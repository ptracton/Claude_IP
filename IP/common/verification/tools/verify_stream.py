#!/usr/bin/env python3
"""verify_stream.py - Verify the shared claude stream components.

Components (IP/common/design/rtl/{verilog,vhdl}/), one list (COMPONENTS) so the
stream FIFO and the format converter join later:
  skid_buffer   claude_skid_buffer   spec .agents/IP_SPEC_skid_buffer.md

Each component has an SV bench and a pure-VHDL bench in
IP/common/verification/stream/tb/ built on the shared stream BFMs
(IP/common/verification/tasks/tasks_stream.sv, claude_stream_bfm_pkg.vhd):

  stream source BFM -> DUT -> stream sink BFM (+ the component's contract monitor)

Runs ("pairs", bench-DUT): sv-sv, sv-vhdl (SV bench, VHDL DUT), vhdl-vhdl
(pure-VHDL bench). Every run is the bench's directed tests and then a vector
pass: claude_stream_vec.py writes random vectors, the bench sends them with
random gaps / stalls and writes what the DUT delivered, and the two files are
compared bit-exactly.

  --sim icarus    sv-sv (Icarus has no VHDL)
  --sim verilator sv-sv (Verilator --binary --timing; no VHDL)
  --sim ghdl      vhdl-vhdl
  --sim xsim      sv-sv, sv-vhdl (Vivado xsim)
  --sim modelsim  sv-sv, sv-vhdl
  --sim vcs       sv-sv, sv-vhdl (csun.edu)
  --sim xcelium   sv-sv, sv-vhdl (csun.edu)
  --sim vcs_vhdl  vhdl-vhdl, the pure-VHDL bench on VCS-MX (csun.edu has no GHDL)
  --sim local     icarus + verilator + ghdl + xsim + modelsim (standard hosts)
  --sim all       every simulator found in PATH
  --set NAME,...  parameter sets (default: all of the component's SETS)
  --coverage      with --sim vcs (or all): VCS code coverage of the DUT, urg reports in
                  work/coverage/. Gate 1, every run: score after the reviewed waivers in
                  stream/coverage_waivers.txt >= 90. Gate 2, per component and DUT
                  language: all runs merged (urg -flex_merge modules) >= 90.
  --lint          Verilator -Wall (SV) and GHDL analysis + synthesis (VHDL) for every
                  parameter set, Yosys (SV, and VHDL through the GHDL plugin) on the
                  standard hosts; SpyGlass lint/lint_rtl per set on csun.edu
                  (stream/lint/spyglass/). Out-of-range parameters must stop
                  elaboration in both languages (Verilator + GHDL, or VCS).
  --formal        VC Formal (csun.edu): claude_stream_fv on both ports plus the
                  component's harness (stream/formal/), every FORMAL configuration,
                  SV and VHDL. --jobs, --max-time, --traces as verify_mst_if.py.
  --mutants       broken copies of the SV RTL (MUTANTS): each must fail formal
                  (default configuration) and the VCS simulation (default set).
  --dc            Design Compiler (csun.edu), the component's DC variants, SV and
                  VHDL, SAED90 / SAED32 / SAED14 / SKY130 (--pdk), 100 MHz. PASS =
                  timing met, no design-rule violators, no latches, no
                  input-to-output path, clean pre-scan dft_drc.
  --sta           PrimeTime STA of those netlists (SKY130 at ss / tt / ff).
  --gls           gate-level simulation (VCS) of every netlist with the SV bench
                  (tests only), with DC's SDF (+notimingcheck); --no-sdf: zero delay.
  --uvm           UVM tests (uvm_common.py, stream/uvm/): the shared stream source / sink
                  agents (tasks/uvm/), scoreboard and coverage, every parameter set, SV
                  and VHDL DUT, five tests each, plus the UVM mutants (each must fail a
                  test); xsim on the standard hosts, VCS on csun.edu (--sim picks)
  --fpga          out-of-context Vivado (xc7z010) and Quartus (5CSEMA4U23C6)
                  synthesis of every component, SV and VHDL, when the tools are in PATH.

Requires IP_COMMON_PATH (source any IP's setup.sh). Results: one line per run on
the console and in IP/common/verification/stream/results.log. Work files go to
IP/common/verification/stream/work/ (removed by --clean).

Examples:
  python3 verify_stream.py --sim local --lint
  python3 verify_stream.py --sim vcs --coverage
  python3 verify_stream.py --formal --mutants
  python3 verify_stream.py --dc --sta --gls --pdk saed32
"""

import argparse
import datetime
import os
import re
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import verify_mst_if as vm          # noqa: E402  (shared helpers: run, coverage, DC / STA judges)
import claude_stream_vec as svec    # noqa: E402

run, fresh_dir, judge_sim, run_parallel = vm.run, vm.fresh_dir, vm.judge_sim, vm.run_parallel

LANGS = ["sv", "vhdl"]
PAIRS = ["sv-sv", "sv-vhdl", "vhdl-vhdl"]   # bench-DUT
VEC_BEATS = 1000

COMPONENTS = {
    "skid_buffer": {
        "top": "claude_skid_buffer",
        "tb": "tb_claude_skid_buffer",
        "params": ["DW", "UW", "IW", "HAS_KEEP", "REG"],
        "defaults": {"DW": 16, "UW": 2, "IW": 0, "HAS_KEEP": 0, "REG": 1},
        # Spec verification plan: default, DW 1 with UW 0, DW 32 with IW 4 and
        # HAS_KEEP 1, DW 128, REG 0.
        "sets": {
            "default": {},
            "dw1_uw0": {"DW": 1, "UW": 0},
            "keep":    {"DW": 32, "IW": 4, "HAS_KEEP": 1},
            "dw128":   {"DW": 128},
            "reg0":    {"REG": 0},
        },
        # Out-of-range parameters that must stop elaboration (rtl.md 4f).
        "bad": [{"DW": 4097}, {"UW": 65}, {"IW": 17}, {"HAS_KEEP": 2},
                {"DW": 12, "HAS_KEEP": 1}, {"REG": 2}],
        # Formal configurations (harness-only key: HAS_READY).
        "formal": [{}, {"REG": 0}, {"DW": 1, "UW": 0}, {"DW": 32, "IW": 4, "HAS_KEEP": 1},
                   {"HAS_READY": 0}],
        "formal_defaults": {"HAS_READY": 1},
        # Design Compiler variants: (name suffix, parameters).
        "dc": [("", {}), ("_dw128", {"DW": 128})],
        # Mutants (spec): (name, original text, replacement) in the SV RTL.
        "mutants": [
            ("ready_decode",   # s_data_tready decoded, not registered: no skid capture
             "assign s_data_tready = ready_q;",
             "assign s_data_tready = (state_q != ST_TWO) | m_data_tready;"),
            ("skid_not_first",  # main reloads from the input when skid holds a beat
             "main_q <= main_from_skid ? skid_q : s_beat;",
             "main_q <= s_beat;"),
            ("tlast_wrong_entry",  # tlast taken from the skid entry
             "assign m_beat        = main_q;",
             "assign m_beat        = {main_q[BeatW-1:DW+1], skid_q[DW], main_q[DW-1:0]};"),
        ],
    },
}


def guard_env() -> str:
    return vm.guard_env()


class Paths:
    def __init__(self, common: str):
        self.common = common
        self.rtl_sv = os.path.join(common, "design", "rtl", "verilog")
        self.rtl_vhdl = os.path.join(common, "design", "rtl", "vhdl")
        self.tasks = os.path.join(common, "verification", "tasks")
        self.formal = os.path.join(common, "verification", "formal")
        self.stream = os.path.join(common, "verification", "stream")
        self.tb = os.path.join(self.stream, "tb")
        self.stream_formal = os.path.join(self.stream, "formal")
        self.work = os.path.join(self.stream, "work")
        self.results = os.path.join(self.stream, "results.log")

    def rtl(self, name: str, lang: str) -> str:
        if lang == "vhdl":
            return os.path.join(self.rtl_vhdl, f"{name}.vhd")
        return os.path.join(self.rtl_sv, f"{name}.sv")


def params_of(comp, pset):
    """Full parameter dict of a set (RTL defaults filled in)."""
    p = dict(COMPONENTS[comp]["defaults"])
    p.update(COMPONENTS[comp]["sets"].get(pset, pset) if isinstance(pset, str) else pset)
    return p


def make_vectors(comp, p, wdir, seed=7):
    """Write vec_in.txt for parameters p; returns its path."""
    fmt = svec.StreamFormat(DW=p["DW"], UW=p["UW"], IW=p["IW"], HAS_KEEP=p["HAS_KEEP"])
    path = os.path.join(wdir, "vec_in.txt")
    svec.write(path, fmt, svec.random_beats(fmt, VEC_BEATS, seed))
    return path


def judge_vectors(log, top, vin, vout):
    ok, why = judge_sim(log, top)
    if not ok:
        return False, f"vector pass: {why}"
    try:
        ef, eb = svec.read(vin)
        gf, gb = svec.read(vout)
    except (OSError, ValueError) as e:
        return False, f"vector pass: {e}"
    bad = svec.compare(ef, gb, eb)
    return (not bad), (f"vector pass: {bad[0]}" if bad else "")


# ---------------------------------------------------------------------------
# Simulation
# ---------------------------------------------------------------------------

def dut_file(paths, comp, lang, rtl=None):
    return rtl if (rtl and lang == "sv") else paths.rtl(COMPONENTS[comp]["top"], lang)


def run_icarus(paths, comp, pair, p, wdir, rtl=None):
    if pair != "sv-sv":
        return None, ""
    c = COMPONENTS[comp]
    top, log = c["tb"], os.path.join(wdir, "sim.log")
    vvp = os.path.join(wdir, "sim.vvp")
    gp = [f"-P{top}.{k}={v}" for k, v in p.items()]
    rc, _ = run(["iverilog", "-g2012", "-I", paths.tasks] + gp + ["-o", vvp,
                dut_file(paths, comp, "sv", rtl), os.path.join(paths.tb, f"{top}.sv")], wdir, log)
    if rc != 0:
        return False, "iverilog compile failed"
    run(["vvp", "-n", vvp], wdir, log)
    ok, why = judge_sim(log, top)
    if not ok:
        return ok, why
    vin, vout = make_vectors(comp, p, wdir), os.path.join(wdir, "vec_out.txt")
    vlog = os.path.join(wdir, "vec.log")
    run(["vvp", "-n", vvp, f"+VEC_IN={vin}", f"+VEC_OUT={vout}"], wdir, vlog)
    return judge_vectors(vlog, top, vin, vout)


def run_verilator(paths, comp, pair, p, wdir, rtl=None):
    """Verilator --binary --timing build of the SV bench (sv-sv: Verilator has no VHDL);
    one build, then the directed tests and the vector pass, as run_icarus."""
    if pair != "sv-sv":
        return None, ""
    c = COMPONENTS[comp]
    top, log = c["tb"], os.path.join(wdir, "sim.log")
    obj = os.path.join(wdir, "obj")
    gp = [f"-G{k}={v}" for k, v in p.items()]
    rc, _ = run(["verilator", "--binary", "--timing", "-j", "4", "--top-module", top,
                 "--timescale", "1ns/1ps", "-Mdir", obj,
                 # lint is --lint's job; keep the build to errors
                 "-Wno-fatal", "-Wno-lint", "-Wno-style", f"-I{paths.tasks}"] + gp
                + [dut_file(paths, comp, "sv", rtl), os.path.join(paths.tb, f"{top}.sv")],
                wdir, log)
    if rc != 0:
        return False, "verilator build failed"
    exe = os.path.join(obj, f"V{top}")
    run([exe], wdir, log)
    ok, why = judge_sim(log, top)
    if not ok:
        return ok, why
    vin, vout = make_vectors(comp, p, wdir), os.path.join(wdir, "vec_out.txt")
    vlog = os.path.join(wdir, "vec.log")
    run([exe, f"+VEC_IN={vin}", f"+VEC_OUT={vout}"], wdir, vlog)
    return judge_vectors(vlog, top, vin, vout)


def vhdl_bench_files(paths, comp):
    c = COMPONENTS[comp]
    return [paths.rtl(c["top"], "vhdl"), os.path.join(paths.tasks, "claude_stream_bfm_pkg.vhd"),
            os.path.join(paths.tb, f"{c['tb']}.vhd")]


def run_ghdl(paths, comp, pair, p, wdir, rtl=None):
    if pair != "vhdl-vhdl":
        return None, ""
    top, log = COMPONENTS[comp]["tb"], os.path.join(wdir, "sim.log")
    for f in vhdl_bench_files(paths, comp):
        rc, _ = run(["ghdl", "-a", "--std=08", f"--workdir={wdir}", f], wdir, log)
        if rc != 0:
            return False, f"ghdl -a failed on {os.path.basename(f)}"
    rc, _ = run(["ghdl", "-e", "--std=08", f"--workdir={wdir}", top], wdir, log)
    if rc != 0:
        return False, "ghdl -e failed"
    gp = [f"-g{k}={v}" for k, v in p.items()]
    run(["ghdl", "-r", "--std=08", f"--workdir={wdir}", top] + gp, wdir, log)
    ok, why = judge_sim(log, top)
    if not ok:
        return ok, why
    vin, vout = make_vectors(comp, p, wdir), os.path.join(wdir, "vec_out.txt")
    vlog = os.path.join(wdir, "vec.log")
    run(["ghdl", "-r", "--std=08", f"--workdir={wdir}", top] + gp
        + [f"-gVEC_IN={vin}", f"-gVEC_OUT={vout}"], wdir, vlog)
    return judge_vectors(vlog, top, vin, vout)


def _vcs_setup(wdir):
    with open(os.path.join(wdir, "synopsys_sim.setup"), "w") as fh:
        fh.write("WORK > DEFAULT\nDEFAULT : ./work_lib\n")
    os.makedirs(os.path.join(wdir, "work_lib"), exist_ok=True)


def run_vcs_vhdl(paths, comp, pair, p, wdir, rtl=None):
    """The pure-VHDL bench on VCS-MX (as GHDL runs it)."""
    if pair != "vhdl-vhdl":
        return None, ""
    top, log = COMPONENTS[comp]["tb"], os.path.join(wdir, "sim.log")
    _vcs_setup(wdir)
    rc, _ = run(["vhdlan", "-full64", "-vhdl08"] + vhdl_bench_files(paths, comp), wdir, log)
    if rc != 0:
        return False, "vhdlan failed"

    def elab(extra, simv, lg):
        # Top-level generics through a generics file (-gv would hit every instance's
        # generic of the same name, reference_vcs_gv.md); -lca for -gfile on a VHDL top.
        gfile = os.path.join(wdir, f"generics_{os.path.basename(simv)}.txt")
        with open(gfile, "w") as fh:
            for k, v in list(p.items()) + list(extra.items()):
                val = f'"{v}"' if isinstance(v, str) else v
                fh.write(f"assign {val} /{top.upper()}/{k}\n")
        return run(["vcs", "-full64", "-lca", "-gfile", gfile, top, "-o", simv], wdir, lg)[0]

    simv = os.path.join(wdir, "simv")
    if elab({}, simv, log) != 0:
        return False, "vcs elaboration failed"
    run([simv], wdir, log)
    ok, why = judge_sim(log, top)
    if not ok:
        return ok, why
    vin, vout = make_vectors(comp, p, wdir), os.path.join(wdir, "vec_out.txt")
    vlog = os.path.join(wdir, "vec.log")
    simv2 = os.path.join(wdir, "simv_vec")
    if elab({"VEC_IN": vin, "VEC_OUT": vout}, simv2, vlog) != 0:
        return False, "vector pass: vcs elaboration failed"
    run([simv2], wdir, vlog)
    return judge_vectors(vlog, top, vin, vout)


def sv_bench_sources(paths, comp, pair, rtl=None):
    """(sv files, vhdl files) for an SV-bench pair."""
    c = COMPONENTS[comp]
    dut_lang = pair.split("-")[1]
    sv = [os.path.join(paths.tb, f"{c['tb']}.sv")]
    vhdl = []
    if dut_lang == "vhdl":
        vhdl.append(paths.rtl(c["top"], "vhdl"))
    else:
        sv.insert(0, dut_file(paths, comp, "sv", rtl))
    return sv, vhdl


def run_xsim(paths, comp, pair, p, wdir, rtl=None):
    if pair == "vhdl-vhdl":
        return None, ""
    top, log = COMPONENTS[comp]["tb"], os.path.join(wdir, "sim.log")
    sv, vhdl = sv_bench_sources(paths, comp, pair, rtl)
    if vhdl:
        rc, _ = run(["xvhdl", "-2008"] + vhdl, wdir, log)
        if rc != 0:
            return False, "xvhdl failed"
    rc, _ = run(["xvlog", "-sv", "-i", paths.tasks] + sv, wdir, log)
    if rc != 0:
        return False, "xvlog failed"
    gp = []
    for k, v in p.items():
        gp += ["-generic_top", f"{k}={v}"]
    rc, _ = run(["xelab", "-debug", "off", "--O0", "-timescale", "1ns/1ps"] + gp
                + [top, "-s", "snap"], wdir, log)
    if rc != 0:
        return False, "xelab failed"
    run(["xsim", "snap", "-R"], wdir, log)
    ok, why = judge_sim(log, top)
    if not ok:
        return ok, why
    vin, vout = make_vectors(comp, p, wdir), os.path.join(wdir, "vec_out.txt")
    vlog = os.path.join(wdir, "vec.log")
    run(["xsim", "snap", "-R", "-testplusarg", f"VEC_IN={vin}", "-testplusarg",
         f"VEC_OUT={vout}"], wdir, vlog)
    return judge_vectors(vlog, top, vin, vout)


def run_modelsim(paths, comp, pair, p, wdir, rtl=None):
    if pair == "vhdl-vhdl":
        return None, ""
    top, log = COMPONENTS[comp]["tb"], os.path.join(wdir, "sim.log")
    sv, vhdl = sv_bench_sources(paths, comp, pair, rtl)
    run(["vlib", "work"], wdir, log)
    if vhdl:
        rc, _ = run(["vcom", "-2008", "-quiet"] + vhdl, wdir, log)
        if rc != 0:
            return False, "vcom failed"
    rc, _ = run(["vlog", "-sv", "-quiet", "-timescale", "1ns/1ps", "+incdir+" + paths.tasks]
                + sv, wdir, log)
    if rc != 0:
        return False, "vlog failed"
    gp = [f"-G{k}={v}" for k, v in p.items()]
    base = ["vsim", "-c", "-quiet", "-t", "1ps"] + gp
    run(base + ["-do", "run -all; quit -f", top], wdir, log)
    ok, why = judge_sim(log, top)
    if not ok:
        return ok, why
    vin, vout = make_vectors(comp, p, wdir), os.path.join(wdir, "vec_out.txt")
    vlog = os.path.join(wdir, "vec.log")
    run(base + [f"+VEC_IN={vin}", f"+VEC_OUT={vout}", "-do", "run -all; quit -f", top],
        wdir, vlog)
    return judge_vectors(vlog, top, vin, vout)


COVERAGE = {"on": False}
COV_METRICS = vm.COV_METRICS
COV_TARGET = vm.COV_TARGET


def run_vcs(paths, comp, pair, p, wdir, rtl=None):
    if pair == "vhdl-vhdl":
        return None, ""
    top, log = COMPONENTS[comp]["tb"], os.path.join(wdir, "sim.log")
    sv, vhdl = sv_bench_sources(paths, comp, pair, rtl)
    simv = os.path.join(wdir, "simv")
    _vcs_setup(wdir)
    if vhdl:
        rc, _ = run(["vhdlan", "-full64", "-vhdl08"] + vhdl, wdir, log)
        if rc != 0:
            return False, "vhdlan failed"
    rc, _ = run(["vlogan", "-full64", "-sverilog", "-timescale=1ns/1ps", "+incdir+" + paths.tasks]
                + sv, wdir, log)
    if rc != 0:
        return False, "vlogan failed"
    gp = [f"-pvalue+{top}.{k}={v}" for k, v in p.items()]
    cov, cov_elab = [], []
    if COVERAGE["on"]:
        # Coverage of the DUT only (as verify_mst_if.py): -cm_noconst / -cm_seqnoconst
        # leave out logic constant by construction; -lca for a VHDL DUT tree.
        hier = os.path.join(wdir, "cov_hier.cfg")
        with open(hier, "w") as fh:
            fh.write(f"+tree {top}.u_dut\n")
        cov = ["-cm", COV_METRICS, "-cm_dir", os.path.join(wdir, "cov.vdb")]
        cov_elab = cov + ["-cm_hier", hier, "-cm_noconst", "-cm_seqnoconst", "-lca"]
    rc, _ = run(["vcs", "-full64", "-timescale=1ns/1ps"] + gp + cov_elab + [top, "-o", simv],
                wdir, log)
    if rc != 0:
        return False, "vcs elaboration failed"
    run([simv] + cov + (["-cm_name", "tests"] if cov else []), wdir, log)
    ok, why = judge_sim(log, top)
    if not ok:
        return ok, why
    vin, vout = make_vectors(comp, p, wdir), os.path.join(wdir, "vec_out.txt")
    vlog = os.path.join(wdir, "vec.log")
    run([simv, f"+VEC_IN={vin}", f"+VEC_OUT={vout}"] + cov
        + (["-cm_name", "vectors"] if cov else []), wdir, vlog)
    return judge_vectors(vlog, top, vin, vout)


def run_xcelium(paths, comp, pair, p, wdir, rtl=None):
    if pair == "vhdl-vhdl":
        return None, ""
    top, log = COMPONENTS[comp]["tb"], os.path.join(wdir, "sim.log")
    sv, vhdl = sv_bench_sources(paths, comp, pair, rtl)
    cmd = ["xrun", "-64", "-timescale", "1ns/1ps", "-sv", "-incdir", paths.tasks]
    # Path-qualified -gpg (not -defparam: it misses VHDL generics, reference_xcelium_defparam).
    for k, v in p.items():
        cmd += ["-gpg", f"{top}.{k} => {v}"]
    if vhdl:
        cmd += ["-v200x", "-inc_v200x_pkg"] + vhdl
    cmd += sv + ["-top", top]
    rc, _ = run(cmd, wdir, log)
    ok, why = judge_sim(log, top)
    if ok and rc != 0:
        return False, f"xrun exit code {rc}"
    if not ok:
        return ok, why
    vin, vout = make_vectors(comp, p, wdir), os.path.join(wdir, "vec_out.txt")
    vlog = os.path.join(wdir, "vec.log")
    run(cmd + [f"+VEC_IN={vin}", f"+VEC_OUT={vout}"], wdir, vlog)
    return judge_vectors(vlog, top, vin, vout)


SIMS = {"icarus": ("iverilog", run_icarus), "verilator": ("verilator", run_verilator),
        "ghdl": ("ghdl", run_ghdl), "xsim": ("xvlog", run_xsim),
        "modelsim": ("vsim", run_modelsim), "vcs": ("vcs", run_vcs),
        "vcs_vhdl": ("vhdlan", run_vcs_vhdl), "xcelium": ("xrun", run_xcelium)}


def sim_flow(paths, sims, comps, pairs, sets, jobs=1):
    results = []
    for sim in sims:
        tool, runner = SIMS[sim]
        if not shutil.which(tool):
            line = f"SKIPPED: sim {sim}  ({tool} not in PATH)"
            print("  " + line)
            results.append((None, line))
            continue
        todo = [(comp, pair, s) for comp in comps for pair in pairs
                for s in (sets or COMPONENTS[comp]["sets"])]

        def one(t):
            comp, pair, s = t
            wdir = fresh_dir(os.path.join(paths.work, "sim", sim, comp, pair, s))
            ok, why = runner(paths, comp, pair, params_of(comp, s), wdir)
            if ok is None:
                return None
            line = (f"{'PASS' if ok else 'FAIL'}: sim {sim}/{comp}/{pair}/{s}"
                    + ("  (tests + vectors)" if ok else f"  ({why})"))
            print("  " + line, flush=True)
            return (ok, line)

        results += [r for r in run_parallel(one, todo, jobs) if r is not None]
    return results


# ---------------------------------------------------------------------------
# Code coverage (--coverage): the VCS runs of sim_flow, reported with urg
# ---------------------------------------------------------------------------

def coverage_flow(paths, comps, jobs):
    """Gate 1, every run: the DUT's score after the run's waivers
    (stream/coverage_waivers.txt) >= COV_TARGET. Gate 2, per component and DUT
    language: every VCS run merged (urg -lca -flex_merge modules) >= COV_TARGET.
    Reports as verify_mst_if.py: per_run.txt, summary.txt, waived.txt, gaps.txt,
    unused_waivers.txt in work/coverage/."""
    base = os.path.join(paths.work, "sim", "vcs")
    rpt = fresh_dir(os.path.join(paths.work, "coverage"))
    runs = []
    for comp in comps:
        for pair in PAIRS:
            pdir = os.path.join(base, comp, pair)
            if not os.path.isdir(pdir):
                continue
            for s in sorted(os.listdir(pdir)):
                d = os.path.join(pdir, s)
                if os.path.isdir(os.path.join(d, "cov.vdb")):
                    runs.append((comp, pair, s, d))
    if not runs:
        return [(False, "FAIL: coverage  (no VCS coverage database: --coverage needs --sim vcs)")]

    def one(r):
        comp, pair, s, d = r
        out = os.path.join(d, "cov_report")
        run(["urg", "-full64", "-lca", "-dir", os.path.join(d, "cov.vdb"), "-format", "text",
             "-report", out], d, os.path.join(d, "urg.log"))
        return r, vm.urg_dut_row(out, None, dut=COMPONENTS[comp]["top"])

    wfile = os.path.join(paths.stream, "coverage_waivers.txt")
    waivers = vm.load_cov_waivers(wfile)
    used = set()
    results, table, waived_txt, gaps_txt = [], [], [], []
    for (comp, pair, s, d), row in run_parallel(one, runs, jobs):
        label = f"{comp}/{pair}/{s}"
        if row is None:
            results.append((False, f"FAIL: coverage {label}  (no urg report, see {d}/urg.log)"))
            continue
        items = vm.cov_items(os.path.join(d, "cov_report", "modinfo.txt"), None,
                             dut=COMPONENTS[comp]["top"])
        if isinstance(items, str):
            results.append((False, f"FAIL: coverage {label}  (report not understood: {items})"))
            continue
        wrow, waived, left = vm.apply_cov_waivers(items, label, waivers, used)
        table.append((label, row, wrow, len(waived)))
        waived_txt += [f"{label}  {m:6} {k}  (weight {w})  # {why}" for m, k, w, why in waived]
        gaps_txt += [f"{label}  {m:6} {k}  (weight {w})" for m, k, w in left]
        results.append(vm._cov_line(float(wrow[0]) >= COV_TARGET, label, wrow,
                                    f"; urg {row[0]}, {len(waived)} waived, {len(left)} open"))

    merged = []
    for comp in comps:
        for lang in LANGS:
            vdbs = [os.path.join(d, "cov.vdb") for c, pair, _, d in runs
                    if c == comp and pair.split("-")[1] == lang]
            if not vdbs:
                continue
            tag = f"{comp}_{lang}"
            out = os.path.join(rpt, f"merged_{tag}")
            log = os.path.join(rpt, f"urg_{tag}.log")
            run(["urg", "-full64", "-lca", "-flex_merge", "modules", "-format", "both",
                 "-report", out, "-dbname", os.path.join(rpt, f"merged_{tag}.vdb")]
                + sum((["-dir", v] for v in vdbs), []), rpt, log)
            row = vm.urg_dut_row(out, None, dut=COMPONENTS[comp]["top"])
            label = f"{comp}/{lang} merged ({len(vdbs)} runs)"
            if row is None:
                results.append((False, f"FAIL: coverage {label}  (urg merge failed, see {log})"))
                continue
            merged.append((label, row))
            results.append(vm._cov_line(float(row[0]) >= COV_TARGET, label, row))

    with open(os.path.join(rpt, "per_run.txt"), "w") as fh:
        fh.write(f"stream-component code coverage, DUT module per VCS run (target "
                 f"{COV_TARGET:.0f}, gated after waivers; {os.path.relpath(wfile, paths.common)})\n")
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
        fh.write(f"# {len(unused)} waivers matched no item in these runs\n")
        fh.write("".join(f"{r} {m} {i}  # {why}\n" for r, m, i, why in unused))
    hdr = f"{'run':40}{'SCORE':>8}{'LINE':>8}{'COND':>8}{'TOGGLE':>8}{'FSM':>8}{'BRANCH':>8}\n"
    with open(os.path.join(rpt, "summary.txt"), "w") as fh:
        fh.write("stream-component code coverage, every run merged (urg -flex_merge modules)\n")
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

def verilator_flags(paths):
    flags = []
    with open(os.path.join(paths.stream, "lint", "verilator.flags")) as fh:
        for line in fh:
            line = line.strip()
            if line and not line.startswith("#"):
                flags += line.split()
    return flags


def vcs_param_check(paths, comp, over, wdir):
    """[sv_caught, vhdl_caught]: does VCS stop on these parameters (as verify_mst_if.py)?"""
    top = COMPONENTS[comp]["top"]
    tag = "_".join(f"{k}{v}" for k, v in over.items())
    caught = []
    for lang in LANGS:
        d = fresh_dir(os.path.join(wdir, f"{tag}_{lang}"))
        log = os.path.join(d, "vcs.log")
        _vcs_setup(d)
        if lang == "sv":
            rc, _ = run(["vlogan", "-full64", "-sverilog", paths.rtl(top, "sv")], d, log)
            ov = [f"-pvalue+{top}.{k}={v}" for k, v in over.items()]
        else:
            rc, _ = run(["vhdlan", "-full64", "-vhdl08", paths.rtl(top, "vhdl")], d, log)
            ov = sum((["-gv", f"{k}={v}"] for k, v in over.items()), [])
        if rc != 0:
            caught.append(False)
            continue
        rc, _ = run(["vcs", "-full64"] + ov + [top, "-o", "simv"], d, log)
        if rc != 0:
            caught.append(True)
            continue
        rc, out = run([os.path.join(d, "simv")], d, log)
        caught.append(rc != 0 or "severity failure" in out.lower()
                      or re.search(r"\bFAILURE\b|Error-\[", out) is not None)
    return caught


def spyglass_lint(paths, prj_src, top, wdir):
    """SpyGlass lint/lint_rtl on one project; PASS only with zero findings."""
    fresh_dir(wdir)
    prj = os.path.join(wdir, os.path.basename(prj_src))
    src_dir = os.path.dirname(prj_src)
    with open(prj_src) as fh, open(prj, "w") as out:
        for line in fh:
            out.write(re.sub(r"(\.\./\S+)",
                             lambda m: os.path.normpath(os.path.join(src_dir, m.group(1))), line))
    log = os.path.join(wdir, "spyglass.log")
    run(["spyglass_vc", "-project", prj, "-goal", vm.SPYGLASS_GOAL, "-batch", "-app", "lint"],
        wdir, log)
    name = os.path.splitext(os.path.basename(prj_src))[0]
    rpt = os.path.join(wdir, "vcst_rtdb", "spyglass", name, top, "lint", "lint_rtl",
                       "spyglass_reports", "moresimple.rpt")
    if not os.path.isfile(rpt):
        found = [os.path.join(r, f) for r, _, fs in os.walk(os.path.join(wdir, "vcst_rtdb"))
                 for f in fs if f == "moresimple.rpt"]
        if not found:
            return [(False, f"FAIL: lint spyglass {name}  (no report; see {log})")]
        rpt = found[0]
    real = []
    with open(rpt) as fh:
        for raw in fh:
            m = vm.SPYGLASS_ROW_RE.match(raw.rstrip("\n"))
            if not m:
                continue
            rule, sev, msg = m.group(1), m.group(2).lower(), m.group(3).strip()
            if rule in vm.SPYGLASS_BENIGN_RULES or (rule == "PrjToTclSummary"
                                                     and "Skipped option" in msg):
                continue
            real.append(f"{sev} {rule}: {msg}")
    ok = not real
    line = f"{'PASS' if ok else 'FAIL'}: lint spyglass {name}  ({len(real)} finding(s))"
    return [(ok, "\n      ".join([line] + real))]


def lint_flow(paths, comps):
    results = []
    wroot = fresh_dir(os.path.join(paths.work, "lint"))
    for comp in comps:
        c = COMPONENTS[comp]
        top = c["top"]
        sv, vhd = paths.rtl(top, "sv"), paths.rtl(top, "vhdl")
        log = os.path.join(wroot, f"{top}.log")
        for s, over in c["sets"].items():
            if shutil.which("verilator"):
                rc, out = run(["verilator"] + verilator_flags(paths)
                              + [f"-G{k}={v}" for k, v in over.items()] + [sv], wroot, log)
                ok = rc == 0 and "%Warning" not in out and "%Error" not in out
                results.append((ok, f"{'PASS' if ok else 'FAIL'}: lint verilator {top}/{s}"))
            else:
                results.append((None, f"SKIPPED: lint verilator {top}/{s}  (not in PATH)"))
            if shutil.which("ghdl"):
                gw = fresh_dir(os.path.join(wroot, "ghdl", s))
                rc1, o1 = run(["ghdl", "-a", "--std=08", f"--workdir={gw}", vhd], wroot, log)
                rc2, o2 = run(["ghdl", "--synth", "--std=08", f"--workdir={gw}"]
                              + [f"-g{k}={v}" for k, v in over.items()] + [top], wroot, log)
                ok = rc1 == 0 and rc2 == 0 and "warning" not in (o1 + o2).lower()
                results.append((ok, f"{'PASS' if ok else 'FAIL'}: lint ghdl {top}/{s}"))
            else:
                results.append((None, f"SKIPPED: lint ghdl {top}/{s}  (not in PATH)"))
            if shutil.which("yosys"):
                chp = " ".join(f"-set {k} {v}" for k, v in over.items())
                rc, _ = run(["yosys", "-q", "-p", f"read_verilog -sv {sv}; "
                             f"chparam {chp} {top}; synth -top {top}" if chp else
                             f"read_verilog -sv {sv}; synth -top {top}"], wroot, log)
                results.append((rc == 0, f"{'PASS' if rc == 0 else 'FAIL'}: synth yosys {top}/{s} (sv)"))
                gg = " ".join(f"-g{k}={v}" for k, v in over.items())
                rc, _ = run(["yosys", "-m", "ghdl", "-q", "-p",
                             f"ghdl --std=08 {gg} {vhd} -e {top}; synth -top {top}"], wroot, log)
                results.append((rc == 0, f"{'PASS' if rc == 0 else 'FAIL'}: synth yosys+ghdl "
                                         f"{top}/{s} (vhdl)"))
            else:
                results.append((None, f"SKIPPED: synth yosys {top}/{s}  (not in PATH)"))
            prj = os.path.join(paths.stream, "lint", "spyglass", f"{top}_{s}.prj")
            if shutil.which("spyglass_vc"):
                if os.path.isfile(prj):
                    results += spyglass_lint(paths, prj, top,
                                             os.path.join(wroot, "spyglass", f"{top}_{s}"))
                else:
                    results.append((False, f"FAIL: lint spyglass {top}_{s}  (no project {prj})"))
        if shutil.which("spyglass_vc") and not shutil.which("ghdl"):
            results.append((None, f"SKIPPED: lint {top} (vhdl)  (csun.edu: no GHDL, and "
                                  "SpyGlass has no VHDL-2008 mode)"))

        # Out-of-range parameters must stop elaboration in both languages; where VCS
        # does the check, the defaults must go through first (control).
        use_vcs = not (shutil.which("verilator") or shutil.which("ghdl")) and shutil.which("vcs")
        if use_vcs:
            ctl = vcs_param_check(paths, comp, {"DW": c["defaults"]["DW"]},
                                  os.path.join(wroot, "vcs_param"))
            ok = not any(ctl)
            results.append((ok, f"{'PASS' if ok else 'FAIL'}: param-check {top} defaults "
                                "accepted (control, vcs)"))
        for over in c["bad"]:
            tag = ",".join(f"{k}={v}" for k, v in over.items())
            caught = []
            if shutil.which("verilator"):
                rc, _ = run(["verilator", "--lint-only"] + [f"-G{k}={v}" for k, v in over.items()]
                            + [sv], wroot, log)
                caught.append(rc != 0)
            if shutil.which("ghdl"):
                gw = os.path.join(wroot, "ghdl", "default")
                rc, _ = run(["ghdl", "--synth", "--std=08", f"--workdir={gw}"]
                            + [f"-g{k}={v}" for k, v in over.items()] + [top], wroot, log)
                caught.append(rc != 0)
            if not caught and use_vcs:
                caught = vcs_param_check(paths, comp, over, os.path.join(wroot, "vcs_param"))
            if not caught:
                results.append((None, f"SKIPPED: param-check {top} {tag}  (no Verilator, GHDL "
                                      "or VCS in PATH)"))
                continue
            ok = all(caught)
            results.append((ok, f"{'PASS' if ok else 'FAIL'}: param-check {top} {tag}"))
    for ok, line in results:
        print("  " + line)
    return results


# ---------------------------------------------------------------------------
# Formal (VC Formal) and mutants
# ---------------------------------------------------------------------------

def formal_tag(comp, cfg):
    c = COMPONENTS[comp]
    full = dict(c["defaults"], **c["formal_defaults"])
    return "".join(f"_{k.lower()}{v}" for k, v in cfg.items() if full.get(k) != v) or "_default"


def formal_jobs(paths, cv, comps, langs, max_time, rtl=None, cfgs=None, tag=""):
    jobs = []
    for comp in comps:
        c = COMPONENTS[comp]
        top = c["top"]
        for over in (cfgs if cfgs is not None else c["formal"]):
            cfg = dict(c["defaults"], **c["formal_defaults"])
            cfg.update(over)
            for lang in langs:
                name = f"{top}{formal_tag(comp, over)}_{lang}{tag}"
                cfg_dir = os.path.join(paths.work, "formal_cfg", name)
                os.makedirs(cfg_dir, exist_ok=True)
                with open(os.path.join(cfg_dir, f"{top}_fv_cfg.svh"), "w") as fh:
                    fh.write(f"// Generated by verify_stream.py for {name}\n")
                    for k, v in cfg.items():
                        fh.write(f"`define CLAUDE_STR_FV_{k} {v}\n")
                over_rtl = {k: cfg[k] for k in c["params"] if cfg[k] != c["defaults"][k]}
                elab = []
                if over_rtl and lang == "vhdl":
                    gfile = os.path.join(cfg_dir, "generics.txt")
                    with open(gfile, "w") as fh:
                        for k, v in over_rtl.items():
                            fh.write(f"assign {v} /{top.upper()}/{k}\n")
                    elab.append(f"-gfile {gfile}")
                elif over_rtl:
                    elab += [f"-pvalue+{top}.{k}={v}" for k, v in over_rtl.items()]
                jobs.append(cv.VcfJob(
                    name=name, top=top, lang=lang, proto="stream",
                    rtl_files=[rtl if (rtl and lang == "sv") else paths.rtl(top, lang)],
                    sva_files=[os.path.join(paths.formal, "claude_stream_fv.sv"),
                               os.path.join(paths.stream_formal, f"{top}_fv.sv"),
                               os.path.join(paths.stream_formal, f"{top}_fv_bind.sv")],
                    bind_module=f"{top}_fv_bind",
                    incdirs=[cfg_dir, paths.stream_formal],
                    max_time=max_time,
                    clock="clk", reset="rst_n", reset_sense="low",
                    elab_opts=" ".join(elab),
                ))
    return jobs


def _vcf():
    sys.path.insert(0, HERE)
    import claude_vcf as cv  # noqa: E402
    return cv


def formal_flow(paths, comps, langs, max_time, traces, n_jobs):
    cv = _vcf()
    vcf = cv.find_vcf()
    if not vcf:
        return [(False, "FAIL: formal  (vcf not found in PATH: VC Formal is a csun.edu tool)")]
    print(f"  Tool: {cv.vcf_version(vcf)}")
    waivers = cv.load_waivers(os.path.join(paths.stream_formal, "claude_stream_fv_waivers.txt"))
    jobs = formal_jobs(paths, cv, comps, langs, max_time)
    print(f"  {len(jobs)} proofs, {max(1, n_jobs)} at a time, budget {max_time} each", flush=True)

    def one(job):
        r = cv.run_job(job, os.path.join(paths.work, "formal", job.name), waivers,
                       traces=traces, vcf=vcf)
        line = cv.summary_line(r).replace(": ", ": formal ", 1)
        detail = [f"      FAILING {p.kind} {p.name}: {why}" for p, why in r.failures]
        detail += [f"      waived  {p.kind} {p.name}: {why}" for p, why in r.waived]
        print("\n".join(["  " + line] + detail), flush=True)
        return r.passed, line

    return run_parallel(one, jobs, n_jobs)


def make_mutant(paths, comp, name, old, new):
    """Write the mutant SV file; returns its path (or None if old is not found)."""
    top = COMPONENTS[comp]["top"]
    with open(paths.rtl(top, "sv")) as fh:
        text = fh.read()
    if text.count(old) != 1:
        return None
    d = os.path.join(paths.work, "mutants", comp)
    os.makedirs(d, exist_ok=True)
    path = os.path.join(d, f"{top}_{name}.sv")
    with open(path, "w") as fh:
        fh.write(text.replace(old, new))
    return path


def mutant_flow(paths, comps, max_time, n_jobs):
    """Every mutant must fail formal (default configuration, SV) and the VCS
    simulation of the SV bench (default set). PASS = killed by both."""
    cv = _vcf()
    vcf = cv.find_vcf()
    results = []
    todo = []
    for comp in comps:
        for name, old, new in COMPONENTS[comp]["mutants"]:
            path = make_mutant(paths, comp, name, old, new)
            if path is None:
                results.append((False, f"FAIL: mutant {comp}/{name}  (original text not found "
                                       "exactly once in the RTL)"))
                continue
            todo.append((comp, name, path))
    waivers = cv.load_waivers(os.path.join(paths.stream_formal,
                                           "claude_stream_fv_waivers.txt")) if vcf else []

    def one(t):
        comp, name, path = t
        killed = []
        if vcf:
            job = formal_jobs(paths, cv, [comp], ["sv"], max_time, rtl=path, cfgs=[{}],
                              tag=f"_mut_{name}")[0]
            r = cv.run_job(job, os.path.join(paths.work, "formal", job.name), waivers, vcf=vcf)
            killed.append(("formal", r.ran and not r.passed,
                           ", ".join(p.name.split(".")[-1] for p, _ in r.failures[:3])))
        if shutil.which("vcs"):
            wdir = fresh_dir(os.path.join(paths.work, "mutants", comp, f"sim_{name}"))
            ok, why = run_vcs(paths, comp, "sv-sv", params_of(comp, "default"), wdir, rtl=path)
            killed.append(("sim", not ok, why[:80]))
        if not killed:
            return (None, f"SKIPPED: mutant {comp}/{name}  (no vcf or vcs)")
        ok = all(k for _, k, _ in killed)
        detail = "; ".join(f"{t} {'killed' if k else 'SURVIVED'}" + (f" ({w})" if w else "")
                           for t, k, w in killed)
        line = f"{'PASS' if ok else 'FAIL'}: mutant {comp}/{name}  ({detail})"
        print("  " + line, flush=True)
        return (ok, line)

    return results + run_parallel(one, todo, n_jobs)


# ---------------------------------------------------------------------------
# Design Compiler, PrimeTime, gate-level simulation (csun.edu)
# ---------------------------------------------------------------------------

def dc_variants(comps):
    """[(netlist name, comp, lang, params)]."""
    out = []
    for comp in comps:
        c = COMPONENTS[comp]
        for lang in LANGS:
            for sfx, params in c["dc"]:
                name = c["top"] + sfx + ("_vhdl" if lang == "vhdl" else "")
                out.append((name, comp, lang, params))
    return out


def dc_flow(paths, comps, pdks, jobs):
    if not shutil.which("dc_shell"):
        return [(False, "FAIL: dc  (dc_shell not in PATH: Design Compiler is a csun.edu tool)")]
    tcl = os.path.join(paths.common, "synthesis", "stream", "designcompiler", "synth.tcl")
    libs = dict(vm.PDKS)
    if "sky130" in pdks:
        dbs, b = vm.sky130_dbs(paths)
        libs["sky130"] = dbs[b.SKY130_SYNTH_CORNER] if dbs else None
    variants = dc_variants(comps)
    spec = " ".join(f"{n}|{COMPONENTS[c]['top']}|{lang}|"
                    + (",".join(f"{k}={v}" for k, v in p.items()) or "-")
                    for n, c, lang, p in variants)

    def one(pdk):
        out = fresh_dir(os.path.join(paths.work, "dc", pdk))
        run_dir = fresh_dir(os.path.join(out, "run"))
        log = os.path.join(out, "dc.log")
        if not libs[pdk] or not os.path.isfile(libs[pdk]):
            return [(False, f"FAIL: dc {pdk}  (library not found: {libs[pdk]})")]
        env = dict(os.environ, STR_PDK=pdk, STR_LIB=libs[pdk], STR_OUT_DIR=out,
                   STR_VARIANTS=spec, IP_COMMON_PATH=paths.common)
        print(f"  [dc/{pdk}] running ...", flush=True)
        rc, text = run(["dc_shell", "-f", tcl], run_dir, log, timeout=vm.DC_TIMEOUT_S, env=env)
        done = rc == 0 and "Synthesis complete" in text
        lines = [vm.judge_dc(out, pdk, n, done, text) for n, _, _, _ in variants]
        for ok, line in lines:
            print("  " + line, flush=True)
        return lines

    return [r for rs in run_parallel(one, pdks, jobs) for r in rs]


def sta_flow(paths, comps, pdks, jobs):
    if not shutil.which("pt_shell"):
        return [(False, "FAIL: sta  (pt_shell not in PATH: PrimeTime is a csun.edu tool)")]
    tcl = os.path.join(paths.common, "synthesis", "stream", "primetime", "sta.tcl")
    names = [n for n, _, _, _ in dc_variants(comps)]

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
                       timeout=vm.DC_TIMEOUT_S, env=env)
        done = "PrimeTime STA complete" in text
        lines = [vm.judge_sta(out, target, n, done) for n in names]
        for ok, line in lines:
            print("  " + line, flush=True)
        return lines

    return [r for rs in run_parallel(one, vm.sta_targets(paths, pdks), jobs) for r in rs]


def run_gls(paths, name, comp, params, pdk, sdf, wdir):
    c = COMPONENTS[comp]
    top = c["tb"]
    tag = f"gls{'' if sdf else '-nosdf'} {pdk} {name}"
    net_dir = os.path.join(paths.work, "dc", pdk, "netlists")
    netlist, sdf_file = os.path.join(net_dir, f"{name}.v"), os.path.join(net_dir, f"{name}.sdf")
    if not os.path.isfile(netlist) or (sdf and not os.path.isfile(sdf_file)):
        return (False, f"FAIL: {tag}  (netlist / SDF not found; run --dc first)")
    log = os.path.join(wdir, "sim.log")
    try:
        cells, v_libs = vm.gls_cell_files(paths, pdk, wdir)
    except OSError as e:
        return (False, f"FAIL: {tag}  (cell models: {e})")
    missing = [f for f in cells + v_libs[1::2] if not os.path.isfile(f)]
    if missing:
        return (False, f"FAIL: {tag}  (cell models not found: {missing[0]})")
    gp = [f"-pvalue+{top}.{k}={v}" for k, v in params_of(comp, params).items()]
    simv = os.path.join(wdir, "simv")
    cmd = (["vcs", "-full64", "-sverilog", "-timescale=1ns/1ps", "-o", simv,
            "+notimingcheck", "+neg_tchk", "+vcs+initreg+random",
            "+incdir+" + paths.tasks, "+define+STR_POSTSYN", f"+define+STR_DUT={name}"]
           + (["-sdf", f"typ:{top}.u_dut:{sdf_file}"] if sdf else ["+delay_mode_zero"])
           + gp + cells + [netlist, os.path.join(paths.tb, f"{top}.sv")] + v_libs
           + ["-top", top])
    rc, out = run(cmd, wdir, log, timeout=vm.GLS_TIMEOUT_S)
    if rc != 0:
        errs = [l for l in out.splitlines() if l.startswith("Error-")]
        return (False, f"FAIL: {tag}  (compile failed" + (f": {errs[0]}" if errs else "") + ")")
    if sdf and not re.search(r"SDF annotation|annotat", out, re.I):
        return (False, f"FAIL: {tag}  (no SDF annotation reported by VCS)")
    sdf_err = [l for l in out.splitlines() if re.match(r"\s*Error-\[SDF", l)]
    if sdf_err:
        return (False, f"FAIL: {tag}  ({sdf_err[0].strip()})")
    run([simv, "+vcs+initreg+0"], wdir, log, timeout=vm.GLS_TIMEOUT_S)
    ok, why = judge_sim(log, top)
    with open(log, errors="replace") as fh:
        m = re.search(r"\[stream\] beats (\d+)", fh.read())
    stats = f"  ({m.group(1)} beats)" if m and ok else ""
    return (ok, f"{'PASS' if ok else 'FAIL'}: {tag}" + (stats if ok else f"  ({why})"))


def gls_flow(paths, comps, pdks, jobs, sdf=True):
    if not shutil.which("vcs"):
        return [(False, "FAIL: gls  (vcs not in PATH: gate-level simulation runs on csun.edu)")]
    runs = [(pdk, n, c, p) for pdk in pdks for n, c, _, p in dc_variants(comps)]

    def one(r):
        pdk, name, comp, p = r
        wdir = fresh_dir(os.path.join(paths.work, "gls" if sdf else "gls_nosdf", pdk, name))
        res = run_gls(paths, name, comp, p, pdk, sdf, wdir)
        print("  " + res[1], flush=True)
        return res

    return run_parallel(one, runs, jobs)


def fpga_flow(paths, comps):
    results = []
    for comp in comps:
        top = COMPONENTS[comp]["top"]
        for lang in LANGS:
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
                results.append((rc == 0, f"{'PASS' if rc == 0 else 'FAIL'}: synth quartus "
                                         f"{top} ({lang})"))
            else:
                results.append((None, f"SKIPPED: synth quartus {top} ({lang})  (not in PATH)"))
    for ok, line in results:
        print("  " + line, flush=True)
    return results


# ---------------------------------------------------------------------------

def main() -> int:
    paths = Paths(guard_env())
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--sim", choices=list(SIMS) + ["local", "all", "none"], default="none")
    ap.add_argument("--comp", choices=list(COMPONENTS) + ["all"], default="all")
    ap.add_argument("--pair", choices=PAIRS + ["all"], default="all")
    ap.add_argument("--set", default=None, help="comma-separated parameter sets")
    ap.add_argument("--coverage", action="store_true")
    ap.add_argument("--lint", action="store_true")
    ap.add_argument("--formal", action="store_true")
    ap.add_argument("--mutants", action="store_true")
    ap.add_argument("--lang", choices=LANGS + ["all"], default="all", help="formal: DUT language")
    ap.add_argument("--max-time", default="30M", help="VC Formal budget per proof")
    ap.add_argument("--jobs", type=int, default=3, help="parallel jobs (csun.edu: at most 3)")
    ap.add_argument("--traces", action="store_true", help="formal: FSDB counterexamples")
    ap.add_argument("--dc", action="store_true")
    ap.add_argument("--sta", action="store_true")
    ap.add_argument("--gls", action="store_true")
    ap.add_argument("--no-sdf", action="store_true")
    ap.add_argument("--fpga", action="store_true")
    ap.add_argument("--uvm", action="store_true")
    ap.add_argument("--pdk", default="all", help="comma-separated (saed90,saed32,saed14,sky130)")
    ap.add_argument("--clean", action="store_true", help="remove the work directory and exit")
    args = ap.parse_args()

    if args.clean:
        shutil.rmtree(paths.work, ignore_errors=True)
        print(f"Removed {paths.work}")
        return 0
    if args.sim == "none" and not (args.lint or args.formal or args.mutants or args.dc
                                   or args.sta or args.gls or args.fpga or args.uvm):
        ap.error("nothing to do")
    comps = list(COMPONENTS) if args.comp == "all" else [args.comp]
    pairs = PAIRS if args.pair == "all" else [args.pair]
    sets = args.set.split(",") if args.set else None
    for comp in comps:
        for s in sets or []:
            if s not in COMPONENTS[comp]["sets"]:
                ap.error(f"unknown set '{s}' for {comp} ({', '.join(COMPONENTS[comp]['sets'])})")
    pdks = list(vm.PDKS) if args.pdk == "all" else args.pdk.split(",")
    for pk in pdks:
        if pk not in vm.PDKS:
            ap.error(f"unknown PDK '{pk}'")
    sims = {"local": ["icarus", "verilator", "ghdl", "xsim", "modelsim"], "all": list(SIMS),
            "none": []}.get(args.sim, [args.sim])
    if args.coverage and "vcs" not in sims:
        ap.error("--coverage needs --sim vcs (or --sim all)")
    COVERAGE["on"] = args.coverage
    langs = LANGS if args.lang == "all" else [args.lang]

    results = []
    if args.lint:
        print("=== Lint ===")
        results += lint_flow(paths, comps)
    if args.fpga:
        print("=== FPGA synthesis ===")
        results += fpga_flow(paths, comps)
    if args.dc:
        print("=== Design Compiler ===")
        results += dc_flow(paths, comps, pdks, args.jobs)
    if args.sta:
        print("=== PrimeTime STA ===")
        results += sta_flow(paths, comps, pdks, args.jobs)
    if args.gls:
        print("=== Gate-level simulation ===")
        results += gls_flow(paths, comps, pdks, args.jobs, sdf=not args.no_sdf)
    if sims:
        print("=== Simulation ===")
        results += sim_flow(paths, sims, comps, pairs, sets, args.jobs)
    if args.coverage:
        print("=== Code coverage ===")
        results += coverage_flow(paths, comps, args.jobs)
    if args.uvm:
        print("=== UVM ===")
        import uvm_common as uc
        uvm_sims = [s for s in sims if s in uc.SIMS] or [
            "xsim" if shutil.which("xvlog") else "vcs"]
        for s in uvm_sims:
            if "skid_buffer" in comps:
                results += uc.uvm_flow(paths.common, uc.skid_configs(sets), langs, s,
                                       jobs=max(args.jobs, 4))
                results += uc.mutant_flow(paths.common, ["skid_buffer"], s,
                                          jobs=max(args.jobs, 4))
    if args.formal:
        print("=== Formal ===")
        results += formal_flow(paths, comps, langs, args.max_time, args.traces, args.jobs)
    if args.mutants:
        print("=== Mutants ===")
        results += mutant_flow(paths, comps, args.max_time, args.jobs)

    ran = [(ok, l) for ok, l in results if ok is not None]
    n_pass = sum(1 for ok, _ in ran if ok)
    stamp = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
    os.makedirs(paths.stream, exist_ok=True)
    with open(paths.results, "w") as fh:
        fh.write(f"# verify_stream.py {' '.join(sys.argv[1:])}  ({stamp})\n")
        for _, line in results:
            fh.write(line + "\n")
        fh.write(f"# {n_pass}/{len(ran)} PASS ({len(results) - len(ran)} skipped)\n")
    print(f"\n{n_pass}/{len(ran)} PASS, {len(results) - len(ran)} skipped "
          f"(summary in {paths.results})")
    return 0 if ran and n_pass == len(ran) else 1


if __name__ == "__main__":
    sys.exit(main())
