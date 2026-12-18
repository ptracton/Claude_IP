#!/usr/bin/env python3
"""ip_meta.py - <ip>.ip.yaml generation and consistency check (.agents/IP_SPEC_ip_meta.md v1.3).

Usage (source the IP's setup.sh first):
    python3 IP/common/tools/ip_meta.py IP/system/fifo                 # write the generated sections
    python3 IP/common/tools/ip_meta.py IP/system/fifo --check         # consistency check (PARAMS)
    python3 IP/common/tools/ip_meta.py IP/system/fifo --check --no-elab   # static checks only (static.log)
    python3 IP/common/tools/ip_meta.py IP/system/fifo --selftest      # deliberate mismatches

The file <ip>/<ip>.ip.yaml has a written part (above the line
"# ---- generated sections (ip_meta.py) ----", kept byte for byte) and a generated part
(below it, rewritten by this script, never edited by hand):

  ports         per protocol top: name, dir, width, plane (from the SV and VHDL tops)
  register_map  from the .rdl (IP/common/design/systemrdl/tools/claude_rdl_gen.py)
  resources     {} for now (synthesis readers per IP: later phase)
  status        {steps: {}} for now (regression readers per IP: later phase)

--check (lint.md item 10, reported as PARAMS: PASS / FAIL):
  versions   ip.yaml version = the .rdl's claude_ip_version (STD_VERSION)
  spec       every spec_versions entry names a version in .agents/IP_SPEC_<name>.md's change log
  params     every top (SV and VHDL) has exactly the ip.yaml parameters, same defaults
  ports      SV and VHDL tops of each protocol have identical ports (name, direction, width;
             widths compared at the defaults and at every range boundary)
  planes     every port belongs to exactly one declared plane or group
  ranges     every parameter range is the RTL's elaboration check: each boundary value inside
             the range elaborates, and each value just outside is rejected with the RTL's
             "out of range" message naming the parameter (IP_SPEC_sideband.md rule 6).
             A value rejected by something else (an array bound, an unnamed assertion) is
             a WARN: still refused, but the rule-6 check did not fire first.
             VCS on csun.edu (SV -pvalue+, VHDL -gfile with /TOP/ paths: -gv would set the
             generic in every instance); Verilator / GHDL where they are installed.
  generated  the generated sections in the file are what this script writes now

Each IP provides its compile file lists in verification/tools/ip_meta_hooks.py:
    files(proto, lang, params) -> [paths in analysis order]

Written-part keys added in spec v1.1 (all optional):
  parameters[].values      allowed values when they are not a contiguous range
  parameters[].tops        per-protocol override, e.g. {apb: {values: [32]}}
  groups                   {name: [port, ...]} for IP-specific ports (pins, native ports)
  planes.dma.ports / planes.irq.port are derived from IP_SPEC_sideband.md names
Added in spec v1.2 (2026-12-17, bus_matrix):
  parameters[].type: vector  a vector parameter (SV packed range, VHDL fixed-width vector);
                             its default is not compared and it has no range check
  package defaults           a parameter default naming an IP package constant
                             (pkg::NAME in SV, NAME in VHDL) is resolved from *_pkg.sv / *_pkg.vhd
Added in spec v1.3 (2026-12-17, sram):
  tops.<key>.proto / .variant  more than one top per protocol: key <proto>_<variant>
                             (sram apb_dp: {proto: apb, variant: dp, ...}); ports, ranges and
                             hooks.files() are per key
  parameters[].variants      the parameter exists only in tops of these variants (WIDTH_B: [dp])
  parameters[].vhdl_default  the VHDL generic's literal default when VHDL cannot default one
                             generic to another (WIDTH_B := 0 for "= WIDTH"); that value is
                             not used as a reject case for VHDL
  parameters[].type: bit / string   SV bit (0 / 1, no range check: the type bounds it) /
                             string (default compared as text, no range check)
  default naming a parameter default: WIDTH (another parameter) compared as text
  planes.control.prefix      the register bus ports carry a prefix (sram R_PSEL ...)
  planes.memory_slave        {prefixes: ["", A_, B_]}: bus ports that carry memory data, not
                             registers (prefix + the protocol's bus port names)
  hooks width_names(env)     optional: {name: value or function} for port widths that use an
                             SV localparam or a VHDL package function (sram NPD, pick())
"""

import argparse
import concurrent.futures
import datetime
import importlib.util
import os
import re
import shutil
import socket
import subprocess
import sys

try:
    import yaml
except ImportError:  # pragma: no cover
    print("ERROR: PyYAML is not installed (pip install pyyaml).")
    sys.exit(1)

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
AGENTS = os.path.join(REPO, ".agents")
COMMON = os.path.join(REPO, "IP", "common")
MARKER = "# ---- generated sections (ip_meta.py) ----"
META_VERSION = 1


def _on_csun():
    try:
        name = subprocess.run(["hostname", "-f"], capture_output=True, text=True,
                              timeout=5).stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        name = ""
    return (name or socket.getfqdn()).endswith(".csun.edu")


ON_CSUN = _on_csun()

# ---------------------------------------------------------------------------
# Top-level parsers (house style: rtl.md; ANSI SV ports, VHDL entity with generic / port)
# ---------------------------------------------------------------------------


def _strip_sv_comments(text):
    text = re.sub(r"/\*.*?\*/", " ", text, flags=re.S)
    return re.sub(r"//[^\n]*", "", text)


def _strip_vhdl_comments(text):
    return re.sub(r"--[^\n]*", "", text)


def _split_top(body, sep=","):
    """Split on sep outside parentheses / brackets / braces."""
    out, depth, cur = [], 0, []
    for ch in body:
        if ch in "([{":
            depth += 1
        elif ch in ")]}":
            depth -= 1
        if ch == sep and depth == 0:
            out.append("".join(cur))
            cur = []
        else:
            cur.append(ch)
    if "".join(cur).strip():
        out.append("".join(cur))
    return [s.strip() for s in out if s.strip()]


def _balanced(text, start):
    """text[start] == '(' -> index of the matching ')'."""
    depth = 0
    for i in range(start, len(text)):
        if text[i] == "(":
            depth += 1
        elif text[i] == ")":
            depth -= 1
            if depth == 0:
                return i
    raise ValueError("unbalanced parentheses")


def norm_expr(e):
    return re.sub(r"\s+", "", e)


def parse_sv_top(path, module):
    """-> (params [(name, default expr)], ports [(name, dir, width)]) of an ANSI SV module."""
    text = _strip_sv_comments(open(path).read())
    text = re.sub(r"`(ifdef|ifndef|else|endif)\b[^\n]*", "", text)
    m = re.search(r"\bmodule\s+%s\b" % re.escape(module), text)
    if not m:
        raise ValueError("module %s not found in %s" % (module, path))
    i = m.end()
    params = []
    rest = text[i:].lstrip()
    if rest.startswith("#"):
        p0 = text.index("(", i)
        p1 = _balanced(text, p0)
        for item in _split_top(text[p0 + 1:p1]):
            if re.match(r"localparam\b", item):
                continue                                 # v1.3: not settable (sram NPD)
            pm = re.match(r"(?:parameter\s+)?(?:(?:[\w:]+|\[[^\]]*\])\s*)*?(\w+)\s*=\s*(.+)$", item,
                          re.S)  # v1.2: packed ranges (logic [N*4-1:0] P = ...)
            if not pm:
                raise ValueError("cannot parse parameter '%s' in %s" % (item, path))
            params.append((pm.group(1), norm_expr(pm.group(2))))
        i = p1 + 1
    q0 = text.index("(", i)
    q1 = _balanced(text, q0)
    ports, last_dir, last_w = [], None, ""
    for item in _split_top(text[q0 + 1:q1]):
        pm = re.match(r"(input|output|inout)\s+(?:(?:logic|wire|reg|bit|var)\s+)*"
                      r"(?:(signed|unsigned)\s+)?(\[[^\]]+\])?\s*(\w+)$", item, re.S)
        if pm:
            last_dir, last_w = pm.group(1), norm_expr(pm.group(3) or "")
            ports.append((pm.group(4), last_dir, last_w))
        elif re.match(r"\w+$", item) and last_dir:
            ports.append((item, last_dir, last_w))       # continuation: same dir / width
        else:
            raise ValueError("cannot parse port '%s' in %s" % (item, path))
    return params, ports


def _vhdl_width(typ):
    m = re.search(r"\((.+)\s+(downto|to)\s+(.+)\)\s*$", typ, re.S | re.I)
    if not m:
        return ""
    hi, lo = norm_expr(m.group(1)), norm_expr(m.group(3))
    return "[%s:%s]" % ((hi, lo) if m.group(2).lower() == "downto" else (lo, hi))


def parse_vhdl_entity(path, entity):
    """-> (generics [(name, default expr)], ports [(name, dir, width)]) of a VHDL entity."""
    text = _strip_vhdl_comments(open(path).read())
    m = re.search(r"\bentity\s+%s\s+is\b" % re.escape(entity), text, re.I)
    if not m:
        raise ValueError("entity %s not found in %s" % (entity, path))
    end = re.search(r"\bend\s+(entity\b|%s\b)" % re.escape(entity), text[m.end():], re.I)
    body = text[m.end():m.end() + end.start()]
    params, ports = [], []
    g = re.search(r"\bgeneric\s*\(", body, re.I)
    if g:
        g1 = _balanced(body, g.end() - 1)
        for item in _split_top(body[g.end():g1], ";"):
            gm = re.match(r"([\w\s,]+?)\s*:\s*([^:]+?)\s*(?::=\s*(.+))?$", item, re.S)
            for name in gm.group(1).split(","):
                params.append((name.strip(), norm_expr(gm.group(3) or "")))
    p = re.search(r"\bport\s*\(", body, re.I)
    p1 = _balanced(body, p.end() - 1)
    dirs = {"in": "input", "out": "output", "inout": "inout", "buffer": "output"}
    for item in _split_top(body[p.end():p1], ";"):
        pm = re.match(r"([\w\s,]+?)\s*:\s*(in|out|inout|buffer)\s+(.+)$", item, re.S | re.I)
        if not pm:
            raise ValueError("cannot parse port '%s' in %s" % (item, path))
        for name in pm.group(1).split(","):
            ports.append((name.strip(), dirs[pm.group(2).lower()], _vhdl_width(pm.group(3))))
    return params, ports


# ---------------------------------------------------------------------------
# Width / default expressions: compared textually, else evaluated
# ---------------------------------------------------------------------------


def _clog2(x):
    return max(0, (int(x) - 1).bit_length())


def eval_expr(expr, env):
    """Integer value of a width / default expression under env, or None."""
    e = expr.replace("$clog2", "clog2").replace("**", "^^")
    e = re.sub(r"(?<![/])/(?![/])", "//", e).replace("^^", "**")
    e = re.sub(r"\bmod\b", "%", e, flags=re.I)
    if re.search(r"[^\w\s()+\-*/%,]", e):
        return None
    try:
        return int(eval(e, {"__builtins__": {}}, dict(env, clog2=_clog2)))  # noqa: S307
    except Exception:
        return None


def _unscope(expr):
    """pkg::NAME -> NAME (package constants are looked up by name, spec v1.2)."""
    return re.sub(r"\b\w+::", "", expr)


def width_bits(w, env):
    if not w:
        return 1
    m = re.fullmatch(r"\[(.+):(.+)\]", w)
    hi, lo = eval_expr(m.group(1), env), eval_expr(m.group(2), env)
    return None if hi is None or lo is None else hi - lo + 1


# ---------------------------------------------------------------------------
# Planes (IP_SPEC_sideband.md port table)
# ---------------------------------------------------------------------------

BUS_RE = {
    "apb": r"P[A-Z]+n?",
    "ahb": r"H[A-Z]+n?",
    "axi4l": r"ACLK|ARESETn|(AW|W|B|AR|R)[A-Z]+",
    "wb": r"[A-Z]+_[IO]",
    "axi4": r"ACLK|ARESETn|(AW|W|B|AR|R)[A-Z]+",
}
SIDEBAND = [  # (regex, plane, needs) - needs: key of the written part that must declare it
    (r"irq_o", "irq", "planes.irq"),
    (r"dbg_freeze_i|idle_o|idle_\w+_o|wake_\w+_o", "sideband", None),
    (r"qreq_n_i|qaccept_n_o|qdeny_o|qactive_o", "power", "power.pwr_gate"),
    (r"dma_(tx|rx)_(req_o|ack_i)", "dma", "planes.dma"),
    (r"evt_\w+_[io]", "events", "planes.events"),
    (r"[sm]_ctl_\w+", "ctl_port", "planes.ctl_port"),
    (r"tick_\w+_i", "ticks", "ticks"),
    (r"test_mode_i|scan_en_i", "dft", "planes.dft"),
]


def _get(meta, dotted):
    v = meta
    for k in dotted.split("."):
        if not isinstance(v, dict):
            return None
        v = v.get(k)
    return v


def top_proto(meta, key):
    """Protocol of a tops key (spec v1.3: key <proto>_<variant> with a proto field)."""
    t = (meta.get("tops") or {}).get(key) or {}
    return t.get("proto", key)


def classify(meta, key, name):
    """[(plane, problem or None)] for one port; a valid port has exactly one entry."""
    hits = []
    bus = BUS_RE[top_proto(meta, key)]
    ctl = _get(meta, "planes.control")
    pre = (ctl.get("prefix") or "") if isinstance(ctl, dict) else ""
    if re.fullmatch(re.escape(pre) + "(?:%s)" % bus, name):
        hits.append(("control", None))
    for mp in (_get(meta, "planes.memory_slave.prefixes") or []):
        if re.fullmatch(re.escape(mp) + "(?:%s)" % bus, name):
            hits.append(("memory_slave", None))
    for rx, plane, need in SIDEBAND:
        if re.fullmatch(rx, name):
            ok = need is None or bool(_get(meta, need))
            hits.append((plane, None if ok else "%s not declared" % need))
    for s in (_get(meta, "planes.streams") or []):
        if name == s["port"] or name.startswith(s["port"] + "_"):
            hits.append(("stream:" + s["port"], None))
    for g, names in (meta.get("groups") or {}).items():
        if name in names:
            hits.append(("group:" + g, None))
    return hits


# ---------------------------------------------------------------------------
# Spec versions
# ---------------------------------------------------------------------------


def spec_versions_known(name):
    path = os.path.join(AGENTS, "IP_SPEC_%s.md" % name)
    if not os.path.isfile(path):
        return None
    text = open(path).read()
    log = text[text.find("## Change log"):] if "## Change log" in text else ""
    vers = set(re.findall(r"^\|\s*(\d+(?:\.\d+)+)\s*\|", log, re.M))
    m = re.search(r"Spec version:\s*\*\*([\d.]+)\*\*", text)
    if m:
        vers.add(m.group(1))
    return vers


# ---------------------------------------------------------------------------
# The IP
# ---------------------------------------------------------------------------


class Ip:
    def __init__(self, ip_dir):
        self.dir = os.path.abspath(ip_dir)
        self.name = os.path.basename(self.dir)
        self.path = os.path.join(self.dir, "%s.ip.yaml" % self.name)
        if not os.path.isfile(self.path):
            raise SystemExit("ERROR: %s not found" % self.path)
        text = open(self.path).read()
        if MARKER not in text:
            raise SystemExit("ERROR: %s has no '%s' line" % (self.path, MARKER))
        self.written_text = text[:text.index(MARKER)]
        self.generated_text = text[text.index(MARKER):]
        self.meta = yaml.safe_load(text) or {}
        self.sv_dir = os.path.join(self.dir, "design", "rtl", "verilog")
        self.vhdl_dir = os.path.join(self.dir, "design", "rtl", "vhdl")

    # --- tops ---------------------------------------------------------------
    def tops(self):
        return self.meta.get("tops") or {}

    def sv_file(self, module):
        return os.path.join(self.sv_dir, module + ".sv")

    def vhdl_file(self, entity):
        return os.path.join(self.vhdl_dir, entity + ".vhd")

    def parsed(self, proto):
        t = self.tops()[proto]
        out = {}
        if "sv" in t:
            out["sv"] = parse_sv_top(self.sv_file(t["sv"]), t["sv"])
        if "vhdl" in t:
            out["vhdl"] = parse_vhdl_entity(self.vhdl_file(t["vhdl"]), t["vhdl"])
        return out

    # --- package constants (spec v1.2) -----------------------------------------
    def pkg_consts(self, lang):
        """{NAME: int} of the integer constants in the IP's own packages (*_pkg.sv /
        *_pkg.vhd), so a parameter default such as bus_matrix_pkg::BM_NUM_MASTERS (SV) or
        BM_NUM_MASTERS (VHDL, use work.<pkg>.all) can be compared with ip.yaml."""
        d = self.sv_dir if lang == "sv" else self.vhdl_dir
        ext = "_pkg.sv" if lang == "sv" else "_pkg.vhd"
        rx = (r"\b(?:localparam|parameter)\s+(?:[\w:]+\s+|\[[^\]]*\]\s*)*?(\w+)\s*=\s*([^;]+);" if lang == "sv"
              else r"\bconstant\s+(\w+)\s*:\s*[^:;]+:=\s*([^;]+);")
        env = {}
        for f in sorted(os.listdir(d)) if os.path.isdir(d) else []:
            if not f.endswith(ext):
                continue
            text = open(os.path.join(d, f)).read()
            text = _strip_sv_comments(text) if lang == "sv" else _strip_vhdl_comments(text)
            for name, expr in re.findall(rx, text, re.I):
                v = eval_expr(_unscope(norm_expr(expr)), env)
                if v is not None:
                    env[name] = v
        return env

    # --- parameters -----------------------------------------------------------
    def variant(self, key):
        return (self.tops().get(key) or {}).get("variant")

    def params(self, key=None):
        """All parameters, or (key given) those of that top (spec v1.3 variants)."""
        ps = self.meta.get("parameters") or []
        if key is None:
            return ps
        v = self.variant(key)
        return [p for p in ps if "variants" not in p or v in p["variants"]]

    def defaults(self, key=None):
        """Integer defaults only: a type: vector parameter (v1.2) has no checked default, a
        string parameter (v1.3) none for widths. A default naming another parameter (v1.3,
        WIDTH_B: WIDTH) is resolved to that parameter's value."""
        d = {p["name"]: p["default"] for p in self.params(key)
             if p.get("type") not in ("vector", "string")}
        for _ in range(len(d)):
            for k, v in d.items():
                if isinstance(v, str):
                    r = eval_expr(norm_expr(v), {a: b for a, b in d.items()
                                                 if not isinstance(b, str)})
                    if r is not None:
                        d[k] = r
        return d

    def allowed(self, p, proto):
        """('range', lo, hi) / ('values', [..]) / None for parameter p on this top."""
        if p.get("type") in ("bit", "string", "vector"):
            return None
        spec = dict(p)
        ov = p.get("tops") or {}
        spec.update(ov.get(proto) or ov.get(top_proto(self.meta, proto)) or {})
        if "values" in spec and isinstance(spec["values"], list):
            return ("values", sorted(spec["values"]))
        if "range" in spec:
            return ("range", spec["range"][0], spec["range"][1])
        return None

    def envs(self, proto):
        """Parameter environments for width comparison: defaults + each boundary value
        (a parameter defaulting to another one follows it unless it is the one varied)."""
        d = self.defaults(proto)
        refs = {p["name"]: norm_expr(p["default"]) for p in self.params(proto)
                if isinstance(p.get("default"), str) and p["name"] in d}
        out = [dict(d)]
        for p in self.params(proto):
            a = self.allowed(p, proto)
            vals = a[1] if a and a[0] == "values" else ([a[1], a[2]] if a else [])
            for v in vals:
                e = dict(d, **{p["name"]: v})
                for k, r in refs.items():
                    if k != p["name"] and r == p["name"]:
                        e[k] = v
                out.append(e)
        # v1.3: names the port widths use beyond the parameters (an SV localparam, a VHDL
        # package function), from the IP's hooks: width_names(env) -> {name: value / callable}
        hooks = self.hooks()
        if hooks is not None and hasattr(hooks, "width_names"):
            out = [dict(e, **hooks.width_names(e)) for e in out]
        return out

    def hooks(self):
        if not hasattr(self, "_hooks"):
            self._hooks = load_hooks(self)
        return self._hooks

    # --- registers ------------------------------------------------------------
    def rdl_path(self):
        rel = _get(self.meta, "registers.rdl")
        return os.path.join(self.dir, rel) if rel else None

    def rdl_version(self):
        """claude_ip_version from the .rdl text (no compiler needed)."""
        p = self.rdl_path()
        if not p:
            return None
        m = re.search(r'claude_ip_version\s*=\s*"([^"]+)"', open(p).read())
        return m.group(1) if m else None

    def reg_map(self):
        rdl_rel = _get(self.meta, "registers.rdl")
        if not rdl_rel:
            return None
        rdl = os.path.join(self.dir, rdl_rel)
        tops = re.findall(r"^\s*addrmap\s+(\w+)\s*\{", open(rdl).read(), re.M)
        common_rdl = os.path.join(COMMON, "design", "systemrdl")
        sys.path.insert(0, os.path.join(common_rdl, "tools"))
        import claude_rdl_gen  # noqa: E402
        try:
            return claude_rdl_gen.compile_map(rdl, tops[-1], common_rdl)
        except SystemExit:
            # not SystemRDL that systemrdl-compiler accepts (the compiler printed why):
            # register_map is written as null and --check reports it
            return False


# ---------------------------------------------------------------------------
# Generated sections
# ---------------------------------------------------------------------------


def _flow(d):
    return yaml.safe_dump(d, default_flow_style=True, sort_keys=False, width=10000).strip()


def rdl_available():
    """systemrdl-compiler importable (a bare 'systemrdl' namespace directory does not count)."""
    try:
        from systemrdl import RDLCompiler  # noqa: F401
        return True
    except ImportError:
        return False


def generate(ip, regs=True):
    """Text of the generated part (from the marker line to the end). regs False: the
    register_map lines are left out (systemrdl-compiler missing; --check compares the rest)."""
    lines = [MARKER,
             "# Do not edit below this line: IP/common/tools/ip_meta.py rewrites it.",
             "ports:"]
    for proto in ip.tops():
        lines.append("  %s:" % proto)
        par = ip.parsed(proto)
        lang = "sv" if "sv" in par else "vhdl"
        for name, d, w in par[lang][1]:
            planes = [pl for pl, _ in classify(ip.meta, proto, name)]
            lines.append("    - " + _flow({"name": name, "dir": d, "width": w or "1",
                                           "plane": planes[0] if len(planes) == 1 else None}))
    m = ip.reg_map() if regs else None
    if not regs:
        pass
    elif m is None:
        lines.append("register_map: []")
    elif m is False:
        lines.append("register_map: null   # %s does not compile with systemrdl-compiler"
                     % _get(ip.meta, "registers.rdl"))
    else:
        lines.append("register_map:")
        for r in m.regs:
            lines.append("  - name: %s" % r.name)
            lines.append("    offset: 0x%03X" % r.offset)
            lines.append("    reset: 0x%08X" % r.reset)
            lines.append("    fields:")
            for f in r.fields:
                bits = "%d" % f.lsb if f.width == 1 else "%d:%d" % (f.msb, f.lsb)
                lines.append("      - " + _flow({"name": f.name, "bits": bits,
                                                 "access": f.access, "reset": f.reset}))
    lines += ["resources: {}   # per PDK / FPGA: later phase (synthesis readers per IP)",
              "status:         # per step: later phase (regression readers per IP)",
              "  steps: {}", ""]
    return "\n".join(lines)


# ---------------------------------------------------------------------------
# Elaboration (ranges)
# ---------------------------------------------------------------------------


def load_hooks(ip):
    path = os.path.join(ip.dir, "verification", "tools", "ip_meta_hooks.py")
    if not os.path.isfile(path):
        return None
    sys.path.insert(0, os.path.dirname(path))
    spec = importlib.util.spec_from_file_location("ip_meta_hooks_" + ip.name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def _run(cmd, cwd, log, timeout=1800):
    try:
        p = subprocess.run(cmd, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                           text=True, errors="replace", timeout=timeout)
        out, rc = p.stdout, p.returncode
    except subprocess.TimeoutExpired:
        out, rc = "TIMEOUT after %d s" % timeout, 124
    with open(log, "a") as fh:
        fh.write("$ %s\n%s\n" % (" ".join(cmd), out))
    return rc, out


def elab_tool(lang, want):
    if want in ("auto", "vcs") and shutil.which("vcs"):
        return "vcs"
    if want in ("auto", "oss"):
        if lang == "sv" and shutil.which("verilator"):
            return "verilator"
        if lang == "vhdl" and shutil.which("ghdl"):
            return "ghdl"
    return None


def elaborate(tool, lang, top, files, over, wdir):
    """-> (elaborated ok, log text)."""
    os.makedirs(wdir, exist_ok=True)
    log = os.path.join(wdir, "elab.log")
    open(log, "w").close()
    if tool == "vcs":
        with open(os.path.join(wdir, "synopsys_sim.setup"), "w") as fh:
            fh.write("WORK > DEFAULT\nDEFAULT : ./work_lib\n")
        os.makedirs(os.path.join(wdir, "work_lib"), exist_ok=True)
        if lang == "sv":
            rc, _ = _run(["vlogan", "-full64", "-sverilog"] + files, wdir, log)
            ov = ["-pvalue+%s.%s=%s" % (top, k, v) for k, v in over.items()]
        else:
            rc, _ = _run(["vhdlan", "-full64", "-vhdl08"] + files, wdir, log)
            gfile = os.path.join(wdir, "generics.txt")
            with open(gfile, "w") as fh:
                for k, v in over.items():
                    fh.write("assign %s /%s/%s\n" % (v, top.upper(), k))
            ov = ["-lca", "-gfile", gfile]      # -gfile is an LCA feature
        ok = rc == 0
        if ok:
            rc, _ = _run(["vcs", "-full64"] + ov + [top, "-o", "simv"], wdir, log)
            ok = rc == 0
        if ok:
            rc, out = _run([os.path.join(wdir, "simv")], wdir, log, timeout=300)
            ok = rc == 0 and not re.search(r"Error-\[|\bFATAL\b|\bFAILURE\b|"
                                           r"severity failure", out, re.I)
    elif tool == "verilator":
        rc, _ = _run(["verilator", "--lint-only", "-Wno-fatal", "--top-module", top]
                     + ["-G%s=%s" % (k, v) for k, v in over.items()] + files, wdir, log)
        ok = rc == 0
    else:  # ghdl
        ok = True
        for f in files:
            rc, _ = _run(["ghdl", "-a", "--std=08", "--workdir=" + wdir, f], wdir, log)
            ok = ok and rc == 0
        if ok:
            rc, _ = _run(["ghdl", "--synth", "--std=08", "--workdir=" + wdir]
                         + ["-g%s=%s" % (k, v) for k, v in over.items()] + [top], wdir, log)
            ok = rc == 0
    return ok, open(log, errors="replace").read()


def range_cases(ip, proto, lang=None):
    """[(param, value, expect_ok)] for one top (and language: a VHDL sentinel default,
    spec v1.3 vhdl_default, is accepted by VHDL and is not a reject case there)."""
    cases = []
    for p in ip.params(proto):
        a = ip.allowed(p, proto)
        if not a:
            continue
        if a[0] == "range":
            lo, hi = a[1], a[2]
            cases += [(p["name"], lo, True), (p["name"], hi, True), (p["name"], hi + 1, False)]
            if lo > 0:
                cases.append((p["name"], lo - 1, False))
        else:
            vals = a[1]
            cases += [(p["name"], v, True) for v in vals]
            cases.append((p["name"], vals[-1] + 1, False))
            if vals[0] > 0:
                cases.append((p["name"], vals[0] - 1, False))
            gap = next((v + 1 for v, n in zip(vals, vals[1:]) if n > v + 1), None)
            if gap is not None:
                cases.append((p["name"], gap, False))
    if lang == "vhdl":
        sent = {p["name"]: p["vhdl_default"] for p in ip.params(proto) if "vhdl_default" in p}
        cases = [c for c in cases if c[2] or sent.get(c[0]) != c[1]]
    return cases


def check_ranges(ip, hooks, tool_want, jobs, work, only_tops=None, extra=None):
    """-> [(ok or None, line)]."""
    if hooks is None:
        return [(False, "FAIL: ranges  (verification/tools/ip_meta_hooks.py missing)")]
    jobs_l = []
    for proto, t in ip.tops().items():
        if only_tops and proto not in only_tops:
            continue
        for lang in ("sv", "vhdl"):
            if lang not in t:
                continue
            tool = elab_tool(lang, tool_want)
            for name, v, expect in (extra or {}).get(proto, range_cases(ip, proto, lang)):
                jobs_l.append((proto, lang, t[lang], tool, name, v, expect))
    res = []

    def one(job):
        proto, lang, top, tool, name, v, expect = job
        tag = "%s %s/%s %s=%s %s" % ("accept" if expect else "reject", proto, lang, name, v,
                                     "" if tool is None else "(%s)" % tool)
        if tool is None:
            return (None, "SKIPPED: range %s  (no elaboration tool for %s)" % (tag, lang))
        p = dict(ip.defaults(proto), **{name: v})
        files = hooks.files(proto, lang, p)
        wdir = os.path.join(work, "%s_%s_%s_%s" % (proto, lang, name, v))
        shutil.rmtree(wdir, ignore_errors=True)
        ok, log = elaborate(tool, lang, top, files, {name: v}, wdir)
        if not expect and not ok and not re.search(
                r"\b%s\b.{0,200}?out of range|out of range[^\n]*\b%s\b" % (name, name),
                log, re.I | re.S):
            # rejected, but not by a rule-6 check naming the parameter: a warning (user
            # 2026-12-15); the first error line and the log are kept
            first = next((ln.strip() for ln in log.splitlines()
                          if re.search(r"Error-\[|FAILURE|\$error|\bfatal\b", ln, re.I)
                          and not ln.startswith("$ ")), "?")
            keep = os.path.join(work, "warn_%s_%s_%s_%s.log" % (proto, lang, name, v))
            shutil.copy(os.path.join(wdir, "elab.log"), keep)
            shutil.rmtree(wdir, ignore_errors=True)
            return (True, "WARN: range %s  (rejected without a '%s ... out of range' check: "
                          "%s; %s)" % (tag, name, first[:120], keep))
        if expect:
            good = ok
            why = "" if ok else "rejected"
        else:
            # the RTL's message names the parameter (rule 6); a VHDL generic's own type range
            # ("DEPTH := POSITIVE(0);" / "Value 0 is out of range ...") is a line apart
            msg = re.search(r"\b%s\b.{0,200}?out of range|out of range[^\n]*\b%s\b"
                            % (name, name), log, re.I | re.S)
            good = (not ok) and msg is not None
            why = ("elaborated" if ok else
                   "" if msg else "failed without an '%s ... out of range' message" % name)
        if good:
            shutil.rmtree(wdir, ignore_errors=True)     # keep only failing cases (disk)
        return (good, "%s: range %s%s" % ("PASS" if good else "FAIL", tag,
                                          "" if good else "  (%s; %s)" % (why, wdir)))

    with concurrent.futures.ThreadPoolExecutor(max_workers=max(1, jobs)) as ex:
        res = list(ex.map(one, jobs_l))
    return res


# ---------------------------------------------------------------------------
# Static checks
# ---------------------------------------------------------------------------


def check_static(ip, mutate=None):
    """-> [(ok, line)]. mutate(name, obj) lets --selftest inject mismatches."""
    res = []
    meta = ip.meta if mutate is None else mutate("meta", ip.meta)
    # meta_version / name
    ok = meta.get("meta_version") == META_VERSION and meta.get("name") == ip.name
    res.append((ok, "%s: meta  meta_version %s, name %s" % ("PASS" if ok else "FAIL",
                                                           meta.get("meta_version"),
                                                           meta.get("name"))))
    # version = claude_ip_version
    rv = ip.rdl_version()
    if ip.rdl_path():
        ok = str(meta.get("version")) == str(rv)
        res.append((ok, "%s: version  ip.yaml %s, rdl claude_ip_version %s"
                        % ("PASS" if ok else "FAIL", meta.get("version"), rv)))
    # spec versions
    for name, ver in (meta.get("spec_versions") or {}).items():
        known = spec_versions_known(name)
        ok = known is not None and str(ver) in known
        why = ("no .agents/IP_SPEC_%s.md" % name if known is None else
               "known: %s" % ", ".join(sorted(known, key=lambda s: [int(x) for x in
                                                                    s.split(".")])))
        res.append((ok, "%s: spec %s %s%s" % ("PASS" if ok else "FAIL", name, ver,
                                              "" if ok else "  (%s)" % why)))
    consts = {lang: ip.pkg_consts(lang) for lang in ("sv", "vhdl")}
    for proto in meta.get("tops") or {}:
        var = ((meta.get("tops") or {}).get(proto) or {}).get("variant")
        plist = [p for p in meta.get("parameters") or []
                 if "variants" not in p or var in p["variants"]]       # v1.3 variants
        want = [p["name"] for p in plist]
        par = ip.parsed(proto)
        if mutate is not None:
            par = mutate("parsed:" + proto, par)
        # parameters: names, order-free; defaults equal
        for lang, (params, _) in par.items():
            names = [n for n, _ in params]
            miss = [n for n in want if n not in names]
            extra = [n for n in names if n not in want]
            defaults = {p["name"]: p.get("vhdl_default", p["default"]) if lang == "vhdl"
                        else p["default"] for p in plist
                        if p.get("type") != "vector"}            # v1.2: vector defaults not checked
            bad_def = [n for n, e in params if n in defaults
                       and not _default_eq(e, defaults[n], consts[lang])]
            ok = not (miss or extra or bad_def)
            det = "; ".join(x for x in ("missing " + ",".join(miss) if miss else "",
                                        "not in ip.yaml " + ",".join(extra) if extra else "",
                                        "default differs " + ",".join(bad_def)
                                        if bad_def else "") if x)
            res.append((ok, "%s: params %s/%s  %d parameters%s"
                            % ("PASS" if ok else "FAIL", proto, lang, len(names),
                               "" if ok else "  (%s)" % det)))
        # ports: SV == VHDL
        if "sv" in par and "vhdl" in par:
            sv = par["sv"][1]
            vh = par["vhdl"][1]
            probs = []
            sv_n = [n for n, _, _ in sv]
            vh_n = [n for n, _, _ in vh]
            if sv_n != vh_n:
                only_sv = [n for n in sv_n if n not in vh_n]
                only_vh = [n for n in vh_n if n not in sv_n]
                if only_sv:
                    probs.append("only in SV: " + ",".join(only_sv))
                if only_vh:
                    probs.append("only in VHDL: " + ",".join(only_vh))
                if not (only_sv or only_vh):
                    probs.append("order differs")
            vmap = {n: (d, w) for n, d, w in vh}
            envs = ip.envs(proto)
            for n, d, w in sv:
                if n not in vmap:
                    continue
                vd, vw = vmap[n]
                if d != vd:
                    probs.append("%s direction %s / %s" % (n, d, vd))
                elif w != vw:
                    bits = [(width_bits(w, e), width_bits(vw, e)) for e in envs]
                    if any(a is None or a != b for a, b in bits):
                        probs.append("%s width %s / %s" % (n, w or "1", vw or "1"))
            ok = not probs
            res.append((ok, "%s: ports %s  SV and VHDL, %d ports%s"
                            % ("PASS" if ok else "FAIL", proto, len(sv),
                               "" if ok else "  (%s)" % "; ".join(probs))))
        # planes
        lang = "sv" if "sv" in par else "vhdl"
        probs = []
        for n, _, _ in par[lang][1]:
            hits = classify(meta, proto, n)
            if not hits:
                probs.append("%s: no plane or group" % n)
            elif len(hits) > 1:
                probs.append("%s: in %s" % (n, ", ".join(h for h, _ in hits)))
            elif hits[0][1]:
                probs.append("%s: %s" % (n, hits[0][1]))
        ok = not probs
        res.append((ok, "%s: planes %s  every port in exactly one declared plane / group%s"
                        % ("PASS" if ok else "FAIL", proto,
                           "" if ok else "  (%s)" % "; ".join(probs))))
    return res


def _default_eq(rtl, want, consts):
    """RTL default expression == ip.yaml default: as text (a string literal, v1.3, or a
    default naming another parameter), else as integers (package constants resolved)."""
    if isinstance(want, str):
        return norm_expr(rtl) in (norm_expr(want), '"%s"' % want) or (
            _unscope(norm_expr(rtl)) == norm_expr(want))
    return eval_expr(_unscope(rtl), consts) == want


def _drop_regs(text):
    return re.sub(r"^register_map:.*?(?=^resources:)", "", text, flags=re.M | re.S)


def check_generated(ip):
    if rdl_available() or not ip.rdl_path():
        gen = generate(ip)
        ok = ip.generated_text == gen
        res = [(ok, "%s: generated  sections up to date%s"
                    % ("PASS" if ok else "FAIL",
                       "" if ok else "  (run ip_meta.py %s)" % ip.dir))]
        if re.search(r"^register_map: null", gen, re.M):
            res.append((False, "FAIL: registers  %s does not compile with systemrdl-compiler"
                               % _get(ip.meta, "registers.rdl")))
        return res
    ok = _drop_regs(ip.generated_text) == generate(ip, regs=False)
    return [(ok, "%s: generated  ports / resources / status up to date%s"
                 % ("PASS" if ok else "FAIL", "" if ok else "  (run ip_meta.py %s)" % ip.dir)),
            (None, "SKIPPED: generated  register_map  (systemrdl-compiler not installed)")]


# ---------------------------------------------------------------------------
# Self-test: the spec's deliberate mismatches must be caught
# ---------------------------------------------------------------------------


def selftest(ip, hooks, tool_want, work):
    res = []

    def expect_fail(label, lines):
        caught = any(ok is False for ok, _ in lines)
        res.append((caught, "%s: selftest %s  %s" % ("PASS" if caught else "FAIL", label,
                                                     "caught" if caught else "NOT caught")))

    proto = next(iter(ip.tops()))

    def vhdl_extra(kind, obj):
        if kind == "parsed:" + proto and "vhdl" in obj:
            p, ports = obj["vhdl"]
            obj = dict(obj, vhdl=(p, ports + [("selftest_extra_i", "input", "")]))
        return obj
    expect_fail("port only in VHDL", check_static(ip, vhdl_extra))

    def bad_spec(kind, obj):
        if kind == "meta":
            obj = dict(obj, spec_versions=dict(obj.get("spec_versions") or {},
                                               sideband="9.9"))
        return obj
    expect_fail("unknown spec version", check_static(ip, bad_spec))

    # v1.2: a default from a package constant must still be compared (and caught when wrong)
    sv_par = ip.parsed(proto).get("sv", ([], []))[0]
    pkg_p = next((n for n, e in sv_par if "::" in e
                  and any(q["name"] == n and q.get("type") != "vector" for q in ip.params())), None)
    if pkg_p is None:
        res.append((None, "SKIPPED: selftest package default  (no parameter default from a package)"))
    else:
        def bad_default(kind, obj):
            if kind == "meta":
                obj = dict(obj, parameters=[dict(q, default=q["default"] + 1)
                                            if q["name"] == pkg_p else q
                                            for q in obj.get("parameters") or []])
            return obj
        expect_fail("package default differs (%s)" % pkg_p, check_static(ip, bad_default))

    # v1.3: a variant-only parameter claimed for every top must be caught on the others
    var_p = next((q["name"] for q in ip.params() if q.get("variants")), None)
    if var_p is not None:
        def no_variants(kind, obj):
            if kind == "meta":
                obj = dict(obj, parameters=[{k: v for k, v in q.items() if k != "variants"}
                                            if q["name"] == var_p else q
                                            for q in obj.get("parameters") or []])
            return obj
        expect_fail("variant parameter on every top (%s)" % var_p,
                    check_static(ip, no_variants))

    ranged = next(((p, ip.allowed(p, proto)) for p in ip.params(proto)
                   if ip.allowed(p, proto) and ip.allowed(p, proto)[0] == "range"), None)
    if ranged is None:
        res.append((None, "SKIPPED: selftest range wider than RTL  (no ranged parameter)"))
    else:
        p, a = ranged
        # widened by one: the old hi + 1 is now claimed in range and must be rejected by the RTL
        lines = check_ranges(ip, hooks, tool_want, 1, work, only_tops=[proto],
                             extra={proto: [(p["name"], a[2] + 1, True)]})
        if all(ok is None for ok, _ in lines):
            res.append((None, "SKIPPED: selftest range wider than RTL  (no elaboration tool)"))
        else:
            expect_fail("range wider than RTL (%s up to %d)" % (p["name"], a[2] + 1), lines)

    regs = rdl_available() or not ip.rdl_path()
    a, b = generate(ip, regs), generate(ip, regs)
    res.append((a == b, "%s: selftest generated sections reproducible"
                        % ("PASS" if a == b else "FAIL")))
    return res


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0],
                                 formatter_class=argparse.RawDescriptionHelpFormatter,
                                 epilog=__doc__)
    ap.add_argument("ip_dir", help="IP root, e.g. IP/system/fifo")
    ap.add_argument("--check", action="store_true", help="consistency check (PARAMS)")
    ap.add_argument("--no-elab", action="store_true", help="--check without the range check")
    ap.add_argument("--selftest", action="store_true", help="deliberate mismatches")
    ap.add_argument("--elab-tool", choices=["auto", "vcs", "oss"], default="auto",
                    help="auto: VCS when installed, else Verilator / GHDL")
    ap.add_argument("--top", action="append", help="limit the range check to these protocols")
    ap.add_argument("--jobs", type=int, default=3, help="parallel elaborations (max 3 on csun)")
    args = ap.parse_args()

    ip = Ip(args.ip_dir)
    work = os.path.join(ip.dir, "verification", "work", "ip_meta")
    if not (args.check or args.selftest):
        if ip.rdl_path() and not rdl_available():
            print("ERROR: systemrdl-compiler is not installed; the register map cannot be "
                  "generated here (pip install systemrdl-compiler, or run on the standard host).")
            return 1
        text = ip.written_text + generate(ip)
        with open(ip.path, "w") as fh:
            fh.write(text)
        print("Wrote %s (generated sections)" % ip.path)
        return 0

    os.makedirs(work, exist_ok=True)
    stamp = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
    host = "csun.edu" if ON_CSUN else "standard host"
    hooks = load_hooks(ip)
    res = []
    if args.check:
        res += check_static(ip) + check_generated(ip)
        if args.no_elab:
            res.append((None, "SKIPPED: ranges  (--no-elab)"))
        else:
            res += check_ranges(ip, hooks, args.elab_tool, args.jobs,
                                os.path.join(work, "ranges"), args.top)
    if args.selftest:
        res += selftest(ip, hooks, args.elab_tool, os.path.join(work, "selftest"))
    ok = all(r is not False for r, _ in res)
    n_pass = sum(1 for r, _ in res if r is True)
    n_fail = sum(1 for r, _ in res if r is False)
    n_skip = sum(1 for r, _ in res if r is None)
    n_warn = sum(1 for _, line in res if line.startswith("WARN:"))
    head = "PARAMS: %s  %s (%s, %s)  %d pass (%d with warnings), %d fail, %d skipped" % (
        "PASS" if ok else "FAIL", ip.name, host, stamp, n_pass, n_warn, n_fail, n_skip)
    # results.log is the record of a full --check; partial runs get their own log
    log = os.path.join(work, "selftest.log" if args.selftest and not args.check
                       else "static.log" if args.no_elab else "results.log")
    with open(log, "w") as fh:
        fh.write(head + "\n" + "\n".join(line for _, line in res) + "\n")
    for _, line in res:
        if not line.startswith("PASS: range"):
            print(line)
    print("\n" + head + "\nResults: " + log)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
