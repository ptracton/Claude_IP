#!/usr/bin/env python3
"""run_primetime_sta.py - PrimeTime STA of the FIFO register IP's netlists (Step 10, csun.edu).

Reads the Design Compiler netlists of run_vendor_synth.py --dc (work/dc/<pdk>/netlists:
<name>.v, .sdc, .wlm) and checks them with primetime/sta.tcl: SAED90 / SAED32 / SAED14 at
their worst-case corner, SKY130 at ss_100C_1v60, tt_025C_1v80 and ff_n40C_1v95 (the shared
target list of verify_mst_if.sta_targets). PASS = setup and hold met (clock-gating checks
included), report_constraint -all_violators empty (SRAM macro pins apart, the sram rule) and
no check_timing warning (verify_mst_if.judge_sta).

Outputs: work/sta/<target>/{reports,pt.log}; result lines in primetime/results.log
(rewritten by each invocation, which is recorded at the top; committed, --clean keeps it).

Usage (source IP/system/fifo/setup.sh first; run run_vendor_synth.py --dc before):
  python3 run_primetime_sta.py                     # all PDKs / targets, 32 netlists each
  python3 run_primetime_sta.py --pdk sky130 --cfg sram --proto ahb
  python3 run_primetime_sta.py --clean
"""

import argparse
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import run_vendor_synth as rvs  # noqa: E402  (matrix, paths, results file)

vc, sf = rvs.vc, rvs.sf


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--pdk", default="all", help="comma-separated PDKs (default all)")
    ap.add_argument("--cfg", default="all", help="comma-separated configurations")
    ap.add_argument("--proto", choices=sf.PROTOS + ["all"], default="all")
    ap.add_argument("--lang", choices=["sv", "vhdl", "all"], default="all")
    ap.add_argument("--jobs", type=int, default=3)
    ap.add_argument("--clean", action="store_true", help="remove work/sta (keeps primetime/results.log)")
    args = ap.parse_args()

    if args.clean:
        shutil.rmtree(os.path.join(rvs.WORK, "sta"), ignore_errors=True)
        print("Removed work/sta (primetime/results.log is kept)")
        return 0

    pdks = rvs.PDKS if args.pdk == "all" else args.pdk.split(",")
    cfgs = list(rvs.CONFIGS) if args.cfg == "all" else args.cfg.split(",")
    for x, allowed, what in ((pdks, rvs.PDKS, "PDK"), (cfgs, rvs.CONFIGS, "configuration")):
        bad = [v for v in x if v not in allowed]
        if bad:
            ap.error(f"unknown {what} {bad[0]!r}")
    protos = sf.PROTOS if args.proto == "all" else [args.proto]
    if args.lang != "all":
        vc.LANGS = [args.lang]
    group = {"name": "fifo_sync_<proto>", "dir": "fifo", "runner": "run_primetime_sta.py",
             "doc": __doc__, "components": {p: rvs.component(p, cfgs) for p in protos}}

    vc.enter_memory_scope()
    paths = rvs.SynthPaths(rvs.COMMON, group)
    print("=== PrimeTime STA ===")
    res = vc.sta_flow(paths, group, protos, pdks, args.jobs)
    n, t = rvs.write_results(os.path.join(HERE, "primetime"), res)
    print(f"sta: {n}/{t} PASS")
    return 0 if t and n == t else 1


if __name__ == "__main__":
    sys.exit(main())
