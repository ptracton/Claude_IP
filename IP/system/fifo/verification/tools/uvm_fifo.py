#!/usr/bin/env python3
"""uvm_fifo.py - UVM runner of the FIFO register IP (fifo_sync_<proto>, Step 6).

Step rules: .agents/uvm.md. Environment: verification/tasks/uvm/ (fifo_uvm_pkg.sv: scoreboard,
native-side driver, tests; fifo_uvm_ctl_if.sv; tb_fifo_uvm_<proto>.sv, one top per protocol,
with fifo_uvm_model_api.svh) on the shared bus master agent of IP/common
(tasks/uvm/claude_uvm_bus_pkg.sv). The reference model is the directed benches' fifo_model
(design/behavioral/fifo_model.sv), instantiated in each top.
The DUT is the SV or the VHDL top (mixed language), as in sim_fifo.py.

The simulator back ends are the shared ones of IP/common (verify_comp.uvm_flow /
uvm_mutant_flow): xsim (xvlog / xelab --O0 / xsim) on the standard host, VCS
(-ntb_opts uvm-1.2) on csun.edu. PASS = the test printed TEST PASSED (its report phase counts
UVM_ERROR + UVM_FATAL). Results:

  verification/work/<sim>/uvm/results.log      first line PASS / FAIL, then every run
  verification/work/uvm/<sim>/<proto>/<set>/<lang>/<test>.log   simulator logs

Mutants (--mutants): the RTL mutants of sim_fifo.py, each must fail at least one UVM test.
clr_in_test_mode is left out: the UVM benches tie test_mode_i to 0 (functional mode only,
uvm.md), so no UVM test can see it; the directed benches kill it.

Usage (source IP/system/fifo/setup.sh first):
  python3 uvm_fifo.py                          # every protocol, UVM set, language and test
  python3 uvm_fifo.py --proto apb --set default --lang sv --test fifo_random_test
  python3 uvm_fifo.py --mutants --jobs 2
  python3 uvm_fifo.py --list
  python3 uvm_fifo.py --clean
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

sys.path.insert(0, os.path.join(FIFO, "verification", "tools"))
import sim_fifo as sf           # noqa: E402  (tops, file lists, parameter sets, mutants)

vc = sf.vc
UVM = os.path.join(sf.VER, "tasks", "uvm")
UVM_COMMON = os.path.join(COMMON, "verification", "tasks", "uvm")
BEH = os.path.join(FIFO, "design", "behavioral")

TESTS = ["fifo_random_test", "fifo_fill_drain_test", "fifo_access_test", "fifo_reset_test",
         "fifo_dma_test"]
# Every BUS_SIDE, FWFT 0 / 1 on the native reader, each storage style, ECC, DMA, DEPTH 1 / 4 /
# 16 / 17, 32- and 64-bit (APB: 32 only).
SETS = ["default", "d1", "push", "push_fwft_ecc", "pop_ecc_d17", "sram_ecc", "w64_pop_ecc"]
NO_UVM_MUTANTS = ["clr_in_test_mode"]   # test_mode_i is tied 0 in the UVM benches


def incdirs(sim):
    """Include paths as compiler options at the head of the SV list (the shared uvm_build
    passes the list through): fifo_model.sv includes fifo_model_defs.svh, each top includes
    fifo_uvm_model_api.svh."""
    if sim == "xsim":
        # two spellings of xvlog's include option: uvm_build de-duplicates the list, and a
        # second "-i" would be dropped (its directory then read as a source file)
        return ["-i", BEH, "--include", UVM]
    return [f"+incdir+{d}" for d in (BEH, UVM)]


def uvm_files(proto, sim):
    top = f"tb_fifo_uvm_{proto}"
    bench = [os.path.join(UVM_COMMON, "claude_uvm_bus_if.sv"),
             os.path.join(UVM_COMMON, "claude_uvm_bus_pkg.sv"),
             os.path.join(UVM, "fifo_uvm_ctl_if.sv"),
             os.path.join(UVM, "fifo_uvm_pkg.sv"),
             os.path.join(BEH, "fifo_model.sv"),
             os.path.join(UVM, f"{top}.sv")]
    rtl = sf.rtl(proto)

    def files(lang, p):
        if lang == "vhdl":
            return rtl("vhdl", p), incdirs(sim) + bench
        return [], incdirs(sim) + rtl("sv", p) + bench
    return files


def component(proto, tests, sim):
    c = sf.component(proto)
    c["uvm"] = {"top": f"tb_fifo_uvm_{proto}", "tests": tests,
                "sets": [s for s in SETS if s in c["sets"]], "files": uvm_files(proto, sim)}
    c["uvm_mutants"] = [(st, n, f, a, b) for n, f, a, b, st in sf.MUTANTS
                        if n not in NO_UVM_MUTANTS]
    return c


class UvmPaths(sf.FifoPaths):
    """Work area verification/work (verify_comp: <work>/uvm/<sim>/...)."""

    def __init__(self, common, group):
        super().__init__(common, group)
        self.work = sf.WORK


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--sim", choices=["xsim", "vcs", "default"], default="default")
    ap.add_argument("--proto", choices=sf.PROTOS + ["all"], default="all")
    ap.add_argument("--lang", choices=["sv", "vhdl", "all"], default="all")
    ap.add_argument("--set", default=None, help="comma-separated UVM sets (--list)")
    ap.add_argument("--test", default=None, help="comma-separated tests (default: all)")
    ap.add_argument("--mutants", action="store_true",
                    help="run the RTL mutants (each must fail a UVM test)")
    ap.add_argument("--jobs", type=int, default=3 if sf.ON_CSUN else 1)
    ap.add_argument("--list", action="store_true", help="print the UVM sets and tests")
    ap.add_argument("--clean", action="store_true", help="remove the UVM work areas")
    args = ap.parse_args()

    if args.clean:
        for d in (os.path.join(sf.WORK, "uvm"), os.path.join(sf.WORK, "xsim", "uvm"),
                  os.path.join(sf.WORK, "vcs", "uvm")):
            shutil.rmtree(d, ignore_errors=True)
        print("Removed the UVM work areas")
        return 0
    if args.list:
        for s in SETS:
            print(f"  {s:15s} {dict(sf.DEF, **sf.SETS[s])}")
        print("  tests: " + ", ".join(TESTS))
        return 0

    sim = args.sim if args.sim != "default" else ("vcs" if sf.ON_CSUN else "xsim")
    tests = args.test.split(",") if args.test else TESTS
    bad = [t for t in tests if t not in TESTS]
    if bad:
        ap.error(f"unknown test(s) {bad}")
    sets = args.set.split(",") if args.set else None
    if sets and [s for s in sets if s not in SETS]:
        ap.error(f"unknown UVM set(s) {[s for s in sets if s not in SETS]} (--list)")
    comps = sf.PROTOS if args.proto == "all" else [args.proto]
    langs = ["sv", "vhdl"] if args.lang == "all" else [args.lang]

    vc.enter_memory_scope()
    group = {"name": "fifo_sync_<proto>", "dir": "fifo", "runner": "uvm_fifo.py",
             "doc": __doc__, "components": {p: component(p, tests, sim) for p in sf.PROTOS}}
    paths = UvmPaths(COMMON, group)

    if args.mutants:
        print(f"=== UVM mutants ({sim}) ===")
        results = vc.uvm_mutant_flow(paths, group, comps, sim, args.jobs)
    else:
        print(f"=== UVM ({sim}) ===")
        results = vc.uvm_flow(paths, group, comps, langs, sim, sets, args.jobs)

    ran = [(ok, l) for ok, l in results if ok is not None]
    n_pass = sum(1 for ok, _ in ran if ok)
    good = bool(ran) and n_pass == len(ran)
    stamp = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
    rdir = os.path.join(sf.WORK, sim, "uvm")
    os.makedirs(rdir, exist_ok=True)
    name = "mutants.log" if args.mutants else "results.log"
    with open(os.path.join(rdir, name), "w") as fh:
        fh.write("PASS\n" if good else "FAIL\n")
        fh.write(f"# uvm_fifo.py {' '.join(sys.argv[1:])}  ({stamp})\n")
        for _, line in results:
            fh.write(line + "\n")
        fh.write(f"# {n_pass}/{len(ran)} PASS ({len(results) - len(ran)} skipped)\n")
    print(f"\n{n_pass}/{len(ran)} PASS, {len(results) - len(ran)} skipped -> "
          f"{'PASS' if good else 'FAIL'} (summary in {os.path.join(rdir, name)})")
    return 0 if good else 1


if __name__ == "__main__":
    sys.exit(main())
