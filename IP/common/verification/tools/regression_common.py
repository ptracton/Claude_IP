#!/usr/bin/env python3
"""regression_common.py — Regression and report for the shared IP/common components.

The counterpart of an IP's regression_<ip>.py for IP/common: runs every component runner
with the flows of this host (or only collects their results.log with --collect) and writes
one report:

  standard host  IP/common/verification/regression/report_standard_host.md
  csun.edu       IP/common/verification/regression/report.md

Components (COMPONENTS; a new IP/common component joins here with its runner, its
results.log and the flows it must have on each host):

  skid_buffer  verify_stream.py   stream/results.log
  mst_if       verify_mst_if.py   mst_if/results.log
  mem_if       verify_mem_if.py   mem_if/results.log
  ecc          verify_ecc.py      ecc/results.log      (shared runner core verify_comp.py)
  fifo_sync    verify_fifo.py     fifo/results.log     (shared runner core verify_comp.py)
  if_err       verify_if_err.py   if_err/results.log   (shared runner core verify_comp.py)
  std_regs     verify_std_regs.py std_regs/results.log (shared runner core verify_comp.py)
  clk          verify_clk.py      clk/results.log      (shared runner core verify_comp.py;
                                                        no UVM: .agents/IP_SPEC_clk.md)

Every result line of a results.log ("PASS: <flow> ...", "FAIL: ...", "SKIPPED: ...") is one
entry; the flow is its first word (sim, sys, lint, param-check, synth, uvm, uvm-mutant,
coverage, formal, mutant, dc, sta, gls). A component PASSes when every entry passes, every
flow required on this host is present (a missing flow is a FAIL, "not run"), and its
results.log is newer than every source it checks (RTL, benches, UVM, shared tasks, its
runner); otherwise the entry "stale" FAILs and the component must be re-run. SKIPPED
entries (a tool not on this host) are listed, not counted.

Formal re-runs only when design RTL changes (user 2026-12-21): formal entries are stale only
when a file of formal_sources() (the component's design RTL, its formal/ and synth/ files, the
shared checkers) is newer than them, not for bench, UVM, task or runner-script changes. A run
whose earlier formal entries all PASS and are not stale starts the runner without --formal and
appends those entries to the new results.log under "# formal-run: <time> (kept ...)";
--rerun-formal runs formal anyway.

Requires IP_COMMON_PATH (source any IP's setup.sh).

Usage:
  python3 regression_common.py                 # run everything for this host, then report
  python3 regression_common.py --collect       # report from the existing results.log files
  python3 regression_common.py --comp mst_if   # one component (others collected)
  python3 regression_common.py --comp ecc --rerun-formal   # formal even if not stale
"""

import argparse
import datetime
import glob
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from ip_tool_base import ON_CSUN  # noqa: E402

# name: runner, results dir, flags per host, required flows per host, sources (globs
# relative to IP/common) that the results must be newer than.
COMPONENTS = {
    "skid_buffer": dict(
        runner="verify_stream.py", dir="stream",
        std=["--sim", "local", "--lint", "--fpga", "--uvm"],
        csun=["--sim", "all", "--coverage", "--lint", "--formal", "--mutants", "--dc", "--sta",
              "--gls", "--uvm", "--jobs", "3"],
        need_std=["sim", "lint", "param-check", "synth", "uvm", "uvm-mutant"],
        need_csun=["sim", "coverage", "lint", "param-check", "formal", "mutant", "dc", "sta",
                   "gls", "uvm", "uvm-mutant"],
        sources=["design/rtl/*/claude_skid_buffer.*", "verification/stream/tb/*",
                 "verification/stream/uvm/*", "verification/tasks/tasks_stream.sv",
                 "verification/tasks/claude_stream_bfm_pkg.vhd", "verification/tasks/uvm/*",
                 "verification/tools/verify_stream.py", "verification/tools/uvm_common.py"]),
    "mst_if": dict(
        runner="verify_mst_if.py", dir="mst_if",
        std=["--sim", "local", "--lint", "--fpga", "--sys", "--uvm", "--jobs", "6"],
        csun=["--sim", "all", "--coverage", "--lint", "--formal", "--dc", "--sta", "--gls",
              "--sys", "--uvm", "--jobs", "3"],
        need_std=["sim", "sys", "lint", "param-check", "synth", "uvm", "uvm-mutant"],
        need_csun=["sim", "coverage", "sys", "lint", "param-check", "formal", "dc", "sta", "gls",
                   "uvm", "uvm-mutant"],
        sources=["design/rtl/*/claude_*_mst_if.*", "design/rtl/*/claude_*_mem_if.*",
                 "verification/mst_if/tb/*", "verification/mst_if/sys/*",
                 "verification/mst_if/uvm/*", "verification/mst_if/lint/*",
                 "verification/models/*", "verification/tasks/uvm/*",
                 "verification/tools/verify_mst_if.py", "verification/tools/uvm_common.py"]),
    "mem_if": dict(
        runner="verify_mem_if.py", dir="mem_if",
        std=["--sim", "local", "--lint", "--fpga", "--uvm"],
        csun=["--sim", "all", "--formal", "--lint", "--uvm"],
        need_std=["sim", "lint", "synth", "uvm", "uvm-mutant"],
        need_csun=["sim", "lint", "formal", "uvm", "uvm-mutant"],
        sources=["design/rtl/*/claude_*_mem_if.*", "verification/mem_if/tb/*",
                 "verification/mem_if/uvm/*", "verification/mem_if/lint/*",
                 "verification/models/*", "verification/tasks/tasks_*.sv",
                 "verification/tasks/uvm/*", "verification/tools/verify_mem_if.py",
                 "verification/tools/uvm_common.py"]),
    "ecc": dict(
        runner="verify_ecc.py", dir="ecc",
        std=["--sim", "local", "--lint", "--fpga", "--uvm", "--mutants"],
        csun=["--sim", "all", "--coverage", "--lint", "--formal", "--mutants", "--dc", "--sta",
              "--gls", "--uvm", "--jobs", "3"],
        need_std=["sim", "lint", "param-check", "synth", "uvm", "uvm-mutant", "mutant"],
        need_csun=["sim", "coverage", "lint", "param-check", "formal", "mutant", "dc", "sta",
                   "gls", "uvm", "uvm-mutant"],
        sources=["design/rtl/*/claude_ecc_*", "verification/ecc/tb/*", "verification/ecc/synth/*",
                 "verification/ecc/formal/*", "verification/ecc/uvm/*",
                 "verification/tools/verify_ecc.py", "verification/tools/verify_comp.py",
                 "verification/tools/claude_ecc.py", "synthesis/comp/*/*"]),
    "fifo_sync": dict(
        runner="verify_fifo.py", dir="fifo",
        std=["--sim", "local", "--lint", "--fpga", "--uvm", "--mutants"],
        csun=["--sim", "all", "--coverage", "--lint", "--formal", "--mutants", "--dc", "--sta",
              "--gls", "--uvm", "--jobs", "3"],
        need_std=["sim", "lint", "param-check", "synth", "uvm", "uvm-mutant", "mutant"],
        need_csun=["sim", "coverage", "lint", "param-check", "formal", "mutant", "dc", "sta",
                   "gls", "uvm", "uvm-mutant"],
        sources=["design/rtl/*/claude_fifo_*", "design/rtl/*/claude_ecc_*",
                 "verification/fifo/tb/*", "verification/fifo/formal/*",
                 "verification/fifo/uvm/*", "verification/fifo/lint/*",
                 "verification/fifo/lint/blackbox/*", "verification/tools/verify_fifo.py",
                 "verification/tools/verify_comp.py", "synthesis/comp/*/*"]),
    "if_err": dict(
        runner="verify_if_err.py", dir="if_err",
        std=["--sim", "local", "--lint", "--fpga", "--mutants", "--uvm"],
        csun=["--sim", "all", "--coverage", "--lint", "--formal", "--mutants", "--dc", "--sta",
              "--gls", "--uvm", "--jobs", "3"],
        need_std=["sim", "lint", "param-check", "synth", "mutant", "uvm", "uvm-mutant"],
        need_csun=["sim", "coverage", "lint", "param-check", "formal", "mutant", "dc", "sta",
                   "gls", "uvm", "uvm-mutant"],
        sources=["design/rtl/*/claude_*_if_err.*", "design/rtl/*/claude_apb_if.*",
                 "design/rtl/*/claude_ahb_if.*", "design/rtl/*/claude_axi4l_if.*",
                 "design/rtl/*/claude_wb_if.*", "verification/if_err/tb/*",
                 "verification/if_err/synth/*", "verification/if_err/lint/*",
                 "verification/if_err/formal/*", "verification/if_err/uvm/*",
                 "verification/tasks/uvm/claude_uvm_bus_*", "verification/formal/claude_*_fv.sv",
                 "verification/tools/verify_if_err.py", "verification/tools/verify_comp.py",
                 "synthesis/comp/*/*"]),
    "std_regs": dict(
        runner="verify_std_regs.py", dir="std_regs",
        std=["--sim", "local", "--lint", "--fpga", "--uvm", "--mutants"],
        csun=["--sim", "all", "--coverage", "--lint", "--formal", "--mutants", "--dc", "--sta",
              "--gls", "--uvm", "--jobs", "3"],
        need_std=["sim", "lint", "param-check", "synth", "uvm", "uvm-mutant", "mutant"],
        need_csun=["sim", "coverage", "lint", "param-check", "formal", "mutant", "dc", "sta",
                   "gls", "uvm", "uvm-mutant"],
        sources=["design/rtl/*/claude_std_regs*", "verification/std_regs/tb/*",
                 "verification/std_regs/synth/*", "verification/std_regs/formal/*",
                 "verification/std_regs/uvm/*", "verification/std_regs/lint/*",
                 "verification/tools/verify_std_regs.py", "verification/tools/verify_comp.py",
                 "synthesis/comp/*/*"]),
    # Clock cells (.agents/IP_SPEC_clk.md); no UVM in their verification plan.
    "clk": dict(
        runner="verify_clk.py", dir="clk",
        std=["--sim", "local", "--lint", "--fpga", "--mutants"],
        csun=["--sim", "all", "--coverage", "--lint", "--formal", "--mutants", "--dc", "--sta",
              "--gls", "--jobs", "3"],
        need_std=["sim", "lint", "param-check", "synth", "mutant"],
        need_csun=["sim", "coverage", "lint", "param-check", "formal", "mutant", "dc", "sta",
                   "gls"],
        sources=["design/rtl/*/claude_clk_*", "design/rtl/*/claude_tech_pkg.*",
                 "verification/clk/tb/*", "verification/clk/formal/*",
                 "verification/clk/lint/*", "verification/clk/lint/blackbox/*",
                 "verification/tools/verify_clk.py", "verification/tools/verify_comp.py",
                 "synthesis/comp/*/*", "synthesis/clk/*"]),
}


def guard_env() -> str:
    common = os.environ.get("IP_COMMON_PATH")
    if not common:
        print("ERROR: IP_COMMON_PATH is not set.")
        print("       Please run:  source <IP>/setup.sh  (any Claude IP)")
        sys.exit(1)
    return common


def read_results(path):
    """(header line, [(status, flow, text)]) of a results.log; status PASS / FAIL / SKIPPED."""
    if not os.path.isfile(path):
        return None, []
    header, entries = None, []
    with open(path, errors="replace") as fh:
        for line in fh:
            line = line.rstrip("\n")
            if line.startswith("# ") and header is None:
                header = line[2:]
            for st in ("PASS", "FAIL", "SKIPPED"):
                if line.startswith(st + ":"):
                    text = line[len(st) + 1:].strip()
                    flow = text.split()[0] if text else "?"
                    entries.append((st, flow, text))
    return header, entries


FORMAL_RUN_TAG = "# formal-run: "


def formal_sources(c):
    """Files whose change makes formal results stale: design RTL, the component's formal
    checkers / binds / waivers and synth wrappers, the shared checkers (user 2026-12-21)."""
    return ([g for g in c["sources"] if g.startswith("design/rtl/")] +
            [f"verification/{c['dir']}/formal/**/*", f"verification/{c['dir']}/synth/*",
             "verification/formal/*.sv", "verification/formal/*.svh"])


def formal_time(path):
    """Time of the formal entries of *path*: the "# formal-run:" line of kept entries, else
    the results.log time."""
    with open(path, errors="replace") as fh:
        for line in fh:
            if line.startswith(FORMAL_RUN_TAG):
                stamp_txt = line[len(FORMAL_RUN_TAG):].split()[0]
                try:
                    return datetime.datetime.fromisoformat(stamp_txt).timestamp()
                except ValueError:
                    break
    return os.path.getmtime(path)


def keepable_formal(common, c):
    """(formal result lines, their time) when every formal entry of the component PASSes and
    no formal source is newer; else None (formal must run)."""
    res = os.path.join(common, "verification", c["dir"], "results.log")
    if not os.path.isfile(res):
        return None
    _, entries = read_results(res)
    formal = [e for e in entries if e[1] == "formal" and e[0] != "SKIPPED"]
    if not formal or any(st != "PASS" for st, _, _ in formal):
        return None
    t = formal_time(res)
    if newest_source(common, formal_sources(c))[0] > t:
        return None
    lines = [f"{st}: {text}" for st, f, text in entries if f == "formal"]
    return lines, t


def newest_source(common, globs):
    newest, name = 0.0, ""
    for g in globs:
        for f in glob.glob(os.path.join(common, g), recursive=True):
            if os.path.isfile(f) and os.path.getmtime(f) > newest:
                newest, name = os.path.getmtime(f), os.path.relpath(f, common)
    return newest, name


def stamp(t):
    return datetime.datetime.fromtimestamp(t).strftime("%Y-%m-%d %H:%M")


def main() -> int:
    common = guard_env()
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--collect", action="store_true", help="only read the results.log files")
    ap.add_argument("--comp", choices=list(COMPONENTS) + ["all"], default="all",
                    help="component(s) to run (the others are collected)")
    ap.add_argument("--rerun-formal", action="store_true",
                    help="run formal even when its results are not stale")
    args = ap.parse_args()
    host = "csun.edu" if ON_CSUN else "standard host"
    t0 = time.time()
    ran = []
    for name, c in COMPONENTS.items():
        if args.collect or args.comp not in ("all", name):
            continue
        flags = list(c["csun"] if ON_CSUN else c["std"])
        keep = None
        if "--formal" in flags and not args.rerun_formal:
            keep = keepable_formal(common, c)
            if keep:
                flags.remove("--formal")
        cmd = [sys.executable, os.path.join(HERE, c["runner"])] + flags
        print(f"=== {name}: {' '.join(cmd[1:])}", flush=True)
        if keep:
            print(f"    formal kept: {len(keep[0])} PASS entries of {stamp(keep[1])}, "
                  f"no design RTL / formal input newer (--rerun-formal to run it)", flush=True)
        subprocess.run(cmd, cwd=HERE)
        if keep:
            res = os.path.join(common, "verification", c["dir"], "results.log")
            with open(res, "a") as fh:
                fh.write(f"{FORMAL_RUN_TAG}{datetime.datetime.fromtimestamp(keep[1]).isoformat(timespec='seconds')}"
                         f"  (kept by regression_common.py: no design RTL / formal input newer)\n")
                fh.write("\n".join(keep[0]) + "\n")
        ran.append(name)

    rows, sections, total, n_pass = [], [], 0, 0
    for name, c in COMPONENTS.items():
        res = os.path.join(common, "verification", c["dir"], "results.log")
        header, entries = read_results(res)
        need = c["need_csun"] if ON_CSUN else c["need_std"]
        extra = []
        if header is None:
            extra.append(("FAIL", "results", f"no {os.path.relpath(res, common)}"))
        else:
            flows = {f for st, f, _ in entries if st != "SKIPPED"}
            for f in need:
                if f not in flows:
                    extra.append(("FAIL", f, f"{f}: not run (required on the {host})"))
            src_t, src_f = newest_source(common, c["sources"])
            if src_t > os.path.getmtime(res):
                extra.append(("FAIL", "stale", f"results older than {src_f} ({stamp(src_t)}): re-run"))
            if "formal" in flows:
                f_t = formal_time(res)
                fs_t, fs_f = newest_source(common, formal_sources(c))
                if fs_t > f_t:
                    extra.append(("FAIL", "stale", f"formal results ({stamp(f_t)}) older than "
                                  f"{fs_f} ({stamp(fs_t)}): re-run formal"))
        all_e = entries + extra
        counted = [e for e in all_e if e[0] != "SKIPPED"]
        ok_n = sum(1 for e in counted if e[0] == "PASS")
        total += len(counted)
        n_pass += ok_n
        comp_ok = bool(counted) and ok_n == len(counted)
        when = stamp(os.path.getmtime(res)) if header else "-"
        per_flow = {}
        for st, f, _ in all_e:
            p = per_flow.setdefault(f, [0, 0, 0])
            p[0 if st == "PASS" else 1 if st == "FAIL" else 2] += 1
        flows_txt = ", ".join(f"{f} {p[0]}/{p[0] + p[1]}" + (f" (+{p[2]} skipped)" if p[2] else "")
                              for f, p in per_flow.items())
        rows.append(f"| {name} | {len(counted)} | {ok_n} | {'PASS' if comp_ok else 'FAIL'} | "
                    f"{flows_txt} | `{os.path.relpath(res, common)}` ({when}) |")
        lines = [f"### {name}", "", f"Run: `{header or '-'}`", "", "| Entry | Result |", "|---|---|"]
        for st, f, text in all_e:
            lines.append(f"| {text.replace('|', '/')} | {st} |")
        sections.append("\n".join(lines))

    overall = total > 0 and n_pass == total
    out_dir = os.path.join(common, "verification", "regression")
    os.makedirs(out_dir, exist_ok=True)
    out = os.path.join(out_dir, "report.md" if ON_CSUN else "report_standard_host.md")
    mins = (time.time() - t0) / 60
    how = (f"ran {', '.join(ran)}" if ran else "collect only: no runner was started")
    with open(out, "w") as fh:
        fh.write("PASS\n\n" if overall else "FAIL\n\n")
        fh.write("# IP/common Regression Report\n\n")
        fh.write(f"**Generated:** {stamp(time.time())} on {host} ({how}), {mins:.0f} min\n\n")
        fh.write(f"**Overall Result:** {'PASS' if overall else 'FAIL'} — {n_pass}/{total} entries pass\n\n")
        fh.write("Required flows on this host, stale-result guard and entry format: "
                 "`verification/tools/regression_common.py`. SKIPPED entries (tool not on "
                 "this host) are listed, not counted.\n\n")
        fh.write("## Components\n\n")
        fh.write("| Component | Entries | Pass | Result | Flows (pass/run) | Source (time) |\n")
        fh.write("|---|---|---|---|---|---|\n")
        fh.write("\n".join(rows) + "\n\n## All Entries\n\n")
        fh.write("\n\n".join(sections) + "\n")
    print(f"\n{'PASS' if overall else 'FAIL'}: {n_pass}/{total} entries  (report: {out})")
    return 0 if overall else 1


if __name__ == "__main__":
    sys.exit(main())
