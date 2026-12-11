#!/usr/bin/env python3
"""lint_fifo.py - Lint runner of the FIFO register IP (fifo_sync_<proto>, Step 5).

Step rules: .agents/lint.md. Spec: .agents/IP_SPEC_fifo.md v1.2. The tool back ends are the
shared ones of IP/common (verify_comp.lint_flow), run on every protocol top and every
parameter set of sim_fifo.py:

  Verilator -Wall          SV, verification/lint/verilator.flags; any warning fails
  GHDL -a + --synth        VHDL-2008, every generic set; any warning (latches too) fails
  Yosys synth              SV (read_verilog -sv) and VHDL (GHDL plugin)
  SpyGlass lint/lint_rtl   csun.edu only (SV; project generated per top and set); VHDL is
                           SKIPPED there (no GHDL, no VHDL-2008 mode in SpyGlass)
  param-check              every out-of-range parameter must stop elaboration (Verilator
                           and GHDL; VCS on csun.edu)

With MEM_STYLE = 2 the file list uses the lint-only black box of sram_macro_dp
(IP/common/verification/fifo/lint/blackbox), as IP/common's own FIFO lint does: the sram
files are signed off and linted by the sram's flow.

Checks of this runner (Python, every host; lint.md items 7, 9, 10):

  DFT       test_mode_i / scan_en_i are 1-bit inputs of every top and of fifo_core (SV and
            VHDL); no latch or combinational-loop finding in any lint log; no lint pragma
            on the DFT ports
  SIDEBAND  the side-band ports close every top's port list in the standard order
            (IP_SPEC_sideband.md rule 4); no clock is assigned in the FIFO RTL; every
            claude_clk_gate test enable is scan_en_i | test_mode_i (the FIFO has none)
  PARAMS    every parameter with a range in the spec has an out-of-range case in BAD, and
            each one is caught; ip_meta.py --check (SKIPPED until ip_meta.py exists)

Results: verification/lint/lint_results.log (first line PASS / FAIL, then every result
line); tool logs in verification/work/lint/.

Usage (source IP/system/fifo/setup.sh first):
  python3 lint_fifo.py                         # every top, set and language
  python3 lint_fifo.py --lang sv --proto apb --set default,sram_ecc
  python3 lint_fifo.py --inject                # quality gate: a deliberate error must fail
  python3 lint_fifo.py --clean
"""

import argparse
import datetime
import os
import re
import shutil
import sys

FIFO = os.environ.get("CLAUDE_FIFO_PATH")
COMMON = os.environ.get("IP_COMMON_PATH")
if not FIFO or not COMMON:
    print("ERROR: CLAUDE_FIFO_PATH / IP_COMMON_PATH are not set.")
    print("       Please run:  source IP/system/fifo/setup.sh")
    sys.exit(1)

sys.path.insert(0, os.path.join(FIFO, "verification", "tools"))
import sim_fifo as sf           # noqa: E402  (tops, file lists, parameter sets)

vc, vf = sf.vc, sf.vf
LINT = os.path.join(sf.VER, "lint")
RESULTS = os.path.join(LINT, "lint_results.log")
WORK = os.path.join(sf.WORK, "lint")

# Out-of-range cases (spec "Bus versions" / core parameter tables). Each must fail
# elaboration. DATA_W 64 is in range except on APB (D-F9).
BAD = [{"DATA_W": 48}, {"DATA_W": 16}, {"DEPTH": 0}, {"DEPTH": 65536}, {"BUS_SIDE": 3},
       {"FWFT": 2}, {"MEM_STYLE": 3}, {"TECH": 7}, {"ECC_EN": 2}, {"HAS_DMA": 2},
       # prefetch (bus pops, RAM / ECC) below DEPTH 2 + RL: full and empty would overlap
       {"BUS_SIDE": 0, "MEM_STYLE": 1, "DEPTH": 2},
       {"BUS_SIDE": 2, "ECC_EN": 1, "DEPTH": 3},
       {"BUS_SIDE": 1, "FWFT": 1, "MEM_STYLE": 2, "ECC_EN": 1, "DEPTH": 3}]
BAD_APB = [{"DATA_W": 64}]
RANGED = ["DATA_W", "DEPTH", "BUS_SIDE", "FWFT", "MEM_STYLE", "TECH", "ECC_EN", "HAS_DMA"]

# Side-band ports in the standard order (IP_SPEC_sideband.md rule 4): the FIFO has no
# Q-channel (no PWR_GATE), no events and no stream ports; DMA ports are always present.
SIDEBAND = ["irq_o", "dbg_freeze_i", "idle_o", "dma_tx_req_o", "dma_tx_ack_i",
            "dma_rx_req_o", "dma_rx_ack_i", "test_mode_i", "scan_en_i"]
DFT_PORTS = ["test_mode_i", "scan_en_i"]


def lint_files(proto):
    """sim_fifo.rtl(proto) with the core list of verify_fifo.lint_rtl (sram black box)."""
    full = sf.rtl(proto)

    def files(lang, p):
        # verify_comp's VCS out-of-range check (csun.edu) passes only the override (e.g.
        # {"DATA_W": 48}): complete it with the defaults so the file list is defined.
        p = dict(sf.DEF, **p)
        core_sim = vf.fifo_rtl(lang, {"MEM_STYLE": p["MEM_STYLE"]})
        core_lint = vf.lint_rtl(lang, p)
        out = full(lang, p)
        i = out.index(core_sim[0])
        return out[:i] + core_lint + out[i + len(core_sim):]
    return files


def component(proto, sets):
    c = sf.component(proto)
    c["sets"] = {k: v for k, v in c["sets"].items() if sets is None or k in sets}
    c["lint"] = [(c["top"], lint_files(proto))]
    c["bad"] = BAD + (BAD_APB if proto == "apb" else [])
    return c


class LintPaths(sf.FifoPaths):
    """Lint work area verification/work/lint (verify_comp: <work>/lint)."""

    def __init__(self, common, group):
        super().__init__(common, group)
        self.work = sf.WORK


class _Which:
    """shutil for verify_comp with some tools hidden (--lang)."""

    def __init__(self, hidden):
        self.hidden = hidden

    def which(self, name):
        return None if name in self.hidden else shutil.which(name)

    def __getattr__(self, name):
        return getattr(shutil, name)


# ---------------------------------------------------------------------------
# Port-list checks (DFT, SIDEBAND)
# ---------------------------------------------------------------------------

def sv_ports(path, module):
    """[(name, dir, packed-range or '')] of an SV module header, in order."""
    src = re.sub(r"//[^\n]*", "", open(path).read())
    m = re.search(r"\bmodule\s+" + module + r"\b.*?\)\s*\((.*?)\)\s*;", src, re.S)
    if not m:
        return None
    ports = []
    for d, rng, name in re.findall(r"\b(input|output|inout)\s+(?:logic|wire)\s*"
                                   r"(\[[^\]]*\])?\s*(\w+)", m.group(1)):
        ports.append((name, d, rng))
    return ports


def vhdl_ports(path, entity):
    """[(name, dir, type)] of a VHDL entity's port clause, in order."""
    src = re.sub(r"--[^\n]*", "", open(path).read())
    m = re.search(r"\bentity\s+" + entity + r"\s+is\b(.*?)\bend\s+entity", src, re.S | re.I)
    if not m:
        return None
    pm = re.search(r"\bport\s*\((.*)\)\s*;", m.group(1), re.S | re.I)
    if not pm:
        return None
    ports = []
    for names, d, typ in re.findall(r"([\w\s,]+?)\s*:\s*(in|out|inout)\s+([\w]+)",
                                    pm.group(1), re.I):
        for n in names.split(","):
            ports.append((n.strip(), d.lower(), typ.lower()))
    return ports


def units():
    """(label, lang, ports) of every top and fifo_core."""
    out = []
    for name in [f"fifo_sync_{p}" for p in sf.PROTOS] + ["fifo_core"]:
        out.append((f"{name}.sv", "sv", sv_ports(os.path.join(sf.F_SV, name + ".sv"), name)))
        out.append((f"{name}.vhd", "vhdl",
                    vhdl_ports(os.path.join(sf.F_VH, name + ".vhd"), name)))
    return out


def dft_check(lint_logs):
    """lint.md item 7. Returns [(ok, line)]."""
    res = []
    for label, lang, ports in units():
        if ports is None:
            res.append((False, f"FAIL: dft ports {label}  (port list not parsed)"))
            continue
        bad = []
        for want in DFT_PORTS:
            hit = [p for p in ports if p[0] == want]
            if not hit:
                bad.append(f"{want} missing")
            elif lang == "sv" and (hit[0][1] != "input" or hit[0][2]):
                bad.append(f"{want} not a 1-bit input")
            elif lang == "vhdl" and (hit[0][1] != "in" or hit[0][2] not in ("std_ulogic",
                                                                             "std_logic")):
                bad.append(f"{want} not a 1-bit in")
        ok = not bad
        res.append((ok, f"{'PASS' if ok else 'FAIL'}: dft ports {label}"
                        + (f"  ({', '.join(bad)})" if bad else "")))
    # Latches / combinational loops: Verilator LATCH, NOLATCH, UNOPTFLAT; GHDL latch. Only
    # the lint runs of the parameter sets count: the out-of-range cases (ghdl_bad work
    # dirs, Verilator without -Wall) are expected to break elaboration in any way.
    pat = re.compile(r"%Warning-(LATCH|NOLATCH|UNOPTFLAT)|latch", re.I)
    hits = []
    for log in lint_logs:
        if not os.path.isfile(log):
            continue
        keep = True
        with open(log, errors="replace") as fh:
            for ln in fh:
                if ln.startswith("$ "):
                    keep = not ("ghdl_bad" in ln or "vcs_param" in ln
                                or (ln.startswith("$ verilator") and "-Wall" not in ln))
                elif keep and pat.search(ln):
                    hits.append(f"{os.path.basename(log)}: {ln.strip()}")
    ok = not hits
    res.append((ok, f"{'PASS' if ok else 'FAIL'}: dft latches / loops  ({len(hits)} finding(s))"
                    + "".join(f"\n      {h}" for h in hits[:10])))
    # DFT ports: only the DFT0 unused-signal idiom may waive them (no pragma near them).
    prag = re.compile(r"lint_off|spyglass\s+disable", re.I)
    found = []
    for d in (sf.F_SV, sf.F_VH):
        for f in sorted(os.listdir(d)):
            lines = open(os.path.join(d, f)).read().splitlines()
            for i, ln in enumerate(lines):
                if prag.search(ln) and any(p in " ".join(lines[i:i + 4]) for p in DFT_PORTS):
                    found.append(f"{f}:{i + 1}")
    ok = not found
    res.append((ok, f"{'PASS' if ok else 'FAIL'}: dft port waivers (DFT0 only)"
                    + (f"  (pragma at {', '.join(found)})" if found else "")))
    return res


def sideband_check():
    """lint.md item 9. Returns [(ok, line)]."""
    res = []
    for label, _, ports in units():
        if label.startswith("fifo_core"):
            continue
        if ports is None:
            res.append((False, f"FAIL: sideband order {label}  (port list not parsed)"))
            continue
        tail = [p[0] for p in ports][-len(SIDEBAND):]
        ok = tail == SIDEBAND
        res.append((ok, f"{'PASS' if ok else 'FAIL'}: sideband order {label}"
                        + ("" if ok else f"  (last ports {tail})")))
    clk_drv = []
    gates = []
    for d, rx in ((sf.F_SV, r"^\s*assign\s+\w*clk\w*\s*="),
                  (sf.F_VH, r"^\s*\w*clk\w*\s*<=")):
        for f in sorted(os.listdir(d)):
            src = open(os.path.join(d, f)).read()
            clk_drv += [f"{f}: {m.group(0).strip()}"
                        for m in re.finditer(rx, src, re.M | re.I)]
            for m in re.finditer(r"claude_clk_gate\b(.*?);", src, re.S):
                gates.append((f, m.group(1)))
    ok = not clk_drv
    res.append((ok, f"{'PASS' if ok else 'FAIL'}: sideband clocks only from claude_clk_*"
                    + ("" if ok else f"  ({'; '.join(clk_drv)})")))
    bad = [f for f, body in gates
           if not re.search(r"scan_en_i\s*(\||or)\s*test_mode_i|test_mode_i\s*(\||or)\s*scan_en_i",
                            body, re.I)]
    ok = not bad
    res.append((ok, f"{'PASS' if ok else 'FAIL'}: sideband clk_gate test enables  "
                    f"({len(gates)} gate(s))" + ("" if ok else f"  (in {', '.join(bad)})")))
    return res


def params_check(results, comps):
    """lint.md item 10. Returns [(ok, line)]."""
    res = []
    covered = {k for b in BAD for k in b}
    missing = [p for p in RANGED if p not in covered]
    ok = not missing
    res.append((ok, f"{'PASS' if ok else 'FAIL'}: params every ranged parameter has a "
                    "bad case" + (f"  (missing {missing})" if missing else "")))
    pc = [(o, l) for o, l in results if " param-check " in l]
    failed = [l for o, l in pc if o is False]
    skipped = [l for o, l in pc if o is None]
    if pc and len(skipped) == len(pc):
        res.append((None, "SKIPPED: params out-of-range cases  (no tool)"))
    else:
        ok = not failed
        res.append((ok, f"{'PASS' if ok else 'FAIL'}: params out-of-range cases caught  "
                        f"({len(pc) - len(failed) - len(skipped)}/{len(pc)} on "
                        f"{', '.join(comps)})"))
    meta = os.path.join(COMMON, "verification", "tools", "ip_meta.py")
    if not os.path.isfile(meta):
        res.append((None, "SKIPPED: params ip_meta.py --check  (ip_meta.py not written yet; "
                          "no fifo.ip.yaml)"))
    else:
        rc, _ = vc.run([sys.executable, meta, "--check", os.path.join(FIFO, "fifo.ip.yaml")],
                       FIFO, os.path.join(WORK, "ip_meta.log"))
        res.append((rc == 0, f"{'PASS' if rc == 0 else 'FAIL'}: params ip_meta.py --check"))
    return res


# ---------------------------------------------------------------------------
# --inject: quality gate (a deliberate finding must fail the lint)
# ---------------------------------------------------------------------------

def injected_files(proto, wdir):
    """lint_files(proto) with fifo_core.sv / .vhd replaced by copies that carry a
    deliberate finding: an unread SV signal (UNUSEDSIGNAL) and a VHDL latch (clr held
    while test_mode_i = 1)."""
    os.makedirs(wdir, exist_ok=True)
    sv = open(os.path.join(sf.F_SV, "fifo_core.sv")).read()
    i = sv.rindex("endmodule")
    sv = sv[:i] + "  logic lint_inject_q;  // deliberate: never read\n" \
                  "  always_ff @(posedge clk) lint_inject_q <= 1'b1;\n" + sv[i:]
    vh = open(os.path.join(sf.F_VH, "fifo_core.vhd")).read()
    clr = "  clr <= clr_req and not test_mode_i;\n"
    assert vh.count(clr) == 1, "fifo_core.vhd: the clr assignment changed (update --inject)"
    vh = vh.replace(clr, "  p_lint_inject : process (all) is  -- deliberate: latch on clr\n"
                         "  begin\n    if test_mode_i = '0' then\n      clr <= clr_req;\n"
                         "    end if;\n  end process p_lint_inject;\n")
    paths = {"sv": os.path.join(wdir, "fifo_core.sv"), "vhdl": os.path.join(wdir, "fifo_core.vhd")}
    with open(paths["sv"], "w") as fh:
        fh.write(sv)
    with open(paths["vhdl"], "w") as fh:
        fh.write(vh)
    base = lint_files(proto)

    def files(lang, p):
        orig = os.path.join(sf.F_SV if lang == "sv" else sf.F_VH,
                            "fifo_core." + ("sv" if lang == "sv" else "vhd"))
        return [paths[lang] if f == orig else f for f in base(lang, p)]
    return files


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--lang", choices=["sv", "vhdl", "all"], default="all")
    ap.add_argument("--proto", choices=sf.PROTOS + ["all"], default="all")
    ap.add_argument("--set", default=None, help="comma-separated parameter sets")
    ap.add_argument("--inject", action="store_true",
                    help="lint copies of fifo_core with a deliberate finding (must FAIL)")
    ap.add_argument("--clean", action="store_true", help="remove lint outputs")
    args = ap.parse_args()

    if args.clean:
        shutil.rmtree(WORK, ignore_errors=True)
        if os.path.isfile(RESULTS):
            os.remove(RESULTS)
        print(f"Removed {WORK} and {RESULTS}")
        return 0

    comps = sf.PROTOS if args.proto == "all" else [args.proto]
    sets = args.set.split(",") if args.set else None
    if sets:
        unknown = [s for s in sets if s not in sf.SETS]
        if unknown:
            ap.error(f"unknown parameter set(s) {unknown} (sim_fifo.py --list)")
    hidden = {"sv": ["ghdl"], "vhdl": ["verilator", "spyglass_vc"], "all": []}[args.lang]
    vc.shutil = _Which(hidden)
    vc.enter_memory_scope()

    group = {"name": "fifo_sync_<proto>", "dir": "fifo", "runner": "lint_fifo.py",
             "doc": __doc__, "components": {}}
    for p in comps:
        c = component(p, sets)
        if args.inject:
            c["lint"] = [(c["top"], injected_files(p, os.path.join(WORK + "_inject", p)))]
            c["bad"] = []
        group["components"][p] = c
    paths = LintPaths(COMMON, group)

    print("=== Lint (Verilator / GHDL / Yosys / SpyGlass, param-check) ===")
    results = vc.lint_flow(paths, group, comps)
    if args.lang == "sv":
        results = [r for r in results if "yosys+ghdl" not in r[1]]
    elif args.lang == "vhdl":
        results = [r for r in results if not re.search(r"synth yosys \S+ \(sv\)", r[1])]

    if args.inject:
        tools = ["verilator", "ghdl"] if args.lang == "all" else \
                {"sv": ["verilator"], "vhdl": ["ghdl"]}[args.lang]
        missed = [t for t in tools if not any(o is False and f"lint {t} " in l
                                              for o, l in results)]
        print(f"\n--inject: {'every' if not missed else 'NOT every'} linter failed "
              f"the injected copies" + (f" (missed by {missed})" if missed else ""))
        return 0 if not missed else 1

    logs = [os.path.join(WORK, f"fifo_sync_{p}.log") for p in comps]
    print("=== DFT / SIDEBAND / PARAMS ===")
    groups = {"DFT": dft_check(logs), "SIDEBAND": sideband_check(),
              "PARAMS": params_check(results, comps)}
    for _, rs in groups.items():
        for _, line in rs:
            print("  " + line)

    extra = [r for rs in groups.values() for r in rs]
    ran = [(ok, l) for ok, l in results + extra if ok is not None]
    good = bool(ran) and all(ok for ok, _ in ran)
    stamp = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
    os.makedirs(LINT, exist_ok=True)
    with open(RESULTS, "w") as fh:
        fh.write("PASS\n" if good else "FAIL\n")
        fh.write(f"# lint_fifo.py {' '.join(sys.argv[1:])}  ({stamp}, "
                 f"{'csun.edu' if sf.ON_CSUN else 'standard host'})\n")
        for name, rs in groups.items():
            ok = all(o for o, _ in rs if o is not None)
            fh.write(f"{name}: {'PASS' if ok else 'FAIL'}\n")
        for _, line in results + extra:
            fh.write(line + "\n")
        n_pass = sum(1 for ok, _ in ran if ok)
        fh.write(f"# {n_pass}/{len(ran)} PASS ({len(results) + len(extra) - len(ran)} "
                 "skipped)\n")
    n_pass = sum(1 for ok, _ in ran if ok)
    print(f"\n{n_pass}/{len(ran)} PASS, {len(results) + len(extra) - len(ran)} skipped "
          f"-> {'PASS' if good else 'FAIL'} (summary in {RESULTS})")
    return 0 if good else 1


if __name__ == "__main__":
    sys.exit(main())
