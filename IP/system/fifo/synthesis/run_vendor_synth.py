#!/usr/bin/env python3
"""run_vendor_synth.py - Synthesis of the FIFO register IP (fifo_sync_<proto>, Step 10).

Spec: .agents/IP_SPEC_fifo.md, decision D-F12 (netlist matrix); step rules:
.agents/synthesis.md. Four configurations x 4 buses x SV / VHDL = 32 netlists per PDK:

  base  RTL defaults (DATA_W 32, DEPTH 16, BUS_SIDE 0, flops, no ECC / DMA)
  opts  DATA_W 64 (APB: 32, D-F9), DEPTH 17, ECC_EN 1, HAS_DMA 1
  push  BUS_SIDE 1, FWFT 1, MEM_STYLE 1 (inferred RAM), DEPTH 64, ECC_EN 1
  sram  BUS_SIDE 2, MEM_STYLE 2 (the PDK's SRAM macro, TECH per PDK), DEPTH 256, ECC_EN 1

Netlist names: fifo_sync_<proto>[_<cfg>][_vhdl] (base has no suffix).

Flows (the shared back ends of IP/common/verification/tools/verify_comp.py, with this IP's
own Design Compiler script, which adds the new-IP rules: 40 % I/O budgets, DFT signals,
clock gating; see designcompiler/synth.tcl):

  --dc     Design Compiler, SAED90 / SAED32 / SAED14 / SKY130 (csun.edu). PASS = timing met,
           no design-rule violators, no latches (clock-gating latches apart), no input-to-output
           path outside the allow-list below, dft_drc clean (SRAM macro black boxes apart).
  --gls    gate-level simulation of every netlist with SDF (VCS, csun.edu): the Step 4 bench
           tb_fifo_sync_<proto>.sv with +define+CLAUDE_POSTSYN; --no-sdf for zero delay.
  --fpga   Vivado / Quartus out of context (standard host; SKIPPED where not installed).
  PrimeTime STA: run_primetime_sta.py (same netlists).

Outputs: work/dc/<pdk>/{reports,netlists}, work/gls/<pdk>/<name>/sim.log; result lines in
designcompiler/results.log, gatelevel/results.log, fpga/results.log (one file per flow,
rewritten by each invocation, which is recorded at the top; committed, --clean keeps them).

Usage (source IP/system/fifo/setup.sh first):
  python3 run_vendor_synth.py --dc                        # csun.edu: 4 PDKs, 32 netlists each
  python3 run_vendor_synth.py --dc --pdk saed32 --cfg base --proto apb --lang sv
  python3 run_vendor_synth.py --gls --jobs 3
  python3 run_vendor_synth.py --fpga                      # standard host
  python3 run_vendor_synth.py --list
  python3 run_vendor_synth.py --clean
"""

import argparse
import datetime
import os
import re
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
FIFO = os.environ.get("CLAUDE_FIFO_PATH")
COMMON = os.environ.get("IP_COMMON_PATH")
if not FIFO or not COMMON:
    print("ERROR: CLAUDE_FIFO_PATH / IP_COMMON_PATH are not set.")
    print("       Please run:  source IP/system/fifo/setup.sh")
    sys.exit(1)

sys.path.insert(0, os.path.join(FIFO, "verification", "tools"))
sys.path.insert(0, os.path.join(COMMON, "verification", "tools"))
import sim_fifo as sf           # noqa: E402  (file lists, parameters, bench)
import verify_comp as vc        # noqa: E402  (shared DC / PrimeTime / gate-level back ends)
import verify_fifo as vf        # noqa: E402  (sram macro gate-level models)
from ip_tool_base import ON_CSUN  # noqa: E402

WORK = os.path.join(HERE, "work")
# One dc_shell per PDK synthesizes all 32 netlists of the matrix (about 2.7 min each on
# SAED32, 2026-12-08): the shared 1-hour limit of the IP/common components is too short.
vc.vm.DC_TIMEOUT_S = 6 * 3600
PDKS = ["saed90", "saed32", "saed14", "sky130"]

# D-F12. "opts" on APB keeps DATA_W 32 (the APB4 bridge is 32-bit only, D-F9).
CONFIGS = {
    "base": {},
    "opts": {"DATA_W": 64, "DEPTH": 17, "ECC_EN": 1, "HAS_DMA": 1},
    "push": {"BUS_SIDE": 1, "FWFT": 1, "MEM_STYLE": 1, "DEPTH": 64, "ECC_EN": 1},
    "sram": {"BUS_SIDE": 2, "MEM_STYLE": 2, "DEPTH": 256, "ECC_EN": 1},
}


def cfg_params(proto, cfg):
    p = dict(CONFIGS[cfg])
    if proto == "apb" and p.get("DATA_W") == 64:
        p["DATA_W"] = 32
    return p


# Intended combinational input-to-output paths per protocol: the bus bridges' documented
# paths (IP/common claude_<proto>_if_err, verify_if_err.py IN2OUT_OK) carried through the
# regfile read mux to the bus read data. Any other input -> output path fails the DC gate.
IN2OUT_OK = {
    # claude_apb_if_err: PSEL / PENABLE / PWRITE -> wr_en / rd_en, PADDR -> wr_addr / rd_addr;
    # fifo_regfile (claude_std_regs): address -> wr_bad / rd_bad; bridge: err -> PSLVERR.
    "apb":   [(i, "PSLVERR") for i in ("PSEL", "PENABLE", "PWRITE", "PADDR*")],
    "ahb":   [],
    "axi4l": [],
    "wb":    [],
}


def component(proto, cfgs):
    c = sf.component(proto)
    c.update({
        "dc": [("" if cfg == "base" else f"_{cfg}", cfg_params(proto, cfg)) for cfg in cfgs],
        "dc_top": f"fifo_sync_{proto}",
        "dc_rtl": sf.rtl(proto, synth=True),
        "dc_in2out_ok": IN2OUT_OK[proto],
        # SAED90 misses 100 MHz (user decision 2026-12-09, as timer / sram / claude_fifo_sync):
        # setup only; any other reason still fails. synthesis/known_issues.md.
        "known_failures": [{"pdks": ("saed90",), "flows": ("dc", "sta", "gls"),
                            "variants": r".", "why": "SAED90 timing, IP/system/fifo/"
                                                    "synthesis/known_issues.md"},
                           # SKY130 ss_100C_1v60: setup -0.000 ns, 1 violator (user decision
                           # 2026-12-21: accepted). Matches any SKY130 corner of this netlist;
                           # only ss misses. synthesis/known_issues.md.
                           {"pdks": ("sky130",), "flows": ("sta",),
                            "variants": r"^fifo_sync_axi4l_sram$",
                            "why": "SKY130 ss -0.000 ns, IP/system/fifo/synthesis/known_issues.md"}],
        "macros": lambda p: p.get("MEM_STYLE", 0) == 2,
        "gls_tb": f"tb_fifo_sync_{proto}",
        "gls_tb_file": os.path.join(sf.TB, f"tb_fifo_sync_{proto}.sv"),
        "gls_files": vf.gls_files,
        "gls_params": sf.PARAMS,
        "fpga": [(f"fifo_sync_{proto}_{cfg}", f"fifo_sync_{proto}",
                  sf.rtl(proto, synth=True), cfg_params(proto, cfg), None) for cfg in cfgs],
        # Quartus (2026-12-18): the sram configuration (MEM_STYLE 2) maps to the sram's
        # altsyncram leaf (TECH 2 = sram_pkg::TECH_ALTERA; the generic dual-port model's two
        # write processes are rejected by Quartus, 10028), and the SV is read from SV-2005
        # copies (quartus_sv.py; Quartus Lite rejects the sram macro sources as written).
        # Vivado keeps TECH 0 (generic), as before.
        "fpga_tool_params": {"quartus": lambda p: {"TECH": 2} if p.get("MEM_STYLE") == 2 else {}},
        "fpga_quartus_sv2005": True,
    })
    return c


class SynthPaths(vc.Paths):
    """verify_comp's paths with this IP's synthesis scripts and work area."""

    def __init__(self, common, group):
        super().__init__(common, group)
        self.gdir = os.path.join(FIFO, "verification")
        self.synth = HERE
        self.work = WORK
        self.results = os.path.join(WORK, "results.log")


def add_clock_gating(results):
    """Append the clock-gating numbers to each DC line: ", <g> gates, <n>/<m> flops gated"
    (designcompiler/synth.tcl: _checks.rpt ICG, _clock_gating.rpt summary)."""
    out = []
    for ok, line in results:
        m = re.match(r"\S+ dc (\S+) (\S+)  cells", line)
        if m:
            rdir = os.path.join(WORK, "dc", m.group(1), "reports")
            try:
                with open(os.path.join(rdir, f"{m.group(2)}_checks.rpt")) as fh:
                    icg = dict(l.split() for l in fh if l.strip()).get("ICG", "?")
                with open(os.path.join(rdir, f"{m.group(2)}_clock_gating.rpt")) as fh:
                    txt = fh.read()
                g = re.search(r"Number of Gated registers\s*\|\s*(\d+)", txt)
                t = re.search(r"Total number of registers\s*\|\s*(\d+)", txt)
                note = f", {icg} clock gates" + (f", {g.group(1)}/{t.group(1)} flops gated"
                                                 if g and t else "")
                head, sep, tail = line.partition("  (")
                line = head + note + (sep + tail if sep else "")
            except OSError:
                pass
        out.append((ok, line))
    return out


def write_results(flow_dir, results):
    os.makedirs(flow_dir, exist_ok=True)
    stamp = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
    ran = [(ok, l) for ok, l in results if ok is not None]
    n_pass = sum(1 for ok, _ in ran if ok)
    with open(os.path.join(flow_dir, "results.log"), "w") as fh:
        fh.write(f"# run_vendor_synth.py {' '.join(sys.argv[1:])}  ({stamp})\n")
        for _, line in results:
            fh.write(line + "\n")
        fh.write(f"# {n_pass}/{len(ran)} PASS\n")
        fh.write("PASS\n" if ran and n_pass == len(ran) else "FAIL\n")
    return n_pass, len(ran)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--dc", action="store_true", help="Design Compiler (csun.edu)")
    ap.add_argument("--gls", action="store_true", help="gate-level simulation (csun.edu)")
    ap.add_argument("--no-sdf", action="store_true", help="with --gls: zero delay, no SDF")
    ap.add_argument("--fpga", action="store_true", help="Vivado / Quartus (standard host)")
    ap.add_argument("--pdk", default="all", help="comma-separated PDKs (default all)")
    ap.add_argument("--cfg", default="all", help="comma-separated configurations")
    ap.add_argument("--proto", choices=sf.PROTOS + ["all"], default="all")
    ap.add_argument("--lang", choices=["sv", "vhdl", "all"], default="all")
    ap.add_argument("--jobs", type=int, default=3 if ON_CSUN else 1)
    ap.add_argument("--list", action="store_true", help="print the netlist matrix")
    ap.add_argument("--clean", action="store_true", help="remove work/ (keeps the results.log records)")
    args = ap.parse_args()

    if args.clean:
        shutil.rmtree(WORK, ignore_errors=True)
        print(f"Removed {WORK} (the results.log records are kept)")
        return 0

    pdks = PDKS if args.pdk == "all" else args.pdk.split(",")
    cfgs = list(CONFIGS) if args.cfg == "all" else args.cfg.split(",")
    for x, allowed, what in ((pdks, PDKS, "PDK"), (cfgs, CONFIGS, "configuration")):
        bad = [v for v in x if v not in allowed]
        if bad:
            ap.error(f"unknown {what} {bad[0]!r}")
    protos = sf.PROTOS if args.proto == "all" else [args.proto]
    if args.lang != "all":
        vc.LANGS = [args.lang]
    group = {"name": "fifo_sync_<proto>", "dir": "fifo", "runner": "run_vendor_synth.py",
             "doc": __doc__, "components": {p: component(p, cfgs) for p in protos}}

    if args.list:
        for n, comp, lang, p in vc.dc_variants(group, protos):
            print(f"  {n:28s} {dict(sf.DEF, **p)}")
        return 0
    if not (args.dc or args.gls or args.fpga):
        ap.error("nothing to do: give --dc, --gls and / or --fpga (PrimeTime: "
                 "run_primetime_sta.py)")

    vc.enter_memory_scope()
    paths = SynthPaths(COMMON, group)
    os.makedirs(WORK, exist_ok=True)
    rc = 0
    if args.fpga:
        print("=== FPGA (Vivado / Quartus, out of context) ===")
        n, t = write_results(os.path.join(HERE, "fpga"), vc.fpga_flow(paths, group, protos))
        print(f"fpga: {n}/{t} PASS")
        rc |= n != t
    if args.dc:
        print("=== Design Compiler ===")
        res = add_clock_gating(vc.dc_flow(paths, group, protos, pdks, min(args.jobs, len(pdks))))
        n, t = write_results(os.path.join(HERE, "designcompiler"), res)
        print(f"dc: {n}/{t} PASS")
        rc |= n != t or t == 0
    if args.gls:
        print("=== Gate-level simulation" + (" (no SDF)" if args.no_sdf else "") + " ===")
        res = vc.gls_flow(paths, group, protos, pdks, args.jobs, sdf=not args.no_sdf)
        n, t = write_results(os.path.join(HERE, "gatelevel"), res)
        print(f"gls: {n}/{t} PASS")
        rc |= n != t or t == 0
    return 1 if rc else 0


if __name__ == "__main__":
    sys.exit(main())
