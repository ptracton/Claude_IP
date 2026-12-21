#!/usr/bin/env python3
"""formal_fifo.py - Formal runner of the FIFO register IP (fifo_sync_<proto>, Step 7).

Step rules: .agents/formal.md. Two flows, one set of FIFO checkers:

  verification/formal/fifo_core_fv.sv      checker of fifo_core     (ports only, immediate
  verification/formal/fifo_regfile_fv.sv   checker of fifo_regfile   assertions: both tools)

  sby  SymbiYosys (standard host, SV). Yosys has no concurrent SVA and ignores bind, so each
       protocol gets a flat wrapper, verification/formal/fifo_<proto>_formal.sv, generated
       here from the real top (fifo_sync_<proto>.sv copied, renamed, reset assumed in the
       first step, the two checkers instantiated with the connections and parameters of the
       top's own u_regfile / u_core instances), and two SymbiYosys files,
       fifo_<proto>_bmc.sby and fifo_<proto>_cover.sby, with one task per configuration.
       The wrappers and .sby files are rewritten on every run, so they follow the RTL; the
       bus inputs are free (the checkers hold for any regfile traffic).
       Results: verification/formal/results.log (one line per run, last line
       OVERALL: PASS / FAIL); run directories verification/work/formal/sby/.
  vcf  Synopsys VC Formal (csun.edu, SV and VHDL): verification/formal/vcf/ (see its README).

--tool auto (default) picks vcf when it is on PATH, else sby.

A BMC run passes only if its model holds the checkers' assertions (a dropped checker would
pass vacuously); a cover run must reach every cover.

Mutants (--mutants, sby): the RTL mutants of sim_fifo.py, each must make a BMC run fail
(first protocol, the configuration that exposes it).

Usage (source IP/system/fifo/setup.sh first):
  python3 formal_fifo.py                                # every protocol, task, configuration
  python3 formal_fifo.py --proto apb --task bmc --cfg both
  python3 formal_fifo.py --mutants --jobs 2
  python3 formal_fifo.py --tool vcf --rejudge           # earlier VC Formal runs, current waivers
  python3 formal_fifo.py --tool vcf --jobs 2 --resume   # parallel; keep passing up-to-date runs
  python3 formal_fifo.py --list
  python3 formal_fifo.py --clean
"""

import argparse
import datetime
import os
import re
import shutil
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor

FIFO = os.environ.get("CLAUDE_FIFO_PATH")
COMMON = os.environ.get("IP_COMMON_PATH")
if not FIFO or not COMMON:
    print("ERROR: CLAUDE_FIFO_PATH / IP_COMMON_PATH are not set.")
    print("       Please run:  source IP/system/fifo/setup.sh")
    sys.exit(1)

sys.path.insert(0, os.path.join(FIFO, "verification", "tools"))
import sim_fifo as sf           # noqa: E402  (tops, file lists, mutants)

FORMAL = os.path.join(sf.VER, "formal")
WORK = os.path.join(sf.WORK, "formal")
PROTOS = sf.PROTOS
TASKS = ["bmc", "cover"]
DEPTH = 20                       # BMC / cover depth (formal.md)

# Configurations: small DEPTH so the solver reaches full and the tracked entry (fifo_core_fv:
# DEPTH + RL + 1 < 16). Every BUS_SIDE, FWFT 0 / 1 on the native reader, flops and RAM,
# ECC, DMA, DEPTH 1, 64-bit (not APB). With a prefetch stage (bus pops, RAM or ECC) DEPTH is
# at least 2 + RL = 4 with ECC (claude_fifo_sync parameter rule). The sram macro (MEM_STYLE 2) is left to VC Formal.
CFGS = {
    "both":     {"DEPTH": 4, "HAS_DMA": 1},
    "d1":       {"DEPTH": 1},
    "push":     {"BUS_SIDE": 1, "FWFT": 1, "MEM_STYLE": 1, "ECC_EN": 1, "DEPTH": 4,
                 "HAS_DMA": 1},
    "push_std": {"BUS_SIDE": 1, "FWFT": 0, "ECC_EN": 1, "DEPTH": 3},
    "pop":      {"BUS_SIDE": 2, "MEM_STYLE": 1, "ECC_EN": 1, "DEPTH": 4, "HAS_DMA": 1},
    "w64":      {"DATA_W": 64, "ECC_EN": 1, "DEPTH": 4, "HAS_DMA": 1},
}
# Mutant set of sim_fifo.py -> configuration that exposes it
MUTANT_CFG = {"default": "both", "dma": "both", "d4_ram_ecc": "pop", "push_fwft_ecc": "push"}


def cfgs_of(proto):
    return [c for c, v in CFGS.items() if not (proto == "apb" and v.get("DATA_W") == 64)]


def params_of(cfg):
    p = dict(sf.DEF)
    p.update(CFGS[cfg])
    return p


# ---------------------------------------------------------------------------------------------
# Flat wrapper and .sby generation
# ---------------------------------------------------------------------------------------------
def _instance(text, mod, inst):
    """(parameter map text, [(port, expr)]) of `mod #( ... ) inst ( ... );` in text."""
    m = re.search(rf"\b{mod}\s*#\((.*?)\)\s*{inst}\s*\((.*?)\);", text, re.S)
    if not m:
        raise RuntimeError(f"instance {mod} {inst} not found")
    params = re.findall(r"\.(\w+)\s*\(([^()]*)\)", m.group(1))
    ports = re.findall(r"\.(\w+)\s*\(((?:[^()]|\([^()]*\))*)\)", m.group(2))
    return params, [(p, e.strip()) for p, e in ports]


def _ports_of(path, mod):
    with open(path) as fh:
        text = fh.read()
    m = re.search(rf"module {mod}\s*#\((.*?)\)\s*\((.*?)\);", text, re.S)
    return (re.findall(r"parameter\s+int\s+unsigned\s+(\w+)", m.group(1)),
            re.findall(r"input\s+logic\s*(?:\[[^\]]*\])?\s*(\w+)", m.group(2)))


def gen_wrapper(proto, top_src=None):
    """Flat SymbiYosys wrapper of fifo_sync_<proto>: the top plus both checkers."""
    top = f"fifo_sync_{proto}"
    src = top_src or os.path.join(sf.F_SV, f"{top}.sv")
    with open(src) as fh:
        text = fh.read()
    body = []
    for chk, mod, inst in (("fifo_regfile_fv", "fifo_regfile", "u_regfile"),
                           ("fifo_core_fv", "fifo_core", "u_core")):
        params, ports = _instance(text, mod, inst)
        cparams, cports = _ports_of(os.path.join(FORMAL, f"{chk}.sv"), chk)
        conn = dict(ports)
        missing = [p for p in cports if p not in conn]
        if missing:
            raise RuntimeError(f"{proto}: {inst} has no connection for {missing}")
        pm = ",\n".join(f"    .{p:<9} ({e})" for p, e in params if p in cparams)
        pc = ",\n".join(f"    .{p:<16} ({conn[p]})" for p in cports)
        body.append(f"  {chk} #(\n{pm}\n  ) {inst}_fv (\n{pc}\n  );\n")
        if mod == "fifo_regfile":
            clk, rst = conn["clk"], conn["rst_n"]
    body.append(f"  // Reset in the first step (smtbmc starts from any state)\n"
                f"  always @(posedge {clk}) begin\n"
                f"    if ($initstate) assume (!({rst}));\n  end\n")
    head = (f"// fifo_{proto}_formal.sv - GENERATED by verification/tools/formal_fifo.py from\n"
            f"// design/rtl/verilog/{top}.sv: the top, renamed, with the checkers\n"
            f"// fifo_regfile_fv / fifo_core_fv instantiated on its internal wires (Yosys has\n"
            f"// no bind). Do not edit: every run rewrites it.\n\n")
    text = re.sub(rf"\bmodule {top}\b", f"module {top}_formal", text, count=1)
    text = re.sub(rf"endmodule\s*:\s*{top}\b", f"endmodule : {top}_formal", text)
    i = text.rindex("endmodule")
    return head + text[:i] + "\n  // ---- Formal checkers (generated) ----\n" + "\n".join(body) + text[i:]


def rtl_files(proto, rtl_override=None):
    files = sf.rtl(proto)("sv", params_of("both"))
    files = [f for f in files if not f.endswith(f"fifo_sync_{proto}.sv")]
    if rtl_override:
        files = [rtl_override.get(f, f) for f in files]
    return files + [os.path.join(FORMAL, "fifo_regfile_fv.sv"),
                    os.path.join(FORMAL, "fifo_core_fv.sv")]


def gen_sby(proto, task, sby_dir, wrapper, rtl_override=None):
    """SymbiYosys file of one protocol and task, one [tasks] entry per configuration."""
    top = f"fifo_sync_{proto}_formal"
    files = rtl_files(proto, rtl_override) + [wrapper]
    rel = [os.path.relpath(f, sby_dir) for f in files]
    lines = [f"# fifo_{proto}_{task}.sby - GENERATED by verification/tools/formal_fifo.py "
             "(rewritten on every run).",
             f"# {task.upper()} of {top}, depth {DEPTH}, one task per configuration.",
             "", "[tasks]"] + cfgs_of(proto) + ["", "[options]",
             f"mode {'cover' if task == 'cover' else 'bmc'}", f"depth {DEPTH}", "",
             "[engines]", "smtbmc boolector", "", "[script]"]
    lines += [f"read -formal {os.path.basename(f)}" for f in files]
    for c in cfgs_of(proto):
        p = params_of(c)
        sets = " ".join(f"-set {k} {p[k]}" for k in sf.PARAMS)
        lines.append(f"{c}: chparam {sets} {top}")
    lines += [f"prep -top {top}", "", "[files]"] + rel
    return "\n".join(lines) + "\n"


def write_flow_files(protos):
    for proto in protos:
        w = os.path.join(FORMAL, f"fifo_{proto}_formal.sv")
        with open(w, "w") as fh:
            fh.write(gen_wrapper(proto))
        for task in TASKS:
            with open(os.path.join(FORMAL, f"fifo_{proto}_{task}.sby"), "w") as fh:
                fh.write(gen_sby(proto, task, FORMAL, w))


# ---------------------------------------------------------------------------------------------
# Running
# ---------------------------------------------------------------------------------------------
def find_sby():
    return shutil.which("sby")


def run_sby(sby_file, cfg, wdir):
    """Run one task; returns (ok, detail, seconds)."""
    if os.path.isdir(wdir):
        shutil.rmtree(wdir)
    os.makedirs(os.path.dirname(wdir), exist_ok=True)
    t0 = time.time()
    # [files] paths are relative to the .sby file: run from its directory
    p = subprocess.run(["sby", "-d", wdir, os.path.basename(sby_file), cfg],
                       cwd=os.path.dirname(sby_file), stdout=subprocess.PIPE,
                       stderr=subprocess.STDOUT, universal_newlines=True)
    dt = time.time() - t0
    out = p.stdout
    with open(wdir + ".log", "w") as fh:
        fh.write(out)
    fails = re.findall(r"failed assertion (\S+)", out)
    unreached = re.findall(r"Unreached cover statement at (\S+(?: \w+)?)", out)
    if "DONE (PASS" not in out:
        if fails:
            why = "assert " + fails[0]
        elif unreached:
            why = "unreached cover " + ", ".join(sorted(set(unreached)))
        else:
            why = next((l.strip() for l in out.splitlines() if "ERROR" in l), "no PASS")
        return False, why, dt
    return True, "", dt


def checker_asserts(wdir):
    """Assertion cells of each checker in the elaborated model (vacuous-pass guard)."""
    il = os.path.join(wdir, "model", "design_prep.il")
    if not os.path.isfile(il):
        return {}
    with open(il) as fh:
        lines = fh.read().splitlines()
    n = {}
    for i, line in enumerate(lines):
        if line.strip().startswith("cell $assert "):
            src = " ".join(lines[max(0, i - 8):i])
            for chk in ("fifo_core_fv.sv", "fifo_regfile_fv.sv"):
                if chk in src:
                    n[chk] = n.get(chk, 0) + 1
    return n


def flow(protos, tasks, cfgs, jobs):
    write_flow_files(protos)
    todo = [(p, t, c) for p in protos for t in tasks for c in cfgs_of(p)
            if not cfgs or c in cfgs]

    def one(item):
        proto, task, cfg = item
        name = f"fifo_{proto}_{task}_{cfg}"
        wdir = os.path.join(WORK, "sby", name)
        ok, why, dt = run_sby(os.path.join(FORMAL, f"fifo_{proto}_{task}.sby"), cfg, wdir)
        if ok and task == "bmc":
            n = checker_asserts(wdir)
            if not (n.get("fifo_core_fv.sv") and n.get("fifo_regfile_fv.sv")):
                ok, why = False, f"a checker has no assertion in the model ({n})"
        line = f"{'PASS' if ok else 'FAIL'}: {name}  ({dt:.0f} s{', ' + why if why else ''})"
        print("  " + line, flush=True)
        return ok, line

    with ThreadPoolExecutor(max_workers=max(1, jobs)) as ex:
        return list(ex.map(one, todo))


def mutant_flow(jobs):
    proto = PROTOS[0]
    todo = [m for m in sf.MUTANTS if m[0] not in ("clr_in_test_mode",)] + \
           [m for m in sf.MUTANTS if m[0] == "clr_in_test_mode"]

    def one(m):
        name, src, old, new, st = m
        cfg = MUTANT_CFG[st]
        d = os.path.join(WORK, "mutants", name)
        if os.path.isdir(d):
            shutil.rmtree(d)
        os.makedirs(d)
        with open(src) as fh:
            text = fh.read()
        if text.count(old) != 1:
            return False, f"FAIL: mutant {name}  (original text not found exactly once)"
        msrc = os.path.join(d, os.path.basename(src))
        with open(msrc, "w") as fh:
            fh.write(text.replace(old, new))
        w = os.path.join(d, f"fifo_{proto}_formal.sv")
        with open(w, "w") as fh:
            fh.write(gen_wrapper(proto))
        sby_file = os.path.join(d, f"fifo_{proto}_bmc.sby")
        with open(sby_file, "w") as fh:
            fh.write(gen_sby(proto, "bmc", d, w, {src: msrc}))
        ok, why, dt = run_sby(sby_file, cfg, os.path.join(d, "run"))
        killed = (not ok) and why.startswith("assert ")   # an assertion failed (not an error)
        line = (f"{'PASS' if killed else 'FAIL'}: mutant {name}  ({cfg}, {dt:.0f} s, "
                f"{'killed by ' + why if killed else 'survived: ' + (why or 'BMC passed')})")
        print("  " + line, flush=True)
        return killed, line

    with ThreadPoolExecutor(max_workers=max(1, jobs)) as ex:
        return list(ex.map(one, todo))


def write_results(path, results, header):
    ok = all(r for r, _ in results) and results
    with open(path, "w") as fh:
        fh.write(header + "\n")
        for _, line in results:
            fh.write(line + "\n")
        fh.write(f"OVERALL: {'PASS' if ok else 'FAIL'}\n")
    return ok


def do_clean():
    for d in (WORK, os.path.join(sf.WORK, "vcf")):
        if os.path.isdir(d):
            shutil.rmtree(d)
            print(f"  removed {d}")
    for f in ("results.log", "mutants.log", os.path.join("vcf", "results.log")):
        p = os.path.join(FORMAL, f)
        if os.path.isfile(p):
            os.remove(p)
            print(f"  removed {p}")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0],
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--tool", choices=["auto", "sby", "vcf"], default="auto")
    ap.add_argument("--proto", choices=PROTOS + ["all"], default="all")
    ap.add_argument("--task", choices=TASKS + ["all"], default="all")
    ap.add_argument("--cfg", default=None, help="comma-separated configurations (--list)")
    ap.add_argument("--lang", choices=["sv", "vhdl", "all"], default="all", help="vcf only")
    ap.add_argument("--max-time", default="30M", help="vcf only: time limit per job")
    ap.add_argument("--trace", action="store_true", help="vcf only: FSDB per failure")
    ap.add_argument("--rejudge", action="store_true",
                    help="vcf only: judge the earlier runs again with the current waivers")
    ap.add_argument("--resume", action="store_true",
                    help="vcf only: keep earlier passing runs newer than their sources")
    ap.add_argument("--mutants", action="store_true", help="RTL mutants (sby BMC)")
    ap.add_argument("--jobs", type=int, default=1)
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--clean", action="store_true")
    args = ap.parse_args()

    if args.clean:
        do_clean()
        return 0
    if args.list:
        for c, v in CFGS.items():
            print(f"  {c:<9} {v}")
        return 0
    tool = args.tool
    if tool == "auto":
        tool = "vcf" if shutil.which("vcf") else "sby"
    if tool == "vcf":
        import formal_fifo_vcf as fv  # noqa: E402  (VC Formal flow)
        return fv.main(args)
    if not find_sby():
        print("ERROR: sby (SymbiYosys) not found on PATH (OSS CAD Suite, setup.sh).")
        return 1
    stamp = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
    yosys = subprocess.run(["yosys", "-V"], stdout=subprocess.PIPE,
                           universal_newlines=True).stdout.strip()
    protos = PROTOS if args.proto == "all" else [args.proto]
    if args.mutants:
        print("=== formal mutants (sby BMC) ===")
        results = mutant_flow(args.jobs)
        path = os.path.join(FORMAL, "mutants.log")
        cmd = "formal_fifo.py --mutants"
    else:
        tasks = TASKS if args.task == "all" else [args.task]
        cfgs = args.cfg.split(",") if args.cfg else None
        print(f"=== formal (sby, {yosys}) ===")
        results = flow(protos, tasks, cfgs, args.jobs)
        path = os.path.join(FORMAL, "results.log")
        cmd = " ".join(["formal_fifo.py"] + sys.argv[1:])
    ok = write_results(path, results, f"# {cmd}  ({stamp}, {yosys}, depth {DEPTH})")
    n = sum(1 for r, _ in results if r)
    print(f"\n{n}/{len(results)} PASS -> {'PASS' if ok else 'FAIL'} ({path})")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
