#!/usr/bin/env python3
"""formal_timer.py — Formal verification runner for the timer IP block.

Two formal tools are supported:

  sby  SymbiYosys (open source). SV only. Each run writes a flat wrapper per top
       (the RTL top renamed, with the block checkers instantiated on its internal
       wires: Yosys has no bind) and a BMC and a cover .sby file into
       verification/work/sby/. Results:
           ${CLAUDE_TIMER_PATH}/verification/formal/results.log
  vcf  Synopsys VC Formal (FPV). All four bus top-levels in BOTH SystemVerilog
       and VHDL-2008, checked with the same checkers bound into the design
       (common bus checkers from ${IP_COMMON_PATH}/verification/formal/, the
       register-map and per-protocol checkers in verification/formal/vcf/). Results:
           ${CLAUDE_TIMER_PATH}/verification/formal/vcf/results.log
       Run directories: ${CLAUDE_TIMER_PATH}/verification/work/vcf/<top>_<lang>/

--tool auto (default) picks vcf when it is on PATH (e.g. *.csun.edu) and sby
otherwise.

Usage:
    python3 verification/tools/formal_timer.py
    python3 verification/tools/formal_timer.py --tool sby --depth 30
    python3 verification/tools/formal_timer.py --tool vcf --proto apb --lang vhdl
    python3 verification/tools/formal_timer.py --tool vcf --trace   # FSDB per failure
    python3 verification/tools/formal_timer.py --clean
"""

import argparse
import os
import re
import shutil
import subprocess
import sys
from datetime import datetime

PROTOCOLS = ["apb", "ahb", "axi4l", "wb"]
SBY_PATH = os.path.join(os.environ.get("OSS_CAD_SUITE_PATH", "/opt/oss-cad-suite"), "bin", "sby")

# ---------------------------------------------------------------------------
# VC Formal job description (the reusable machinery lives in
# ${IP_COMMON_PATH}/verification/tools/claude_vcf.py)
# ---------------------------------------------------------------------------
SV_RTL = [
    "common:claude_std_regs_pkg.sv",
    "common:claude_std_regs.sv",
    "design/rtl/verilog/timer_reg_pkg.sv",
    "design/rtl/verilog/timer_regfile.sv",
    "design/rtl/verilog/timer_core.sv",
]
VHDL_RTL = [
    "common:claude_std_regs_pkg.vhd",
    "common:claude_std_regs.vhd",
    "design/rtl/vhdl/timer_reg_pkg.vhd",
    "design/rtl/vhdl/timer_regfile.vhd",
    "design/rtl/vhdl/timer_core.vhd",
]
# Block checkers shared by both flows (immediate assertions, Yosys-readable), as the fifo
BLOCK_CHECKERS = [
    "verification/formal/timer_regfile_fv.sv",
    "verification/formal/timer_core_fv.sv",
]
VCF_CHECKERS = ["verification/formal/vcf/timer_regmap_fv.sv"] + BLOCK_CHECKERS
VCF_WAIVERS = "verification/formal/vcf/timer_fv_waivers.txt"


def import_claude_vcf(timer_path):
    """Import claude_vcf from ${IP_COMMON_PATH}/verification/tools."""
    common = os.environ.get(
        "IP_COMMON_PATH", os.path.join(timer_path, "..", "..", "common"))
    sys.path.insert(0, os.path.normpath(os.path.join(common, "verification", "tools")))
    import claude_vcf  # noqa: E402  (path set up above)
    return claude_vcf


def vcf_jobs(cv, timer_path, protos, langs, max_time):
    """Build one claude_vcf.VcfJob per (protocol, language)."""
    def ip(rel):
        return os.path.join(timer_path, rel)

    def rtl_path(rel, lang):
        # "common:<file>" is IP/common/design/rtl/{verilog|vhdl}/<file>
        if rel.startswith("common:"):
            sub = "vhdl" if lang == "vhdl" else "verilog"
            return os.path.join(cv.common_path(), "design", "rtl", sub, rel[len("common:"):])
        return ip(rel)

    jobs = []
    for proto in protos:
        top = f"timer_{proto}"
        for lang in langs:
            # The timer tops use the error-response bridges claude_<proto>_if_err
            # (side-band retrofit 2026-12-16), not cv.common_bridge_file (claude_<proto>_if).
            if lang == "vhdl":
                rtl = ([rtl_path(f, lang) for f in VHDL_RTL] +
                       [rtl_path(f"common:claude_{proto}_if_err.vhd", lang)] +
                       [ip(f"design/rtl/vhdl/{top}.vhd")])
            else:
                rtl = ([rtl_path(f"common:claude_{proto}_if_err.sv", lang)] +
                       [rtl_path(f, lang) for f in SV_RTL] +
                       [ip(f"design/rtl/verilog/{top}.sv")])
            sva = (cv.common_checker_files(proto) + [ip(f) for f in VCF_CHECKERS] +
                   [ip(f"verification/formal/vcf/{top}_fv.sv"),
                    ip(f"verification/formal/vcf/{top}_fv_bind.sv")])
            jobs.append(cv.VcfJob(
                name=f"{top}_{lang}", top=top, lang=lang, proto=proto,
                rtl_files=rtl, sva_files=sva, bind_module=f"{top}_fv_bind",
                incdirs=[ip("verification/formal/vcf")], max_time=max_time,
            ))
    return jobs


def run_vcf_flow(timer_path, args):
    """Run VC Formal for the selected protocols/languages. Returns exit code."""
    cv = import_claude_vcf(timer_path)
    vcf = cv.find_vcf()
    if not vcf:
        print("ERROR: vcf (Synopsys VC Formal) not found on PATH.")
        return 1

    protos = PROTOCOLS if args.proto == "all" else [args.proto]
    langs = cv.LANGS if args.lang == "all" else [args.lang]
    waivers = cv.load_waivers(os.path.join(timer_path, VCF_WAIVERS))
    work = os.path.join(timer_path, "verification", "work", "vcf")
    results_log = os.path.join(timer_path, "verification", "formal", "vcf", "results.log")

    print(f"[vcf] {cv.vcf_version(vcf)}")
    results = []
    for job in vcf_jobs(cv, timer_path, protos, langs, args.max_time):
        print(f"[vcf] Running {job.name} ...", flush=True)
        r = cv.run_job(job, os.path.join(work, job.name), waivers,
                       traces=args.trace, vcf=vcf)
        results.append(r)
        print(f"[vcf] {cv.summary_line(r)}")
        for p, why in r.failures:
            print(f"        {why:<24} {p.name}")
        # Per-run result, same shape as the other verification results logs.
        with open(os.path.join(work, job.name, "results.log"), "w") as fh:
            fh.write(("PASS" if r.passed else "FAIL") + "\n")

    overall = "PASS" if results and all(r.passed for r in results) else "FAIL"
    lines = [overall, f"Generated: {datetime.now().isoformat(timespec='seconds')}",
             f"Tool: {cv.vcf_version(vcf)}", ""]
    for r in results:
        lines.append(cv.summary_line(r))
        lines += [f"    FAIL   {why:<24} {p.name}" for p, why in r.failures]
        lines += [f"    WAIVED {p.name}  ({why})" for p, why in r.waived]
        lines.append(f"    report: {os.path.relpath(r.report_path, timer_path)}")
    with open(results_log, "w") as fh:
        fh.write("\n".join(lines) + "\n")

    print()
    print("============================================")
    print("VC Formal Results")
    print("============================================")
    for r in results:
        print(" ", cv.summary_line(r))
    print("============================================")
    print(f"Overall: {overall}")
    print(f"Results written to: {results_log}")
    return 0 if overall == "PASS" else 1


def find_sby():
    """Return path to sby, checking SBY_PATH then PATH."""
    if os.path.isfile(SBY_PATH) and os.access(SBY_PATH, os.X_OK):
        return SBY_PATH
    found = shutil.which("sby")
    if found:
        return found
    return None


# ---------------------------------------------------------------------------
# SymbiYosys: flat wrapper and .sby generation (written on every run)
# ---------------------------------------------------------------------------
SBY_TASKS = ("bmc", "cover")


def _instance(text, mod, inst):
    """[(port, expr)] of `mod [#( ... )] inst ( ... );` in text."""
    m = re.search(rf"\b{mod}\s*(?:#\((?:[^()]|\([^()]*\))*\))?\s*{inst}\s*\((.*?)\);",
                  text, re.S)
    if not m:
        raise RuntimeError(f"instance {mod} {inst} not found")
    ports = re.findall(r"\.(\w+)\s*\(((?:[^()]|\([^()]*\))*)\)", m.group(1))
    return [(p, e.strip()) for p, e in ports]


def _checker_ports(path, mod):
    """Port names of checker module *mod* in *path* (all inputs)."""
    with open(path) as fh:
        text = fh.read()
    m = re.search(rf"module {mod}\s*(?:#\((?:[^()]|\([^()]*\))*\))?\s*\((.*?)\);", text, re.S)
    return re.findall(r"input\s+logic\s*(?:\[[^\]]*\])?\s*(\w+)", m.group(1))


def gen_wrapper(timer_path, proto):
    """Flat SymbiYosys wrapper of timer_<proto>: the top plus the block checkers."""
    top = f"timer_{proto}"
    with open(os.path.join(timer_path, "design", "rtl", "verilog", f"{top}.sv")) as fh:
        text = fh.read()
    body = []
    clk = rst = None
    for rel, mod, inst, params in (
            (BLOCK_CHECKERS[0], "timer_regfile", "u_regfile", ""),
            (BLOCK_CHECKERS[1], "timer_core", "u_core", " #(.DATA_W(DATA_W))")):
        chk = os.path.splitext(os.path.basename(rel))[0]
        conn = dict(_instance(text, mod, inst))
        cports = _checker_ports(os.path.join(timer_path, rel), chk)
        missing = [p for p in cports if p not in conn]
        if missing:
            raise RuntimeError(f"{proto}: {inst} has no connection for {missing}")
        pc = ",\n".join(f"    .{p:<16} ({conn[p]})" for p in cports)
        body.append(f"  {chk}{params} {inst}_fv (\n{pc}\n  );\n")
        clk, rst = conn["clk"], conn["rst_n"]
    body.append(f"  // Reset in the first step (smtbmc starts from any state)\n"
                f"  always @(posedge {clk}) begin\n"
                f"    if ($initstate) assume (!({rst}));\n  end\n")
    head = (f"// {top}_formal.sv - GENERATED by verification/tools/formal_timer.py from\n"
            f"// design/rtl/verilog/{top}.sv: the top, renamed, with the checkers\n"
            f"// timer_regfile_fv / timer_core_fv instantiated on its internal wires (Yosys has\n"
            f"// no bind). Do not edit: every run rewrites it.\n\n")
    text = re.sub(rf"\bmodule {top}\b", f"module {top}_formal", text, count=1)
    text = re.sub(rf"endmodule\s*:\s*{top}\b", f"endmodule : {top}_formal", text)
    i = text.rindex("endmodule")
    return (head + text[:i] + "\n  // ---- Formal checkers (generated) ----\n" +
            "\n".join(body) + text[i:])


def sby_rtl_files(timer_path, proto):
    """RTL and checker files of the SymbiYosys flow (SV), wrapper excluded."""
    common = os.path.join(os.environ.get("IP_COMMON_PATH",
                                         os.path.join(timer_path, "..", "..", "common")),
                          "design", "rtl", "verilog")
    files = []
    for f in SV_RTL:
        files.append(os.path.join(common, f[len("common:"):]) if f.startswith("common:")
                     else os.path.join(timer_path, f))
    files.append(os.path.join(common, f"claude_{proto}_if_err.sv"))
    return [os.path.normpath(f) for f in files] + [os.path.join(timer_path, f)
                                                   for f in BLOCK_CHECKERS]


def gen_sby(timer_path, proto, task, depth, sby_dir, wrapper):
    """SymbiYosys file of one protocol and task (bmc or cover)."""
    top = f"timer_{proto}_formal"
    files = sby_rtl_files(timer_path, proto) + [wrapper]
    lines = [f"# timer_{proto}_{task}.sby - GENERATED by verification/tools/formal_timer.py "
             "(rewritten on every run).",
             f"# {task.upper()} of {top}, depth {depth}.",
             "", "[options]", f"mode {'cover' if task == 'cover' else 'bmc'}",
             f"depth {depth}", "", "[engines]", "smtbmc boolector", "", "[script]"]
    lines += [f"read -formal {os.path.basename(f)}" for f in files]
    lines += [f"prep -top {top}", "", "[files]"] + files
    return "\n".join(lines) + "\n"


def run_sby_job(sby, sby_file, out_dir):
    """Run one .sby file. Returns (passed, summary lines)."""
    if os.path.isdir(out_dir):
        shutil.rmtree(out_dir)
    result = subprocess.run([sby, "-f", sby_file, "-d", out_dir], stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, text=True,
                            cwd=os.path.dirname(sby_file))
    lines = [line for line in result.stdout.splitlines()
             if "DONE" in line or "failed" in line or "Status:" in line
             or "unreached cover" in line or "ERROR" in line]
    passed = result.returncode == 0
    os.makedirs(out_dir, exist_ok=True)
    with open(os.path.join(out_dir, "results.log"), "w") as fh:   # per job (run_regression)
        fh.write(("PASS" if passed else "FAIL") + "\n")
        fh.writelines(line + "\n" for line in lines)
    return passed, lines


def do_clean(formal_dir):
    """Remove sby and VC Formal run directories."""
    print("Cleaning formal verification artifacts...")
    for sub in ("vcf", "sby"):
        d = os.path.join(formal_dir, "..", "work", sub)
        if os.path.isdir(d):
            shutil.rmtree(d)
            print(f"  removed {os.path.normpath(d)}")
    for proto in PROTOCOLS:
        for d in [
            os.path.join(formal_dir, f"timer_{proto}"),
            os.path.join(formal_dir, "work", f"timer_{proto}"),
        ]:
            if os.path.isdir(d):
                shutil.rmtree(d)
                print(f"  removed {d}")
    work = os.path.join(formal_dir, "work")
    if os.path.isdir(work):
        shutil.rmtree(work)
        print(f"  removed {work}")
    for results_log in [
        os.path.join(formal_dir, "results.log"),          # SymbiYosys
        os.path.join(formal_dir, "vcf", "results.log"),   # VC Formal
    ]:
        if os.path.isfile(results_log):
            os.remove(results_log)
            print(f"  removed {results_log}")
    print("Formal clean complete.")


def main():
    timer_path = os.environ.get("CLAUDE_TIMER_PATH")
    if not timer_path:
        print("ERROR: CLAUDE_TIMER_PATH is not set.")
        print("       Please run:  source timer/setup.sh")
        sys.exit(1)

    parser = argparse.ArgumentParser(
        description="Run formal verification checks on the timer IP block."
    )
    parser.add_argument(
        "--depth",
        type=int,
        default=20,
        help="BMC depth in clock cycles (default: %(default)s)",
    )
    parser.add_argument(
        "--clean",
        action="store_true",
        help="Remove sby and VC Formal run directories and exit",
    )
    parser.add_argument(
        "--tool",
        choices=["auto", "sby", "vcf"],
        default="auto",
        help="formal tool: vcf if on PATH, else sby (default: %(default)s)",
    )
    parser.add_argument("--proto", choices=PROTOCOLS + ["all"], default="all",
                        help="bus top-level (default: %(default)s)")
    parser.add_argument("--lang", choices=["sv", "vhdl", "all"], default="all",
                        help="RTL language (vcf only, default: %(default)s)")
    parser.add_argument("--max-time", default="30M",
                        help="VC Formal time budget per job (default: %(default)s)")
    parser.add_argument("--trace", action="store_true",
                        help="VC Formal: save an FSDB counterexample per failure")
    args = parser.parse_args()

    formal_dir = os.path.join(timer_path, "verification", "formal")
    results_log = os.path.join(formal_dir, "results.log")

    if args.clean:
        do_clean(formal_dir)
        sys.exit(0)

    tool = args.tool
    if tool == "auto":
        tool = "vcf" if shutil.which("vcf") else "sby"
    if tool == "vcf":
        sys.exit(run_vcf_flow(timer_path, args))

    sby = find_sby()
    if not sby:
        print("ERROR: sby not found. Install oss-cad-suite or add sby to PATH.")
        sys.exit(1)

    sby_dir = os.path.join(timer_path, "verification", "work", "sby")
    os.makedirs(sby_dir, exist_ok=True)
    protos = PROTOCOLS if args.proto == "all" else [args.proto]

    results = []
    for proto in protos:
        wrapper = os.path.join(sby_dir, f"timer_{proto}_formal.sv")
        with open(wrapper, "w") as fh:
            fh.write(gen_wrapper(timer_path, proto))
        for task in SBY_TASKS:
            name = f"timer_{proto}_{task}"
            sby_file = os.path.join(sby_dir, f"{name}.sby")
            with open(sby_file, "w") as fh:
                fh.write(gen_sby(timer_path, proto, task, args.depth, sby_dir, wrapper))
            print(f"[sby] Running {name} (depth {args.depth}) ...", flush=True)
            passed, lines = run_sby_job(sby, sby_file, os.path.join(sby_dir, name))
            print(f"[sby] {name}: {'PASS' if passed else 'FAIL'}")
            results.append((name, passed, lines))

    overall = "PASS" if results and all(r[1] for r in results) else "FAIL"
    n_pass = sum(1 for r in results if r[1])
    print()
    print("============================================")
    print("Formal Verification Results (SymbiYosys)")
    print("============================================")
    for name, passed, _ in results:
        print(f"  {name}: {'PASS' if passed else 'FAIL'}")
    print(f"PASS: {n_pass}  FAIL: {len(results) - n_pass}")
    print("============================================")

    with open(results_log, "w") as fh:
        fh.write(f"{overall}\n")
        fh.write(f"Generated: {datetime.now().isoformat(timespec='seconds')}\n")
        fh.write(f"Tool: SymbiYosys ({sby}), depth {args.depth}\n")
        for name, passed, lines in results:
            fh.write(f"  {name}: {'PASS' if passed else 'FAIL'}\n")
            fh.writelines(f"    {line}\n" for line in lines)
        fh.write(f"PASS: {n_pass}  FAIL: {len(results) - n_pass}\n")
    print(f"Results written to: {results_log}")
    sys.exit(0 if overall == "PASS" else 1)


if __name__ == "__main__":
    main()
