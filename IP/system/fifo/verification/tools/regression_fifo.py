#!/usr/bin/env python3
"""regression_fifo.py - Regression runner and report of the FIFO register IP (Step 8).

Step rules: .agents/regression.md. Ported from the sram IP's regression_sram.py (host split,
report layout, --collect) with the stale-result guard of IP/common regression_common.py.
Runs every step runner of the IP for this host, then collects their result files:

  step            standard host                              csun.edu
  sim             sim_fifo.py --sim local                    sim_fifo.py --sim all --coverage
                  (Icarus, Verilator SV; xsim, ModelSim       (VCS, Xcelium SV + VHDL;
                  SV + VHDL)                                 VCS code coverage)
  sim-mutants     sim_fifo.py --mutants (Icarus)             sim_fifo.py --mutants (VCS)
  lint            lint_fifo.py (Verilator, GHDL, checks)     lint_fifo.py (SpyGlass, checks)
  uvm             uvm_fifo.py (xsim)                         uvm_fifo.py (VCS)
  uvm-mutants     uvm_fifo.py --mutants (xsim)               uvm_fifo.py --mutants (VCS)
  formal          formal_fifo.py --tool sby (SymbiYosys)     formal_fifo.py --tool vcf (VC Formal)
  formal-mutants  formal_fifo.py --tool sby --mutants        the same, when sby is on PATH
                                                             (else SKIP)
  firmware        fw_fifo.py (host test, mutants, cross       the same (cross builds SKIP
                  builds ARM / RISC-V)                       without the compilers)
Firmware (Step 9, fw_fifo.py) is the step "firmware"; synthesis (Step 10) joins when its
runner exists.

Every result line of the step's result files ("PASS: ...", "FAIL: ...") is one entry;
"SKIPPED: ..." lines are listed and not counted (a tool or input this host lacks). A step
also FAILs when:
  - a result file is missing, or holds fewer entries than the runner's own lists expect
    (parameter sets, configurations, mutants, UVM sets x tests): a partial run;
  - a result file's overall line says FAIL although every entry passed;
  - a result file is older than any source it checks (RTL, the IP/common RTL it uses,
    benches, tests, UVM, checkers, its runner): "stale", re-run the step;
  - its runner exited non-zero without leaving a failing entry.

Usage (source IP/system/fifo/setup.sh first):
  python3 regression_fifo.py                   # run every step of this host, then report
  python3 regression_fifo.py --collect         # report on the existing result files only
  python3 regression_fifo.py --skip-uvm --skip-formal
  python3 regression_fifo.py --jobs 2          # parallel jobs (standard host: 2, memory)
  python3 regression_fifo.py --clean

A full standard-host run takes about 2.5 hours (Verilator ~36 min, formal ~51 min, UVM
~27 min with its mutants); run it detached. Results:
  verification/regression/report_standard_host.md   standard host (report.md on csun.edu;
                                                    neither host overwrites the other's)
  verification/work/regression_results.log          the console table
Exit status 0 only when every counted entry passes.
"""

import argparse
import glob
import os
import re
import shutil
import subprocess
import sys
from datetime import datetime

FIFO = os.environ.get("CLAUDE_FIFO_PATH")
COMMON = os.environ.get("IP_COMMON_PATH")
if not FIFO or not COMMON:
    print("ERROR: CLAUDE_FIFO_PATH / IP_COMMON_PATH are not set.")
    print("       Please run:  source IP/system/fifo/setup.sh")
    sys.exit(1)

TOOLS = os.path.join(FIFO, "verification", "tools")
sys.path.insert(0, TOOLS)
import sim_fifo as sf            # noqa: E402  (protocols, sets, file lists, mutants)
import uvm_fifo as uf            # noqa: E402  (UVM sets, tests)
import formal_fifo as ff         # noqa: E402  (formal configurations, mutants)
from sim_fifo import ON_CSUN     # noqa: E402

VER = os.path.join(FIFO, "verification")
WORK = os.path.join(VER, "work")
STEPS = ["sim", "sim-mutants", "lint", "uvm", "uvm-mutants", "formal", "formal-mutants",
         "firmware"]
STEP_TIMEOUT = 6 * 3600
# VC Formal: 54 jobs of 30 min to 1 h (formal_fifo_vcf.CFG_MAX_TIME), run --jobs at a time;
# serial they take about 19 h, so the formal step gets its own limit.
FORMAL_TIMEOUT = 20 * 3600
SIMS = sf.CSUN_SIMS if ON_CSUN else sf.STD_SIMS
SV_ONLY = {"icarus", "verilator"}             # no mixed language: SV tops only
UVM_SIM = "vcs" if ON_CSUN else "xsim"


# ---------------------------------------------------------------------------------------------
# Running
# ---------------------------------------------------------------------------------------------
def step_commands(jobs):
    py = sys.executable
    t = lambda name: os.path.join(TOOLS, name)  # noqa: E731
    j = ["--jobs", str(jobs)]
    cmds = {
        "sim": [py, t("sim_fifo.py"), "--sim", "all"] + (["--coverage"] if ON_CSUN else []) + j,
        "sim-mutants": [py, t("sim_fifo.py"), "--mutants"] + j,
        "lint": [py, t("lint_fifo.py")],
        "uvm": [py, t("uvm_fifo.py")] + j,
        "uvm-mutants": [py, t("uvm_fifo.py"), "--mutants"] + j,
        "formal": [py, t("formal_fifo.py"), "--tool", "vcf" if ON_CSUN else "sby"] + j,
        "formal-mutants": [py, t("formal_fifo.py"), "--tool", "sby", "--mutants"] + j,
        "firmware": [py, t("fw_fifo.py")],
    }
    if ON_CSUN and not shutil.which("sby"):
        del cmds["formal-mutants"]              # SymbiYosys only; reported as SKIP
    return cmds


def run_step(label, cmd):
    print(f"\n{'=' * 78}\n  {label}\n  {' '.join(cmd)}\n{'=' * 78}", flush=True)
    limit = FORMAL_TIMEOUT if label == "formal" else STEP_TIMEOUT
    try:
        return subprocess.run(cmd, timeout=limit).returncode
    except subprocess.TimeoutExpired:
        print(f"ERROR: {label} timed out after {limit} s")
        return 124


# ---------------------------------------------------------------------------------------------
# Sources (stale guard)
# ---------------------------------------------------------------------------------------------
def _files(*patterns):
    out = []
    for p in patterns:
        out += [f for f in glob.glob(p, recursive=True) if os.path.isfile(f)]
    return out


def rtl_sources():
    """FIFO RTL plus every IP/common RTL file a top or parameter set uses."""
    files = set(_files(os.path.join(FIFO, "design", "rtl", "**", "*")))
    for proto in sf.PROTOS:
        for lang in ("sv", "vhdl"):
            for name, over in sf.sets_of(proto).items():
                p = dict(sf.DEF, **over)
                files.update(sf.rtl(proto)(lang, p))
    return sorted(f for f in files if os.path.isfile(f))


def step_sources(step):
    vt = os.path.join(COMMON, "verification", "tools")
    sim = _files(os.path.join(VER, "testbench", "*"), os.path.join(VER, "tests", "*"),
                 os.path.join(FIFO, "design", "behavioral", "*"),
                 os.path.join(TOOLS, "sim_fifo.py"), os.path.join(vt, "verify_comp.py"),
                 os.path.join(vt, "verify_fifo.py"))
    uvm = _files(os.path.join(VER, "tasks", "uvm", "*"),
                 os.path.join(COMMON, "verification", "tasks", "uvm", "*"),
                 os.path.join(FIFO, "design", "behavioral", "*"),
                 os.path.join(TOOLS, "uvm_fifo.py"), os.path.join(TOOLS, "sim_fifo.py"),
                 os.path.join(vt, "verify_comp.py"))
    # Formal re-runs only when the design RTL (rtl_sources) or formal's own inputs change:
    # checkers, bind files, waivers (user 2026-12-21). Formal reads no testbench, and a runner
    # script change does not alter a completed proof, so neither makes the results stale.
    formal = _files(os.path.join(VER, "formal", "fifo_core_fv.sv"),
                    os.path.join(VER, "formal", "fifo_regfile_fv.sv"))
    if ON_CSUN:
        formal += _files(os.path.join(VER, "formal", "vcf", "*.sv"),
                         os.path.join(VER, "formal", "vcf", "*.svh"),
                         os.path.join(VER, "formal", "vcf", "*.txt"),
                         os.path.join(COMMON, "verification", "formal", "*.sv"))
    # Formal mutants: the mutant definitions (RTL edits) live in sim_fifo.MUTANTS.
    formal_mut = formal + _files(os.path.join(TOOLS, "sim_fifo.py"))
    lint = _files(os.path.join(TOOLS, "lint_fifo.py"), os.path.join(VER, "lint", "*.md"),
                  os.path.join(vt, "verify_comp.py"))
    if step == "firmware":                      # tested against the register model, not RTL
        return _files(os.path.join(FIFO, "firmware", "include", "*"),
                      os.path.join(FIFO, "firmware", "src", "*"),
                      os.path.join(FIFO, "firmware", "test", "*"),
                      os.path.join(FIFO, "firmware", "examples", "*"),
                      os.path.join(FIFO, "firmware", "CMakeLists.txt"),
                      os.path.join(FIFO, "firmware", "build.sh"),
                      os.path.join(TOOLS, "fw_fifo.py"))
    by_step = {"sim": sim, "sim-mutants": sim, "uvm": uvm, "uvm-mutants": uvm,
               "formal": formal, "formal-mutants": formal_mut, "lint": lint}
    return rtl_sources() + by_step[step]


def newest(files):
    best = (0.0, "")
    for f in files:
        t = os.path.getmtime(f)
        if t > best[0]:
            best = (t, f)
    return best


def stamp(t):
    return datetime.fromtimestamp(t).strftime("%Y-%m-%d %H:%M") if t else "missing"


# ---------------------------------------------------------------------------------------------
# Collecting
# ---------------------------------------------------------------------------------------------
LINE = re.compile(r"^(PASS|FAIL|SKIPPED): (\S+)(?: (\S+))?(?:\s+(.*))?$")


def read_lines(path, flows=None, prefix=None):
    """[(status, name, note)] of the result lines of one file.

    Most runners write "<status>: <flow> <name>  (note)"; flows keeps the listed flows.
    The formal logs write "<status>: <name>  (note)": prefix names those entries instead."""
    out = []
    with open(path, errors="replace") as fh:
        for ln in fh:
            m = LINE.match(ln.rstrip("\n"))
            if not m:
                continue
            if prefix:
                rest = " ".join(x for x in (m.group(3), m.group(4)) if x)
                out.append((m.group(1), f"{prefix}/{m.group(2)}", rest.strip()[:120]))
            elif m.group(3) and (flows is None or m.group(2) in flows):
                note = (m.group(4) or "").strip()
                out.append((m.group(1), f"{m.group(2)}/{m.group(3)}", note[:120]))
    return out


def overall_fail(path):
    """True when the file's own overall verdict is FAIL (first line or OVERALL:)."""
    with open(path, errors="replace") as fh:
        lines = [l.strip() for l in fh if l.strip()]
    if not lines:
        return True
    if lines[0] in ("PASS", "FAIL"):
        return lines[0] == "FAIL"
    last = [l for l in lines if l.startswith("OVERALL:")]
    return bool(last) and "FAIL" in last[-1]


def collect_file(step, path, expect=None, flows=None, prefix=None):
    """Entries of one result file plus the guards (missing, partial, verdict)."""
    rel = os.path.relpath(path, FIFO)
    if not os.path.isfile(path):
        return [("FAIL", f"{step}/{rel}", "missing")]
    rows = read_lines(path, flows, prefix)
    counted = [r for r in rows if r[0] != "SKIPPED"]
    if expect is not None and len(counted) < expect:
        rows.append(("FAIL", f"{step}/{rel}",
                     f"{len(counted)} of {expect} entries (partial run: re-run the step)"))
    if overall_fail(path) and all(r[0] != "FAIL" for r in rows):
        rows.append(("FAIL", f"{step}/{rel}", "overall verdict FAIL"))
    if not rows:
        rows.append(("FAIL", f"{step}/{rel}", "no result lines"))
    return rows


def sim_combos():
    return [(s, p, lang) for s in SIMS for p in sf.PROTOS for lang in ("sv", "vhdl")
            if not (lang == "vhdl" and s in SV_ONLY)]


def collect(step):
    """(entries, [result files])."""
    if step == "sim":
        rows, files = [], []
        for s, p, lang in sim_combos():
            f = os.path.join(WORK, s, f"{p}_{lang}", "results.log")
            files.append(f)
            rows += collect_file(step, f, len(sf.sets_of(p)), flows={"sim"})
        if ON_CSUN:                                 # coverage lines of the --coverage run
            f = os.path.join(WORK, "results.log")
            files.append(f)
            rows += collect_file("coverage", f, None, flows={"coverage"})
        return rows, files
    if step == "sim-mutants":
        f = os.path.join(WORK, "mutants.log")
        return collect_file(step, f, len(sf.MUTANTS) * len(sf.PROTOS)), [f]
    if step == "lint":
        f = os.path.join(VER, "lint", "lint_results.log")
        return collect_file(step, f), [f]
    if step in ("uvm", "uvm-mutants"):
        f = os.path.join(WORK, UVM_SIM, "uvm", "results.log" if step == "uvm" else "mutants.log")
        if step == "uvm":
            sets = sum(1 for p in sf.PROTOS for s in uf.SETS
                       if not (p == "apb" and sf.SETS[s].get("DATA_W") == 64))
            n = sets * 2 * len(uf.TESTS)
        else:
            n = (len(sf.MUTANTS) - len(uf.NO_UVM_MUTANTS)) * len(sf.PROTOS)
        return collect_file(step, f, n), [f]
    if step == "formal":
        if ON_CSUN:
            import formal_fifo_vcf as fv           # noqa: E402
            f = os.path.join(VER, "formal", "vcf", "results.log")
            n = sum(len(fv.cfgs_of(p)) for p in sf.PROTOS) * 2
        else:
            f = os.path.join(VER, "formal", "results.log")
            n = sum(len(ff.cfgs_of(p)) for p in sf.PROTOS) * len(ff.TASKS)
        return collect_file(step, f, n, prefix="formal"), [f]
    if step == "formal-mutants":
        f = os.path.join(VER, "formal", "mutants.log")
        return collect_file(step, f, len(sf.MUTANTS), flows={"mutant"}), [f]
    if step == "firmware":
        import fw_fifo as fw                       # noqa: E402
        f = fw.LOG
        # at least host/build + every mutant + the 3 compile rows (cross rows may be SKIPPED)
        return collect_file(step, f, 1 + len(fw.MUTANTS) + 3, flows={"fw"}), [f]
    raise ValueError(step)


# ---------------------------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------------------------
def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0],
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--collect", action="store_true",
                    help="run nothing; report on the existing result files")
    for s in STEPS:
        ap.add_argument(f"--skip-{s}", action="store_true", help=f"skip the {s} step")
    ap.add_argument("--jobs", type=int, default=3 if ON_CSUN else 2)
    ap.add_argument("--clean", action="store_true", help="remove the regression outputs")
    args = ap.parse_args()

    rdir = os.path.join(VER, "regression")
    report = os.path.join(rdir, "report.md" if ON_CSUN else "report_standard_host.md")
    console = os.path.join(WORK, "regression_results.log")
    if args.clean:
        for f in (console,):
            if os.path.isfile(f):
                os.remove(f)
                print(f"  removed {f}")
        return 0

    cmds = step_commands(args.jobs)
    active = [s for s in STEPS if s in cmds and not getattr(args, "skip_" + s.replace("-", "_"))]
    start = datetime.now()
    codes = {}
    if not args.collect:
        for s in active:
            codes[s] = run_step(s, cmds[s])

    entries, srcinfo = {}, {}
    for s in active:
        rows, files = collect(s)
        src_t, src_f = newest(step_sources(s))
        present = [f for f in files if os.path.isfile(f)]
        res_t = min((os.path.getmtime(f) for f in present), default=0.0)
        if present and src_t > res_t:
            rows.append(("FAIL", f"{s}/stale",
                         f"{os.path.relpath(src_f, os.path.dirname(FIFO))} ({stamp(src_t)}) is "
                         f"newer than the oldest result ({stamp(res_t)}): re-run the step"))
        if codes.get(s, 0) != 0 and all(r[0] != "FAIL" for r in rows):
            rows.append(("FAIL", f"{s}/runner", f"exit status {codes[s]}"))
        entries[s] = rows
        srcinfo[s] = res_t

    counted = [r for s in entries for r in entries[s] if r[0] != "SKIPPED"]
    n_pass = sum(1 for r in counted if r[0] == "PASS")
    n_fail = len(counted) - n_pass
    n_skip = sum(1 for s in entries for r in entries[s] if r[0] == "SKIPPED")
    overall = "PASS" if counted and n_fail == 0 else "FAIL"
    skipped = [s for s in STEPS if s not in active]
    when = datetime.now().strftime("%Y-%m-%d %H:%M")
    host = "csun.edu" if ON_CSUN else "standard host"
    mins = int((datetime.now() - start).total_seconds() // 60)

    def step_ok(rows):
        c = [r for r in rows if r[0] != "SKIPPED"]
        return sum(1 for r in c if r[0] == "PASS"), len(c)

    sep = "=" * 78
    con = [sep, f"fifo_sync_<proto> regression - {when} ({host}"
                f"{', collect only' if args.collect else ''})", sep]
    for s, rows in entries.items():
        p, n = step_ok(rows)
        con.append(f"  {s:<15} {p:>5}/{n:<5} {'PASS' if p == n and n else 'FAIL'}"
                   f"   (results {stamp(srcinfo[s])})")
    for s in skipped:
        con.append(f"  {s:<15} {'':>11} SKIP" + ("" if s in cmds else "  (not on this host)"))
    fails = [r for s in entries for r in entries[s] if r[0] == "FAIL"]
    if fails:
        con.append("-" * 78)
        con += [f"  FAIL  {name}  {note}" for _, name, note in fails[:60]]
        if len(fails) > 60:
            con.append(f"  ... {len(fails) - 60} more (see the report)")
    con += ["-" * 78,
            f"  Total: {len(counted)}  Pass: {n_pass}  Fail: {n_fail}  Skipped entries: {n_skip}"
            f"  Skipped steps: {len(skipped)}", sep,
            "REGRESSION PASSED" if overall == "PASS" else "REGRESSION FAILED"]
    text = "\n".join(con)
    print("\n" + text)
    os.makedirs(WORK, exist_ok=True)
    with open(console, "w") as fh:
        fh.write(text + "\n")

    os.makedirs(rdir, exist_ok=True)
    with open(report, "w") as fh:
        fh.write(f"{overall}\n\n# fifo_sync_<proto> Regression Report\n\n")
        fh.write(f"**Generated:** {when} on {host}"
                 f"{' (collect only: no step was run)' if args.collect else f', {mins} min'}\n\n")
        skip_word = "entry" if n_skip == 1 else "entries"
        fh.write(f"**Overall Result:** {overall} - {n_pass}/{len(counted)} entries pass"
                 f"{f', {n_skip} skipped {skip_word} listed' if n_skip else ''}\n\n")
        fh.write("## Steps\n\n| Step | Entries | Pass | Result | Results written |\n"
                 "|---|---|---|---|---|\n")
        for s, rows in entries.items():
            p, n = step_ok(rows)
            fh.write(f"| {s} | {n} | {p} | {'PASS' if p == n and n else 'FAIL'} | "
                     f"{stamp(srcinfo[s])} |\n")
        for s in skipped:
            fh.write(f"| {s} | - | - | SKIP | "
                     f"{'skipped' if s in cmds else 'not run on this host'} |\n")
        if fails:
            fh.write("\n## Failures\n\n| Entry | Note |\n|---|---|\n")
            for _, name, note in fails:
                fh.write(f"| {name} | {note.replace('|', '/')} |\n")
        fh.write("\n## All Entries\n")
        for s, rows in entries.items():
            fh.write(f"\n### {s}\n\n| Entry | Result | Note |\n|---|---|---|\n")
            for st, name, note in rows:
                fh.write(f"| {name} | {st} | {note.replace('|', '/') if st != 'PASS' else ''} |\n")
    print(f"\nReport: {report}")
    return 0 if overall == "PASS" else 1


if __name__ == "__main__":
    sys.exit(main())
