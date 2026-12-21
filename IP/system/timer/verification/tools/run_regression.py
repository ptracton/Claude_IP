#!/usr/bin/env python3
"""run_regression.py — Full regression harness for the Timer IP.

Runs simulation (Icarus SV + GHDL VHDL + Vivado xsim UVM),
formal verification (VC Formal where `vcf` is on PATH, e.g. csun.edu;
SymbiYosys otherwise) and lint (lint_timer.py, re-run each time);
prints a consolidated pass/fail table.

Usage:
    python3 run_regression.py [--skip-sim] [--skip-uvm] [--skip-formal] [--skip-lint]

Results written to:
    ${CLAUDE_TIMER_PATH}/verification/work/regression_results.log
"""

import argparse
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

# Host detection
import socket


def _hostname_fqdn() -> str:
    """Return the host FQDN.

    socket.getfqdn() falls back to the short hostname when reverse DNS
    doesn't resolve (observed on some *.csun.edu machines), so shell out to
    `hostname -f` first — the same command setup.sh uses for host detection.
    """
    try:
        out = subprocess.run(["hostname", "-f"], capture_output=True,
                             text=True, timeout=5)
        fqdn = out.stdout.strip()
        if fqdn:
            return fqdn
    except (OSError, subprocess.TimeoutExpired):
        pass
    return socket.getfqdn()


ON_CSUN = _hostname_fqdn().endswith(".csun.edu")

STEP_TIMEOUT = 600
# VC Formal runs 8 jobs in sequence at up to 30 minutes each (formal_timer.py --max-time
# default); lane AG took 32 minutes. SymbiYosys takes minutes.
FORMAL_TIMEOUT = 5 * 3600


def get_timer_path() -> str:
    path = os.environ.get("CLAUDE_TIMER_PATH")
    if not path:
        print("ERROR: CLAUDE_TIMER_PATH is not set.  Run: source timer/setup.sh")
        sys.exit(1)
    return path


def run_step(label: str, cmd: list, cwd: str = None,
             timeout: int = STEP_TIMEOUT) -> bool:
    """Run a subprocess step, returning True on success."""
    print(f"\n{'='*60}")
    print(f"  Running: {label}")
    print(f"{'='*60}")
    try:
        result = subprocess.run(cmd, cwd=cwd, timeout=timeout)
        return result.returncode == 0
    except FileNotFoundError as exc:
        print(f"ERROR: {exc}")
        return False
    except subprocess.TimeoutExpired:
        print(f"ERROR: {label} timed out after {timeout} s")
        return False


def read_result_log(path: str) -> str:
    """Read first line of a results.log; return 'PASS', 'FAIL', or 'MISSING'."""
    try:
        with open(path) as fh:
            return fh.readline().strip()
    except FileNotFoundError:
        return "MISSING"


# Per-test result line written by every bench: "test_x: PASS", optionally
# followed by "  (N checks)"; ModelSim echoes it with a "# " prefix.
_TEST_LINE = re.compile(r"^(?:#\s*)?(test_\w+):\s+(PASS|FAIL)\b")


def parse_per_test_results(log_path: str) -> list:
    """Return list of (label, status) per test from a results.log.

    Counts only the tests the run reports (the SV benches run six tests,
    the VHDL benches three); a FAIL line for a test overrides any PASS.
    A log with no per-test lines gives one "(overall)" entry taken from
    its first line, downgraded to FAIL if any later line contains "FAIL".
    """
    if not os.path.isfile(log_path):
        return []

    with open(log_path) as fh:
        lines = [l.strip() for l in fh]

    per_test = {}
    for line in lines:
        m = _TEST_LINE.match(line)
        if m and per_test.get(m.group(1)) != "FAIL":
            per_test[m.group(1)] = m.group(2)

    # The first line is the run's overall verdict: never let it be hidden.
    if per_test and lines and lines[0] == "FAIL" and "FAIL" not in per_test.values():
        per_test["(overall)"] = "FAIL"

    if not per_test and lines:
        overall = lines[0] if lines[0] in ("PASS", "FAIL", "SKIP") else "MISSING"
        if overall == "PASS" and any("FAIL" in l for l in lines[1:]):
            overall = "FAIL"
        per_test = {"(overall)": overall}

    return list(per_test.items())


def collect_results(timer_path: str) -> list:
    """Walk work/ and collect (label, status) pairs, counting individual tests."""
    work = Path(timer_path) / "verification" / "work"
    entries = []

    # Determine which simulators to collect based on host
    if ON_CSUN:
        expected_sims = {"vcs", "xcelium"}
    else:
        expected_sims = {"icarus", "ghdl", "modelsim", "xsim"}

    # Simulation results: work/<sim>/<proto>_<lang>/results.log
    # Skip xsim/uvm — collected separately as a single UVM entry below.
    for sim_dir in sorted(work.iterdir()):
        if sim_dir.name in ("formal", "regression_results.log"):
            continue
        if not sim_dir.is_dir():
            continue
        if sim_dir.name not in expected_sims:
            continue  # Skip simulators not expected on this host
        for run_dir in sorted(sim_dir.iterdir()):
            if not run_dir.is_dir():
                continue
            if sim_dir.name == "xsim" and run_dir.name == "uvm":
                continue
            rlog = str(run_dir / "results.log")
            for test, status in parse_per_test_results(rlog):
                label = f"sim/{sim_dir.name}/{run_dir.name}/{test}"
                entries.append((label, status))

    # Formal results: work/formal/<proto>/results.log  (one per protocol)
    formal_work = work / "formal"
    if formal_work.exists():
        for proto_dir in sorted(formal_work.iterdir()):
            if not proto_dir.is_dir():
                continue
            rlog = proto_dir / "results.log"
            status = read_result_log(str(rlog))
            entries.append((f"formal/{proto_dir.name}", status))

    # SymbiYosys results: work/sby/timer_<proto>_<task>/results.log  (one per job)
    sby_work = work / "sby"
    if sby_work.exists():
        for job_dir in sorted(sby_work.iterdir()):
            if not job_dir.is_dir():
                continue
            status = read_result_log(str(job_dir / "results.log"))
            entries.append((f"formal/sby/{job_dir.name}", status))

    # VC Formal results: work/vcf/<top>_<lang>/results.log  (one per job)
    vcf_work = work / "vcf"
    if vcf_work.exists():
        for job_dir in sorted(vcf_work.iterdir()):
            if not job_dir.is_dir():
                continue
            status = read_result_log(str(job_dir / "results.log"))
            entries.append((f"formal/vcf/{job_dir.name}", status))

    # UVM results: work/xsim/uvm/results.log — single entry per test run (only on standard hosts)
    if not ON_CSUN:
        uvm_work = work / "xsim" / "uvm"
        if uvm_work.exists():
            rlog = uvm_work / "results.log"
            status = read_result_log(str(rlog))
            entries.append(("uvm/xsim/timer_base_test", status))

    return entries


def main():
    timer_path = get_timer_path()
    tools_dir = os.path.join(timer_path, "verification", "tools")

    parser = argparse.ArgumentParser(description="Timer IP regression harness.")
    parser.add_argument("--skip-sim",    action="store_true")
    parser.add_argument("--skip-uvm",    action="store_true",
                        help="Skip Vivado xsim UVM simulation")
    parser.add_argument("--skip-formal", action="store_true")
    parser.add_argument("--skip-lint",   action="store_true")
    parser.add_argument("--skip-modelsim", action="store_true",
                        help="Skip ModelSim SV+VHDL simulation")
    parser.add_argument("--skip-xsim",     action="store_true",
                        help="Skip Vivado xsim SV+VHDL directed simulation")
    args = parser.parse_args()

    # ------------------------------------------------------------------ #
    # 1. Simulation
    # ------------------------------------------------------------------ #
    if not args.skip_sim:
        if ON_CSUN:
            # On csun.edu, only VCS and Xcelium are available
            run_step(
                "VCS SV simulation (all protocols)",
                [sys.executable,
                 os.path.join(tools_dir, "sim_timer.py"),
                 "--sim", "vcs", "--proto", "all", "--lang", "sv"],
            )
            run_step(
                "VCS VHDL simulation (all protocols)",
                [sys.executable,
                 os.path.join(tools_dir, "sim_timer.py"),
                 "--sim", "vcs", "--proto", "all", "--lang", "vhdl"],
            )
            run_step(
                "VCS VHDL RTL + SV bench simulation (all protocols)",
                [sys.executable,
                 os.path.join(tools_dir, "sim_timer.py"),
                 "--sim", "vcs", "--proto", "all", "--lang", "vhdl_sv"],
            )
            run_step(
                "Xcelium SV simulation (all protocols)",
                [sys.executable,
                 os.path.join(tools_dir, "sim_timer.py"),
                 "--sim", "xcelium", "--proto", "all", "--lang", "sv"],
            )
            run_step(
                "Xcelium VHDL simulation (all protocols)",
                [sys.executable,
                 os.path.join(tools_dir, "sim_timer.py"),
                 "--sim", "xcelium", "--proto", "all", "--lang", "vhdl"],
            )
            run_step(
                "Xcelium VHDL RTL + SV bench simulation (all protocols)",
                [sys.executable,
                 os.path.join(tools_dir, "sim_timer.py"),
                 "--sim", "xcelium", "--proto", "all", "--lang", "vhdl_sv"],
            )
        else:
            # On standard hosts
            run_step(
                "Icarus SV simulation (all protocols)",
                [sys.executable,
                 os.path.join(tools_dir, "sim_timer.py"),
                 "--sim", "icarus", "--proto", "all", "--lang", "sv"],
            )
            run_step(
                "GHDL VHDL simulation (all protocols)",
                [sys.executable,
                 os.path.join(tools_dir, "sim_timer.py"),
                 "--sim", "ghdl", "--proto", "all", "--lang", "vhdl"],
            )

    # ------------------------------------------------------------------ #
    # 1b. ModelSim directed simulation (SV + VHDL) - only on standard hosts
    # ------------------------------------------------------------------ #
    if not args.skip_modelsim and not ON_CSUN:
        run_step(
            "ModelSim SV simulation (all protocols)",
            [sys.executable,
             os.path.join(tools_dir, "sim_timer.py"),
             "--sim", "modelsim", "--proto", "all", "--lang", "sv"],
        )
        run_step(
            "ModelSim VHDL simulation (all protocols)",
            [sys.executable,
             os.path.join(tools_dir, "sim_timer.py"),
             "--sim", "modelsim", "--proto", "all", "--lang", "vhdl"],
        )

    # ------------------------------------------------------------------ #
    # 1c. Vivado xsim directed simulation (SV + VHDL) - only on standard hosts
    # ------------------------------------------------------------------ #
    if not args.skip_xsim and not ON_CSUN:
        run_step(
            "Vivado xsim SV simulation (all protocols)",
            [sys.executable,
             os.path.join(tools_dir, "sim_timer.py"),
             "--sim", "xsim", "--proto", "all", "--lang", "sv"],
        )
        run_step(
            "Vivado xsim VHDL simulation (all protocols)",
            [sys.executable,
             os.path.join(tools_dir, "sim_timer.py"),
             "--sim", "xsim", "--proto", "all", "--lang", "vhdl"],
        )

    # ------------------------------------------------------------------ #
    # 1d. UVM simulation (Vivado xsim) - only on standard hosts
    # ------------------------------------------------------------------ #
    if not args.skip_uvm and not ON_CSUN:
        run_step(
            "UVM simulation — timer_base_test (Vivado xsim)",
            [sys.executable,
             os.path.join(tools_dir, "uvm_timer.py"),
             "--test", "timer_base_test"],
        )

    # ------------------------------------------------------------------ #
    # 2. Formal verification
    # ------------------------------------------------------------------ #
    if not args.skip_formal:
        if shutil.which("vcf"):
            # Synopsys VC Formal (csun.edu): 4 protocols x SV + VHDL
            run_step(
                "VC Formal verification (all protocols, SV + VHDL)",
                [sys.executable,
                 os.path.join(tools_dir, "formal_timer.py"),
                 "--tool", "vcf"],
                timeout=FORMAL_TIMEOUT,
            )
        else:
            run_step(
                "SymbiYosys formal verification (all protocols)",
                [sys.executable,
                 os.path.join(tools_dir, "formal_timer.py"),
                 "--tool", "sby"],
                timeout=FORMAL_TIMEOUT,
            )

    # ------------------------------------------------------------------ #
    # 2b. Lint: re-run so the collected lint_results.log is never stale
    #     (SpyGlass + GHDL on csun.edu, Verilator + GHDL elsewhere)
    # ------------------------------------------------------------------ #
    if not args.skip_lint:
        run_step("Lint (all languages)",
                 [sys.executable,
                  os.path.join(tools_dir, "lint_timer.py"),
                  "--lang", "all"])

    # ------------------------------------------------------------------ #
    # 3. Collect all results
    # ------------------------------------------------------------------ #
    results = collect_results(timer_path)

    # Lint
    if not args.skip_lint:
        lint_log = os.path.join(timer_path, "verification", "lint", "lint_results.log")
        lint_status = read_result_log(lint_log)
        results.append(("lint", lint_status))

    # ------------------------------------------------------------------ #
    # 4. Summarise
    # ------------------------------------------------------------------ #
    total = len(results)
    n_pass = sum(1 for _, s in results if s == "PASS")
    n_skip = sum(1 for _, s in results if s in ("SKIP", "MISSING"))
    n_fail = total - n_pass - n_skip

    sep = "=" * 60
    lines = []
    lines.append(sep)
    lines.append("Timer IP Regression Results")
    lines.append(sep)
    for label, status in results:
        lines.append(f"  {label:<40} {status}")
    lines.append("-" * 60)
    lines.append(f"  Total: {total}  Pass: {n_pass}  Fail: {n_fail}  Skip: {n_skip}")
    lines.append(sep)
    lines.append("REGRESSION PASSED" if n_fail == 0 else "REGRESSION FAILED")

    report = "\n".join(lines)
    print("\n" + report)

    # Write report file
    out_path = os.path.join(timer_path, "verification", "work", "regression_results.log")
    with open(out_path, "w") as fh:
        fh.write(report + "\n")
    print(f"\nReport written to: {out_path}")

    sys.exit(0 if n_fail == 0 else 1)


if __name__ == "__main__":
    main()
