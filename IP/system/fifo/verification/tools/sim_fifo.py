#!/usr/bin/env python3
"""sim_fifo.py - Simulation runner of the FIFO register IP (fifo_sync_<proto>, Step 4).

Spec: .agents/IP_SPEC_fifo.md v1.2 ("Verification plan", bus versions); step rules:
.agents/directed_tests.md. One bench per protocol top:

  verification/testbench/tb_fifo_sync_<proto>.sv   SV bench (DUT: SV or VHDL top)
  verification/testbench/fifo_tb_common.svh        native-side driver, test helpers
  design/behavioral/fifo_model.sv                   reference model (u_model), included
                                                    by the bench with fifo_model_defs.svh
  verification/tests/test_*.sv                     directed tests (SV)

The VHDL tops are verified with the same SV bench, mixed language (directed_tests.md,
"Alternative for system benches", as the sram IP): the bench uses the reference model of
the FIFO (design/behavioral/fifo_model.sv: queue, ECC classes, register model, native side),
and a VHDL twin of it would be a second model to keep in step. Only the DUT file list changes; the VHDL runs meet exactly
the SV targets. GHDL and VCS-MX (pure-VHDL simulators) therefore have no runs here; the
VHDL RTL is linted with GHDL in the lint step, and the core claude_fifo_sync has its own
pure-VHDL bench in IP/common.

The simulator back ends are the shared ones of IP/common (verify_comp.py: Icarus,
Verilator, GHDL, xsim, ModelSim, VCS, VCS-MX, Xcelium; the same commands, logs and PASS
rule as every IP/common component); this file gives them the FIFO's tops, file lists and
parameter sets, and writes the per-combination result files of the step:

  verification/work/<sim>/<proto>_<lang>/results.log    PASS / FAIL (every set)
  verification/work/results.log                         every run of the last invocation

<lang>: sv = SV bench + SV top, vhdl = SV bench + VHDL top (mixed-language simulators:
xsim, ModelSim, VCS, Xcelium).

Usage (source IP/system/fifo/setup.sh first):
  python3 sim_fifo.py                          # this host's simulators, all protos / langs
  python3 sim_fifo.py --sim icarus --proto apb --set default
  python3 sim_fifo.py --sim local --jobs 2     # Icarus, Verilator, xsim, ModelSim
  python3 sim_fifo.py --sim all --coverage     # csun.edu: VCS (+ coverage), Xcelium
  python3 sim_fifo.py --mutants                # injected bugs, each must fail the bench
  python3 sim_fifo.py --coverage-report        # csun.edu: re-judge the last coverage run
  python3 sim_fifo.py --list                   # parameter sets
  python3 sim_fifo.py --clean

On csun.edu only VCS / Xcelium are used; asking for icarus, modelsim, xsim or verilator
there is an error. The standard host defaults to --jobs 1 (memory).
"""

import argparse
import datetime
import os
import shutil
import sys

FIFO = os.environ.get("CLAUDE_FIFO_PATH")
COMMON = os.environ.get("IP_COMMON_PATH")
if not FIFO or not COMMON:
    print("ERROR: CLAUDE_FIFO_PATH / IP_COMMON_PATH are not set.")
    print("       Please run:  source IP/system/fifo/setup.sh")
    sys.exit(1)

sys.path.insert(0, os.path.join(COMMON, "verification", "tools"))
import verify_comp as vc        # noqa: E402  (shared simulator back ends)
import verify_fifo as vf        # noqa: E402  (claude_fifo_sync file list, sram macro model)
from ip_tool_base import ON_CSUN  # noqa: E402

VER = os.path.join(FIFO, "verification")
TB = os.path.join(VER, "testbench")
TESTS = os.path.join(VER, "tests")
BEH = os.path.join(FIFO, "design", "behavioral")    # fifo_model.sv, fifo_model_defs.svh
WORK = os.path.join(VER, "work")
F_SV = os.path.join(FIFO, "design", "rtl", "verilog")
F_VH = os.path.join(FIFO, "design", "rtl", "vhdl")
C_SV = os.path.join(COMMON, "design", "rtl", "verilog")
C_VH = os.path.join(COMMON, "design", "rtl", "vhdl")

PROTOS = ["apb", "ahb", "axi4l", "wb"]
PARAMS = ["DATA_W", "DEPTH", "BUS_SIDE", "FWFT", "MEM_STYLE", "ECC_EN", "HAS_DMA"]
DEF = {"DATA_W": 32, "DEPTH": 16, "BUS_SIDE": 0, "FWFT": 0, "MEM_STYLE": 0, "ECC_EN": 0,
       "HAS_DMA": 0}

# Parameter sets (every protocol; "w64*" not on APB, whose bridge is 32-bit only, D-F9).
# BUS_SIDE 0 / 1 / 2, FWFT 0 / 1 on the native read port, MEM_STYLE 0 / 1 / 2 (generic
# sram macro model), ECC, DMA, DEPTH 1 / 2 / 3 / 5 / 16 / 17 / 100.
SETS = {
    "default":       {},
    "dma":           {"HAS_DMA": 1},
    "d1":            {"DEPTH": 1},
    "d4_ram_ecc":    {"DEPTH": 4, "MEM_STYLE": 1, "ECC_EN": 1},
    "push":          {"BUS_SIDE": 1, "HAS_DMA": 1},
    "push_fwft":     {"BUS_SIDE": 1, "FWFT": 1},
    "push_fwft_ecc": {"BUS_SIDE": 1, "FWFT": 1, "ECC_EN": 1, "MEM_STYLE": 1, "DEPTH": 4},
    "push_ecc_d5":   {"BUS_SIDE": 1, "ECC_EN": 1, "DEPTH": 5, "HAS_DMA": 1},
    "pop":           {"BUS_SIDE": 2, "HAS_DMA": 1},
    "pop_d2":        {"BUS_SIDE": 2, "DEPTH": 2},
    "pop_ecc_d17":   {"BUS_SIDE": 2, "ECC_EN": 1, "DEPTH": 17, "HAS_DMA": 1},
    "sram_ecc":      {"MEM_STYLE": 2, "ECC_EN": 1, "DEPTH": 17, "HAS_DMA": 1},
    "push_sram":     {"BUS_SIDE": 1, "FWFT": 1, "MEM_STYLE": 2},
    "ram_d100":      {"MEM_STYLE": 1, "DEPTH": 100, "HAS_DMA": 1},
    "w64":           {"DATA_W": 64},
    "w64_push_ecc":  {"DATA_W": 64, "BUS_SIDE": 1, "FWFT": 1, "ECC_EN": 1},
    "w64_pop_ecc":   {"DATA_W": 64, "BUS_SIDE": 2, "ECC_EN": 1, "DEPTH": 17, "HAS_DMA": 1},
}


# Mutants of the FIFO RTL (quality gate, directed_tests.md): each must make the SV bench
# fail (VCS on csun.edu, else Icarus; shared verify_comp.mutant_flow). (name, file, original
# text, mutated text, parameter set)
REGF_SV = os.path.join(F_SV, "fifo_regfile.sv")
CORE_SV = os.path.join(F_SV, "fifo_core.sv")
MUTANTS = [
    ("freeze_ignored", REGF_SV,       # debug freeze does not stop the DATA pop
     "assign peek   = rd_peek | freeze;", "assign peek   = rd_peek;", "default"),
    ("af_reset", REGF_SV,             # THRESH.AF_THRESH reset value DEPTH - 1
     "af_q <= Depth16;", "af_q <= Depth16 - 16'd1;", "default"),
    ("status_strobes_ignored", REGF_SV,  # STATUS W1C ignores the byte strobes
     "assign stk_clr = w_status ? (wd[11:8] & wm[11:8]) : 4'b0000;",
     "assign stk_clr = w_status ? wd[11:8] : 4'b0000;", "default"),
    ("err_en_ignored", REGF_SV,       # write error response with STD_CTRL.ERR_EN 0
     "assign wr_err = wr_bad & err_en;", "assign wr_err = wr_bad;", "default"),
    ("ovf_unf_swapped", REGF_SV,      # STATUS overflow / underflow bits swapped
     "assign stk_set = {ev_ecc_uncorr, ev_ecc_corr, ev_underflow, ev_overflow};",
     "assign stk_set = {ev_ecc_uncorr, ev_ecc_corr, ev_overflow, ev_underflow};", "default"),
    ("ecc_irq_swapped", REGF_SV,      # ECC interrupt causes swapped
     "assign irq_event = {ev_ecc_uncorr, ev_ecc_corr, ev_underflow, ev_overflow, 3'b000};",
     "assign irq_event = {ev_ecc_corr, ev_ecc_uncorr, ev_underflow, ev_overflow, 3'b000};",
     "d4_ram_ecc"),
    ("idle_early", CORE_SV,           # idle_o after 6 quiet cycles instead of 8
     "idle_q  <= quiet & (&quiet_q) & ~test_mode_i;",
     "idle_q  <= quiet & (&quiet_q[4:0]) & ~test_mode_i;", "default"),
    ("rx_burst_ignored", CORE_SV,     # DMA RX request ignores the burst unit
     "assign rx_thr    = (17'(dma_rx_wm) > unit) ? 17'(dma_rx_wm) : unit;",
     "assign rx_thr    = 17'(dma_rx_wm);", "dma"),
    ("head_hidden", CORE_SV,          # PEEK / freeze read show 0
     "assign head_data = core_rd_data;", "assign head_data = '0;", "default"),
    ("native_unc_lost", CORE_SV,      # fifo_ecc_uncorr never set
     "assign fifo_ecc_uncorr = core_ecc_uncorr;", "assign fifo_ecc_uncorr = 1'b0;",
     "push_fwft_ecc"),
    ("clr_in_test_mode", CORE_SV,     # CLEAR / SOFT_RST flush not gated by test_mode_i
     "assign clr = clr_req & ~test_mode_i;", "assign clr = clr_req;", "default"),
]


def sets_of(proto):
    return {k: v for k, v in SETS.items() if not (proto == "apb" and v.get("DATA_W") == 64)}


def rtl(proto, synth=False):
    """DUT file list of one protocol top, analysis order. synth: MEM_STYLE 2 with the sram's
    real macro dispatcher and technology leaves (Step 10), not the simulation model."""
    def files(lang, p):
        core = vf.fifo_rtl(lang, {"MEM_STYLE": p["MEM_STYLE"]}, synth=synth)
        if lang == "sv":
            return ([os.path.join(C_SV, "claude_std_regs_pkg.sv"),
                     os.path.join(C_SV, "claude_std_regs.sv")] + core +
                    [os.path.join(C_SV, f"claude_{proto}_if_err.sv")] +
                    [os.path.join(F_SV, f) for f in ("fifo_reg_pkg.sv", "fifo_regfile.sv",
                                                     "fifo_core.sv", f"fifo_sync_{proto}.sv")])
        return ([os.path.join(C_VH, "claude_std_regs_pkg.vhd"),
                 os.path.join(C_VH, "claude_std_regs.vhd")] + core +
                [os.path.join(C_VH, f"claude_{proto}_if_err.vhd")] +
                [os.path.join(F_VH, f) for f in ("fifo_reg_pkg.vhd", "fifo_regfile.vhd",
                                                 "fifo_core.vhd", f"fifo_sync_{proto}.vhd")])
    return files


def vhdl_generates(p, dut):
    """If-generate branches of the VHDL DUT modules elaborated with parameter set p (the
    conditions as in fifo_core.vhd / fifo_regfile.vhd). verify_comp.py drops the others
    from VCS-MX coverage and fails if code on a dropped line is ever covered."""
    bs, dma, ecc = p["BUS_SIDE"], p["HAS_DMA"] == 1, p["ECC_EN"] != 0
    head = (p["FWFT"] if bs == 1 else 1) == 1          # core_fwft(BUS_SIDE, FWFT)
    if dut == "fifo_core":
        return {"gen_wr_native": bs == 2, "gen_wr_bus": bs != 2,
                "gen_rd_native": bs == 1, "gen_rd_bus": bs != 1,
                "gen_head": head, "gen_no_head": not head,
                "gen_dma": dma, "gen_no_dma": not dma,
                "gen_idle": bs == 0, "gen_no_idle": bs != 0}
    return {"gen_ecc_cnt": ecc, "gen_no_ecc_cnt": not ecc}      # fifo_regfile


def component(proto):
    return {
        "top": f"fifo_sync_{proto}", "tb": f"tb_fifo_sync_{proto}",
        "params": PARAMS, "defaults": DEF, "sets": sets_of(proto), "bad": [],
        "rtl": rtl(proto),
        "tb_sv": os.path.join(TB, f"tb_fifo_sync_{proto}.sv"),
        "tb_vhdl": None,                 # VHDL tops: the SV bench (see the header)
        "pairs": ["sv-sv", "sv-vhdl"],
        "incdirs": [TB, TESTS, BEH],
        "cov_duts": ["fifo_regfile", "fifo_core", f"fifo_sync_{proto}"],
        "vhdl_generates": vhdl_generates,
        "vhdl_gen_src": {"fifo_core": os.path.join(F_VH, "fifo_core.vhd"),
                         "fifo_regfile": os.path.join(F_VH, "fifo_regfile.vhd")},
        "mutants": [(n, f, a, b, {"set": st}) for n, f, a, b, st in MUTANTS],
    }


GROUP = {"name": "fifo_sync_<proto>", "dir": "fifo", "runner": "sim_fifo.py", "doc": __doc__,
         "components": {p: component(p) for p in PROTOS}}


class FifoPaths(vc.Paths):
    """verify_comp's paths with the work area in this IP (verification/work/vc)."""

    def __init__(self, common, group):
        super().__init__(common, group)
        self.gdir = VER
        self.work = os.path.join(WORK, "vc")
        self.results = os.path.join(WORK, "results.log")


LANG_PAIRS = {"sv": ["sv-sv"], "vhdl": ["sv-vhdl"]}
STD_SIMS = ["icarus", "verilator", "xsim", "modelsim"]
CSUN_SIMS = ["vcs", "xcelium"]
NO_RUNS = ["ghdl", "vcs_vhdl"]   # pure-VHDL simulators: no VHDL bench here (see the header)


def write_combination_logs(results, stamp):
    """verification/work/<sim>/<proto>_<lang>/results.log from the result lines."""
    combos = {}
    for ok, line in results:
        if ok is None:
            continue
        # "PASS: sim <sim>/<proto>/<pair>/<set>  (why)"
        tag = line.split()[2]
        sim, proto, pair, pset = tag.split("/")
        lang = "sv" if pair == "sv-sv" else "vhdl"
        combos.setdefault((sim, proto, lang), []).append((ok, line))
    for (sim, proto, lang), lines in sorted(combos.items()):
        d = os.path.join(WORK, sim, f"{proto}_{lang}")
        os.makedirs(d, exist_ok=True)
        good = all(ok for ok, _ in lines)
        with open(os.path.join(d, "results.log"), "w") as fh:
            fh.write(f"# sim_fifo.py {sim} {proto} {lang}  ({stamp})\n")
            for _, line in lines:
                fh.write(line + "\n")
            fh.write("PASS\n" if good else "FAIL\n")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--sim", default="default",
                    help="icarus, verilator, xsim, modelsim, vcs, xcelium, "
                         "local (standard host), all (this host's simulators); "
                         "comma-separated list allowed")
    ap.add_argument("--proto", choices=PROTOS + ["all"], default="all")
    ap.add_argument("--lang", choices=["sv", "vhdl", "all"], default="all")
    ap.add_argument("--set", default=None, help="comma-separated parameter sets")
    ap.add_argument("--coverage", action="store_true", help="VCS code coverage (csun.edu)")
    ap.add_argument("--coverage-report", action="store_true",
                    help="only re-judge the coverage of the last --coverage run (urg on the "
                         "saved VCS databases, current waivers / generate map; no simulation)")
    ap.add_argument("--jobs", type=int, default=3 if ON_CSUN else 1)
    ap.add_argument("--mutants", action="store_true",
                    help="run the RTL mutants (each must fail the bench); with --proto")
    ap.add_argument("--list", action="store_true", help="print the parameter sets")
    ap.add_argument("--clean", action="store_true", help="remove verification/work")
    args = ap.parse_args()

    if args.clean:
        shutil.rmtree(WORK, ignore_errors=True)
        os.makedirs(WORK, exist_ok=True)
        print(f"Removed the contents of {WORK}")
        return 0
    if args.list:
        for k, v in SETS.items():
            print(f"  {k:15s} {dict(DEF, **v)}")
        return 0

    host_sims = CSUN_SIMS if ON_CSUN else STD_SIMS
    if args.sim in ("default", "all"):
        sims = host_sims
    elif args.sim == "local":
        sims = STD_SIMS
    else:
        sims = args.sim.split(",")
    for s in sims:
        if s in NO_RUNS:
            print(f"ERROR: {s} has no runs here: the VHDL tops use the SV bench "
                  "(xsim, modelsim, vcs, xcelium)")
            return 1
        if s not in vc.SIMS:
            ap.error(f"unknown simulator '{s}'")
        # csun.edu: other simulators only when installed (per-user OSS CAD Suite)
        if ON_CSUN and s not in CSUN_SIMS and not shutil.which(vc.SIMS[s][0]):
            print(f"ERROR: {s} is not installed on this csun.edu host (use vcs, xcelium)")
            return 1
    if args.coverage and "vcs" not in sims:
        ap.error("--coverage needs VCS (--sim vcs or all on csun.edu)")

    vc.enter_memory_scope()
    paths = FifoPaths(COMMON, GROUP)
    comps = PROTOS if args.proto == "all" else [args.proto]
    pairs = LANG_PAIRS["sv"] + LANG_PAIRS["vhdl"] if args.lang == "all" else LANG_PAIRS[args.lang]
    sets = args.set.split(",") if args.set else None
    vc.STATE["coverage"] = args.coverage

    if args.mutants:
        print("=== Mutants ===")
        results = vc.mutant_flow(paths, GROUP, comps, 0, args.jobs)
        n_pass = sum(1 for ok, _ in results if ok)
        os.makedirs(WORK, exist_ok=True)
        with open(os.path.join(WORK, "mutants.log"), "w") as fh:
            stamp = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
            fh.write(f"# sim_fifo.py {' '.join(sys.argv[1:])}  ({stamp})\n")
            for _, line in results:
                fh.write(line + "\n")
            fh.write(f"# {n_pass}/{len(results)} killed\n")
        print(f"\n{n_pass}/{len(results)} mutants killed (summary in "
              f"{os.path.join(WORK, 'mutants.log')})")
        return 0 if results and n_pass == len(results) else 1

    if args.coverage_report:
        print("=== Code coverage (re-judged, no simulation) ===")
        results = vc.coverage_flow(paths, GROUP, comps, args.jobs)
        n_pass = sum(1 for ok, _ in results if ok)
        os.makedirs(WORK, exist_ok=True)
        with open(os.path.join(WORK, "coverage.log"), "w") as fh:
            stamp = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
            fh.write(f"# sim_fifo.py {' '.join(sys.argv[1:])}  ({stamp})\n")
            for _, line in results:
                fh.write(line + "\n")
            fh.write(f"# {n_pass}/{len(results)} PASS\n")
        print(f"\n{n_pass}/{len(results)} PASS (summary in {os.path.join(WORK, 'coverage.log')})")
        return 0 if results and n_pass == len(results) else 1

    print("=== Simulation ===")
    results = vc.sim_flow(paths, GROUP, sims, comps, pairs, sets, args.jobs)
    if args.coverage:
        print("=== Code coverage ===")
        results += vc.coverage_flow(paths, GROUP, comps, args.jobs)

    ran = [(ok, l) for ok, l in results if ok is not None]
    n_pass = sum(1 for ok, _ in ran if ok)
    stamp = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
    os.makedirs(WORK, exist_ok=True)
    write_combination_logs([r for r in results if r[1].startswith(("PASS: sim", "FAIL: sim"))],
                           stamp)
    with open(paths.results, "w") as fh:
        fh.write(f"# sim_fifo.py {' '.join(sys.argv[1:])}  ({stamp})\n")
        for _, line in results:
            fh.write(line + "\n")
        fh.write(f"# {n_pass}/{len(ran)} PASS ({len(results) - len(ran)} skipped)\n")
    print(f"\n{n_pass}/{len(ran)} PASS, {len(results) - len(ran)} skipped "
          f"(summary in {paths.results})")
    return 0 if ran and n_pass == len(ran) else 1


if __name__ == "__main__":
    sys.exit(main())
