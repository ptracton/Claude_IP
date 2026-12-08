#!/usr/bin/env python3
"""claude_rdl_gen.py - Shared SystemRDL output generators for new register IP.

Compiles an IP's .rdl with systemrdl-compiler (the PeakRDL front end) and writes the
outputs that .agents/rdl.md lists, the same way for every IP:

  - SV package     <ip>_reg_pkg.sv   word offsets, reset values, field LSB / width / mask,
                                     STD_ID type code, version, interrupt cause bits
  - VHDL package   <ip>_reg_pkg.vhd  the same constants
  - C header       <ip>_regs.h       byte offsets, absolute addresses, field macros
  - HTML           <ip>_regs.html    one self-contained page

The register file itself is written by hand (as the timer's, IP/system/timer), because a
new IP's regfile carries behaviour (pops, W1C, errors, the standard block) beyond what a
plain register generator gives; the package constants keep it in step with the .rdl.

User-defined properties read from the top addrmap (declared in claude_std_regs.rdl):
claude_ip_type, claude_ip_version, claude_irq_causes. Type codes come from
claude_ip_types.yaml next to claude_std_regs.rdl.

Output is deterministic (no dates), so running a generator twice gives identical files.
"""

import html
import os
import re
import sys

try:
    from systemrdl import RDLCompiler, RDLCompileError
    from systemrdl.node import AddrmapNode, RegNode
except ImportError:  # pragma: no cover - environment problem, reported to the user
    print("ERROR: systemrdl-compiler is not installed (pip install peakrdl).")
    sys.exit(1)


# ---------------------------------------------------------------------------
# Model
# ---------------------------------------------------------------------------
class Field:
    """One register field."""

    def __init__(self, node):
        self.name = node.inst_name
        self.lsb = node.lsb
        self.msb = node.msb
        self.width = node.width
        self.reset = node.get_property("reset") or 0
        self.desc = node.get_property("desc") or ""
        self.access = _access(node)

    @property
    def mask(self):
        return ((1 << self.width) - 1) << self.lsb


class Reg:
    """One register: name without the regfile instance (STD.STD_ID -> STD_ID)."""

    def __init__(self, node):
        self.name = node.inst_name
        self.offset = node.absolute_address
        self.desc = node.get_property("desc") or ""
        self.fields = sorted((Field(f) for f in node.fields()), key=lambda f: f.lsb)

    @property
    def reset(self):
        value = 0
        for f in self.fields:
            value |= (f.reset << f.lsb) & f.mask
        return value


class Map:
    """Compiled register map plus the claude_* properties."""

    def __init__(self, top, types):
        self.name = top.inst_name
        self.desc = top.get_property("desc") or ""
        self.regs = [Reg(n) for n in top.descendants(unroll=True) if isinstance(n, RegNode)]
        self.regs.sort(key=lambda r: r.offset)
        self.ip_type = _prop(top, "claude_ip_type")
        self.version = _prop(top, "claude_ip_version")
        self.irq_causes = _parse_causes(_prop(top, "claude_irq_causes"))
        self.type_code = None
        if self.ip_type is not None:
            if self.ip_type not in types:
                raise SystemExit("ERROR: claude_ip_type '%s' is not in claude_ip_types.yaml"
                                 % self.ip_type)
            self.type_code = types[self.ip_type]

    def version_tuple(self):
        if self.version is None:
            return None
        m = re.fullmatch(r"(\d+)\.(\d+)\.(\d+)", self.version)
        if not m:
            raise SystemExit("ERROR: claude_ip_version '%s' is not major.minor.patch"
                             % self.version)
        return tuple(int(x) for x in m.groups())


def _prop(node, name):
    try:
        return node.get_property(name)
    except LookupError:
        return None


def _access(fnode):
    """Short access string for documentation: RW, RO, WO, W1C, W1P (write 1, pulse)."""
    sw = fnode.get_property("sw").name
    onwrite = fnode.get_property("onwrite")
    if onwrite is not None and onwrite.name == "woclr":
        return "W1C"
    if fnode.get_property("singlepulse"):
        return "W1P"
    return {"rw": "RW", "r": "RO", "w": "WO", "rw1": "RW", "w1": "WO", "na": "--"}.get(sw, sw)


def _parse_causes(text):
    """'0:NOT_EMPTY:level,3:OVERFLOW:sticky' -> [(0, 'NOT_EMPTY', 'level'), ...]."""
    causes = []
    if not text:
        return causes
    for item in text.split(","):
        bit, name, kind = (x.strip() for x in item.split(":"))
        if kind not in ("level", "sticky"):
            raise SystemExit("ERROR: claude_irq_causes: '%s' must be level or sticky" % item)
        causes.append((int(bit), name, kind))
    return sorted(causes)


def load_types(common_rdl_dir):
    """Read claude_ip_types.yaml without a YAML dependency (flat 'name: {code: 0x..}')."""
    path = os.path.join(common_rdl_dir, "claude_ip_types.yaml")
    types = {}
    with open(path) as fh:
        for line in fh:
            m = re.match(r"\s+(\w+):\s*\{\s*code:\s*(0x[0-9a-fA-F]+|\d+)", line)
            if m:
                types[m.group(1)] = int(m.group(2), 0)
    return types


def compile_map(rdl_file, top_name, common_rdl_dir):
    """Compile rdl_file (with the shared include directory) and return a Map."""
    rdlc = RDLCompiler()
    try:
        rdlc.compile_file(rdl_file, incl_search_paths=[common_rdl_dir])
        root = rdlc.elaborate(top_name)
    except RDLCompileError:
        raise SystemExit("ERROR: SystemRDL compile failed: %s" % rdl_file)
    top = root.top
    assert isinstance(top, AddrmapNode)
    return Map(top, load_types(common_rdl_dir))


# ---------------------------------------------------------------------------
# Writers
# ---------------------------------------------------------------------------
def _write(path, text):
    """Write only when the content changed (keeps timestamps for make-style flows)."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if os.path.exists(path):
        with open(path) as fh:
            if fh.read() == text:
                print("  unchanged  %s" % path)
                return
    with open(path, "w") as fh:
        fh.write(text)
    print("  wrote      %s" % path)


def sv_package(m, pkg, addr_w, rdl_name, generator):
    """SystemVerilog package text."""
    up = pkg.upper()
    pfx = m.prefix
    out = [
        "// %s.sv - %s register-file package." % (pkg, m.name),
        "// Auto-generated by %s - do not edit by hand." % generator,
        "// Single source of truth: %s" % rdl_name,
        "",
        "`ifndef %s_SV" % up,
        "`define %s_SV" % up,
        "",
        "package %s;" % pkg,
        "",
        "  // Constants are shared with benches and firmware; the RTL uses a subset.",
        "  /* verilator lint_off UNUSEDPARAM */",
        "  parameter int unsigned %s_ADDR_W = %d; // regfile word-address width" % (pfx, addr_w),
        "",
    ]
    if m.type_code is not None:
        major, minor, patch = m.version_tuple()
        out += [
            "  // STD_ID / STD_VERSION (claude_ip_types.yaml, claude_ip_version)",
            "  parameter logic [15:0] %s_TYPE_CODE     = 16'h%04X; // %s" % (pfx, m.type_code,
                                                                           m.ip_type),
            "  parameter logic [7:0]  %s_VERSION_MAJOR = 8'd%d;" % (pfx, major),
            "  parameter logic [7:0]  %s_VERSION_MINOR = 8'd%d;" % (pfx, minor),
            "  parameter logic [7:0]  %s_VERSION_PATCH = 8'd%d;" % (pfx, patch),
            "",
        ]
    if m.irq_causes:
        out.append("  // Interrupt causes (IRQ_STATUS / IRQ_ENABLE / IRQ_SET / IRQ_OVF bits)")
        out.append("  parameter int unsigned %s_IRQ_N = %d;" % (pfx, m.irq_causes[-1][0] + 1))
        for bit, name, kind in m.irq_causes:
            out.append("  parameter int unsigned %s_IRQ_%s = %d; // %s" % (pfx, name, bit, kind))
        sticky = sum(1 << b for b, _, k in m.irq_causes if k == "sticky")
        out.append("  parameter logic [31:0] %s_IRQ_STICKY_MASK = 32'h%08X;" % (pfx, sticky))
        out.append("")
    out.append("  // Word offsets (byte offset >> 2)")
    for r in m.regs:
        out.append("  parameter logic [%d:0] %s_%s_OFFSET = %d'h%03X; // 0x%03X" % (
            addr_w - 1, pfx, r.name, addr_w, r.offset >> 2, r.offset))
    for r in m.regs:
        out += ["", "  // %s (0x%03X): %s" % (r.name, r.offset, r.desc[:80])]
        out.append("  parameter logic [31:0] %s_%s_RESET = 32'h%08X;" % (pfx, r.name, r.reset))
        for f in r.fields:
            n = "%s_%s_%s" % (pfx, r.name, f.name)
            out.append("  parameter int unsigned %s_LSB = %d; // %s" % (n, f.lsb, f.access))
            out.append("  parameter int unsigned %s_WIDTH = %d;" % (n, f.width))
            out.append("  parameter logic [31:0] %s_MASK = 32'h%08X;" % (n, f.mask))
    out += [
        "  /* verilator lint_on UNUSEDPARAM */",
        "",
        "endpackage : %s" % pkg,
        "",
        "`endif // %s_SV" % up,
        "",
    ]
    return "\n".join(out)


def vhdl_package(m, pkg, addr_w, rdl_name, generator):
    """VHDL-2008 package text (constants only, no body)."""
    pfx = m.prefix
    out = [
        "-- %s.vhd - %s register-file package (VHDL-2008)." % (pkg, m.name),
        "-- Auto-generated by %s - do not edit by hand." % generator,
        "-- Single source of truth: %s" % rdl_name,
        "-- Same constants as %s.sv." % pkg,
        "",
        "library ieee;",
        "use ieee.std_logic_1164.all;",
        "",
        "package %s is" % pkg,
        "",
        "  constant %s_ADDR_W : positive := %d; -- regfile word-address width" % (pfx, addr_w),
        "",
    ]
    if m.type_code is not None:
        major, minor, patch = m.version_tuple()
        out += [
            "  -- STD_ID / STD_VERSION (claude_ip_types.yaml, claude_ip_version)",
            "  constant %s_TYPE_CODE     : std_ulogic_vector(15 downto 0) := x\"%04X\"; -- %s"
            % (pfx, m.type_code, m.ip_type),
            "  constant %s_VERSION_MAJOR : std_ulogic_vector(7 downto 0) := x\"%02X\";"
            % (pfx, major),
            "  constant %s_VERSION_MINOR : std_ulogic_vector(7 downto 0) := x\"%02X\";"
            % (pfx, minor),
            "  constant %s_VERSION_PATCH : std_ulogic_vector(7 downto 0) := x\"%02X\";"
            % (pfx, patch),
            "",
        ]
    if m.irq_causes:
        out.append("  -- Interrupt causes (IRQ_STATUS / IRQ_ENABLE / IRQ_SET / IRQ_OVF bits)")
        out.append("  constant %s_IRQ_N : natural := %d;" % (pfx, m.irq_causes[-1][0] + 1))
        for bit, name, kind in m.irq_causes:
            out.append("  constant %s_IRQ_%s : natural := %d; -- %s" % (pfx, name, bit, kind))
        sticky = sum(1 << b for b, _, k in m.irq_causes if k == "sticky")
        out.append("  constant %s_IRQ_STICKY_MASK : std_ulogic_vector(31 downto 0) := x\"%08X\";"
                   % (pfx, sticky))
        out.append("")
    out.append("  -- Word offsets (byte offset / 4)")
    for r in m.regs:
        bits = format(r.offset >> 2, "0%db" % addr_w)
        out.append("  constant %s_%s_OFFSET : std_ulogic_vector(%d downto 0) := \"%s\"; -- 0x%03X"
                   % (pfx, r.name, addr_w - 1, bits, r.offset))
    for r in m.regs:
        out += ["", "  -- %s (0x%03X): %s" % (r.name, r.offset, r.desc[:80])]
        out.append("  constant %s_%s_RESET : std_ulogic_vector(31 downto 0) := x\"%08X\";"
                   % (pfx, r.name, r.reset))
        for f in r.fields:
            n = "%s_%s_%s" % (pfx, r.name, f.name)
            out.append("  constant %s_LSB : natural := %d; -- %s" % (n, f.lsb, f.access))
            out.append("  constant %s_WIDTH : positive := %d;" % (n, f.width))
            out.append("  constant %s_MASK : std_ulogic_vector(31 downto 0) := x\"%08X\";"
                       % (n, f.mask))
    out += ["", "end package %s;" % pkg, ""]
    return "\n".join(out)


def c_header(m, guard, rdl_name, generator, base_macro=True):
    """C99 header text."""
    pfx = m.prefix
    out = [
        "/* %s - %s register definitions (C99)." % (guard.lower().replace("_h", ".h"), m.name),
        " * Auto-generated by %s - do not edit by hand." % generator,
        " * Single source of truth: %s" % rdl_name,
        " */",
        "",
        "#ifndef %s" % guard,
        "#define %s" % guard,
        "",
        "#include <stdint.h>",
        "",
    ]
    if base_macro:
        out += [
            "/* Base address placeholder - override before including this header. */",
            "#ifndef %s_BASE_ADDR" % pfx,
            "#  define %s_BASE_ADDR  (0x00000000UL)" % pfx,
            "#endif",
            "",
        ]
    if m.type_code is not None:
        major, minor, patch = m.version_tuple()
        out += [
            "/* STD_ID type code and version this header was generated for */",
            "#define %s_TYPE_CODE      (0x%04XU)  /* %s */" % (pfx, m.type_code, m.ip_type),
            "#define %s_VERSION_MAJOR  (%dU)" % (pfx, major),
            "#define %s_VERSION_MINOR  (%dU)" % (pfx, minor),
            "#define %s_VERSION_PATCH  (%dU)" % (pfx, patch),
            "",
        ]
    if m.irq_causes:
        out.append("/* Interrupt causes: bit numbers in IRQ_STATUS / IRQ_ENABLE / IRQ_SET */")
        for bit, name, kind in m.irq_causes:
            out.append("#define %s_IRQ_%s  (%dU)  /* %s */" % (pfx, name, bit, kind))
        sticky = sum(1 << b for b, _, k in m.irq_causes if k == "sticky")
        out.append("#define %s_IRQ_STICKY_MASK  (0x%08XUL)" % (pfx, sticky))
        out.append("")
    out.append("/* Register byte offsets */")
    for r in m.regs:
        out.append("#define %s_%s_OFFSET  (0x%03XU)" % (pfx, r.name, r.offset))
    out.append("")
    if base_macro:
        out.append("/* Register absolute addresses */")
        for r in m.regs:
            out.append("#define %s_%s_ADDR  ((volatile uint32_t *)(%s_BASE_ADDR + %s_%s_OFFSET))"
                       % (pfx, r.name, pfx, pfx, r.name))
        out.append("")
    for r in m.regs:
        out.append("/* %s (0x%03X): %s */" % (r.name, r.offset, r.desc[:90]))
        out.append("#define %s_%s_RESET  (0x%08XUL)" % (pfx, r.name, r.reset))
        for f in r.fields:
            n = "%s_%s_%s" % (pfx, r.name, f.name)
            out.append("/** %s - %s (%s) */" % (f.name, f.desc[:80], f.access))
            out.append("#define %s_LSB    (%dU)" % (n, f.lsb))
            if f.width == 1:
                out.append("#define %s_BIT    (%dU)" % (n, f.lsb))
            out.append("#define %s_WIDTH  (%dU)" % (n, f.width))
            out.append("#define %s_MASK   (0x%08XUL)" % (n, f.mask))
            out.append("#define %s_GET(reg)     (((uint32_t)(reg) & %s_MASK) >> %s_LSB)"
                       % (n, n, n))
            out.append("#define %s_SET(reg, v)  (((uint32_t)(reg) & ~%s_MASK) | "
                       "(((uint32_t)(v) << %s_LSB) & %s_MASK))" % (n, n, n, n))
        out.append("")
    out += ["#endif /* %s */" % guard, ""]
    return "\n".join(out)


def html_doc(m, rdl_name, generator):
    """One self-contained HTML page with every register and field."""
    e = html.escape
    out = [
        "<!DOCTYPE html>",
        "<html><head><meta charset=\"utf-8\"><title>%s registers</title>" % e(m.name),
        "<style>body{font-family:sans-serif;max-width:60em;margin:2em auto}"
        "table{border-collapse:collapse;width:100%%}td,th{border:1px solid #999;"
        "padding:2px 6px;text-align:left;vertical-align:top}th{background:#eee}"
        "code{font-size:95%%}</style></head><body>",
        "<h1>%s</h1>" % e(m.name),
        "<p>%s</p>" % e(m.desc),
        "<p>Generated by %s from %s - do not edit by hand.</p>" % (e(generator), e(rdl_name)),
    ]
    if m.type_code is not None:
        out.append("<p>STD_ID type code <code>0x%04X</code> (%s), version %s.</p>"
                   % (m.type_code, e(m.ip_type), e(m.version)))
    if m.irq_causes:
        out.append("<h2>Interrupt causes</h2><table><tr><th>Bit</th><th>Cause</th>"
                   "<th>Kind</th></tr>")
        for bit, name, kind in m.irq_causes:
            out.append("<tr><td>%d</td><td>%s</td><td>%s</td></tr>" % (bit, e(name), kind))
        out.append("</table>")
    out.append("<h2>Register map</h2><table><tr><th>Offset</th><th>Register</th>"
               "<th>Reset</th><th>Description</th></tr>")
    for r in m.regs:
        out.append("<tr><td><code>0x%03X</code></td><td><a href=\"#%s\">%s</a></td>"
                   "<td><code>0x%08X</code></td><td>%s</td></tr>"
                   % (r.offset, e(r.name), e(r.name), r.reset, e(r.desc)))
    out.append("</table>")
    for r in m.regs:
        out.append("<h3 id=\"%s\">%s (0x%03X)</h3><p>%s</p>" % (e(r.name), e(r.name),
                                                               r.offset, e(r.desc)))
        out.append("<table><tr><th>Bits</th><th>Field</th><th>Access</th><th>Reset</th>"
                   "<th>Description</th></tr>")
        for f in sorted(r.fields, key=lambda x: -x.lsb):
            bits = "%d" % f.lsb if f.width == 1 else "%d:%d" % (f.msb, f.lsb)
            out.append("<tr><td>%s</td><td>%s</td><td>%s</td><td>0x%X</td><td>%s</td></tr>"
                       % (bits, e(f.name), f.access, f.reset, e(f.desc)))
        out.append("</table>")
    out += ["</body></html>", ""]
    return "\n".join(out)


def generate(rdl_file, top_name, prefix, outputs, common_rdl_dir, generator, addr_w=10,
             rdl_name=None):
    """Compile and write the requested outputs.

    outputs: dict with any of the keys sv_pkg, vhdl_pkg, c_header, html -> path.
    """
    m = compile_map(rdl_file, top_name, common_rdl_dir)
    m.prefix = prefix
    rdl_name = rdl_name or os.path.basename(rdl_file)
    if "sv_pkg" in outputs:
        pkg = os.path.splitext(os.path.basename(outputs["sv_pkg"]))[0]
        _write(outputs["sv_pkg"], sv_package(m, pkg, addr_w, rdl_name, generator))
    if "vhdl_pkg" in outputs:
        pkg = os.path.splitext(os.path.basename(outputs["vhdl_pkg"]))[0]
        _write(outputs["vhdl_pkg"], vhdl_package(m, pkg, addr_w, rdl_name, generator))
    if "c_header" in outputs:
        guard = os.path.basename(outputs["c_header"]).upper().replace(".", "_")
        _write(outputs["c_header"], c_header(m, guard, rdl_name, generator,
                                             base_macro=outputs.get("c_base", True)))
    if "html" in outputs:
        _write(outputs["html"], html_doc(m, rdl_name, generator))
    return m
