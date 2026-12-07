#!/usr/bin/env python3
"""uvm_common.py — UVM runs of the shared IP/common components (Vivado xsim or VCS).

Components (one entry in COMPONENTS each; new IP/common components join here):

  skid_buffer  claude_skid_buffer      stream/uvm/ (skid_buffer_uvm_pkg, tb_skid_buffer_uvm)
               every parameter set of verify_stream.py, DUT SV and VHDL
  mst_if       claude_<proto>_mst_if   mst_if/uvm/ (mst_if_uvm_pkg, tb_mst_if_uvm_<proto>)
               every protocol and width of verify_mst_if.py (+ AHB HAS_HWSTRB 0), DUT SV
               and VHDL; slave adapter and claude_mem_model are the signed-off SV ones
  mem_if       claude_<proto>_mem_if   mem_if/uvm/ (mem_if_uvm_pkg, tb_mem_if_uvm_<proto>)
               shared bus master agent (claude_uvm_bus_pkg: AHB bursts / BUSY, AXI in
               flight, ...) -> DUT (SV or VHDL) -> claude_mem_model; APB / WB 8-32, AHB
               8-64, AXI4-Lite 32 / 64

Shared agents: IP/common/verification/tasks/uvm/ (claude_uvm_stream_pkg, claude_uvm_mem_pkg,
claude_uvm_bus_pkg, claude_uvm_*_if). One build per configuration (component, parameter set, DUT language),
then one run per test. PASS = the test printed "TEST PASSED" (it counts UVM_ERROR and
UVM_FATAL itself, uvm.md) and no "TEST FAILED".

  --sim xsim   standard hosts: xvlog -L uvm / xvhdl, xelab --O0 -generic_top, xsim -R
               (--O0: the default optimizer mis-evaluates case functions, reference memory)
  --sim vcs    csun.edu: vhdlan (VHDL DUT), vcs -ntb_opts uvm-1.2 -pvalue+..., simv
  --sim auto   xsim when xvlog is in PATH, else vcs
  --mutants    the MUTANTS list only: broken copies of the SV RTL (built in the work
               directory), each must make at least one test fail (uvm.md)

Work files: stream/work/uvm/, mst_if/work/uvm/ (git-ignored, removed by --clean of the
component runners).

Also run from verify_stream.py --uvm and verify_mst_if.py --uvm (results in their
results.log). Standalone: results in IP/common/verification/uvm_results.log.

Requires IP_COMMON_PATH (source any IP's setup.sh).

Examples:
  python3 uvm_common.py                                  # everything, xsim
  python3 uvm_common.py --comp mst_if --proto ahb --lang vhdl --test mst_random_test
  python3 uvm_common.py --comp skid_buffer --set reg0 --sim vcs
"""

import argparse
import datetime
import os
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

TIMEOUT_S = 1200
COMP_DIR = {"skid_buffer": "stream", "mst_if": "mst_if", "mem_if": "mem_if"}  # <dir>/work/uvm/


def guard_env() -> str:
    common = os.environ.get("IP_COMMON_PATH")
    if not common:
        print("ERROR: IP_COMMON_PATH is not set.")
        print("       Please run:  source <IP>/setup.sh  (any Claude IP)")
        sys.exit(1)
    return common


def rtl(common, name, lang):
    d = "verilog" if lang == "sv" else "vhdl"
    return os.path.join(common, "design", "rtl", d, f"{name}.{'sv' if lang == 'sv' else 'vhd'}")


def shared_uvm(common, pkgs):
    u = os.path.join(common, "verification", "tasks", "uvm")
    return [os.path.join(u, f) for f in
            ["claude_uvm_ctl_if.sv", "claude_uvm_stream_if.sv", "claude_uvm_mem_if.sv",
             "claude_uvm_bus_if.sv"]
            + pkgs]


# ---------------------------------------------------------------------------
# Components
# ---------------------------------------------------------------------------

SKID_TESTS = ["skid_random_test", "skid_full_rate_test", "skid_backpressure_test",
              "skid_ready_toggle_test", "skid_reset_test"]
SKID_SETS = {          # as verify_stream.py COMPONENTS["skid_buffer"]["sets"]
    "default": {},
    "dw1_uw0": {"DW": 1, "UW": 0},
    "keep":    {"DW": 32, "IW": 4, "HAS_KEEP": 1},
    "dw128":   {"DW": 128},
    "reg0":    {"REG": 0},
}

MST_TESTS = ["mst_rw_test", "mst_random_test", "mst_error_test", "mst_stall_test",
             "mst_b2b_test"]
MST_PROTOS = ["apb", "ahb", "axi4l", "wb"]
MST_WIDTHS = {"apb": [32, 16, 8], "ahb": [32, 16, 8], "axi4l": [32, 64], "wb": [32, 16, 8]}
MST_EXTRA = {"ahb": [("w32_nohwstrb", {"DATA_W": 32, "HAS_HWSTRB": 0})]}


def skid_configs(sets=None):
    out = []
    for name, p in SKID_SETS.items():
        if sets and name not in sets:
            continue
        out.append(dict(comp="skid_buffer", name=name, params=p, top="tb_skid_buffer_uvm",
                        tests=SKID_TESTS, dut=["claude_skid_buffer"],
                        pkgs=["claude_uvm_stream_pkg.sv"],
                        bench=[("stream", "uvm", "skid_buffer_uvm_pkg.sv"),
                               ("stream", "uvm", "tb_skid_buffer_uvm.sv")]))
    return out


def mst_configs(protos=None, widths=None):
    out = []
    for proto in MST_PROTOS:
        if protos and proto not in protos:
            continue
        runs = [(f"w{w}", {"DATA_W": w}) for w in MST_WIDTHS[proto]
                if not widths or w in widths]
        runs += [r for r in MST_EXTRA.get(proto, []) if not widths or r[1]["DATA_W"] in widths]
        for name, p in runs:
            out.append(dict(comp="mst_if", name=f"{proto}/{name}", params=p,
                            top=f"tb_mst_if_uvm_{proto}", tests=MST_TESTS,
                            dut=[f"claude_{proto}_mst_if"],
                            sv_fixed=[("design", f"claude_{proto}_mem_if"),
                                      ("models", "claude_mem_model")],
                            pkgs=["claude_uvm_mem_pkg.sv"],
                            bench=[("mst_if", "uvm", "mst_if_uvm_pkg.sv"),
                                   ("mst_if", "uvm", f"tb_mst_if_uvm_{proto}.sv")]))
    return out


MEM_TESTS = ["memif_rw_test", "memif_random_test", "memif_error_test", "memif_stall_test",
             "memif_b2b_test"]
MEM_WIDTHS = {"apb": [32, 16, 8], "ahb": [32, 16, 8, 64], "axi4l": [32, 64], "wb": [32, 16, 8]}


def mem_configs(protos=None, widths=None):
    out = []
    for proto in MST_PROTOS:
        if protos and proto not in protos:
            continue
        for w in MEM_WIDTHS[proto]:
            if widths and w not in widths:
                continue
            out.append(dict(comp="mem_if", name=f"{proto}/w{w}", params={"DATA_W": w},
                            top=f"tb_mem_if_uvm_{proto}", tests=MEM_TESTS,
                            dut=[f"claude_{proto}_mem_if"],
                            sv_fixed=[("models", "claude_mem_model")],
                            pkgs=["claude_uvm_bus_pkg.sv"],
                            bench=[("mem_if", "uvm", "mem_if_uvm_pkg.sv"),
                                   ("mem_if", "uvm", f"tb_mem_if_uvm_{proto}.sv")]))
    return out


def sources(common, cfg, lang):
    """(vhdl_files, sv_files) in compile order for one configuration (cfg["dut_file"]:
    a replacement SV DUT, the mutant runs)."""
    ver = os.path.join(common, "verification")
    vhdl = [rtl(common, d, "vhdl") for d in cfg["dut"]] if lang == "vhdl" else []
    sv = ([cfg["dut_file"]] if cfg.get("dut_file") else
          [rtl(common, d, "sv") for d in cfg["dut"]]) if lang == "sv" else []
    for kind, name in cfg.get("sv_fixed", []):
        sv.append(rtl(common, name, "sv") if kind == "design"
                  else os.path.join(ver, "models", f"{name}.sv"))
    sv += shared_uvm(common, cfg["pkgs"])
    sv += [os.path.join(ver, *parts) for parts in cfg["bench"]]
    return vhdl, sv


# ---------------------------------------------------------------------------
# Tools
# ---------------------------------------------------------------------------

def run(cmd, cwd, log, timeout=TIMEOUT_S):
    try:
        p = subprocess.run(cmd, cwd=cwd, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, universal_newlines=True, timeout=timeout)
        out, rc = p.stdout, p.returncode
    except FileNotFoundError:
        out, rc = f"ERROR: {cmd[0]} not found in PATH\n", 127
    except subprocess.TimeoutExpired:
        out, rc = f"ERROR: {cmd[0]} timed out after {timeout}s\n", 124
    with open(log, "a", errors="replace") as fh:
        fh.write("$ " + " ".join(cmd) + "\n" + out + "\n")
    return rc, out


def judge(text):
    if "TEST FAILED" in text:
        line = next((l for l in text.splitlines() if "UVM_ERROR" in l and "@" in l), "")
        return False, (line.strip()[:200] or "TEST FAILED")
    if "TEST PASSED" in text:
        return True, ""
    line = next((l for l in text.splitlines() if "ERROR" in l or "FATAL" in l), "")
    return False, (line.strip()[:200] or "no TEST PASSED line")


def build_xsim(common, cfg, lang, wdir, log):
    vhdl, sv = sources(common, cfg, lang)
    if vhdl:
        rc, _ = run(["xvhdl", "-2008"] + vhdl, wdir, log)
        if rc != 0:
            return "xvhdl failed"
    rc, _ = run(["xvlog", "--sv", "-L", "uvm"] + sv, wdir, log)
    if rc != 0:
        return "xvlog failed"
    gp = []
    for k, v in cfg["params"].items():
        gp += ["-generic_top", f"{k}={v}"]
    rc, _ = run(["xelab", "--O0", "-debug", "off", "-L", "uvm", "-timescale", "1ns/1ps"] + gp
                + [cfg["top"], "-s", "snap"], wdir, log)
    return None if rc == 0 else "xelab failed"


def run_xsim(wdir, test, log):
    rc, out = run(["xsim", "snap", "-R", "-testplusarg", f"UVM_TESTNAME={test}"], wdir, log)
    return judge(out)


def build_vcs(common, cfg, lang, wdir, log):
    vhdl, sv = sources(common, cfg, lang)
    with open(os.path.join(wdir, "synopsys_sim.setup"), "w") as fh:
        fh.write("WORK > DEFAULT\nDEFAULT : ./work_lib\n")
    os.makedirs(os.path.join(wdir, "work_lib"), exist_ok=True)
    # The UVM library first, on its own (as uvm_sram.py): vlogan analyzes files
    # in order, and uvm_pkg must exist before the agent packages import it.
    rc, _ = run(["vlogan", "-full64", "-sverilog", "-ntb_opts", "uvm-1.2"], wdir, log)
    if rc != 0:
        return "vlogan (uvm-1.2 library) failed"
    if vhdl:
        rc, _ = run(["vhdlan", "-full64", "-vhdl08"] + vhdl, wdir, log)
        if rc != 0:
            return "vhdlan failed"
    rc, _ = run(["vlogan", "-full64", "-sverilog", "-ntb_opts", "uvm-1.2",
                 "-timescale=1ns/1ps"] + sv, wdir, log)
    if rc != 0:
        return "vlogan failed"
    pv = [f"-pvalue+{cfg['top']}.{k}={v}" for k, v in cfg["params"].items()]
    rc, _ = run(["vcs", "-full64", "-ntb_opts", "uvm-1.2", "-timescale=1ns/1ps"] + pv
                + [cfg["top"], "-o", "simv"], wdir, log)
    return None if rc == 0 else "vcs elaboration failed"


def run_vcs(wdir, test, log):
    rc, out = run([os.path.join(wdir, "simv"), f"+UVM_TESTNAME={test}"], wdir, log)
    return judge(out)


SIMS = {"xsim": ("xvlog", build_xsim, run_xsim), "vcs": ("vcs", build_vcs, run_vcs)}


def uvm_flow(common, configs, langs, sim, tests=None, jobs=4):
    """Build and run every configuration x DUT language; returns [(ok, line)]."""
    tool, build, runner = SIMS[sim]
    if not shutil.which(tool):
        line = f"SKIPPED: uvm {sim}  ({tool} not in PATH)"
        print("  " + line, flush=True)
        return [(None, line)]
    items = [(c, l) for c in configs for l in langs]

    def one(item):
        cfg, lang = item
        tag = f"uvm {sim}/{cfg['comp']}/{cfg['name']}/{lang}"
        wdir = os.path.join(common, "verification", COMP_DIR[cfg["comp"]], "work", "uvm", sim,
                            cfg["name"].replace("/", "_"), lang)
        if os.path.isdir(wdir):
            shutil.rmtree(wdir)
        os.makedirs(wdir)
        log = os.path.join(wdir, "build.log")
        why = build(common, cfg, lang, wdir, log)
        lines = []
        for t in (tests or cfg["tests"]):
            if t not in cfg["tests"]:
                continue
            if why:
                ok, w = False, why
            else:
                ok, w = runner(wdir, t, os.path.join(wdir, f"{t}.log"))
            line = f"{'PASS' if ok else 'FAIL'}: {tag}/{t}" + ("" if ok else f"  ({w})")
            print("  " + line, flush=True)
            lines.append((ok, line))
        return lines

    with ThreadPoolExecutor(max_workers=max(1, jobs)) as ex:
        return [r for rs in ex.map(one, items) for r in rs]


# ---------------------------------------------------------------------------
# Mutants: broken copies of the SV RTL; each must make at least one UVM test fail
# (uvm.md: prove the tests can fail). (component, configuration, name, original, mutant)
# ---------------------------------------------------------------------------

MUTANTS = [
    ("skid_buffer", "default", "ready_decode",
     "assign s_data_tready = ready_q;",
     "assign s_data_tready = (state_q != ST_TWO) | m_data_tready;"),
    ("skid_buffer", "default", "skid_not_first",
     "main_q <= main_from_skid ? skid_q : s_beat;", "main_q <= s_beat;"),
    ("skid_buffer", "keep", "tlast_wrong_entry",
     "assign m_beat        = main_q;",
     "assign m_beat        = {main_q[BeatW-1:DW+1], skid_q[DW], main_q[DW-1:0]};"),
    ("mst_if", "apb/w32", "apb_pslverr_dropped",
     "        mem_err_o   <= PSLVERR;", "        mem_err_o   <= 1'b0;"),
    ("mst_if", "apb/w32", "apb_paddr_bit5",
     "      PADDR  <= mem_addr_i;", "      PADDR  <= mem_addr_i ^ 32'h20;"),
    ("mst_if", "ahb/w32_nohwstrb", "ahb_rule8_removed",
     "  assign illegal = (HAS_HWSTRB == 0) && mem_we_i && !aligned;",
     "  assign illegal = 1'b0;"),
    ("mst_if", "axi4l/w32", "axi4l_err_from_rresp0",
     "        mem_err_o   <= RRESP[1];", "        mem_err_o   <= RRESP[0];"),
    ("mst_if", "wb/w32", "wb_err_dropped",
     "        mem_err_o   <= ERR_I;", "        mem_err_o   <= 1'b0;"),
    ("mem_if", "apb/w32", "memif_apb_pslverr_dropped",
     "  assign PSLVERR = mem_rvalid_i & pending_q & mem_err_i;", "  assign PSLVERR = 1'b0;"),
    ("mem_if", "ahb/w32", "memif_ahb_hwstrb_ignored",
     "  assign mem_be_o    = dp_write_q ? (dp_mask_q & HWSTRB) : dp_mask_q;",
     "  assign mem_be_o    = dp_mask_q;"),
    ("mem_if", "ahb/w32", "memif_ahb_addr_bit6",
     "  assign mem_addr_o  = dp_addr_q;", "  assign mem_addr_o  = dp_addr_q ^ 32'h40;"),
    ("mem_if", "axi4l/w32", "memif_axi4l_wstrb_ignored",
     "  assign mem_be_o    = cur_write ? w_strb_q : {(DATA_W/8){1'b1}};",
     "  assign mem_be_o    = {(DATA_W/8){1'b1}};"),
    ("mem_if", "wb/w32", "memif_wb_err_dropped",
     "  assign ERR_O = mem_rvalid_i & pending_q &  mem_err_i;", "  assign ERR_O = 1'b0;"),
]


def mutant_flow(common, comps, sim, jobs=4):
    tool, build, runner = SIMS[sim]
    if not shutil.which(tool):
        return [(None, f"SKIPPED: uvm-mutant {sim}  ({tool} not in PATH)")]
    all_cfgs = {(c["comp"], c["name"]): c
                for c in skid_configs() + mst_configs() + mem_configs()}
    items = [m for m in MUTANTS if m[0] in comps]

    def one(m):
        comp, cname, name, orig, repl = m
        cfg = dict(all_cfgs[(comp, cname)])
        tag = f"uvm-mutant {sim}/{comp}/{name}"
        wdir = os.path.join(common, "verification", COMP_DIR[comp], "work", "uvm", sim,
                            "mutants", name)
        if os.path.isdir(wdir):
            shutil.rmtree(wdir)
        os.makedirs(wdir)
        src = rtl(common, cfg["dut"][0], "sv")
        with open(src) as fh:
            text = fh.read()
        if text.count(orig) != 1:
            return False, f"FAIL: {tag}  (mutation point not found once in {os.path.basename(src)})"
        cfg["dut_file"] = os.path.join(wdir, os.path.basename(src))
        with open(cfg["dut_file"], "w") as fh:
            fh.write(text.replace(orig, repl))
        log = os.path.join(wdir, "build.log")
        why = build(common, cfg, "sv", wdir, log)
        if why:
            return False, f"FAIL: {tag}  (mutant did not build: {why})"
        killers = [t for t in cfg["tests"]
                   if not runner(wdir, t, os.path.join(wdir, f"{t}.log"))[0]]
        ok = bool(killers)
        line = (f"PASS: {tag}  (killed by {', '.join(killers)})" if ok
                else f"FAIL: {tag}  (survived every test)")
        print("  " + line, flush=True)
        return ok, line

    with ThreadPoolExecutor(max_workers=max(1, jobs)) as ex:
        return list(ex.map(one, items))


def main() -> int:
    common = guard_env()
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--comp", choices=["skid_buffer", "mst_if", "mem_if", "all"], default="all")
    ap.add_argument("--sim", choices=["auto", "xsim", "vcs"], default="auto")
    ap.add_argument("--lang", choices=["sv", "vhdl", "all"], default="all", help="DUT language")
    ap.add_argument("--set", default=None, help="skid_buffer: comma-separated parameter sets")
    ap.add_argument("--proto", choices=MST_PROTOS + ["all"], default="all")
    ap.add_argument("--width", default=None, help="mst_if: comma-separated DATA_W values")
    ap.add_argument("--test", default=None, help="comma-separated test names (default: all)")
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--mutants", action="store_true",
                    help="only the mutant runs (MUTANTS): each must fail a test")
    args = ap.parse_args()
    sim = args.sim
    if sim == "auto":
        sim = "xsim" if shutil.which("xvlog") else "vcs"
    langs = ["sv", "vhdl"] if args.lang == "all" else [args.lang]
    cfgs = []
    if args.comp in ("skid_buffer", "all"):
        cfgs += skid_configs(args.set.split(",") if args.set else None)
    if args.comp in ("mst_if", "all"):
        cfgs += mst_configs(None if args.proto == "all" else [args.proto],
                            [int(w) for w in args.width.split(",")] if args.width else None)
    if args.comp in ("mem_if", "all"):
        cfgs += mem_configs(None if args.proto == "all" else [args.proto],
                            [int(w) for w in args.width.split(",")] if args.width else None)
    comps = ["skid_buffer", "mst_if", "mem_if"] if args.comp == "all" else [args.comp]
    if args.mutants:
        results = mutant_flow(common, comps, sim, args.jobs)
    else:
        results = uvm_flow(common, cfgs, langs, sim,
                           args.test.split(",") if args.test else None, args.jobs)
    ran = [r for r in results if r[0] is not None]
    n_pass = sum(1 for ok, _ in ran if ok)
    path = os.path.join(common, "verification", "uvm_results.log")
    stamp = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
    with open(path, "w") as fh:
        fh.write(f"# uvm_common.py {' '.join(sys.argv[1:])}  ({stamp})\n")
        for _, line in results:
            fh.write(line + "\n")
        fh.write(f"# {n_pass}/{len(ran)} PASS ({len(results) - len(ran)} skipped)\n")
    print(f"\n{n_pass}/{len(ran)} PASS, {len(results) - len(ran)} skipped  (summary in {path})")
    return 0 if ran and n_pass == len(ran) else 1


if __name__ == "__main__":
    sys.exit(main())
