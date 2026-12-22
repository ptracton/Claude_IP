#!/usr/bin/env python3
"""verify_mst_if.py — Verify the shared claude_<proto>_mst_if master adapters.

The adapters live in IP/common/design/rtl/{verilog,vhdl}/claude_<proto>_mst_if.*
(spec: .agents/IP_SPEC_mem_bus_initiator.md). Each loopback testbench
IP/common/verification/mst_if/tb/tb_claude_<proto>_mst_if.sv connects

  initiator BFM -> claude_<proto>_mst_if (DUT) -> bus -> claude_<proto>_mem_if
  -> claude_mem_model

and checks both sides of the DUT. The DUT and the slave adapter can each be the SV
or the VHDL version ("pairs": sv-sv, sv-vhdl, vhdl-sv, vhdl-vhdl, master first).

  --sim icarus    sv-sv only (Icarus has no VHDL)
  --sim verilator sv-sv only (Verilator --binary --timing; no VHDL)
  --sim ghdl      vhdl-vhdl only, with the pure-VHDL benches tb_claude_<proto>_mst_if.vhd
  --sim xsim      every pair (mixed-language), Vivado xsim
  --sim modelsim  every pair (mixed-language), ModelSim (Intel FPGA edition)
  --sim vcs       every pair (csun.edu)
  --sim xcelium   every pair (csun.edu)
  --sim vcs_vhdl  vhdl-vhdl only, the pure-VHDL benches (as GHDL) on VCS-MX (csun.edu has
                  no GHDL)
  --sim local     icarus + verilator + ghdl + xsim + modelsim (standard hosts)
  --sim all       every simulator found in PATH
  --width W,...   DATA_W values (default 32,16,8)
  --lint          Verilator -Wall on the SV adapter and GHDL analysis + synthesis
                  check of the VHDL adapter (standard hosts), Yosys synthesis of
                  the SV adapter and of the VHDL adapter (GHDL plugin). On csun.edu:
                  SpyGlass lint/lint_rtl on the SV adapters (lint/spyglass/*.prj; VHDL
                  is SKIPPED there, see .agents/reference_spyglass_lint.md). Also
                  checks that out-of-range parameters stop elaboration in both
                  languages (Verilator + GHDL, or VCS where those are missing).

  --dc            Design Compiler (csun.edu): every adapter, SV and VHDL, at its RTL
                  default parameters, on SAED90 / SAED32 / SAED14 / SKY130 (--pdk),
                  100 MHz. PASS = netlist written, timing met, no design-rule
                  violators (max transition / capacitance / fanout), no latches, no
                  combinational path from an input to an output (all outputs
                  registered, spec "Timing"), and a clean pre-scan dft_drc (0 violations,
                  every flop a valid scan cell; no scan inserted, synthesis.md "DFT").
  --sta           PrimeTime STA (csun.edu) of those netlists: SAED90/32/14 at their
                  single corner, SKY130 at ss / tt / ff. PASS = setup and hold met,
                  no constraint violators, no check_timing warning.
  --gls           gate-level simulation (csun.edu, VCS): the loopback bench with
                  each Design Compiler netlist (from SV and from VHDL RTL; --dc first)
                  as the DUT, with DC's SDF and the PDK's cell models
                  (+notimingcheck: timing is PrimeTime's job). --no-sdf runs the same
                  netlists at zero delay (function only).
  --sys           system test (spec verification plan): two master adapters through
                  the signed-off bus_matrix_<proto> (default configuration) to four slave
                  adapters and claude_mem_model, IP/common/verification/mst_if/sys/. Every
                  protocol in four language combinations (adapters SV / VHDL x bus_matrix
                  SV / VHDL) on xsim, ModelSim, VCS and Xcelium; Icarus and Verilator run SV
                  adapters + SV bus_matrix only. Uses the --sim selection (--sim local:
                  Icarus, Verilator, xsim, ModelSim); without --sim, every one of these
                  simulators in PATH.
  --coverage      with --sim vcs (or all): VCS code coverage (line, condition, toggle,
                  FSM, branch) of the DUT in every VCS run, urg reports in work/coverage/.
                  Gate: each adapter (protocol x DUT language), all of its runs merged
                  (urg -flex_merge modules), scores >= 90. per_run.txt lists every run
                  (not gated: one parameter set alone cannot reach every item).
  --uvm           UVM tests (uvm_common.py, mst_if/uvm/): the shared mem_* initiator agent
                  (tasks/uvm/) in front of each adapter, SV and VHDL DUT, every protocol
                  and width (+ AHB HAS_HWSTRB 0), five tests each, against the reference
                  memory, plus the UVM mutants (each must fail a test); xsim on the
                  standard hosts, VCS on csun.edu (--sim picks)
  --fpga          out-of-context synthesis of every adapter, SV and VHDL, in Vivado
                  (xc7z010, Zybo-Z7) and Quartus (5CSEMA4U23C6, DE0-Nano-SoC), when
                  vivado / quartus_map are in PATH

  --formal        VC Formal (csun.edu): bus checker in the master-checked role +
                  memory-bus checker in the target-checked role + end-to-end
                  transfer checker, bound into each adapter (SV and VHDL) for
                  each configuration in FORMAL_CONFIGS
                  (IP/common/verification/mst_if/formal/). --jobs N runs N proofs
                  at once (default 3), --max-time sets the budget per proof.

Requires IP_COMMON_PATH (source any IP's setup.sh). Results: one line per run on
the console and in IP/common/verification/mst_if/results.log. Work files go to
IP/common/verification/mst_if/work/ (removed by --clean).

Examples:
  python3 verify_mst_if.py --sim local --lint
  python3 verify_mst_if.py --sim xsim --pair vhdl-sv --width 32
  python3 verify_mst_if.py --sim vcs --proto apb
  python3 verify_mst_if.py --sim vcs --coverage
  python3 verify_mst_if.py --formal --proto ahb --lang vhdl --traces
"""

import argparse
import datetime
import os
import re
import shutil
import subprocess
import sys

# Protocols whose master adapter exists (the others are added as they are built).
PROTOS = ["apb", "ahb", "axi4l", "wb"]
PAIRS = ["sv-sv", "sv-vhdl", "vhdl-sv", "vhdl-vhdl"]
WIDTHS = [32, 16, 8]
# Default widths per protocol (AXI4-Lite allows only 32 and 64).
# Wishbone port sizes are 8, 16, 32 and 64.
WIDTHS_BY_PROTO = {"axi4l": [32, 64], "wb": [32, 16, 8, 64]}
# Extra testbench parameter sets per protocol (each runs at every width).
VARIANTS = {
    "apb": [{}],
    "ahb": [{"HAS_HWSTRB": 1, "HAS_HNONSEC": 1}, {"HAS_HWSTRB": 0, "HAS_HNONSEC": 0}],
    "axi4l": [{}],
    "wb": [{"MAX_RETRY": 4}, {"MAX_RETRY": 0}],
}
# Protocols Icarus cannot simulate (none since the 2026-11-27 slave-adapter fix).
ICARUS_NO = {}
SIM_TIMEOUT_S = 900
LANGS = ["sv", "vhdl"]
# Formal: configurations proven per protocol (each in SV and VHDL). Keys left
# out take FORMAL_DEFAULTS. Widths beyond these are covered by simulation.
FORMAL_DEFAULTS = {"DATA_W": 32, "ADDR_W": 32, "HAS_HWSTRB": 1, "HAS_HNONSEC": 0, "MAX_RETRY": 4}
FORMAL_CONFIGS = {
    "apb":   [{}, {"DATA_W": 8}],
    "ahb":   [{}, {"HAS_HWSTRB": 0, "HAS_HNONSEC": 1}, {"DATA_W": 8}],
    "axi4l": [{}, {"DATA_W": 64}],
    "wb":    [{}, {"MAX_RETRY": 0}, {"DATA_W": 8}],
}
# RTL parameters of each adapter (others in FORMAL_DEFAULTS are wrapper-only).
RTL_PARAMS = {"apb": ["DATA_W", "ADDR_W"],
              "ahb": ["DATA_W", "ADDR_W", "HAS_HWSTRB", "HAS_HNONSEC"],
              "axi4l": ["DATA_W", "ADDR_W"],
              "wb": ["DATA_W", "ADDR_W", "MAX_RETRY"]}


def guard_env() -> str:
    common = os.environ.get("IP_COMMON_PATH")
    if not common:
        print("ERROR: IP_COMMON_PATH is not set.")
        print("       Please run:  source <IP>/setup.sh  (any Claude IP)")
        sys.exit(1)
    return common


class Paths:
    def __init__(self, common: str):
        self.common = common
        self.rtl_sv = os.path.join(common, "design", "rtl", "verilog")
        self.rtl_vhdl = os.path.join(common, "design", "rtl", "vhdl")
        self.models = os.path.join(common, "verification", "models")
        self.mst_if = os.path.join(common, "verification", "mst_if")
        self.formal = os.path.join(common, "verification", "formal")
        self.mst_if_formal = os.path.join(self.mst_if, "formal")
        self.tb = os.path.join(self.mst_if, "tb")
        self.work = os.path.join(self.mst_if, "work")
        self.results = os.path.join(self.mst_if, "results.log")

    def rtl(self, name: str, lang: str) -> str:
        if lang == "vhdl":
            return os.path.join(self.rtl_vhdl, f"{name}.vhd")
        return os.path.join(self.rtl_sv, f"{name}.sv")

    def tb_sources(self, proto: str):
        return [os.path.join(self.models, "claude_mem_model.sv"),
                os.path.join(self.tb, f"tb_claude_{proto}_mst_if.sv")]


def run(cmd, cwd, log_path, timeout=SIM_TIMEOUT_S, env=None):
    """Run cmd in cwd, append its output to log_path. Returns (rc, output)."""
    try:
        p = subprocess.run(cmd, cwd=cwd, stdin=subprocess.DEVNULL, env=env,
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                           universal_newlines=True, timeout=timeout)
        out, rc = p.stdout, p.returncode
    except FileNotFoundError:
        out, rc = f"ERROR: {cmd[0]} not found in PATH\n", 127
    except subprocess.TimeoutExpired:
        out, rc = f"ERROR: {cmd[0]} timed out after {timeout}s\n", 124
    with open(log_path, "a") as fh:
        fh.write("$ " + " ".join(cmd) + "\n" + out + "\n")
    return rc, out


def judge_sim(log_path: str, top: str):
    """PASS only if the testbench printed its PASS line and nothing failed."""
    with open(log_path, errors="replace") as fh:
        text = fh.read()
    if f"PASS {top}" not in text:
        fail = [l for l in text.splitlines()
                if "FAIL" in l or "ERROR" in l or "Error-" in l or "*E," in l]
        return False, (fail[0].strip() if fail else "no PASS line in log")
    if "ERROR [claude_mem_model]" in text:
        return False, "memory-bus violation reported by claude_mem_model"
    return True, ""


def fresh_dir(path: str) -> str:
    if os.path.isdir(path):
        shutil.rmtree(path)
    os.makedirs(path)
    return path


# ---------------------------------------------------------------------------
# Simulation
# ---------------------------------------------------------------------------

def sources_by_lang(paths: Paths, proto: str, pair: str):
    """(sv_files, vhdl_files) for the DUT and the slave adapter of a pair."""
    mst_lang, slv_lang = pair.split("-")
    sv, vhdl = [], []
    for name, lang in ((f"claude_{proto}_mst_if", mst_lang), (f"claude_{proto}_mem_if", slv_lang)):
        (vhdl if lang == "vhdl" else sv).append(paths.rtl(name, lang))
    return sv, vhdl


def gparams(width, variant):
    p = {"DATA_W": width}
    p.update(variant)
    return p


def run_icarus(paths, proto, pair, width, variant, wdir):
    top = f"tb_claude_{proto}_mst_if"
    log = os.path.join(wdir, "sim.log")
    sv, vhdl = sources_by_lang(paths, proto, pair)
    if vhdl:
        return None, "Icarus has no VHDL"
    if proto in ICARUS_NO:
        return "skip", ICARUS_NO[proto]
    vvp = os.path.join(wdir, "sim.vvp")
    gp = [f"-P{top}.{k}={v}" for k, v in gparams(width, variant).items()]
    rc, _ = run(["iverilog", "-g2012", "-I", paths.tb] + gp + ["-o", vvp]
                + sv + paths.tb_sources(proto), wdir, log)
    if rc != 0:
        return False, "iverilog compile failed"
    run(["vvp", "-n", vvp], wdir, log)
    return judge_sim(log, top)


def verilator_build(top, sources, incdirs, gp, wdir, log, extra=()):
    """Verilator --binary --timing build of an SV bench; returns the executable or None."""
    obj = os.path.join(wdir, "obj")
    rc, _ = run(["verilator", "--binary", "--timing", "-j", "4", "--top-module", top,
                 "--timescale", "1ns/1ps", "-Mdir", obj,
                 # lint is --lint's job; keep the build to errors
                 "-Wno-fatal", "-Wno-lint", "-Wno-style"] + [f"-I{d}" for d in incdirs]
                + list(extra) + gp + sources, wdir, log)
    return os.path.join(obj, f"V{top}") if rc == 0 else None


def run_verilator(paths, proto, pair, width, variant, wdir):
    top = f"tb_claude_{proto}_mst_if"
    log = os.path.join(wdir, "sim.log")
    sv, vhdl = sources_by_lang(paths, proto, pair)
    if vhdl:
        return None, "Verilator has no VHDL"
    gp = [f"-G{k}={v}" for k, v in gparams(width, variant).items()]
    exe = verilator_build(top, sv + paths.tb_sources(proto), [paths.tb], gp, wdir, log)
    if exe is None:
        return False, "verilator build failed"
    run([exe], wdir, log)
    return judge_sim(log, top)


def run_ghdl(paths, proto, pair, width, variant, wdir):
    top = f"tb_claude_{proto}_mst_if"
    log = os.path.join(wdir, "sim.log")
    if pair != "vhdl-vhdl":
        return None, "GHDL runs only the pure-VHDL pair"
    files = [paths.rtl(f"claude_{proto}_mst_if", "vhdl"), paths.rtl(f"claude_{proto}_mem_if", "vhdl"),
             os.path.join(paths.models, "claude_mem_model.vhd"),
             os.path.join(paths.tb, "mst_if_stim.vhd"), os.path.join(paths.tb, f"{top}.vhd")]
    for f in files:
        rc, _ = run(["ghdl", "-a", "--std=08", f"--workdir={wdir}", f], wdir, log)
        if rc != 0:
            return False, f"ghdl -a failed on {os.path.basename(f)}"
    rc, _ = run(["ghdl", "-e", "--std=08", f"--workdir={wdir}", top], wdir, log)
    if rc != 0:
        return False, "ghdl -e failed"
    gp = [f"-g{k}={v}" for k, v in gparams(width, variant).items()]
    run(["ghdl", "-r", "--std=08", f"--workdir={wdir}", top] + gp, wdir, log)
    return judge_sim(log, top)


def run_vcs_vhdl(paths, proto, pair, width, variant, wdir):
    """The pure-VHDL bench (as GHDL runs it) on VCS-MX: csun.edu has no GHDL."""
    top = f"tb_claude_{proto}_mst_if"
    log = os.path.join(wdir, "sim.log")
    if pair != "vhdl-vhdl":
        return None, "the pure-VHDL bench has only the vhdl-vhdl pair"
    with open(os.path.join(wdir, "synopsys_sim.setup"), "w") as fh:
        fh.write("WORK > DEFAULT\nDEFAULT : ./work_lib\n")
    os.makedirs(os.path.join(wdir, "work_lib"), exist_ok=True)
    files = [paths.rtl(f"claude_{proto}_mst_if", "vhdl"), paths.rtl(f"claude_{proto}_mem_if", "vhdl"),
             os.path.join(paths.models, "claude_mem_model.vhd"),
             os.path.join(paths.tb, "mst_if_stim.vhd"), os.path.join(paths.tb, f"{top}.vhd")]
    rc, _ = run(["vhdlan", "-full64", "-vhdl08"] + files, wdir, log)
    if rc != 0:
        return False, "vhdlan failed"
    # Top-level generics only: -gv would also set every instance's generic of the same
    # name (reference_vcs_gv.md), so a generics file with the top's path.
    gfile = os.path.join(wdir, "generics.txt")
    with open(gfile, "w") as fh:
        for k, v in gparams(width, variant).items():
            fh.write(f"assign {v} /{top.upper()}/{k}\n")
    simv = os.path.join(wdir, "simv")
    # -lca: VCS needs it for -gfile on a VHDL top ("unified generic overriding in MX").
    rc, _ = run(["vcs", "-full64", "-lca", "-gfile", gfile, top, "-o", simv], wdir, log)
    if rc != 0:
        return False, "vcs elaboration failed"
    run([simv], wdir, log)
    return judge_sim(log, top)


def run_xsim(paths, proto, pair, width, variant, wdir):
    top = f"tb_claude_{proto}_mst_if"
    log = os.path.join(wdir, "sim.log")
    sv, vhdl = sources_by_lang(paths, proto, pair)
    if vhdl:
        rc, _ = run(["xvhdl", "-2008"] + vhdl, wdir, log)
        if rc != 0:
            return False, "xvhdl failed"
    rc, _ = run(["xvlog", "-sv", "-i", paths.tb] + sv + paths.tb_sources(proto), wdir, log)
    if rc != 0:
        return False, "xvlog failed"
    # --O0: the default xelab optimizer runs for many minutes on these benches.
    # -timescale: the shared RTL has no `timescale (as for VCS / Xcelium).
    gp = []
    for k, v in gparams(width, variant).items():
        gp += ["-generic_top", f"{k}={v}"]
    rc, _ = run(["xelab", "-debug", "off", "--O0", "-timescale", "1ns/1ps"] + gp
                + [top, "-s", "snap"], wdir, log)
    if rc != 0:
        return False, "xelab failed"
    run(["xsim", "snap", "-R"], wdir, log)
    return judge_sim(log, top)


def run_modelsim(paths, proto, pair, width, variant, wdir):
    top = f"tb_claude_{proto}_mst_if"
    log = os.path.join(wdir, "sim.log")
    sv, vhdl = sources_by_lang(paths, proto, pair)
    rc, _ = run(["vlib", "work"], wdir, log)
    if vhdl:
        rc, _ = run(["vcom", "-2008", "-quiet"] + vhdl, wdir, log)
        if rc != 0:
            return False, "vcom failed"
    rc, _ = run(["vlog", "-sv", "-quiet", "-timescale", "1ns/1ps", "+incdir+" + paths.tb]
                + sv + paths.tb_sources(proto), wdir, log)
    if rc != 0:
        return False, "vlog failed"
    gp = [f"-G{k}={v}" for k, v in gparams(width, variant).items()]
    run(["vsim", "-c", "-quiet", "-t", "1ps"] + gp + ["-do", "run -all; quit -f", top], wdir, log)
    return judge_sim(log, top)


def run_vcs(paths, proto, pair, width, variant, wdir):
    top = f"tb_claude_{proto}_mst_if"
    log = os.path.join(wdir, "sim.log")
    sv, vhdl = sources_by_lang(paths, proto, pair)
    simv = os.path.join(wdir, "simv")
    with open(os.path.join(wdir, "synopsys_sim.setup"), "w") as fh:
        fh.write("WORK > DEFAULT\nDEFAULT : ./work_lib\n")
    os.makedirs(os.path.join(wdir, "work_lib"), exist_ok=True)
    if vhdl:
        rc, _ = run(["vhdlan", "-full64", "-vhdl08"] + vhdl, wdir, log)
        if rc != 0:
            return False, "vhdlan failed"
    rc, _ = run(["vlogan", "-full64", "-sverilog", "-timescale=1ns/1ps", "+incdir+" + paths.tb]
                + sv + paths.tb_sources(proto), wdir, log)
    if rc != 0:
        return False, "vlogan failed"
    gp = [f"-pvalue+{top}.{k}={v}" for k, v in gparams(width, variant).items()]
    cov, cov_elab = [], []
    if COVERAGE["on"]:
        # Code coverage of the DUT only (the slave adapter and the model are not
        # under test here). -cm_noconst / -cm_seqnoconst leave out logic that is
        # constant by construction (as sim_sram.py). -lca: VHDL DUT trees.
        hier = os.path.join(wdir, "cov_hier.cfg")
        with open(hier, "w") as fh:
            fh.write(f"+tree {top}.u_dut\n")
        cov = ["-cm", COV_METRICS, "-cm_dir", os.path.join(wdir, "cov.vdb")]
        cov_elab = cov + ["-cm_hier", hier, "-cm_noconst", "-cm_seqnoconst", "-lca"]
    rc, _ = run(["vcs", "-full64", "-timescale=1ns/1ps"] + gp + cov_elab + [top, "-o", simv],
                wdir, log)
    if rc != 0:
        return False, "vcs elaboration failed"
    run([simv] + cov, wdir, log)
    return judge_sim(log, top)


def run_xcelium(paths, proto, pair, width, variant, wdir):
    top = f"tb_claude_{proto}_mst_if"
    log = os.path.join(wdir, "sim.log")
    sv, vhdl = sources_by_lang(paths, proto, pair)
    cmd = ["xrun", "-64", "-timescale", "1ns/1ps", "-sv", "-incdir", paths.tb]
    # Hierarchical -gpg, not -defparam: Xcelium does not propagate a defparam'd
    # top-level parameter into a VHDL instance's generics (*W,CUPPNV), so the
    # VHDL adapter would keep its default DATA_W / HAS_*. A path-qualified -gpg
    # sets only the testbench parameter (a bare -gpg would hit every instance).
    for k, v in gparams(width, variant).items():
        cmd += ["-gverbose", "-gpg", f"{top}.{k} => {v}"]
    if vhdl:
        cmd += ["-v200x", "-inc_v200x_pkg"] + vhdl
    cmd += sv + paths.tb_sources(proto) + ["-top", top]
    rc, _ = run(cmd, wdir, log)
    ok, why = judge_sim(log, top)
    if ok and rc != 0:
        return False, f"xrun exit code {rc}"
    return ok, why


# Code coverage (--coverage, VCS only; csun has no IMC to report Xcelium's).
COVERAGE = {"on": False}
COV_METRICS = "line+cond+fsm+tgl+branch"
COV_TARGET = 90.0       # score of the DUT module, every run (as the sram)


SIMS = {"icarus": ("iverilog", run_icarus), "verilator": ("verilator", run_verilator),
        "ghdl": ("ghdl", run_ghdl), "xsim": ("xvlog", run_xsim),
        "modelsim": ("vsim", run_modelsim),
        "vcs": ("vcs", run_vcs), "vcs_vhdl": ("vhdlan", run_vcs_vhdl), "xcelium": ("xrun", run_xcelium)}


def sim_flow(paths, sims, protos, pairs, widths):
    results = []
    for sim in sims:
        tool, runner = SIMS[sim]
        if not shutil.which(tool):
            line = f"SKIPPED: sim {sim}  ({tool} not in PATH)"
            print("  " + line)
            results.append((None, line))
            continue
        for proto in protos:
            skipped = set()
            for pair in pairs:
                for variant in VARIANTS[proto]:
                    vtag = "".join(f"_{k.lower()}{v}" for k, v in variant.items())
                    for width in (widths or WIDTHS_BY_PROTO.get(proto, WIDTHS)):
                        name = f"{sim}/{proto}/{pair}/w{width}{vtag}"
                        wdir = fresh_dir(os.path.join(paths.work, "sim", sim, proto, pair,
                                                      f"w{width}{vtag}"))
                        ok, why = runner(paths, proto, pair, width, variant, wdir)
                        if ok is None:
                            continue
                        if ok == "skip":
                            if (sim, proto) not in skipped:
                                line = f"SKIPPED: sim {sim}/{proto}  ({why})"
                                print("  " + line, flush=True)
                                results.append((None, line))
                                skipped.add((sim, proto))
                            continue
                        line = f"{'PASS' if ok else 'FAIL'}: sim {name}" + ("" if ok else f"  ({why})")
                        print("  " + line, flush=True)
                        results.append((ok, line))
    return results


# ---------------------------------------------------------------------------
# Code coverage (--coverage): VCS runs of sim_flow, reported with urg
# ---------------------------------------------------------------------------

_COV_ROW = re.compile(r"^\s*" + r"\s+".join([r"([0-9.]+|--)"] * 6)
                      + r"\s+(?:[A-Za-z_0-9]+\.)?([A-Za-z_0-9]+)(?: [A-Za-z_0-9]+)?\s*$")


def urg_dut_row(rpt_dir, proto, dut=None):
    """(score, line, cond, tgl, fsm, branch) of the DUT module in urg's modlist.txt
    (SV "claude_apb_mst_if", VHDL "DEFAULT.CLAUDE_APB_MST_IF RTL"), or None.
    dut: module name (default claude_<proto>_mst_if; verify_stream.py passes its own)."""
    dut = (dut or f"claude_{proto}_mst_if").lower()
    path = os.path.join(rpt_dir, "modlist.txt")
    if not os.path.isfile(path):
        return None
    with open(path) as fh:
        for line in fh:
            m = _COV_ROW.match(line)
            if m and m.group(7).lower() == dut:
                return m.groups()[:6]
    return None


# Per-run waivers of coverage items that a run cannot reach (constant by
# construction for its parameters, or impossible with a compliant slave).
# File: IP/common/verification/mst_if/coverage_waivers.txt, one per line:
#   <run glob> <metric> <item glob>   # justification
# run  = <proto>/<pair>/<config dir>, e.g. "wb/vhdl-*/*_max_retry0"
# item = the uncovered item as cov_items() names it (lower case, blanks collapsed):
#   line    "<previous source line> / <source text>" (comments skipped: the same
#           statement can appear in reachable and unreachable places)
#   cond    "<expression> | <row>"          e.g. "(rty_q = max_retry) | 0"
#   toggle  "<signal>[<bits>] <0->1|1->0>"
#   fsm     "<from>-><to>"
#   branch  "<branch source line> | <row>"
# Globs: the run glob is fnmatch, in the item glob only "*" is a wildcard (item
# names contain [ ]); both take "{a,b,...}" lists. Both case-insensitive. A waived item is removed from its
# metric's total; urg's score is the mean of the metric percentages.
COV_METRICS_ORDER = ("line", "cond", "toggle", "fsm", "branch")
_COV_HEAD = re.compile(r"^(Line|Cond|Toggle|FSM|Branch) Coverage for Module : (\S+)")
_COV_STATUS = r"(Covered|Not Covered|Excluded|Unreachable)"


def _norm(text):
    return " ".join(text.split()).lower()


def cov_items(modinfo, proto, dut=None, skip_lines=None):
    """Totals and uncovered items of the DUT module in a urg text modinfo.txt.

    Returns {metric: {"total": n, "covered": n, "items": [(key, weight)]}}.
    Weights add up to total - covered for every metric (checked: a mismatch
    means the report format changed and is returned as an error string).

    skip_lines (set of source line numbers, verify_comp.py): line / cond / branch items on
    these lines are removed from the items and the totals. VCS-MX instruments the code of
    VHDL if-generate branches that are not elaborated; verify_comp passes their line
    ranges. A covered item on a skipped line is an error (the generate map is wrong)."""
    dut = (dut or f"claude_{proto}_mst_if").lower()
    res = {m: {"total": 0, "covered": 0, "items": []} for m in COV_METRICS_ORDER}
    metric, expr, src, hdr, in_trans, prev = None, None, "", "", False, ""
    skip = skip_lines or set()
    skipped = {m: 0 for m in COV_METRICS_ORDER}
    bad = []                       # covered items on skipped lines
    cond_no, src_no, hdr_no = None, None, None
    with open(modinfo, errors="replace") as fh:
        lines = fh.read().splitlines()
    for line in lines:
        m = _COV_HEAD.match(line)
        if m:
            metric = m.group(1).lower() if m.group(2).split(".")[-1].lower() == dut else None
            expr, hdr, in_trans = None, "", False
            continue
        if line.startswith("====="):
            metric = None
            continue
        if metric is None:
            continue
        r = res[metric]
        f = line.split()
        if metric == "line":
            if f[:1] == ["TOTAL"] and len(f) >= 3:
                r["total"], r["covered"] = int(f[1]), int(f[2])
            mm = re.match(r"^\s*\d+\s+(\d+)/(\d+)\s+(?:==>)?\s*(.*)$", line)
            if mm and skip and int(f[0]) in skip:
                if int(mm.group(1)) > 0:
                    bad.append(f"line {f[0]}")
                skipped["line"] += int(mm.group(2))
            elif mm and int(mm.group(1)) < int(mm.group(2)):
                r["items"].append((f"{prev} / {_norm(mm.group(3))}",
                                   int(mm.group(2)) - int(mm.group(1))))
            mt = mm or re.match(r"^\s*\d+\s+()()(.*\S)\s*$", line)
            if mt and mt.group(3).strip() and not mt.group(3).lstrip().startswith(("--", "//")):
                prev = _norm(mt.group(3))
        elif metric == "cond":
            if f[:1] == ["Conditions"] and len(f) >= 3:
                r["total"], r["covered"] = int(f[1]), int(f[2])
            mm = re.match(r"^\s*LINE\s+(\d+)\s*$", line)
            if mm:
                cond_no = int(mm.group(1))
                continue
            mm = re.match(r"^\s*(?:SUB-)?EXPRESSION\s+(.*)$", line)
            if mm:
                expr = _norm(mm.group(1))
                continue
            mm = re.match(r"^\s*([01\-](?:\s+[01\-])*)\s+" + _COV_STATUS + r"\s*$", line)
            if mm and expr is not None and skip and cond_no in skip:
                if mm.group(2) == "Covered":
                    bad.append(f"cond line {cond_no}")
                elif mm.group(2) == "Not Covered":
                    skipped["cond"] += 1
            elif mm and expr is not None and mm.group(2) == "Not Covered":
                r["items"].append((f"{expr} | {_norm(mm.group(1))}", 1))
        elif metric == "toggle":
            if line.startswith(("Total Bits 0->1", "Total Bits 1->0")):
                r["total"] += int(f[3])
                r["covered"] += int(f[4])
            mm = re.match(r"^(\S+?)(?:\[(\d+)(?::(\d+))?\])?\s+(Yes|No)\s+(Yes|No)\s+(Yes|No)\b",
                          line)
            if mm:
                hi = int(mm.group(2)) if mm.group(2) else 0
                lo = int(mm.group(3)) if mm.group(3) else hi
                bits = "" if mm.group(2) is None else (
                    f"[{hi}]" if hi == lo else f"[{hi}:{lo}]")
                for d, v in (("1->0", mm.group(5)), ("0->1", mm.group(6))):
                    if v == "No":
                        r["items"].append((_norm(f"{mm.group(1)}{bits} {d}"), hi - lo + 1))
        elif metric == "fsm":
            if f[:1] == ["Transitions"] and len(f) >= 3:
                r["total"] += int(f[1])
                r["covered"] += int(f[2])
            if f[:1] == ["transitions"]:
                in_trans = True
                continue
            if f[:1] == ["states"] or not f:
                in_trans = False
            mm = re.match(r"^(\S+->\S+)\s+\d*\s*" + _COV_STATUS + r"\s*$", line)
            if in_trans and mm and mm.group(2) == "Not Covered":
                r["items"].append((_norm(mm.group(1)), 1))
        elif metric == "branch":
            if f[:1] == ["Branches"] and len(f) >= 3 and r["total"] == 0:
                r["total"], r["covered"] = int(f[1]), int(f[2])
                continue
            if re.match(r"^\s+-1-\s*$", line) and src:
                hdr, hdr_no = src, src_no              # the branch's first source line
            mm = re.match(r"^(\d+)\s+(.*\S)\s*$", line)
            if mm:
                src, src_no = _norm(mm.group(2)), int(mm.group(1))
            mm = re.match(r"^\s*(\S+(?:\s+\S+)*?)\s+" + _COV_STATUS + r"\s*$", line)
            if (mm and hdr and skip and hdr_no in skip and not line.startswith("-1-")
                    and mm.group(2) in ("Covered", "Not Covered")):
                if mm.group(2) == "Covered":
                    bad.append(f"branch line {hdr_no}")
                else:
                    skipped["branch"] += 1
            elif mm and hdr and mm.group(2) == "Not Covered" and not line.startswith("-1-"):
                r["items"].append((f"{hdr} | {_norm(mm.group(1))}", 1))
    if bad:
        return (f"covered item(s) inside a generate marked not elaborated: "
                f"{', '.join(bad[:5])} ({modinfo})")
    for name, r in res.items():
        r["total"] -= skipped[name]
        miss = sum(w for _, w in r["items"])
        if miss != r["total"] - r["covered"]:
            return (f"{name}: {miss} uncovered items parsed, urg reports "
                    f"{r['total'] - r['covered']} ({modinfo})")
    return res


def load_cov_waivers(path):
    """[(run glob, metric, item glob, reason)] from coverage_waivers.txt."""
    out = []
    if not os.path.isfile(path):
        return out
    with open(path) as fh:
        for n, raw in enumerate(fh, 1):
            body, _, why = raw.partition("#")
            if not body.strip():
                continue
            f = body.split(None, 2)
            if len(f) != 3 or f[1] not in COV_METRICS_ORDER or not why.strip():
                raise SystemExit(f"{path}:{n}: expected '<run glob> <metric> <item glob> "
                                 f"# justification'")
            out.append((f[0].lower(), f[1], _norm(f[2]), why.strip()))
    return out


def _item_glob(pattern, text):
    """Item glob match: only "*" is a wildcard, plus "{a,b,...}" lists (e.g. the masked bits
    "irq_hw[{0,2,4}] *"; nested braces are not supported)."""
    m = re.search(r"\{([^{}]*)\}", pattern)
    if m:
        return any(_item_glob(pattern[:m.start()] + alt + pattern[m.end():], text)
                   for alt in m.group(1).split(","))
    return re.fullmatch(".*".join(re.escape(p) for p in pattern.split("*")), text) is not None


def run_glob_match(label, rg):
    """Run glob of a coverage waiver: fnmatch, plus "{a,b,...}" lists (each alternative
    tried, e.g. "*/sv-vhdl/{default,dma}/*"; nested braces are not supported)."""
    import fnmatch
    m = re.search(r"\{([^{}]*)\}", rg)
    if not m:
        return fnmatch.fnmatchcase(label, rg)
    return any(run_glob_match(label, rg[:m.start()] + alt + rg[m.end():])
               for alt in m.group(1).split(","))


def apply_cov_waivers(items, label, waivers, used):
    """(row, waived, open): score row after waivers, waived [(metric, key, w, reason)],
    uncovered items left [(metric, key, w)]."""
    waived, left, pcts = [], [], []
    for metric in COV_METRICS_ORDER:
        r = items[metric]
        removed = 0
        for key, w in r["items"]:
            hit = next((i for i, (rg, mt, ig, _) in enumerate(waivers)
                        if mt == metric and run_glob_match(label.lower(), rg)
                        and _item_glob(ig, key)), None)
            if hit is None:
                left.append((metric, key, w))
            else:
                used.add(hit)
                removed += w
                waived.append((metric, key, w, waivers[hit][3]))
        tot = r["total"] - removed
        pcts.append(None if tot <= 0 else 100.0 * r["covered"] / tot)
    nums = [p for p in pcts if p is not None]
    score = sum(nums) / len(nums) if nums else 0.0
    row = tuple([f"{score:.2f}"] + ["--" if p is None else f"{p:.2f}" for p in pcts])
    return row, waived, left


def _cov_line(ok, label, row, extra=""):
    names = ("line", "cond", "toggle", "fsm", "branch")
    detail = ", ".join(f"{n} {v}" for n, v in zip(names, row[1:]) if v != "--")
    return (ok, f"{'PASS' if ok else 'FAIL'}: coverage {label}  score {row[0]} "
                f"(target {COV_TARGET:.0f}; {detail}){extra}")


def coverage_flow(paths, protos, jobs):
    """Code coverage of the master adapters. Reports in work/coverage/.

    Gate 1, every run: the DUT's score after the run's waivers
    (mst_if/coverage_waivers.txt: items the run cannot reach, constant for its
    parameters or impossible with a compliant slave) >= COV_TARGET. VCS does not
    filter constants out of VHDL conditions and toggle, and one parameter set
    alone cannot reach every item (claude_wb_mst_if with MAX_RETRY = 0 has no
    retry path), hence the waivers. per_run.txt lists urg's score and the score
    after waivers, waived.txt every waived item with its reason, gaps.txt every
    item still uncovered.

    Gate 2, per adapter (protocol x DUT language): every VCS run of that adapter
    merged by module definition (urg -lca -flex_merge modules: the runs are
    different designs, a plain merge would keep only the first one's
    instances), urg's score (no waivers) >= COV_TARGET."""
    base = os.path.join(paths.work, "sim", "vcs")
    rpt = fresh_dir(os.path.join(paths.work, "coverage"))
    runs = []
    for proto in protos:
        pdir = os.path.join(base, proto)
        if not os.path.isdir(pdir):
            continue
        for pair in PAIRS:
            pair_dir = os.path.join(pdir, pair)
            if not os.path.isdir(pair_dir):
                continue
            for cfg in sorted(os.listdir(pair_dir)):
                d = os.path.join(pair_dir, cfg)
                if os.path.isdir(os.path.join(d, "cov.vdb")):
                    runs.append((proto, pair, cfg, d))
    if not runs:
        return [(False, "FAIL: coverage  (no VCS coverage database: --coverage needs --sim vcs)")]

    def one(r):
        proto, pair, cfg, d = r
        out = os.path.join(d, "cov_report")
        run(["urg", "-full64", "-lca", "-dir", os.path.join(d, "cov.vdb"), "-format", "text",
             "-report", out], d, os.path.join(d, "urg.log"))
        return r, urg_dut_row(out, proto)

    wfile = os.path.join(paths.mst_if, "coverage_waivers.txt")
    waivers = load_cov_waivers(wfile)
    used = set()
    results, table, waived_txt, gaps_txt = [], [], [], []
    for (proto, pair, cfg, d), row in run_parallel(one, runs, jobs):
        label = f"{proto}/{pair}/{cfg}"
        if row is None:
            results.append((False, f"FAIL: coverage {label}  (no urg report, see {d}/urg.log)"))
            continue
        items = cov_items(os.path.join(d, "cov_report", "modinfo.txt"), proto)
        if isinstance(items, str):
            results.append((False, f"FAIL: coverage {label}  (report not understood: {items})"))
            continue
        wrow, waived, left = apply_cov_waivers(items, label, waivers, used)
        table.append((label, row, wrow, len(waived)))
        waived_txt += [f"{label}  {m:6} {k}  (weight {w})  # {why}" for m, k, w, why in waived]
        gaps_txt += [f"{label}  {m:6} {k}  (weight {w})" for m, k, w in left]
        results.append(_cov_line(float(wrow[0]) >= COV_TARGET, label, wrow,
                                 f"; urg {row[0]}, {len(waived)} waived, {len(left)} open"))

    merged = []
    for proto in protos:
        for lang in LANGS:
            vdbs = [os.path.join(d, "cov.vdb") for p, pair, _, d in runs
                    if p == proto and pair.split("-")[0] == lang]
            if not vdbs:
                continue
            tag = f"{proto}_{lang}"
            out = os.path.join(rpt, f"merged_{tag}")
            log = os.path.join(rpt, f"urg_{tag}.log")
            run(["urg", "-full64", "-lca", "-flex_merge", "modules", "-format", "both",
                 "-report", out, "-dbname", os.path.join(rpt, f"merged_{tag}.vdb")]
                + sum((["-dir", v] for v in vdbs), []), rpt, log)
            row = urg_dut_row(out, proto)
            label = f"{proto}/{lang} merged ({len(vdbs)} runs)"
            if row is None:
                results.append((False, f"FAIL: coverage {label}  (urg merge failed, see {log})"))
                continue
            merged.append((label, row))
            results.append(_cov_line(float(row[0]) >= COV_TARGET, label, row))

    hdr = f"{'run':40}{'SCORE':>8}{'LINE':>8}{'COND':>8}{'TOGGLE':>8}{'FSM':>8}{'BRANCH':>8}\n"
    with open(os.path.join(rpt, "per_run.txt"), "w") as fh:
        fh.write(f"master-adapter code coverage, DUT module per VCS run (target {COV_TARGET:.0f}, "
                 f"gated after waivers; {os.path.relpath(wfile, paths.common)})\n")
        fh.write(f"{'run':40}{'urg':>8}  after waivers: SCORE / LINE / COND / TOGGLE / FSM / "
                 f"BRANCH  (items waived)\n")
        for label, row, wrow, nw in table:
            fh.write(f"{label:40}{row[0]:>8}  " + " / ".join(wrow) + f"  ({nw})\n")
    with open(os.path.join(rpt, "waived.txt"), "w") as fh:
        fh.write(f"# {len(waived_txt)} waived coverage items (run, metric, item, weight, reason)\n")
        fh.write("\n".join(waived_txt) + "\n")
    with open(os.path.join(rpt, "gaps.txt"), "w") as fh:
        fh.write(f"# {len(gaps_txt)} coverage items still uncovered after waivers\n")
        fh.write("\n".join(gaps_txt) + "\n")
    unused = [w for i, w in enumerate(waivers) if i not in used]
    with open(os.path.join(rpt, "unused_waivers.txt"), "w") as fh:
        fh.write(f"# {len(unused)} waivers matched no item in these runs (stale, or for runs "
                 f"not in this selection)\n")
        fh.write("".join(f"{r} {m} {i}  # {why}\n" for r, m, i, why in unused))
    with open(os.path.join(rpt, "summary.txt"), "w") as fh:
        fh.write("master-adapter code coverage, every run of an adapter merged "
                 "(urg -flex_merge modules)\n")
        fh.write(hdr)
        for label, row in merged:
            fh.write(f"{label:40}" + "".join(f"{v:>8}" for v in row) + "\n")
    print(f"  [coverage] {rpt}/per_run.txt, {rpt}/summary.txt")
    print(f"  [coverage] {len(waived_txt)} items waived, {len(gaps_txt)} still uncovered "
          f"(waived.txt, gaps.txt), {len(unused)} waivers unused (unused_waivers.txt)")
    for _, line in results:
        print("  " + line, flush=True)
    return results


# ---------------------------------------------------------------------------
# Lint
# ---------------------------------------------------------------------------

# Out-of-range parameter values that must stop elaboration (sideband spec rule 6).
BAD_PARAMS = {"apb": [("DATA_W", 12), ("DATA_W", 64), ("ADDR_W", 33)],
              "ahb": [("DATA_W", 24), ("DATA_W", 2048), ("ADDR_W", 65), ("HAS_HWSTRB", 2)],
              "axi4l": [("DATA_W", 16), ("DATA_W", 128), ("ADDR_W", 65)],
              "wb": [("DATA_W", 24), ("DATA_W", 128), ("ADDR_W", 65), ("MAX_RETRY", 256)]}


def verilator_flags(paths):
    """Flags from mst_if/lint/verilator.flags ('#' comments and blank lines ignored).

    A relative *.vlt entry (waiver file) is resolved against mst_if/lint/, since
    Verilator runs in the work directory."""
    lint_dir = os.path.join(paths.mst_if, "lint")
    flags = []
    with open(os.path.join(lint_dir, "verilator.flags")) as fh:
        for line in fh:
            line = line.strip()
            if line and not line.startswith("#"):
                for tok in line.split():
                    if tok.endswith(".vlt") and not os.path.isabs(tok):
                        tok = os.path.join(lint_dir, tok)
                    flags.append(tok)
    return flags


def lint_flow(paths, protos):
    results = []
    wroot = fresh_dir(os.path.join(paths.work, "lint"))
    for proto in protos:
        top = f"claude_{proto}_mst_if"
        sv, vhd = paths.rtl(top, "sv"), paths.rtl(top, "vhdl")
        log = os.path.join(wroot, f"{top}.log")

        if shutil.which("verilator"):
            rc, out = run(["verilator"] + verilator_flags(paths) + [sv], wroot, log)
            ok = rc == 0 and "%Warning" not in out and "%Error" not in out
            results.append((ok, f"{'PASS' if ok else 'FAIL'}: lint verilator {top}"))
        else:
            results.append((None, f"SKIPPED: lint verilator {top}  (not in PATH)"))

        if shutil.which("ghdl"):
            gw = fresh_dir(os.path.join(wroot, "ghdl"))
            rc1, _ = run(["ghdl", "-a", "--std=08", f"--workdir={gw}", vhd], wroot, log)
            rc2, out = run(["ghdl", "--synth", "--std=08", f"--workdir={gw}", top], wroot, log)
            ok = rc1 == 0 and rc2 == 0 and "warning" not in out.lower()
            results.append((ok, f"{'PASS' if ok else 'FAIL'}: lint ghdl {top}"))
        else:
            results.append((None, f"SKIPPED: lint ghdl {top}  (not in PATH)"))

        # Parameter checks must stop elaboration in both languages. Where VCS does
        # the check, a legal value must go through first (control).
        if not (shutil.which("verilator") or shutil.which("ghdl")) and shutil.which("vcs"):
            ctl = vcs_param_check(paths, proto, "DATA_W", 32, os.path.join(wroot, "vcs_param"))
            ok = not any(ctl)
            results.append((ok, f"{'PASS' if ok else 'FAIL'}: param-check {top} DATA_W=32 "
                                "accepted (control, vcs)"))
        for pname, value in BAD_PARAMS.get(proto, []):
            caught = []
            if shutil.which("verilator"):
                rc, _ = run(["verilator", "--lint-only", f"-G{pname}={value}", sv], wroot, log)
                caught.append(rc != 0)
            if shutil.which("ghdl"):
                gw = os.path.join(wroot, "ghdl")
                rc, _ = run(["ghdl", "--synth", "--std=08", f"--workdir={gw}",
                             f"-g{pname}={value}", top], wroot, log)
                caught.append(rc != 0)
            if not caught and shutil.which("vcs"):
                caught = vcs_param_check(paths, proto, pname, value,
                                         os.path.join(wroot, "vcs_param"))
            if not caught:
                results.append((None, f"SKIPPED: param-check {top} {pname}={value}"
                                      "  (no Verilator, GHDL or VCS in PATH)"))
                continue
            ok = all(caught)
            results.append((ok, f"{'PASS' if ok else 'FAIL'}: param-check {top} {pname}={value}"))

        # Yosys synthesis: SV directly, VHDL through the GHDL plugin.
        if shutil.which("yosys"):
            rc, out = run(["yosys", "-q", "-p", f"read_verilog -sv {sv}; synth -top {top}"],
                          wroot, log)
            results.append((rc == 0, f"{'PASS' if rc == 0 else 'FAIL'}: synth yosys {top} (sv)"))
            rc, out = run(["yosys", "-m", "ghdl", "-q", "-p",
                           f"ghdl --std=08 {vhd} -e {top}; synth -top {top}"], wroot, log)
            results.append((rc == 0, f"{'PASS' if rc == 0 else 'FAIL'}: synth yosys+ghdl {top} (vhdl)"))
        else:
            results.append((None, f"SKIPPED: synth yosys {top}  (not in PATH)"))

        if shutil.which("spyglass_vc"):
            results += spyglass_lint(paths, top, os.path.join(wroot, "spyglass", top))
            if not shutil.which("ghdl"):
                results.append((None, f"SKIPPED: lint {top} (vhdl)  (csun.edu: no GHDL, and "
                                      "SpyGlass has no VHDL-2008 mode)"))
    for ok, line in results:
        print("  " + line)
    return results


def vcs_param_check(paths, proto, pname, value, wdir):
    """[sv_caught, vhdl_caught]: does VCS stop on an out-of-range parameter?

    SV: the generate-block $error stops elaboration. VHDL: the concurrent
    'assert ... severity failure' fires at time 0, so the design is also run."""
    top = f"claude_{proto}_mst_if"
    caught = []
    for lang in ("sv", "vhdl"):
        d = fresh_dir(os.path.join(wdir, f"{pname}_{value}_{lang}"))
        log = os.path.join(d, "vcs.log")
        with open(os.path.join(d, "synopsys_sim.setup"), "w") as fh:
            fh.write("WORK > DEFAULT\nDEFAULT : ./work_lib\n")
        os.makedirs(os.path.join(d, "work_lib"))
        if lang == "sv":
            rc, _ = run(["vlogan", "-full64", "-sverilog", paths.rtl(top, "sv")], d, log)
            over = [f"-pvalue+{top}.{pname}={value}"]
        else:
            rc, _ = run(["vhdlan", "-full64", "-vhdl08", paths.rtl(top, "vhdl")], d, log)
            over = ["-gv", f"{pname}={value}"]        # the only VHDL entity
        if rc != 0:
            caught.append(False)                     # analysis must succeed
            continue
        rc, _ = run(["vcs", "-full64"] + over + [top, "-o", "simv"], d, log)
        if rc != 0:
            caught.append(True)
            continue
        # No stimulus: the run ends at time 0, after the concurrent assertions.
        rc, out = run([os.path.join(d, "simv")], d, log)
        caught.append(rc != 0 or "severity failure" in out.lower()
                      or re.search(r"\bFAILURE\b|Error-\[", out) is not None)
    return caught


# SpyGlass (csun.edu): one static project per adapter in mst_if/lint/spyglass/,
# copied into the work directory with absolute paths (the tool writes its
# vcst_rtdb and session files into the run directory).
SPYGLASS_GOAL = "lint/lint_rtl"
# Translator / environment noise present in every run (timer's lint_timer.py).
SPYGLASS_BENIGN_RULES = {"COM_OPT009", "COM_OPT010"}
SPYGLASS_ROW_RE = re.compile(
    r'^\[\d+\]\s+(\S+)\s+\S+\s+(fatal|error|warning|info)\s+\S+\s+\S+\s+\S+\s+(.*)$',
    re.IGNORECASE,
)


def spyglass_lint(paths, top, wdir):
    """Run SpyGlass lint/lint_rtl on the SV adapter; PASS only with zero findings
    (pass/fail from moresimple.rpt, not the exit code)."""
    src = os.path.join(paths.mst_if, "lint", "spyglass", f"{top}.prj")
    fresh_dir(wdir)
    prj = os.path.join(wdir, f"{top}.prj")
    src_dir = os.path.dirname(src)
    with open(src) as fh, open(prj, "w") as out:
        for line in fh:
            # Relative RTL paths in the static project resolve against its directory.
            out.write(re.sub(r"(\.\./\S+)",
                             lambda m: os.path.normpath(os.path.join(src_dir, m.group(1))),
                             line))
    log = os.path.join(wdir, "spyglass.log")
    run(["spyglass_vc", "-project", prj, "-goal", SPYGLASS_GOAL, "-batch", "-app", "lint"],
        wdir, log)
    rpt = os.path.join(wdir, "vcst_rtdb", "spyglass", top, top, "lint", "lint_rtl",
                       "spyglass_reports", "moresimple.rpt")
    if not os.path.isfile(rpt):
        return [(False, f"FAIL: lint spyglass {top}  (no report; see {log})")]
    real = []
    with open(rpt) as fh:
        for raw in fh:
            m = SPYGLASS_ROW_RE.match(raw.rstrip("\n"))
            if not m:
                continue
            rule, sev, msg = m.group(1), m.group(2).lower(), m.group(3).strip()
            if rule in SPYGLASS_BENIGN_RULES or (rule == "PrjToTclSummary"
                                                  and "Skipped option" in msg):
                continue
            real.append(f"{sev} {rule}: {msg}")
    ok = not real
    line = f"{'PASS' if ok else 'FAIL'}: lint spyglass {top}  ({len(real)} finding(s))"
    return [(ok, "\n      ".join([line] + real))]


# ---------------------------------------------------------------------------
# Formal (VC Formal)
# ---------------------------------------------------------------------------

def formal_cfg_tag(cfg):
    """Job-name suffix of a configuration, e.g. _w32 or _w32_hwstrb0_hnonsec1."""
    tag = f"_w{cfg['DATA_W']}"
    for k in ("HAS_HWSTRB", "HAS_HNONSEC"):
        if cfg[k] != FORMAL_DEFAULTS[k]:
            tag += f"_{k[4:].lower()}{cfg[k]}"
    if cfg["MAX_RETRY"] != FORMAL_DEFAULTS["MAX_RETRY"]:
        tag += f"_retry{cfg['MAX_RETRY']}"
    return tag


def formal_jobs(paths, cv, protos, langs, max_time, rtl=None):
    """One VcfJob per (protocol, configuration, language), plus its config dir."""
    jobs = []
    for proto in protos:
        top = f"claude_{proto}_mst_if"
        for over in FORMAL_CONFIGS[proto]:
            cfg = dict(FORMAL_DEFAULTS, **over)
            for lang in langs:
                name = f"{top}{formal_cfg_tag(cfg)}_{lang}" + ("_rtl" if rtl else "")
                # The bind reads the configuration from a generated header: an SV
                # bind cannot see VHDL generics.
                cfg_dir = os.path.join(paths.work, "formal_cfg", name)
                os.makedirs(cfg_dir, exist_ok=True)
                with open(os.path.join(cfg_dir, "claude_mst_if_fv_cfg.svh"), "w") as fh:
                    fh.write(f"// Generated by verify_mst_if.py for {name}\n")
                    for k, v in cfg.items():
                        fh.write(f"`define CLAUDE_MST_FV_{k} {v}\n")
                # Non-default RTL parameters (FORMAL_DEFAULTS = RTL defaults): -pvalue+
                # for SV; for VHDL a generics file with the top's path, because -gv
                # would also set the generic in every bound checker that has one.
                over_rtl = {k: cfg[k] for k in RTL_PARAMS[proto] if cfg[k] != FORMAL_DEFAULTS[k]}
                elab = []
                if over_rtl and lang == "vhdl":
                    gfile = os.path.join(cfg_dir, "generics.txt")
                    with open(gfile, "w") as fh:
                        for k, v in over_rtl.items():
                            fh.write(f"assign {v} /{top.upper()}/{k}\n")
                    elab.append(f"-gfile {gfile}")
                elif over_rtl:
                    elab += [f"-pvalue+{top}.{k}={v}" for k, v in over_rtl.items()]
                job = cv.VcfJob(
                    name=name, top=top, lang=lang, proto=proto,
                    rtl_files=[rtl or paths.rtl(top, lang)],
                    sva_files=[os.path.join(paths.formal, f"claude_{proto}_fv.sv"),
                               os.path.join(paths.formal, "claude_mem_fv.sv"),
                               os.path.join(paths.formal, "claude_mst_xfer_fv.sv"),
                               os.path.join(paths.mst_if_formal, f"{top}_fv.sv"),
                               os.path.join(paths.mst_if_formal, f"{top}_fv_bind.sv")],
                    bind_module=f"{top}_fv_bind",
                    incdirs=[cfg_dir, paths.mst_if_formal],
                    max_time=max_time,
                    elab_opts=" ".join(elab),
                )
                jobs.append(job)
    return jobs


def formal_flow(paths, protos, langs, max_time, traces, n_jobs, rtl=None):
    sys.path.insert(0, os.path.join(paths.common, "verification", "tools"))
    import claude_vcf as cv  # noqa: E402
    from concurrent.futures import ThreadPoolExecutor

    vcf = cv.find_vcf()
    if not vcf:
        line = "FAIL: formal  (vcf not found in PATH — VC Formal is a csun.edu tool)"
        print("  " + line)
        return [(False, line)]
    print(f"  Tool: {cv.vcf_version(vcf)}")
    waivers = cv.load_waivers(os.path.join(paths.mst_if_formal, "claude_mst_if_fv_waivers.txt"))
    jobs = formal_jobs(paths, cv, protos, langs, max_time, rtl)
    if rtl:
        print(f"  RTL override: {rtl}")
    print(f"  {len(jobs)} proofs, {max(1, n_jobs)} at a time, budget {max_time} each", flush=True)

    def one(job):
        run_dir = os.path.join(paths.work, "formal", job.name)
        r = cv.run_job(job, run_dir, waivers, traces=traces, vcf=vcf)
        line = cv.summary_line(r).replace(": ", ": formal ", 1)
        detail = [f"      FAILING {p.kind} {p.name}: {why}" for p, why in r.failures]
        detail += [f"      waived  {p.kind} {p.name}: {why}" for p, why in r.waived]
        print("\n".join(["  " + line] + detail), flush=True)
        return r.passed, line

    with ThreadPoolExecutor(max_workers=max(1, n_jobs)) as ex:
        results = list(ex.map(one, jobs))      # results in job order
    return results


# ---------------------------------------------------------------------------
# Design Compiler and PrimeTime (csun.edu)
# ---------------------------------------------------------------------------

# Worst-case library of each PDK (the SAED EDKs ship one corner; SKY130's ASCII
# .libs are compiled to .db once by the shared build_sky130_libs.py cache).
SAED90_PDK = "/opt/ECE_Lib/SAED90nm_EDK_10072017/SAED90_EDK/SAED_EDK90nm"
SAED32_EDK = "/opt/ECE_Lib/SAED32_EDK"
SAED14_EDK = "/opt/ECE_Lib/SAED14nm_EDK_03_2025"
PDKS = {
    "saed90": f"{SAED90_PDK}/Digital_Standard_cell_Library/synopsys/models/saed90nm_max.db",
    "saed32": f"{SAED32_EDK}/lib/stdcell_rvt/db_nldm/saed32rvt_ss0p95v125c.db",
    "saed14": f"{SAED14_EDK}/SAED14nm_EDK_STD_RVT/liberty/nldm/base/saed14rvt_base_ss0p72v125c.db",
    "sky130": None,     # from build_sky130_libs (SKY130_SYNTH_CORNER)
}
DC_TIMEOUT_S = 3600
_SLACK_RE = re.compile(r"slack \((MET|VIOLATED)[^)]*\)\s+([-\d.]+)")


def sky130_dbs(paths):
    """{corner: db} for SKY130 (compiled with lc_shell on first use), or None."""
    sys.path.insert(0, os.path.join(paths.common, "synthesis", "designcompiler"))
    import build_sky130_libs  # noqa: E402
    return build_sky130_libs.ensure_sky130_dbs(build_sky130_libs.SKY130_PDK), build_sky130_libs


def variant_names(protos):
    return [f"claude_{p}_mst_if{sfx}" for sfx in ("", "_vhdl") for p in protos]


def run_parallel(fn, items, jobs):
    from concurrent.futures import ThreadPoolExecutor
    with ThreadPoolExecutor(max_workers=max(1, jobs)) as ex:
        return list(ex.map(fn, items))


def dc_flow(paths, protos, pdks, jobs):
    if not shutil.which("dc_shell"):
        return [(False, "FAIL: dc  (dc_shell not in PATH — Design Compiler is a csun.edu tool)")]
    tcl = os.path.join(paths.common, "synthesis", "mst_if", "designcompiler", "synth.tcl")
    libs = dict(PDKS)
    if "sky130" in pdks:
        dbs, b = sky130_dbs(paths)
        libs["sky130"] = dbs[b.SKY130_SYNTH_CORNER] if dbs else None

    def one(pdk):
        out = fresh_dir(os.path.join(paths.work, "dc", pdk))
        run_dir = fresh_dir(os.path.join(out, "run"))
        log = os.path.join(out, "dc.log")
        if not libs[pdk] or not os.path.isfile(libs[pdk]):
            return [(False, f"FAIL: dc {pdk}  (library not found: {libs[pdk]})")]
        env = dict(os.environ, MST_PDK=pdk, MST_LIB=libs[pdk], MST_OUT_DIR=out,
                   MST_PROTOS=" ".join(protos), IP_COMMON_PATH=paths.common)
        print(f"  [dc/{pdk}] running ...", flush=True)
        rc, text = run(["dc_shell", "-f", tcl], run_dir, log, timeout=DC_TIMEOUT_S, env=env)
        done = rc == 0 and "Synthesis complete" in text
        lines = []
        for name in variant_names(protos):
            lines.append(judge_dc(out, pdk, name, done, text))
        for ok, line in lines:
            print("  " + line, flush=True)
        return lines

    return [r for rs in run_parallel(one, pdks, jobs) for r in rs]


# Design-rule violators in report_constraint -all_violators (shared with the sram and
# bus_matrix STA flows): IP/common/synthesis/designcompiler/drv_check.py.
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..",
                                "synthesis", "designcompiler"))
from drv_check import DRV_SECTIONS, count_drv_violations  # noqa: E402,F401


def judge_dc(out, pdk, name, done, log_text, macro_net_re="", macro_cell_re="", dft_ok=(),
             no_paths=False):
    """macro_net_re / macro_cell_re (component SRAM variants, verify_comp.py): design-rule
    rows on nets driven by vendor SRAM macro pins, and dft_drc TEST-451 black boxes that are
    SRAM macros, are not counted (the sram rule: macro-pin limits are left to physical
    design, IP/system/sram/synthesis/known_issues.md). dft_ok: accepted dft_drc findings,
    see judge_dft_drc. no_paths: a netlist without timing paths (claude_clk_pll, the PLL
    macro's pin model) passes timing with no slack reported (DC: "No paths."), but fails on
    any SDC command error (UID / CMD / SEL / UIO) in the DC log."""
    rpt = lambda kind: os.path.join(out, "reports", f"{name}_{kind}.rpt")  # noqa: E731
    netlist = os.path.join(out, "netlists", f"{name}.v")
    if not done or not os.path.isfile(netlist) or not os.path.isfile(rpt("checks")):
        errs = [l for l in log_text.splitlines() if l.startswith(("Error", "ERROR"))]
        return (False, f"FAIL: dc {pdk} {name}  (no netlist" +
                (f"; {errs[0].strip()}" if errs else "") + ")")
    with open(rpt("checks")) as fh:
        checks = dict(l.split() for l in fh if l.strip())
    with open(rpt("timing")) as fh:
        slacks = [(m.group(1), float(m.group(2))) for m in _SLACK_RE.finditer(fh.read())]
    with open(rpt("area")) as fh:
        area_text = fh.read()
    area = re.search(r"Total cell area:\s*([\d.]+)", area_text)
    cells = re.search(r"Number of cells:\s*(\d+)", area_text)
    ffs = re.search(r"Number of sequential cells:\s*(\d+)", area_text)
    wns = min(s for _, s in slacks) if slacks else None
    met = (bool(slacks) or no_paths) and all(m == "MET" for m, _ in slacks)
    latches, in2out = int(checks.get("LATCHES", -1)), int(checks.get("IN2OUT", -1))
    with open(rpt("constraint")) as fh:
        drv_text = fh.read()
    if macro_net_re and os.path.isfile(rpt("macro_nets")):
        # Nets on SRAM macro pins as synth.tcl lists them, and the macro pins themselves.
        with open(rpt("macro_nets")) as fh:
            nets = [l.strip() for l in fh if l.strip()]
        macro_net_re = "|".join([macro_net_re, r"u_prim[^/]*/[^/]+$"]
                                + [f"^{re.escape(n)}$" for n in nets])
    drv = count_drv_violations(drv_text, macro_net_re)
    dft_bad, dft_note = judge_dft_drc(rpt("dft_drc"), macro_cell_re, dft_ok)
    # With no timing paths, no slack exposes a constraint that did not take: any SDC
    # command error in the log fails (claude_clk_pll, UID-251 seen 2026-12-22).
    sdc_errs = ([l.strip() for l in log_text.splitlines()
                 if re.match(r"Error: .*\((UID|CMD|SEL|UIO)-\d+\)", l)] if no_paths else [])
    ok = (met and latches == 0 and in2out == 0 and drv == 0 and not dft_bad
          and not sdc_errs)
    why = [] if ok else [w for w, bad in ((f"SDC error: {sdc_errs[0] if sdc_errs else ''}",
                                           bool(sdc_errs)),
                                          ("timing VIOLATED", not met),
                                          (f"{drv} constraint violators", drv != 0),
                                          (f"{latches} latches", latches != 0),
                                          (f"{in2out} input-to-output paths", in2out != 0),
                                          (dft_note, dft_bad)) if bad]
    return _dc_line(ok, pdk, name, cells, ffs, area, wns, why, dft_note, no_paths)


def judge_dft_drc(path, macro_cell_re="", dft_ok=()):
    """(failed, note) from synth.tcl's <name>_dft_drc.rpt (pre-scan dft_drc).

    Gate (synthesis.md "DFT"): zero DRC violations and every flop a valid scan
    cell. No DFT Compiler license: SKIPPED, not a failure (the rule's fallback
    is the SpyGlass DFT goal; these adapters have no test ports to check).
    dft_ok: [(class, cell regex)] accepted by a user decision (verify_comp.py "dc_dft_ok"):
    passes when every violation is of an accepted class and every flop with a violation
    matches that class's regex (claude_clk_div odd N: D14 on the half-period copy b_q)."""
    if not os.path.isfile(path):
        return True, "no dft_drc report"
    with open(path, errors="replace") as fh:
        text = fh.read()
    if "DFT DRC: SKIPPED" in text:
        return False, "dft_drc SKIPPED"
    viol = re.search(r"Total violations:\s*(\d+)", text)
    # "1 out of 9 sequential cells have violations" / "0 out of 1 sequential cell has
    # violations" (a design with one flop, e.g. claude_clk_div N = 2).
    seq = re.search(r"(\d+) out of (\d+) sequential cells? (?:has|have) violations", text)
    if viol and not seq and "There are no sequential cells in this design" in text:
        # A purely combinational design (e.g. claude_apb_if_err): nothing to scan. Its
        # only possible finding is D8 "clock cannot capture data" (no flop to capture
        # into); any other violation class still fails.
        classes = set(re.findall(r"^\s*\d+ .*\((\w+)\)\s*$", text.split("DRC Report", 1)[-1],
                                 re.MULTILINE))
        if classes <= {"D8"}:
            return False, "dft_drc n/a (no sequential cells; D8 only)"
        return True, f"dft_drc violations {sorted(classes)} in a design without flops"
    # A clock cell (claude_clk_*, 2026-12-21): its only sequential cells are library
    # integrated clock-gating cells, nothing to scan ("N out of N sequential cell(s)
    # has / have violations", each listed as "is a clock gating cell"). As the purely
    # combinational case: D8 "clock cannot capture data" is the only finding allowed.
    n_cg = len(re.findall(r"is a clock gating cell", text))
    if viol and seq and int(seq.group(1)) == int(seq.group(2)) and n_cg > 0:
        classes = set(re.findall(r"^\s*\d+ .*\((\w+)\)\s*$", text.split("DRC Report", 1)[-1]
                                 .split("Sequential Cell Report", 1)[0], re.MULTILINE))
        if classes <= {"D8"}:
            return False, "dft_drc n/a (clock-gating cells only; D8 only)"
        return True, f"dft_drc violations {sorted(classes)} in a clock cell"
    if not viol or not seq:
        return True, "dft_drc report unreadable"
    nv, nbad, nseq = int(viol.group(1)), int(seq.group(1)), int(seq.group(2))
    summary = text.split("DRC Report", 1)[-1].split("Sequential Cell Report", 1)[0]
    # Clock gating (synthesis.md, new IP; first: fifo_sync_<proto>, 2026-12-08): each gate's
    # test enable is scan_en_i | test_mode_i, so with test_mode_i Constant 1 the gate's latch
    # is constant 1 (TEST-505): the gate is held open in test mode, as the DFT rule wants.
    # Not counted when every cell reported for TEST-505 is a clock-gate latch (DC names them
    # clk_gate_<register>/latch); such a latch is not a flop to scan either.
    n505 = sum(int(n) for n in re.findall(r"^\s*(\d+) .*\(TEST-505\)\s*$", summary, re.MULTILINE))
    cg_note = ""
    if n505:
        cells = []
        for m in re.finditer(r"Warning: Cell (\S+) has constant [01] value\. \(TEST-505\)\s*\n"
                             r"(?:Information: Cells with this violation :(.*?)\. \(TEST-283\))?",
                             text, re.S):
            cells += [m.group(1)] + [c.strip() for c in (m.group(2) or "").split(",") if c.strip()]
        cells = set(cells)
        if (len(cells) == n505 and n505 <= nbad
                and all(re.search(r"(?:^|/)clk_gate_[^/]*/latch$", c) for c in cells)):
            nv, nbad, nseq = nv - n505, nbad - n505, nseq - n505
            summary = re.sub(r"^\s*\d+ .*\(TEST-505\)\s*$", "", summary, flags=re.MULTILINE)
            cg_note = f" ({n505} clock-gate latches held open in test mode, TEST-505)"
    if nv and not nbad and macro_cell_re:
        # SRAM macros have no test model: each is one TEST-451 "unknown (black box)"
        # violation. Not counted when every violation is TEST-451 and every cell listed
        # for it (TEST-283) is an SRAM macro instance.
        classes = re.findall(r"^\s*(\d+) .*\((TEST-\d+)\)\s*$", summary, re.MULTILINE)
        cells = []
        for m in re.finditer(r"\(TEST-451\)\s*\n(?:Information: Cells with this violation :"
                             r"(.*?)\. \(TEST-283\))?", text):
            cells += [c.strip() for c in (m.group(1) or "").split(",") if c.strip()]
        rx = re.compile(macro_cell_re)
        if (classes and all(t == "TEST-451" for _, t in classes)
                and sum(int(n) for n, _ in classes) == nv
                and len(set(cells)) == nv and all(rx.search(c) for c in cells)):
            return False, (f"dft_drc 0 violations outside {nv} SRAM macros (TEST-451), "
                           f"{nseq}/{nseq} scan-ready{cg_note}")
    if nv and dft_ok:
        by_class = re.findall(r"^\s*(\d+) .*\((\w+)\)\s*$", summary, re.MULTILINE)
        bad_cells = re.findall(r"^\s{6,}([^\s*][^\s]*)\s*$", text.split(
            "SEQUENTIAL CELLS WITH VIOLATIONS", 1)[-1].split("SEQUENTIAL CELLS WITHOUT", 1)[0],
            re.MULTILINE) if "SEQUENTIAL CELLS WITH VIOLATIONS" in text else []
        allowed = dict(dft_ok)
        if (by_class and all(k in allowed for _, k in by_class)
                and sum(int(n) for n, _ in by_class) == nv
                and len(bad_cells) == nbad
                and all(any(re.search(allowed[k], c) for _, k in by_class) for c in bad_cells)):
            kinds = ", ".join(sorted({k for _, k in by_class}))
            return False, (f"dft_drc {nv} accepted ({kinds}: {', '.join(bad_cells)}), "
                           f"{nseq - nbad}/{nseq} scan-ready{cg_note}")
    if not nv and nbad:
        # A clock cell with flops and library clock-gating cells (claude_clk_mux2,
        # 2026-12-22): no violation, and the only "sequential cells with violations" are
        # the gates ("2 cells are clock gating cells"): not flops to scan.
        m = re.search(r"^\s*\*\s+(\d+) cells? (?:are|is a) clock gating cells?\s*$", text,
                      re.MULTILINE)
        if m and int(m.group(1)) == nbad:
            return False, (f"dft_drc 0 violations, {nseq - nbad}/{nseq - nbad} flops "
                           f"scan-ready, {nbad} library clock-gating cells{cg_note}")
    if nv or nbad:
        return True, f"dft_drc {nv} violations, {nbad}/{nseq} flops not scannable{cg_note}"
    return False, f"dft_drc 0 violations, {nseq}/{nseq} scan-ready{cg_note}"


def _dc_line(ok, pdk, name, cells, ffs, area, wns, why, dft_note="", no_paths=False):
    g = lambda m: m.group(1) if m else "?"  # noqa: E731
    w = f"{wns:+.3f}" if wns is not None else ("none" if no_paths else "?")
    dft = f", {dft_note}" if dft_note and ok else ""
    return (ok, f"{'PASS' if ok else 'FAIL'}: dc {pdk} {name}  cells {g(cells)}, FFs {g(ffs)}, "
                f"area {g(area)}, WNS {w} ns{dft}" + (f"  ({', '.join(why)})" if why else ""))


def sta_targets(paths, pdks):
    """[(target, netlist PDK, library)]: SAED at their corner, SKY130 at ss / tt / ff."""
    targets = [(pk, pk, PDKS[pk]) for pk in pdks if pk != "sky130"]
    if "sky130" in pdks:
        dbs, _ = sky130_dbs(paths)
        for corner, db in (dbs or {}).items():
            targets.append((corner, "sky130", db))
        if not dbs:
            targets.append(("sky130", "sky130", None))
    return targets


def sta_flow(paths, protos, pdks, jobs):
    if not shutil.which("pt_shell"):
        return [(False, "FAIL: sta  (pt_shell not in PATH — PrimeTime is a csun.edu tool)")]
    tcl = os.path.join(paths.common, "synthesis", "mst_if", "primetime", "sta.tcl")
    names = variant_names(protos)

    def one(t):
        target, pdk, lib = t
        out = fresh_dir(os.path.join(paths.work, "sta", target))
        run_dir = fresh_dir(os.path.join(out, "run"))
        if not lib or not os.path.isfile(lib):
            return [(False, f"FAIL: sta {target}  (library not found: {lib})")]
        env = dict(os.environ, PT_TARGET=target, PT_LIB=lib,
                   PT_NET_DIR=os.path.join(paths.work, "dc", pdk, "netlists"),
                   PT_RPT_DIR=os.path.join(out, "reports"), PT_VARIANTS=" ".join(names))
        print(f"  [sta/{target}] running ...", flush=True)
        rc, text = run(["pt_shell", "-f", tcl], run_dir, os.path.join(out, "pt.log"),
                       timeout=DC_TIMEOUT_S, env=env)
        done = "PrimeTime STA complete" in text
        lines = [judge_sta(out, target, n, done) for n in names]
        for ok, line in lines:
            print("  " + line, flush=True)
        return lines

    return [r for rs in run_parallel(one, sta_targets(paths, pdks), jobs) for r in rs]


def count_violated(text, exclude=""):
    """(counted, excluded) VIOLATED rows of a report_constraint -all_violators report.
    exclude: regex on the row's pin / net name (on the row, or alone on the line before it
    when the name is long); matching rows are counted apart."""
    rx = re.compile(exclude) if exclude else None
    n = x = 0
    name = ""
    for line in text.splitlines():
        f = line.split()
        if "(VIOLATED" in line:
            if f and not re.fullmatch(r"-?[\d.]+", f[0]):
                name = f[0]
            if rx and name and rx.search(name):
                x += 1
            else:
                n += 1
            name = ""
        elif len(f) == 1 and not f[0].startswith("-"):
            name = f[0]
    return n, x


def judge_sta(out, target, name, done, macro_pin_re="", no_paths=False):
    """macro_pin_re (component SRAM variants, verify_comp.py): violators on vendor SRAM
    macro pins are not counted (the sram rule, column mDRV of its STA report). no_paths: a
    netlist without timing paths (claude_clk_pll) passes with no setup / hold group; the
    violator count and check_timing still apply."""
    rdir = os.path.join(out, "reports")
    qor_p = os.path.join(rdir, f"{name}_qor.rpt")
    if not done or not os.path.isfile(qor_p):
        return (False, f"FAIL: sta {target} {name}  (no report; see {out}/pt.log)")
    with open(qor_p) as fh:
        qor = fh.read()
    setup = hold = None
    # One section per path group and analysis type; setup and hold kept apart.
    for kind, body in re.findall(r"Timing Path Group '[^']*' \((max_delay/setup|min_delay/hold)\)"
                                 r"(.*?)(?=Timing Path Group|\Z)", qor, re.S):
        m = re.search(r"Critical Path Slack:\s*(-?[\d.]+)", body)
        if not m:
            continue
        v = float(m.group(1))
        # A slack PrimeTime prints as -0.000 is negative (a violator below the print
        # resolution); float() gives -0.0, which "< 0" would call met (2026-12-21).
        if v == 0 and m.group(1).startswith("-"):
            v = -1e-9
        if kind.startswith("max"):
            setup = v if setup is None else min(setup, v)
        else:
            hold = v if hold is None else min(hold, v)
    with open(os.path.join(rdir, f"{name}_constraint.rpt")) as fh:
        viol, mviol = count_violated(fh.read(), macro_pin_re)
    with open(os.path.join(rdir, f"{name}_check_timing.rpt")) as fh:
        ct = fh.read()
    # Any check_timing warning fails (unconstrained endpoints, no clock, missing
    # input delays, loops, ...); a clean run prints only Information lines.
    ct_warn = sum(1 for l in ct.splitlines() if l.lstrip().startswith("Warning:"))
    s_bad = setup is None and not no_paths or setup is not None and setup < 0
    h_bad = hold is None and not no_paths or hold is not None and hold < 0
    ok = not s_bad and not h_bad and viol == 0 and ct_warn == 0
    f = lambda v: f"{v:+.3f}" if v is not None else ("none" if no_paths else "?")  # noqa: E731
    why = [w for w, bad in (("setup", s_bad), ("hold", h_bad),
                            (f"{viol} violators", viol != 0),
                            (f"{ct_warn} check_timing warnings", ct_warn != 0)) if bad]
    return (ok, f"{'PASS' if ok else 'FAIL'}: sta {target} {name}  setup {f(setup)} ns, "
                f"hold {f(hold)} ns, violators {viol}"
                + (f" (+{mviol} on SRAM macro pins)" if mviol else "")
                + (f"  ({', '.join(why)})" if why else ""))


# ---------------------------------------------------------------------------
# System test: two master adapters -> bus_matrix -> four slave adapters
# ---------------------------------------------------------------------------

SYS_LANGS = [("sv", "sv"), ("vhdl", "vhdl"), ("sv", "vhdl"), ("vhdl", "sv")]  # (adapters, bus_matrix)
# Simulators with a system-test runner (run_sys). Icarus and Verilator run SV adapters + SV
# bus_matrix only (no VHDL).
SYS_SIMS = ["icarus", "verilator", "xsim", "modelsim", "vcs", "xcelium"]


def bus_matrix_files(paths, proto, lang):
    """The signed-off bus_matrix_<proto> in compile order (as sim_bus_matrix.py)."""
    ext = "sv" if lang == "sv" else "vhd"
    d = os.path.normpath(os.path.join(paths.common, "..", "interface", "bus_matrix", "design",
                                      "rtl", "verilog" if lang == "sv" else "vhdl"))
    return [os.path.join(d, f"{n}.{ext}") for n in
            ("bus_matrix_pkg", "bus_matrix_decoder", "bus_matrix_arb", "bus_matrix_core",
             f"bus_matrix_{proto}_tgt", f"bus_matrix_{proto}_ini", f"bus_matrix_{proto}")]


def run_sys(paths, sim, proto, alang, blang, wdir, rtl=None):
    top = f"tb_sys_{proto}"
    log = os.path.join(wdir, "sim.log")
    sysdir = os.path.join(paths.mst_if, "sys")
    adapters = [rtl or paths.rtl(f"claude_{proto}_mst_if", alang),
                paths.rtl(f"claude_{proto}_mem_if", alang)]
    bm = bus_matrix_files(paths, proto, blang)
    sv = [f for f in adapters + bm if f.endswith(".sv")]
    vhdl = [f for f in bm + adapters if f.endswith(".vhd")]      # bus_matrix_pkg first
    bench = [os.path.join(paths.models, "claude_mem_model.sv"), os.path.join(sysdir, f"{top}.sv")]
    if sim == "vcs":
        with open(os.path.join(wdir, "synopsys_sim.setup"), "w") as fh:
            fh.write("WORK > DEFAULT\nDEFAULT : ./work_lib\n")
        os.makedirs(os.path.join(wdir, "work_lib"), exist_ok=True)
        if vhdl:
            rc, _ = run(["vhdlan", "-full64", "-vhdl08"] + vhdl, wdir, log)
            if rc != 0:
                return False, "vhdlan failed"
        rc, _ = run(["vlogan", "-full64", "-sverilog", "-timescale=1ns/1ps", "+incdir+" + sysdir]
                    + sv + bench, wdir, log)
        if rc != 0:
            return False, "vlogan failed"
        rc, _ = run(["vcs", "-full64", "-timescale=1ns/1ps", top, "-o", os.path.join(wdir, "simv")],
                    wdir, log)
        if rc != 0:
            return False, "vcs elaboration failed"
        run([os.path.join(wdir, "simv")], wdir, log, timeout=SIM_TIMEOUT_S)
        return judge_sim(log, top)
    if sim == "xcelium":
        cmd = ["xrun", "-64", "-timescale", "1ns/1ps", "-sv", "-incdir", sysdir]
        if vhdl:
            cmd += ["-v200x", "-inc_v200x_pkg"] + vhdl
        rc, _ = run(cmd + sv + bench + ["-top", top], wdir, log, timeout=SIM_TIMEOUT_S)
        ok, why = judge_sim(log, top)
        if ok and rc != 0:
            return False, f"xrun exit code {rc}"
        return ok, why
    if sim == "icarus":
        if vhdl:
            return None, "Icarus has no VHDL"
        vvp = os.path.join(wdir, "sim.vvp")
        rc, _ = run(["iverilog", "-g2012", "-I", sysdir, "-o", vvp] + sv + bench, wdir, log)
        if rc != 0:
            return False, "iverilog compile failed"
        run(["vvp", "-n", vvp], wdir, log, timeout=SIM_TIMEOUT_S)
        return judge_sim(log, top)
    if sim == "verilator":
        if vhdl:
            return None, "Verilator has no VHDL"
        # No C++ function / file splitting: Verilator 5.043 then emits fork-join code that
        # does not compile (`__Vfork_N__sync` not declared) for sys_tests.sv's forks.
        exe = verilator_build(top, sv + bench, [sysdir], [], wdir, log,
                              extra=["--output-split-cfuncs", "0", "--output-split", "0"])
        if exe is None:
            return False, "verilator build failed"
        run([exe], wdir, log, timeout=SIM_TIMEOUT_S)
        return judge_sim(log, top)
    if sim == "xsim":
        if vhdl:
            rc, _ = run(["xvhdl", "-2008"] + vhdl, wdir, log)
            if rc != 0:
                return False, "xvhdl failed"
        rc, _ = run(["xvlog", "-sv", "-i", sysdir] + sv + bench, wdir, log)
        if rc != 0:
            return False, "xvlog failed"
        # --O0 and -timescale as run_xsim (xelab optimizer time; RTL without `timescale).
        rc, _ = run(["xelab", "-debug", "off", "--O0", "-timescale", "1ns/1ps", top,
                     "-s", "snap"], wdir, log)
        if rc != 0:
            return False, "xelab failed"
        run(["xsim", "snap", "-R"], wdir, log, timeout=SIM_TIMEOUT_S)
        return judge_sim(log, top)
    if sim == "modelsim":
        run(["vlib", "work"], wdir, log)
        if vhdl:
            rc, _ = run(["vcom", "-2008", "-quiet"] + vhdl, wdir, log)
            if rc != 0:
                return False, "vcom failed"
        rc, _ = run(["vlog", "-sv", "-quiet", "-timescale", "1ns/1ps", "+incdir+" + sysdir]
                    + sv + bench, wdir, log)
        if rc != 0:
            return False, "vlog failed"
        run(["vsim", "-c", "-quiet", "-t", "1ps", "-do", "run -all; quit -f", top], wdir, log,
            timeout=SIM_TIMEOUT_S)
        return judge_sim(log, top)
    return None, f"{sim}: system test not wired up for this simulator"


def sys_flow(paths, protos, sims, jobs, rtl=None, langs=None):
    runs, results = [], []
    for sim in sims:
        tool = SIMS.get(sim, (sim, None))[0]
        if sim not in SYS_SIMS:
            results.append((None, f"SKIPPED: sys {sim}  (no system-test runner for {sim})"))
            continue
        if not shutil.which(tool):
            results.append((None, f"SKIPPED: sys {sim}  ({tool} not in PATH)"))
            continue
        for proto in protos:
            for alang, blang in SYS_LANGS:
                if sim in ("icarus", "verilator") and (alang, blang) != ("sv", "sv"):
                    continue                  # no VHDL: SV adapters + SV bus_matrix only
                if rtl and alang not in (langs or LANGS):
                    continue                  # --rtl replaces the master adapter of one language
                runs.append((sim, proto, alang, blang))
    for _, line in results:
        print("  " + line)

    def one(r):
        sim, proto, alang, blang = r
        wdir = fresh_dir(os.path.join(paths.work, "sys", sim, proto, f"{alang}_{blang}"))
        ok, why = run_sys(paths, sim, proto, alang, blang, wdir, rtl)
        line = (f"{'PASS' if ok else 'FAIL'}: sys {sim}/{proto}/adapters-{alang}_bus_matrix-{blang}"
                + ("" if ok else f"  ({why})"))
        print("  " + line, flush=True)
        return ok, line

    return results + run_parallel(one, runs, jobs)


# ---------------------------------------------------------------------------
# Gate-level simulation (csun.edu, VCS)
# ---------------------------------------------------------------------------

# Standard-cell simulation models (as sim_sram.py). SAED14's cells wrap "_func"
# UDPs from companion *_udp.v files. SKY130: primitives.v is compiled from a copy
# with `default_nettype wire (its non-ANSI UDP ports fail under `default_nettype
# none), sky130_fd_sc_hd.v is a -v library (an unused cell references an
# undeclared VPWR). SAED90's SSR flip-flop models disagree with the liberty;
# pdk_cell_models.cell_files() supplies corrected copies.
GLS_CELLS = {
    "saed90": {"cells": [f"{SAED90_PDK}/Digital_Standard_cell_Library/verilog/saed90nm.v"]},
    "saed32": {"cells": [f"{SAED32_EDK}/lib/stdcell_rvt/verilog/saed32nm.v"]},
    "saed14": {"cells": [f"{SAED14_EDK}/SAED14nm_EDK_STD_RVT/verilog/{d}/saed14rvt_{d}{s}.v"
                         for d in ("base", "cg", "dlvl", "iso") for s in ("", "_udp")]},
    "sky130": {"cells": [], "nettype_wire": ["primitives.v"], "v_libs": ["sky130_fd_sc_hd.v"]},
}
# Bench parameters matching the netlists (RTL defaults): the AHB bench's own
# default is HAS_HNONSEC = 1, the adapter's is 0.
GLS_TB_PARAMS = {"apb": {}, "ahb": {"HAS_HWSTRB": 1, "HAS_HNONSEC": 0}, "axi4l": {}, "wb": {}}
GLS_TIMEOUT_S = 3600


def gls_cell_files(paths, pdk, wdir):
    """(compile files, -v library args) for a PDK's standard cells."""
    sys.path.insert(0, os.path.join(paths.common, "verification", "tools"))
    import pdk_cell_models  # noqa: E402
    cfg = GLS_CELLS[pdk]
    cells = pdk_cell_models.cell_files(pdk, wdir) or list(cfg["cells"])
    sky = os.path.join(os.environ.get("CLAUDE_SKY130_PDK_PATH", ""), "libs.ref",
                       "sky130_fd_sc_hd", "verilog")
    for name in cfg.get("nettype_wire", []):
        dst = os.path.join(wdir, "nettype_wire_" + name)
        with open(os.path.join(sky, name)) as fh, open(dst, "w") as out:
            out.write(fh.read().replace("`default_nettype none", "`default_nettype wire"))
        cells.append(dst)
    v_libs = []
    for name in cfg.get("v_libs", []):
        v_libs += ["-v", os.path.join(sky, name)]
    return cells, v_libs


def run_gls(paths, proto, lang, pdk, sdf, wdir):
    top = f"tb_claude_{proto}_mst_if"
    name = f"claude_{proto}_mst_if{'_vhdl' if lang == 'vhdl' else ''}"
    tag = f"gls{'' if sdf else '-nosdf'} {pdk} {name}"
    net_dir = os.path.join(paths.work, "dc", pdk, "netlists")
    netlist = os.path.join(net_dir, f"{name}.v")
    sdf_file = os.path.join(net_dir, f"{name}.sdf")
    if not os.path.isfile(netlist) or (sdf and not os.path.isfile(sdf_file)):
        return (False, f"FAIL: {tag}  (netlist / SDF not found; run --dc first)")
    log = os.path.join(wdir, "sim.log")
    try:
        cells, v_libs = gls_cell_files(paths, pdk, wdir)
    except OSError as e:
        return (False, f"FAIL: {tag}  (cell models: {e})")
    missing = [f for f in cells + v_libs[1::2] if not os.path.isfile(f)]
    if missing:
        return (False, f"FAIL: {tag}  (cell models not found: {missing[0]})")
    params = [f"-pvalue+{top}.{k}={v}" for k, v in GLS_TB_PARAMS[proto].items()]
    simv = os.path.join(wdir, "simv")
    # The slave adapter and the memory model stay RTL (SV); only the DUT is gates.
    cmd = (["vcs", "-full64", "-sverilog", "-timescale=1ns/1ps", "-o", simv,
            "+notimingcheck", "+neg_tchk", "+vcs+initreg+random",
            "+incdir+" + paths.tb, "+define+MST_POSTSYN"]
           + (["-sdf", f"typ:{top}.u_dut:{sdf_file}"] if sdf else ["+delay_mode_zero"])
           + params + cells + [netlist, paths.rtl(f"claude_{proto}_mem_if", "sv")]
           + paths.tb_sources(proto) + v_libs + ["-top", top])
    rc, out = run(cmd, wdir, log, timeout=GLS_TIMEOUT_S)
    if rc != 0:
        errs = [l for l in out.splitlines() if l.startswith("Error-")]
        return (False, f"FAIL: {tag}  (compile failed" + (f": {errs[0]}" if errs else "") + ")")
    if sdf and not re.search(r"SDF annotation|annotat", out, re.I):
        return (False, f"FAIL: {tag}  (no SDF annotation reported by VCS)")
    sdf_err = [l for l in out.splitlines() if re.match(r"\s*Error-\[SDF", l)]
    if sdf_err:
        return (False, f"FAIL: {tag}  ({sdf_err[0].strip()})")
    # Every gate-level flop starts at 0 (no X before the first reset edge).
    run([simv, "+vcs+initreg+0"], wdir, log, timeout=GLS_TIMEOUT_S)
    ok, why = judge_sim(log, top)
    with open(log, errors="replace") as fh:
        m = re.search(r"\[mst_if\] requests (\d+), responses (\d+), errors (\d+)", fh.read())
    stats = f"  ({m.group(1)} requests, {m.group(3)} errors)" if m and ok else ""
    return (ok, f"{'PASS' if ok else 'FAIL'}: {tag}" + (stats if ok else f"  ({why})"))


def gls_flow(paths, protos, pdks, jobs, sdf=True):
    if not shutil.which("vcs"):
        return [(False, "FAIL: gls  (vcs not in PATH — gate-level simulation runs on csun.edu)")]
    runs = [(pdk, proto, lang) for pdk in pdks for lang in LANGS for proto in protos]

    def one(r):
        pdk, proto, lang = r
        wdir = fresh_dir(os.path.join(paths.work, "gls" if sdf else "gls_nosdf",
                                      pdk, f"{proto}_{lang}"))
        res = run_gls(paths, proto, lang, pdk, sdf, wdir)
        print("  " + res[1], flush=True)
        return res

    return run_parallel(one, runs, jobs)


# ---------------------------------------------------------------------------
# FPGA synthesis (smoke test: the adapters build in both vendors' tools)
# ---------------------------------------------------------------------------

def fpga_flow(paths, protos):
    results = []
    for proto in protos:
        top = f"claude_{proto}_mst_if"
        for lang in ("sv", "vhdl"):
            src = paths.rtl(top, lang)
            if shutil.which("vivado"):
                w = fresh_dir(os.path.join(paths.work, "fpga", "vivado", f"{top}_{lang}"))
                rd = f"read_verilog -sv {src}" if lang == "sv" else f"read_vhdl -vhdl2008 {src}"
                with open(os.path.join(w, "synth.tcl"), "w") as fh:
                    fh.write(f"{rd}\nsynth_design -top {top} -part xc7z010clg400-1 "
                             "-mode out_of_context\nreport_utilization -file util.rpt\n")
                log = os.path.join(w, "vivado.log")
                run(["vivado", "-mode", "batch", "-nojournal", "-nolog", "-source", "synth.tcl"],
                    w, log)
                with open(log, errors="replace") as fh:
                    ok = "synth_design completed successfully" in fh.read()
                results.append((ok, f"{'PASS' if ok else 'FAIL'}: synth vivado {top} ({lang})"))
            else:
                results.append((None, f"SKIPPED: synth vivado {top} ({lang})  (not in PATH)"))
            if shutil.which("quartus_map"):
                w = fresh_dir(os.path.join(paths.work, "fpga", "quartus", f"{top}_{lang}"))
                kind = ("SYSTEMVERILOG_FILE " + src) if lang == "sv" else \
                       ("VHDL_FILE " + src + " -hdl_version VHDL_2008")
                with open(os.path.join(w, "m.qsf"), "w") as fh:
                    fh.write('set_global_assignment -name FAMILY "Cyclone V"\n'
                             "set_global_assignment -name DEVICE 5CSEMA4U23C6\n"
                             f"set_global_assignment -name TOP_LEVEL_ENTITY {top}\n"
                             f"set_global_assignment -name {kind}\n")
                rc, _ = run(["quartus_map", "m"], w, os.path.join(w, "quartus.log"))
                results.append((rc == 0, f"{'PASS' if rc == 0 else 'FAIL'}: synth quartus {top} ({lang})"))
            else:
                results.append((None, f"SKIPPED: synth quartus {top} ({lang})  (not in PATH)"))
    for ok, line in results:
        print("  " + line, flush=True)
    return results


# ---------------------------------------------------------------------------

def main() -> int:
    common = guard_env()
    paths = Paths(common)

    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--sim", choices=list(SIMS) + ["local", "all", "none"], default="none")
    ap.add_argument("--lint", action="store_true")
    ap.add_argument("--formal", action="store_true", help="VC Formal (csun.edu)")
    ap.add_argument("--lang", choices=LANGS + ["all"], default="all",
                    help="formal: adapter language")
    ap.add_argument("--max-time", default="30M", help="VC Formal budget per proof")
    ap.add_argument("--jobs", type=int, default=3, help="formal proofs run at once")
    ap.add_argument("--traces", action="store_true", help="formal: FSDB counterexamples")
    ap.add_argument("--rtl", default=None,
                    help="formal / --sys: use this master-adapter file instead of the shipped one "
                         "(needs one --proto and --lang; used to check that the "
                         "harness catches a deliberately broken adapter)")
    ap.add_argument("--fpga", action="store_true", help="Vivado + Quartus synthesis smoke test")
    ap.add_argument("--uvm", action="store_true",
                    help="UVM tests (uvm_common.py): xsim / vcs per --sim, else whichever is in PATH")
    ap.add_argument("--dc", action="store_true", help="Design Compiler synthesis (csun.edu)")
    ap.add_argument("--sta", action="store_true", help="PrimeTime STA of the DC netlists (csun.edu)")
    ap.add_argument("--gls", action="store_true", help="gate-level simulation of the DC netlists")
    ap.add_argument("--sys", action="store_true", help="system test through bus_matrix")
    ap.add_argument("--no-sdf", action="store_true", help="--gls: zero-delay gates, no SDF")
    ap.add_argument("--pdk", default="all",
                    help="--dc / --sta: comma-separated PDKs (saed90,saed32,saed14,sky130)")
    ap.add_argument("--proto", choices=PROTOS + ["all"], default="all")
    ap.add_argument("--pair", choices=PAIRS + ["all"], default="all")
    ap.add_argument("--width", default=None,
                    help="comma-separated DATA_W values (default: 32,16,8; AXI4-Lite 32,64)")
    ap.add_argument("--coverage", action="store_true",
                    help="VCS code coverage of the DUT (with --sim vcs or all), urg reports")
    ap.add_argument("--clean", action="store_true", help="remove the work directory and exit")
    args = ap.parse_args()

    if args.clean:
        shutil.rmtree(paths.work, ignore_errors=True)
        print(f"Removed {paths.work}")
        return 0
    if args.sim == "none" and not (args.lint or args.formal or args.fpga or args.dc or args.sta
                                   or args.gls or args.sys or args.uvm):
        ap.error("nothing to do: give --sim, --lint, --fpga, --dc, --sta, --gls, --sys, --uvm "
                 "and/or --formal")
    pdks = list(PDKS) if args.pdk == "all" else args.pdk.split(",")
    for pk in pdks:
        if pk not in PDKS:
            ap.error(f"unknown PDK '{pk}' (choose from {', '.join(PDKS)})")

    protos = PROTOS if args.proto == "all" else [args.proto]
    pairs = PAIRS if args.pair == "all" else [args.pair]
    widths = [int(w) for w in args.width.split(",")] if args.width else None
    if args.sim == "local":
        sims = ["icarus", "verilator", "ghdl", "xsim", "modelsim"]
    elif args.sim == "all":
        sims = list(SIMS)
    elif args.sim == "none":
        sims = []
    else:
        sims = [args.sim]

    results = []
    if args.lint:
        print("=== Lint ===")
        results += lint_flow(paths, protos)
    if args.fpga:
        print("=== FPGA synthesis ===")
        results += fpga_flow(paths, protos)
    if args.dc:
        print("=== Design Compiler ===")
        results += dc_flow(paths, protos, pdks, args.jobs)
    if args.sta:
        print("=== PrimeTime STA ===")
        results += sta_flow(paths, protos, pdks, args.jobs)
    if args.gls:
        print("=== Gate-level simulation ===")
        results += gls_flow(paths, protos, pdks, args.jobs, sdf=not args.no_sdf)
    if args.sys:
        print("=== System test (bus_matrix) ===")
        langs = LANGS if args.lang == "all" else [args.lang]
        if args.rtl and (len(protos) != 1 or len(langs) != 1):
            ap.error("--rtl needs one --proto and one --lang")
        # The --sim selection (local, all, one simulator); without --sim, every system-test
        # simulator (SKIPPED when not in PATH).
        sys_sims = [s for s in (sims or SYS_SIMS) if s in SYS_SIMS]
        results += sys_flow(paths, protos, sys_sims, args.jobs,
                            rtl=os.path.abspath(args.rtl) if args.rtl else None, langs=langs)
    if args.uvm:
        print("=== UVM ===")
        import uvm_common as uc
        uvm_sims = [s for s in sims if s in uc.SIMS] or [
            "xsim" if shutil.which("xvlog") else "vcs"]
        for s in uvm_sims:
            results += uc.uvm_flow(paths.common,
                                   uc.mst_configs(protos, widths),
                                   LANGS if args.lang == "all" else [args.lang], s,
                                   jobs=max(args.jobs, 4))
            results += uc.mutant_flow(paths.common, ["mst_if"], s, jobs=max(args.jobs, 4))
    if args.coverage and "vcs" not in sims:
        ap.error("--coverage needs --sim vcs (or --sim all)")
    COVERAGE["on"] = args.coverage
    if sims:
        print("=== Simulation ===")
        results += sim_flow(paths, sims, protos, pairs, widths)
    if args.coverage:
        print("=== Code coverage ===")
        results += coverage_flow(paths, protos, args.jobs)
    if args.formal:
        print("=== Formal ===")
        langs = LANGS if args.lang == "all" else [args.lang]
        if args.rtl and (len(protos) != 1 or len(langs) != 1):
            ap.error("--rtl needs one --proto and one --lang")
        results += formal_flow(paths, protos, langs, args.max_time, args.traces, args.jobs,
                               rtl=os.path.abspath(args.rtl) if args.rtl else None)

    ran = [(ok, l) for ok, l in results if ok is not None]
    n_pass = sum(1 for ok, _ in ran if ok)
    stamp = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
    os.makedirs(paths.mst_if, exist_ok=True)
    with open(paths.results, "w") as fh:
        fh.write(f"# verify_mst_if.py {' '.join(sys.argv[1:])}  ({stamp})\n")
        for _, line in results:
            fh.write(line + "\n")
        fh.write(f"# {n_pass}/{len(ran)} PASS ({len(results) - len(ran)} skipped)\n")
    print(f"\n{n_pass}/{len(ran)} PASS, {len(results) - len(ran)} skipped "
          f"(summary in {paths.results})")
    return 0 if ran and n_pass == len(ran) else 1


if __name__ == "__main__":
    sys.exit(main())
