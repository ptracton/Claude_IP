#!/usr/bin/env python3
"""verify_comp.py - Shared runner core for IP/common component groups.

A component group (claude_ecc: verify_ecc.py, claude_fifo_sync: verify_fifo.py,
claude_<proto>_if_err: verify_if_err.py, and later groups) describes its components in a GROUP dictionary and calls main(GROUP). This module
runs every flow of the IP/common verification standard on it, the same flows and result
lines as verify_stream.py / verify_mst_if.py (whose shared helpers it uses):

  --sim icarus|verilator|ghdl|xsim|modelsim|vcs|xcelium|vcs_vhdl|local|all
                  SV bench (pairs sv-sv, sv-vhdl) and pure-VHDL bench (vhdl-vhdl), every
                  parameter set; optional golden pass (the component's "golden" hook writes
                  a file, the bench reads it: +GOLDEN=<file> / generic GOLDEN)
  --coverage      VCS code coverage of the DUT (gates as verify_stream.py)
  --lint          Verilator -Wall, GHDL analysis + synthesis, Yosys (SV and GHDL plugin)
                  per lint top and parameter set; SpyGlass lint/lint_rtl on csun.edu
                  (project generated per top and set); out-of-range parameters must stop
                  elaboration (Verilator + GHDL, or VCS)
  --formal        VC Formal, the component's harness, every formal configuration, SV + VHDL
  --mutants       broken copies of SV RTL files: each must fail formal and the VCS sim
  --dc / --sta / --gls   Design Compiler (+ optional sram macro libraries), PrimeTime,
                  gate-level simulation with SDF (csun.edu)
  --uvm           UVM tests (xsim on the standard host, VCS on csun.edu) and UVM mutants
  --fpga          Vivado / Quartus out-of-context synthesis (+ optional utilisation check)

GROUP keys: name, dir (IP/common/verification/<dir>), title, components. Component keys:
  top, tb, params, defaults, sets, bad          as verify_stream.py
  pairs                                         default ["sv-sv", "sv-vhdl", "vhdl-vhdl"]
  rtl(lang, p)                                  DUT files, analysis order (deps first)
  bench_sv(p) / bench_vhdl(p)                   extra bench-language files (references)
  tb_sv / tb_vhdl                               bench file paths (None: no such bench)
  golden(p, wdir)                               optional: write a file, return its path
  lint                                          [(top, files(lang, p))]
  formal, formal_defaults, formal_top, formal_rtl(lang, p), formal_sva(p), formal_bind,
  formal_cfg (macro prefix)                     VC Formal
  formal_clock, formal_reset                    optional: clock and reset ports of formal_top
                                                (default clk, rst_n; the reset active low)
  formal_extra_clocks: [(port, period, random)]  optional: more clocks (claude_vcf VcfJob;
  formal_extra_resets: [(port, "low"|"high")]     random = only a minimum period) and resets
  formal_assume_proven                          optional: proven lemmas become assumptions
  formal_max_time: [(job glob, time)]           optional: VC Formal time limit for matching
                                                configurations (job name without _sv / _vhdl),
                                                instead of --max-time
  vhdl_generates(p) / vhdl_gen_src              optional: if-generate labels of the VHDL DUT
                                                elaborated per set (VCS-MX coverage, below)
  vcs_vhdl_time_res: "1 PS"                     optional: VCS-MX TIME_RESOLUTION for the
                                                pure-VHDL bench (default 1 NS rounds ps delays)
  dc: [(suffix, params)], dc_top, dc_rtl(lang, p), gls_tb, gls_files(p), macros(p)
  dc_timing_passes: n                           optional: up to n extra incremental compiles
                                                while setup is violated (synth.tcl)
  dc_dft_ok: [(class, cell regex)]              optional: dft_drc findings accepted by a user
                                                decision (e.g. D14 on claude_clk_div's
                                                half-period copy b_q_reg)
  dc_no_paths: bool                             optional: the netlist has no timing path
                                                (claude_clk_pll: the PLL macro's pin model);
                                                DC / PrimeTime pass without slacks, every
                                                other check (DRV, check_timing, dft) stays
  gls: bool                                     optional, default True: False = no gate-level
                                                simulation of the component
  lint_params: {param: value}                   optional: parameter overrides of the lint
                                                runs (Verilator, GHDL, Yosys, SpyGlass)
  dc_in2out_ok: [(input glob, output glob)]     intended combinational input-to-output
                                                paths, not counted by the IN2OUT gate
  dc_tech: bool                                 optional: every DC variant gets TECH = the
                                                PDK's claude_tech_pkg value (clock cells:
                                                the technology leaf), no SRAM macros
  dc_sdc: path                                  optional: the cell's own constraint file,
                                                sourced by synth.tcl in place of the default
                                                clock / IO constraints (COMP_SDC)
  dc_link_libs: fn(pdk) -> [.db]                optional: extra link libraries for DC and
                                                PrimeTime (e.g. SAED14's cg cells)
  ghdl_synth_flags: [flag]                      optional: extra flags of the GHDL synthesis
                                                checks (lint, yosys+ghdl, param-check), e.g.
                                                --latches for the clock cells' generic ICG
  known_failures: [{pdks, flows, variants, why}] accepted timing failures (dc / sta / gls),
                                                see accept_known(); lines read "KNOWN:"
  incdirs: [dir]                                extra SV include directories of the benches
  mutants: [(name, rtl file path, original text, replacement)]
  uvm: dict(top, tests, files(lang, p) -> (vhdl, sv), sets)  (top per component: one
                                                UVM top per protocol is fine)
  uvm_mutants: [(set, name, rtl file path, original text, replacement)]
  fpga: [(tag, top, files(lang, p), params, check-regex or None)]
  fpga_tool_params: optional {tool: fn(params) -> dict}; tool "vivado" / "quartus". The
                    dict is merged over params for that tool only (files(lang, p) and
                    the generics both see it), e.g. the fifo's TECH = ALTERA for Quartus.
  fpga_quartus_sv2005: optional bool; Quartus reads SystemVerilog-2005 copies of the SV
                    files (quartus_sv.py: explicit generate regions, genvars, header
                    localparams), written into the netlist's work directory.

Requires IP_COMMON_PATH (source any IP's setup.sh).
"""

import argparse
import datetime
import fnmatch
import glob
import os
import re
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import verify_mst_if as vm          # noqa: E402  (shared helpers: run, coverage, DC / STA judges)
from ip_tool_base import ON_CSUN    # noqa: E402

run, fresh_dir, judge_sim, run_parallel = vm.run, vm.fresh_dir, vm.judge_sim, vm.run_parallel

LANGS = ["sv", "vhdl"]
PAIRS = ["sv-sv", "sv-vhdl", "vhdl-vhdl"]   # bench-DUT
COV_TARGET = vm.COV_TARGET
COV_METRICS = vm.COV_METRICS
STATE = {"coverage": False}

# Memory safety on the standard host (15 GB RAM, 1 GB swap; a K = 4096 Verilator build took
# the whole PC down on 2026-12-01). The runner re-executes itself in a systemd user scope
# with MemoryMax (default 10G, env CLAUDE_MEM_MAX) and no swap: the runner and every tool
# it starts share that budget, and the kernel kills only them if it is exceeded.
MEM_MAX = os.environ.get("CLAUDE_MEM_MAX", "10G")
# Simulators that compile the design into one large program (C++ / native code); very wide
# parameter sets (a component's "heavy_sets") run only on the interpreting simulators
# (Icarus, GHDL) and on csun.edu's VCS / Xcelium.
COMPILED_LIMITED = {"verilator", "xsim", "modelsim"}
SIM_PAIRS = {"icarus": ["sv-sv"], "verilator": ["sv-sv"], "ghdl": ["vhdl-vhdl"],
             "vcs_vhdl": ["vhdl-vhdl"], "xsim": ["sv-sv", "sv-vhdl"],
             "modelsim": ["sv-sv", "sv-vhdl"], "vcs": ["sv-sv", "sv-vhdl"],
             "xcelium": ["sv-sv", "sv-vhdl"]}


def enter_memory_scope():
    """Re-exec this runner under systemd-run --user --scope -p MemoryMax=... (once)."""
    if ON_CSUN or os.environ.get("CLAUDE_MEM_SCOPE") or MEM_MAX in ("0", "none"):
        return
    if not shutil.which("systemd-run"):
        print(f"WARNING: systemd-run not found: no {MEM_MAX} memory cap", flush=True)
        return
    env = dict(os.environ, CLAUDE_MEM_SCOPE=MEM_MAX)
    cmd = ["systemd-run", "--user", "--scope", "--quiet", "-p", f"MemoryMax={MEM_MAX}",
           "-p", "MemorySwapMax=0", sys.executable] + sys.argv
    print(f"[memory] running under a {MEM_MAX} cgroup cap (no swap)", flush=True)
    sys.stdout.flush()
    os.execvpe("systemd-run", cmd, env)


class Paths:
    def __init__(self, common, group):
        self.common = common
        self.rtl_sv = os.path.join(common, "design", "rtl", "verilog")
        self.rtl_vhdl = os.path.join(common, "design", "rtl", "vhdl")
        self.tasks = os.path.join(common, "verification", "tasks")
        self.formal = os.path.join(common, "verification", "formal")
        self.gdir = os.path.join(common, "verification", group["dir"])
        self.work = os.path.join(self.gdir, "work")
        self.results = os.path.join(self.gdir, "results.log")
        self.synth = os.path.join(common, "synthesis", "comp")


def params_of(c, pset):
    p = dict(c["defaults"])
    p.update(c["sets"].get(pset, {}) if isinstance(pset, str) else pset)
    return p


def subst(files, rtl):
    """Replace files by mutant copies: rtl = {original path: mutant path}."""
    return [rtl.get(f, f) for f in files] if rtl else list(files)


def _vcs_setup(wdir, time_res=None):
    """synopsys_sim.setup for a VCS run. time_res (e.g. "1 PS") sets TIME_RESOLUTION for
    a pure-VHDL run: VCS-MX defaults to 1 NS and rounds a bench's ps delays (component
    key vcs_vhdl_time_res; tb_claude_clk_mux2.vhd hung at 1 NS, 2026-12-22)."""
    with open(os.path.join(wdir, "synopsys_sim.setup"), "w") as fh:
        fh.write("WORK > DEFAULT\nDEFAULT : ./work_lib\n")
        if time_res:
            fh.write(f"TIME_RESOLUTION = {time_res}\n")
    os.makedirs(os.path.join(wdir, "work_lib"), exist_ok=True)


# ---------------------------------------------------------------------------
# Simulation
# ---------------------------------------------------------------------------

def sv_sources(c, pair, p, rtl=None):
    """(sv files, vhdl files) for an SV-bench pair."""
    dut_lang = pair.split("-")[1]
    sv, vhdl = [], []
    if dut_lang == "vhdl":
        vhdl += c["rtl"]("vhdl", p)
    else:
        sv += subst(c["rtl"]("sv", p), rtl)
    sv += c.get("bench_sv", lambda p: [])(p) + [c["tb_sv"]]
    return sv, vhdl


def vhdl_sources(c, p):
    return c["rtl"]("vhdl", p) + c.get("bench_vhdl", lambda p: [])(p) + [c["tb_vhdl"]]


def _incs(paths, c, flag, join=False):
    """Include-directory options: the shared tasks directory plus the component's "incdirs"."""
    out = []
    for d in [paths.tasks] + c.get("incdirs", []):
        out += [flag + d] if join else [flag, d]
    return out


def _golden(c, p, wdir):
    return c["golden"](p, wdir) if c.get("golden") else None


def _uniq(files):
    out = []
    for f in files:
        if f not in out:
            out.append(f)
    return out


def run_icarus(paths, c, pair, p, wdir, rtl=None):
    if pair != "sv-sv":
        return None, ""
    top, log, vvp = c["tb"], os.path.join(wdir, "sim.log"), os.path.join(wdir, "sim.vvp")
    sv, _ = sv_sources(c, pair, p, rtl)
    gp = [f"-P{top}.{k}={v}" for k, v in p.items()]
    rc, _ = run(["iverilog", "-g2012"] + _incs(paths, c, "-I") + gp + ["-o", vvp] + _uniq(sv), wdir, log)
    if rc != 0:
        return False, "iverilog compile failed"
    g = _golden(c, p, wdir)
    run(["vvp", "-n", vvp] + ([f"+GOLDEN={g}"] if g else []), wdir, log)
    return judge_sim(log, top)


def run_verilator(paths, c, pair, p, wdir, rtl=None):
    if pair != "sv-sv":
        return None, ""
    top, log, obj = c["tb"], os.path.join(wdir, "sim.log"), os.path.join(wdir, "obj")
    sv, _ = sv_sources(c, pair, p, rtl)
    gp = [f"-G{k}={v}" for k, v in p.items()]
    rc, _ = run(["verilator", "--binary", "--timing", "-j", "1", "--top-module", top,
                 "--timescale", "1ns/1ps", "-Mdir", obj, "-Wno-fatal", "-Wno-lint",
                 "-Wno-style"] + _incs(paths, c, "-I", join=True) + gp + _uniq(sv), wdir, log)
    if rc != 0:
        return False, "verilator build failed"
    g = _golden(c, p, wdir)
    run([os.path.join(obj, f"V{top}")] + ([f"+GOLDEN={g}"] if g else []), wdir, log)
    return judge_sim(log, top)


def run_ghdl(paths, c, pair, p, wdir, rtl=None):
    if pair != "vhdl-vhdl" or not c.get("tb_vhdl"):
        return None, ""
    top, log = c["tb"], os.path.join(wdir, "sim.log")
    for f in _uniq(vhdl_sources(c, p)):
        rc, _ = run(["ghdl", "-a", "--std=08", "-frelaxed", f"--workdir={wdir}", f], wdir, log)
        if rc != 0:
            return False, f"ghdl -a failed on {os.path.basename(f)}"
    rc, _ = run(["ghdl", "-e", "--std=08", "-frelaxed", f"--workdir={wdir}", top], wdir, log)
    if rc != 0:
        return False, "ghdl -e failed"
    g = _golden(c, p, wdir)
    gp = [f"-g{k}={v}" for k, v in p.items()] + ([f"-gGOLDEN={g}"] if g else [])
    run(["ghdl", "-r", "--std=08", "-frelaxed", f"--workdir={wdir}", top] + gp, wdir, log)
    return judge_sim(log, top)


def run_vcs_vhdl(paths, c, pair, p, wdir, rtl=None):
    if pair != "vhdl-vhdl" or not c.get("tb_vhdl"):
        return None, ""
    top, log = c["tb"], os.path.join(wdir, "sim.log")
    _vcs_setup(wdir, c.get("vcs_vhdl_time_res"))
    rc, _ = run(["vhdlan", "-full64", "-vhdl08"] + _uniq(vhdl_sources(c, p)), wdir, log)
    if rc != 0:
        return False, "vhdlan failed"
    g = _golden(c, p, wdir)
    gfile = os.path.join(wdir, "generics.txt")
    with open(gfile, "w") as fh:
        for k, v in list(p.items()) + ([("GOLDEN", f'"{g}"')] if g else []):
            fh.write(f"assign {v} /{top.upper()}/{k}\n")
    simv = os.path.join(wdir, "simv")
    rc, _ = run(["vcs", "-full64", "-lca", "-gfile", gfile, top, "-o", simv], wdir, log)
    if rc != 0:
        return False, "vcs elaboration failed"
    run([simv], wdir, log)
    return judge_sim(log, top)


def run_xsim(paths, c, pair, p, wdir, rtl=None):
    if pair == "vhdl-vhdl":
        return None, ""
    top, log = c["tb"], os.path.join(wdir, "sim.log")
    sv, vhdl = sv_sources(c, pair, p, rtl)
    if vhdl:
        rc, _ = run(["xvhdl", "-2008"] + _uniq(vhdl), wdir, log)
        if rc != 0:
            return False, "xvhdl failed"
    rc, _ = run(["xvlog", "-sv"] + _incs(paths, c, "-i") + _uniq(sv), wdir, log)
    if rc != 0:
        return False, "xvlog failed"
    gp = []
    for k, v in p.items():
        gp += ["-generic_top", f"{k}={v}"]
    rc, _ = run(["xelab", "-debug", "off", "--O0", "-timescale", "1ns/1ps"] + gp
                + [top, "-s", "snap"], wdir, log)
    if rc != 0:
        return False, "xelab failed"
    g = _golden(c, p, wdir)
    run(["xsim", "snap", "-R"] + (["-testplusarg", f"GOLDEN={g}"] if g else []), wdir, log)
    return judge_sim(log, top)


def run_modelsim(paths, c, pair, p, wdir, rtl=None):
    if pair == "vhdl-vhdl":
        return None, ""
    top, log = c["tb"], os.path.join(wdir, "sim.log")
    sv, vhdl = sv_sources(c, pair, p, rtl)
    run(["vlib", "work"], wdir, log)
    if vhdl:
        rc, _ = run(["vcom", "-2008", "-quiet"] + _uniq(vhdl), wdir, log)
        if rc != 0:
            return False, "vcom failed"
    rc, _ = run(["vlog", "-sv", "-quiet", "-timescale", "1ns/1ps"] + _incs(paths, c, "+incdir+", join=True)
                + _uniq(sv), wdir, log)
    if rc != 0:
        return False, "vlog failed"
    g = _golden(c, p, wdir)
    # Path-qualified: a plain -G<name> overrides every generic of that name in the design
    # (e.g. the sram macro's W inside the FIFO).
    gp = [f"-G/{top}/{k}={v}" for k, v in p.items()]
    run(["vsim", "-c", "-quiet", "-t", "1ps"] + gp + ([f"+GOLDEN={g}"] if g else [])
        + ["-do", "run -all; quit -f", top], wdir, log)
    return judge_sim(log, top)


def run_vcs(paths, c, pair, p, wdir, rtl=None):
    if pair == "vhdl-vhdl":
        return None, ""
    top, log = c["tb"], os.path.join(wdir, "sim.log")
    sv, vhdl = sv_sources(c, pair, p, rtl)
    simv = os.path.join(wdir, "simv")
    _vcs_setup(wdir)
    if vhdl:
        rc, _ = run(["vhdlan", "-full64", "-vhdl08"] + _uniq(vhdl), wdir, log)
        if rc != 0:
            return False, "vhdlan failed"
    rc, _ = run(["vlogan", "-full64", "-sverilog", "-timescale=1ns/1ps", ] + _incs(paths, c, "+incdir+", join=True)
                + _uniq(sv), wdir, log)
    if rc != 0:
        return False, "vlogan failed"
    gp = [f"-pvalue+{top}.{k}={v}" for k, v in p.items()]
    cov, cov_elab = [], []
    if STATE["coverage"]:
        hier = os.path.join(wdir, "cov_hier.cfg")
        with open(hier, "w") as fh:
            fh.write("".join(f"+tree {top}.{inst}\n" for inst in c.get("cov_inst", ["u_dut"])))
        cov = ["-cm", COV_METRICS, "-cm_dir", os.path.join(wdir, "cov.vdb")]
        cov_elab = cov + ["-cm_hier", hier, "-cm_noconst", "-cm_seqnoconst", "-lca"]
    rc, _ = run(["vcs", "-full64", "-timescale=1ns/1ps"] + gp + cov_elab + [top, "-o", simv],
                wdir, log)
    if rc != 0:
        return False, "vcs elaboration failed"
    g = _golden(c, p, wdir)
    run([simv] + ([f"+GOLDEN={g}"] if g else []) + cov + (["-cm_name", "tests"] if cov else []),
        wdir, log)
    return judge_sim(log, top)


def run_xcelium(paths, c, pair, p, wdir, rtl=None):
    if pair == "vhdl-vhdl":
        return None, ""
    top, log = c["tb"], os.path.join(wdir, "sim.log")
    sv, vhdl = sv_sources(c, pair, p, rtl)
    cmd = ["xrun", "-64", "-timescale", "1ns/1ps", "-sv"] + _incs(paths, c, "-incdir")
    for k, v in p.items():
        cmd += ["-gpg", f"{top}.{k} => {v}"]
    if vhdl:
        cmd += ["-v200x", "-inc_v200x_pkg"] + _uniq(vhdl)
    g = _golden(c, p, wdir)
    cmd += _uniq(sv) + ["-top", top] + ([f"+GOLDEN={g}"] if g else [])
    rc, _ = run(cmd, wdir, log)
    ok, why = judge_sim(log, top)
    if ok and rc != 0:
        return False, f"xrun exit code {rc}"
    return ok, why


SIMS = {"icarus": ("iverilog", run_icarus), "verilator": ("verilator", run_verilator),
        "ghdl": ("ghdl", run_ghdl), "xsim": ("xvlog", run_xsim),
        "modelsim": ("vsim", run_modelsim), "vcs": ("vcs", run_vcs),
        "vcs_vhdl": ("vhdlan", run_vcs_vhdl), "xcelium": ("xrun", run_xcelium)}


def sim_flow(paths, group, sims, comps, pairs, sets, jobs):
    results = []
    for sim in sims:
        tool, runner = SIMS[sim]
        if not shutil.which(tool):
            line = f"SKIPPED: sim {sim}  ({tool} not in PATH)"
            print("  " + line)
            results.append((None, line))
            continue
        todo = []
        for comp in comps:
            c = group["components"][comp]
            for pair in pairs:
                if pair not in c.get("pairs", PAIRS):
                    continue
                for s in (sets or c["sets"]):
                    if s not in c["sets"]:
                        continue
                    if sim in COMPILED_LIMITED and s in c.get("heavy_sets", []):
                        if pair not in SIM_PAIRS.get(sim, PAIRS):
                            continue
                        line = f"SKIPPED: sim {sim}/{comp}/{pair}/{s}  (heavy set: Icarus / GHDL / VCS only)"
                        print("  " + line)
                        results.append((None, line))
                        continue
                    todo.append((comp, pair, s))

        def one(t, sim=sim, runner=runner):
            comp, pair, s = t
            c = group["components"][comp]
            wdir = fresh_dir(os.path.join(paths.work, "sim", sim, comp, pair, s))
            ok, why = runner(paths, c, pair, params_of(c, s), wdir)
            if ok is None:
                return None
            line = f"{'PASS' if ok else 'FAIL'}: sim {sim}/{comp}/{pair}/{s}" + \
                   ("" if ok else f"  ({why})")
            print("  " + line, flush=True)
            return (ok, line)

        results += [r for r in run_parallel(one, todo, jobs) if r is not None]
    return results


# ---------------------------------------------------------------------------
# Code coverage (as verify_stream.py)
# ---------------------------------------------------------------------------

def vhdl_generate_ranges(path):
    """{label: (first line, last line)} of the labelled if-generate statements in a VHDL
    file ("<label> : if ... generate" .. "end generate <label>;")."""
    starts, out = {}, {}
    with open(path, errors="replace") as fh:
        for n, line in enumerate(fh, 1):
            code = line.split("--", 1)[0]
            m = re.match(r"^\s*(\w+)\s*:\s*if\b.*\bgenerate\b", code, re.IGNORECASE)
            if m:
                starts[m.group(1).lower()] = n
            m = re.match(r"^\s*end\s+generate\s+(\w+)\s*;", code, re.IGNORECASE)
            if m and m.group(1).lower() in starts:
                out[m.group(1).lower()] = (starts.pop(m.group(1).lower()), n)
    return out


def vhdl_skip_lines(c, params, dut=None):
    """Source lines of the VHDL DUT's if-generate branches not elaborated with params.

    VCS-MX instruments every if-generate branch of a VHDL design unit, also the ones the
    generics switch off, and reports their lines / conditions / branches as uncovered (the
    SV DUT's untaken generates are not instrumented). A component lists its labels in
    "vhdl_generates": lambda params -> {label: elaborated}, for the file "vhdl_gen_src".
    A component with several DUT modules (cov_duts) may instead give "vhdl_gen_src" as
    {dut module: file} and "vhdl_generates" as lambda params, dut -> {label: elaborated};
    a DUT module without an entry has no if-generates (nothing skipped).
    Every labelled if-generate of the file must be in the map, and cov_items() rejects a
    covered item on a skipped line, so a wrong map fails instead of hiding a gap."""
    if not c.get("vhdl_generates"):
        return set(), None
    src = c["vhdl_gen_src"]
    if isinstance(src, dict):
        if dut not in src:
            return set(), None
        ranges = vhdl_generate_ranges(src[dut])
        gens = c["vhdl_generates"](params, dut)
    else:
        ranges = vhdl_generate_ranges(src)
        gens = c["vhdl_generates"](params)
    elab = {k.lower(): v for k, v in gens.items()}
    missing = sorted(set(ranges) - set(elab))
    if missing:
        return set(), f"vhdl_generates misses {', '.join(missing)}"
    skip = set()
    for label, (a, b) in ranges.items():
        if not elab[label]:
            skip.update(range(a, b + 1))
    return skip, None


def coverage_flow(paths, group, comps, jobs):
    """Gate 1, every run and DUT module: score after the waivers in
    <dir>/coverage_waivers.txt >= COV_TARGET. Gate 2, per component, DUT module and DUT
    language: every VCS run merged (urg -flex_merge modules) >= COV_TARGET. A component
    lists its DUT modules in cov_duts (default: its top)."""
    base = os.path.join(paths.work, "sim", "vcs")
    rpt = fresh_dir(os.path.join(paths.work, "coverage"))
    runs = []
    for comp in comps:
        for pair in PAIRS:
            pdir = os.path.join(base, comp, pair)
            if os.path.isdir(pdir):
                for s in sorted(os.listdir(pdir)):
                    d = os.path.join(pdir, s)
                    if not os.path.isdir(os.path.join(d, "cov.vdb")):
                        continue
                    # A set the component no longer defines left its database from an
                    # earlier run (claude_fifo_sync ecc_fwft_d1, removed 2026-12-08, failed
                    # the 2026-12-09 csun.edu run): its line numbers belong to older RTL, so
                    # it is not merged; --clean removes it.
                    if s not in group["components"][comp]["sets"]:
                        print(f"  NOTE: coverage {comp}/{pair}/{s}  (set no longer defined: "
                              f"stale database ignored, {d})")
                        continue
                    runs.append((comp, pair, s, d))
    if not runs:
        return [(False, "FAIL: coverage  (no VCS coverage database: --coverage needs --sim vcs)")]

    def duts_of(comp):
        c = group["components"][comp]
        return c.get("cov_duts", [c["top"]])

    def one(r):
        comp, pair, s, d = r
        out = os.path.join(d, "cov_report")
        run(["urg", "-full64", "-lca", "-dir", os.path.join(d, "cov.vdb"), "-format", "text",
             "-report", out], d, os.path.join(d, "urg.log"))
        return r

    wfile = os.path.join(paths.gdir, "coverage_waivers.txt")
    waivers = vm.load_cov_waivers(wfile) if os.path.isfile(wfile) else []
    used = set()
    results, table, waived_txt, gaps_txt = [], [], [], []
    for comp, pair, s, d in run_parallel(one, runs, jobs):
        out = os.path.join(d, "cov_report")
        for dut in duts_of(comp):
            label = f"{comp}/{pair}/{s}" + (f"/{dut}" if len(duts_of(comp)) > 1 else "")
            row = vm.urg_dut_row(out, None, dut=dut)
            if row is None:
                results.append((False, f"FAIL: coverage {label}  (no urg row, see {d}/urg.log)"))
                continue
            skip, err = (vhdl_skip_lines(group["components"][comp],
                                         params_of(group["components"][comp], s), dut)
                         if pair.split("-")[1] == "vhdl" else (set(), None))
            if err:
                results.append((False, f"FAIL: coverage {label}  ({err})"))
                continue
            items = vm.cov_items(os.path.join(out, "modinfo.txt"), None, dut=dut,
                                 skip_lines=skip)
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
            vdbs = [os.path.join(d, "cov.vdb") for c_, pair, _, d in runs
                    if c_ == comp and pair.split("-")[1] == lang]
            if not vdbs:
                continue
            tag = f"{comp}_{lang}"
            out = os.path.join(rpt, f"merged_{tag}")
            log = os.path.join(rpt, f"urg_{tag}.log")
            run(["urg", "-full64", "-lca", "-flex_merge", "modules", "-format", "both",
                 "-report", out, "-dbname", os.path.join(rpt, f"merged_{tag}.vdb")]
                + sum((["-dir", v] for v in vdbs), []), rpt, log)
            for dut in duts_of(comp):
                row = vm.urg_dut_row(out, None, dut=dut)
                label = f"{comp}/{lang}/{dut} merged ({len(vdbs)} runs)"
                if row is None:
                    results.append((False, f"FAIL: coverage {label}  (urg merge failed, see {log})"))
                    continue
                # Waivers apply to the merge only if they hold in every merged run (an
                # item constant in all of them, e.g. a VHDL generic range check): the
                # waiver's run glob must match each run's label.
                rlabels = [f"{c_}/{pair}/{s_}" + (f"/{dut}" if len(duts_of(comp)) > 1 else "")
                           for c_, pair, s_, _ in runs
                           if c_ == comp and pair.split("-")[1] == lang]
                every = [w for w in waivers
                         if all(vm.run_glob_match(rl.lower(), w[0]) for rl in rlabels)]
                nw = 0
                if every and rlabels:
                    items = vm.cov_items(os.path.join(out, "modinfo.txt"), None, dut=dut)
                    if not isinstance(items, str):
                        row, waived, _ = vm.apply_cov_waivers(items, rlabels[0], every, set())
                        nw = len(waived)
                merged.append((label, row))
                results.append(vm._cov_line(float(row[0]) >= COV_TARGET, label, row,
                                            f"; {nw} waived (in every run)" if nw else ""))
    with open(os.path.join(rpt, "per_run.txt"), "w") as fh:
        fh.write(f"{group['name']} code coverage per VCS run (target {COV_TARGET:.0f}, after "
                 f"waivers in {os.path.relpath(wfile, paths.common)})\n")
        for label, row, wrow, nw in table:
            fh.write(f"{label:56}{row[0]:>8}  " + " / ".join(wrow) + f"  ({nw})\n")
    with open(os.path.join(rpt, "waived.txt"), "w") as fh:
        fh.write("\n".join(waived_txt) + "\n")
    with open(os.path.join(rpt, "gaps.txt"), "w") as fh:
        fh.write("\n".join(gaps_txt) + "\n")
    unused = [w for i, w in enumerate(waivers) if i not in used]
    with open(os.path.join(rpt, "unused_waivers.txt"), "w") as fh:
        fh.write("".join(f"{r} {m} {i}  # {why}\n" for r, m, i, why in unused))
    with open(os.path.join(rpt, "summary.txt"), "w") as fh:
        for label, row in merged:
            fh.write(f"{label:56}" + "".join(f"{v:>8}" for v in row) + "\n")
    print(f"  [coverage] {rpt}: {len(waived_txt)} waived, {len(gaps_txt)} open, "
          f"{len(unused)} waivers unused")
    for _, line in results:
        print("  " + line, flush=True)
    return results


# ---------------------------------------------------------------------------
# Lint
# ---------------------------------------------------------------------------

def verilator_flags(paths):
    f = os.path.join(paths.gdir, "lint", "verilator.flags")
    flags = []
    if os.path.isfile(f):
        with open(f) as fh:
            for line in fh:
                line = line.strip()
                if line and not line.startswith("#"):
                    flags += line.split()
    return flags or ["--lint-only", "-Wall"]


def spyglass_project(path, top, files, over):
    with open(path, "w") as fh:
        fh.write(f"# SpyGlass project - {top} SV lint (generated by verify_comp.py)\n")
        fh.write("set_option projectwdir .\nset_option enableSV yes\n")
        fh.write(f"set_option top {top}\n")
        # Wide parameter sets (claude_ecc K = 4096: R x K = 53k-bit vectors) are
        # otherwise skipped by W123 / W528 ("size too big thus not processed").
        fh.write("set_parameter handle_large_bus yes\n")
        if over:
            fh.write("set_option param { " + " ".join(f"{top}.{k}={v}" for k, v in over.items())
                     + " }\n")
        fh.write("read_file -type verilog { \\\n" + "".join(f"  {f} \\\n" for f in files) + "}\n")


SPYGLASS_LOOP_LIMIT = 16384     # generate loops up to K = 4096 (default 2048)


def spyglass_lint(paths, prj, top, name, wdir):
    """vc_static_shell on a script of our own instead of spyglass_vc -project, so
    that lint_max_loop_limit (an app variable, which a .prj cannot set) is raised
    before the project is read: otherwise LINT_LOOP_LIMIT_EXHAUST at K = 4096."""
    log = os.path.join(wdir, "spyglass.log")
    tcl = prj + ".run.tcl"
    with open(tcl, "w") as fh:
        fh.write(f"set_app_var lint_max_loop_limit {SPYGLASS_LOOP_LIMIT}\n"
                 f"sg_read_project -project {prj} -goal {vm.SPYGLASS_GOAL} -app lint -run\n"
                 "quit\n")
    run(["vc_static_shell", "-full64", "-f", tcl], wdir, log)
    found = [os.path.join(r, f) for r, _, fs in os.walk(os.path.join(wdir, "vcst_rtdb"))
             for f in fs if f == "moresimple.rpt"]
    if not found:
        return (False, f"FAIL: lint spyglass {name}  (no report; see {log})")
    real = []
    with open(found[0]) as fh:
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
    return (ok, "\n      ".join([f"{'PASS' if ok else 'FAIL'}: lint spyglass {name}  "
                                 f"({len(real)} finding(s))"] + real))


def vcs_param_check(paths, top, files_fn, over, wdir):
    caught = []
    for lang in LANGS:
        tag = "_".join(f"{k}{v}" for k, v in over.items())
        d = fresh_dir(os.path.join(wdir, f"{top}_{tag}_{lang}"))
        log = os.path.join(d, "vcs.log")
        _vcs_setup(d)
        p = dict(over)
        files = files_fn(lang, p)
        if lang == "sv":
            rc, _ = run(["vlogan", "-full64", "-sverilog"] + files, d, log)
            ov = [f"-pvalue+{top}.{k}={v}" for k, v in over.items()]
        else:
            rc, _ = run(["vhdlan", "-full64", "-vhdl08"] + files, d, log)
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


def lint_flow(paths, group, comps):
    results = []
    wroot = fresh_dir(os.path.join(paths.work, "lint"))
    use_vcs = not (shutil.which("verilator") or shutil.which("ghdl")) and shutil.which("vcs")
    for comp in comps:
        c = group["components"][comp]
        for top, files_fn in c["lint"]:
            log = os.path.join(wroot, f"{top}.log")
            for s, over in c["sets"].items():
                # lint_params: overrides for lint / Yosys / SpyGlass only (claude_clk_pll:
                # TECH = SAED32, the generic model is simulation only).
                p = dict(params_of(c, s), **c.get("lint_params", {}))
                ov = dict({k: v for k, v in over.items() if k in c["params"]},
                          **c.get("lint_params", {}))
                sv, vhd = files_fn("sv", p), files_fn("vhdl", p)
                if shutil.which("verilator"):
                    rc, out = run(["verilator"] + verilator_flags(paths)
                                  + [f"-G{k}={v}" for k, v in ov.items()]
                                  + ["--top-module", top] + sv, wroot, log)
                    ok = rc == 0 and "%Warning" not in out and "%Error" not in out
                    results.append((ok, f"{'PASS' if ok else 'FAIL'}: lint verilator {top}/{s}"))
                else:
                    results.append((None, f"SKIPPED: lint verilator {top}/{s}  (not in PATH)"))
                if shutil.which("ghdl"):
                    gw = fresh_dir(os.path.join(wroot, "ghdl", top, s))
                    ok, outs = True, ""
                    for f in vhd:
                        rc, o = run(["ghdl", "-a", "--std=08", f"--workdir={gw}", f], wroot, log)
                        ok, outs = ok and rc == 0, outs + o
                    rc, o = run(["ghdl", "--synth", "--std=08", f"--workdir={gw}"]
                                + c.get("ghdl_synth_flags", [])
                                + [f"-g{k}={v}" for k, v in ov.items()] + [top], wroot, log)
                    ok = ok and rc == 0 and "warning" not in (outs + o).lower()
                    results.append((ok, f"{'PASS' if ok else 'FAIL'}: lint ghdl {top}/{s}"))
                else:
                    results.append((None, f"SKIPPED: lint ghdl {top}/{s}  (not in PATH)"))
                if s in c.get("heavy_sets", []):
                    results.append((None, f"SKIPPED: synth yosys {top}/{s}  (heavy set)"))
                elif shutil.which("yosys"):
                    chp = " ".join(f"-set {k} {v}" for k, v in ov.items())
                    rd = f"read_verilog -sv {' '.join(sv)}; "
                    scr = rd + (f"chparam {chp} {top}; " if chp else "") + f"synth -top {top}"
                    rc, _ = run(["yosys", "-q", "-p", scr], wroot, log)
                    results.append((rc == 0, f"{'PASS' if rc == 0 else 'FAIL'}: synth yosys "
                                             f"{top}/{s} (sv)"))
                    gg = " ".join(f"-g{k}={v}" for k, v in ov.items())
                    rc, _ = run(["yosys", "-m", "ghdl", "-q", "-p",
                                 f"ghdl --std=08 {' '.join(c.get('ghdl_synth_flags', []))} {gg} "
                                 f"{' '.join(vhd)} -e {top}; synth -top {top}"],
                                wroot, log)
                    results.append((rc == 0, f"{'PASS' if rc == 0 else 'FAIL'}: synth yosys+ghdl "
                                             f"{top}/{s} (vhdl)"))
                else:
                    results.append((None, f"SKIPPED: synth yosys {top}/{s}  (not in PATH)"))
                if shutil.which("spyglass_vc"):
                    sw = fresh_dir(os.path.join(wroot, "spyglass", f"{top}_{s}"))
                    prj = os.path.join(sw, f"{top}_{s}.prj")
                    spyglass_project(prj, top, sv, ov)
                    results.append(spyglass_lint(paths, prj, top, f"{top}_{s}", sw))
            if shutil.which("spyglass_vc") and not shutil.which("ghdl"):
                results.append((None, f"SKIPPED: lint {top} (vhdl)  (csun.edu: no GHDL, and "
                                      "SpyGlass has no VHDL-2008 mode)"))
            if use_vcs:
                ctl = vcs_param_check(paths, top, files_fn, {}, os.path.join(wroot, "vcs_param"))
                ok = not any(ctl)
                results.append((ok, f"{'PASS' if ok else 'FAIL'}: param-check {top} defaults "
                                    "accepted (control, vcs)"))
            for over in c["bad"].get(top, []) if isinstance(c["bad"], dict) else c["bad"]:
                tag = ",".join(f"{k}={v}" for k, v in over.items())
                p = dict(c["defaults"], **over)
                caught = []
                if shutil.which("verilator"):
                    rc, _ = run(["verilator", "--lint-only", "--top-module", top]
                                + [f"-G{k}={v}" for k, v in over.items()] + files_fn("sv", p),
                                wroot, log)
                    caught.append(rc != 0)
                if shutil.which("ghdl"):
                    gw = fresh_dir(os.path.join(wroot, "ghdl_bad", top, tag.replace(",", "_")))
                    for f in files_fn("vhdl", p):
                        run(["ghdl", "-a", "--std=08", f"--workdir={gw}", f], wroot, log)
                    rc, _ = run(["ghdl", "--synth", "--std=08", f"--workdir={gw}"]
                                + c.get("ghdl_synth_flags", [])
                                + [f"-g{k}={v}" for k, v in over.items()] + [top], wroot, log)
                    caught.append(rc != 0)
                if not caught and use_vcs:
                    caught = vcs_param_check(paths, top, files_fn, over,
                                             os.path.join(wroot, "vcs_param"))
                if not caught:
                    results.append((None, f"SKIPPED: param-check {top} {tag}  (no tool)"))
                    continue
                ok = all(caught)
                results.append((ok, f"{'PASS' if ok else 'FAIL'}: param-check {top} {tag}"))
    for ok, line in results:
        print("  " + line)
    return results


# ---------------------------------------------------------------------------
# Formal (VC Formal) and mutants
# ---------------------------------------------------------------------------

def _vcf():
    import claude_vcf as cv  # noqa: E402
    return cv


def formal_tag(c, cfg):
    full = dict(c["defaults"], **c.get("formal_defaults", {}))
    return "".join(f"_{k.lower()}{v}" for k, v in cfg.items() if full.get(k) != v) or "_default"


def formal_jobs(paths, cv, group, comps, langs, max_time, rtl=None, cfgs=None, tag=""):
    jobs = []
    for comp in comps:
        c = group["components"][comp]
        if not c.get("formal"):
            continue
        top = c["formal_top"]
        for over in (cfgs if cfgs is not None else c["formal"]):
            cfg = dict(c["defaults"], **c.get("formal_defaults", {}))
            cfg.update(over)
            for lang in langs:
                name = f"{top}{formal_tag(c, over)}_{lang}{tag}"
                cfg_dir = os.path.join(paths.work, "formal_cfg", name)
                os.makedirs(cfg_dir, exist_ok=True)
                with open(os.path.join(cfg_dir, f"{c['formal_cfg_file']}"), "w") as fh:
                    fh.write(f"// Generated by verify_comp.py for {name}\n")
                    for k, v in cfg.items():
                        fh.write(f"`define {c['formal_cfg']}_{k} {v}\n")
                p = {k: cfg[k] for k in c["params"]}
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
                rtl_files = c["formal_rtl"](lang, p)
                if lang == "sv":
                    rtl_files = subst(rtl_files, rtl)
                jobs.append(cv.VcfJob(
                    name=name, top=top, lang=lang, proto="stream",
                    rtl_files=rtl_files, sva_files=c["formal_sva"](p),
                    bind_module=c["formal_bind"], incdirs=[cfg_dir, os.path.dirname(
                        c["formal_sva"](p)[-1])],
                    max_time=next((t for g, t in c.get("formal_max_time", [])
                                   if fnmatch.fnmatchcase(f"{top}{formal_tag(c, over)}", g)),
                                  max_time),
                    clock=c.get("formal_clock", "clk"), reset=c.get("formal_reset", "rst_n"),
                    reset_sense="low",
                    extra_clocks=list(c.get("formal_extra_clocks", [])),
                    extra_resets=list(c.get("formal_extra_resets", [])),
                    assume_proven=bool(c.get("formal_assume_proven")),
                    elab_opts=" ".join(elab)))
    return jobs


def _vcf_seconds(t):
    """VC Formal time limit ("30M", "4H", "90S", "45") in seconds."""
    m = re.fullmatch(r"(\d+)([HMS]?)", str(t).strip().upper())
    return int(m.group(1)) * {"H": 3600, "M": 60, "S": 1, "": 60}[m.group(2)] if m else 0


# VC Formal starts 4 prover workers per job. Its time limit is wall-clock time, so jobs
# that share the CPUs reach less: on csun.edu (8 CPUs) three jobs at once turned a 15-minute
# proof into an inconclusive one (claude_fifo_sync SRAM + ECC, 2026-12-06). At most
# cpu_count / 4 formal jobs run at once.
VCF_WORKERS = 4


def formal_flow(paths, group, comps, langs, max_time, traces, n_jobs, only=None):
    cv = _vcf()
    vcf = cv.find_vcf()
    if not vcf:
        return [(False, "FAIL: formal  (vcf not found in PATH: VC Formal is a csun.edu tool)")]
    print(f"  Tool: {cv.vcf_version(vcf)}")
    wf = os.path.join(paths.gdir, "formal", "formal_waivers.txt")
    waivers = cv.load_waivers(wf) if os.path.isfile(wf) else []
    jobs = formal_jobs(paths, cv, group, comps, langs, max_time)
    # Longest time limit first (formal_max_time), so a long job does not start last.
    jobs.sort(key=lambda j: -_vcf_seconds(j.max_time))
    if only:   # --formal-job: only the matching jobs
        jobs = [j for j in jobs if any(fnmatch.fnmatchcase(j.name, g) for g in only)]
        if not jobs:
            return [(False, f"FAIL: formal  (no job matches {only})")]
    n_jobs = max(1, min(n_jobs, (os.cpu_count() or VCF_WORKERS) // VCF_WORKERS))

    def one(job):
        r = cv.run_job(job, os.path.join(paths.work, "formal", job.name), waivers,
                       traces=traces, vcf=vcf)
        line = cv.summary_line(r).replace(": ", ": formal ", 1)
        detail = [f"      FAILING {p.kind} {p.name}: {why}" for p, why in r.failures]
        detail += [f"      waived  {p.kind} {p.name}: {why}" for p, why in r.waived]
        print("\n".join(["  " + line] + detail), flush=True)
        return r.passed, line

    return run_parallel(one, jobs, n_jobs)


def make_mutant(paths, comp, name, src, old, new):
    with open(src) as fh:
        text = fh.read()
    if text.count(old) != 1:
        return None
    d = os.path.join(paths.work, "mutants", comp, name)
    os.makedirs(d, exist_ok=True)
    path = os.path.join(d, os.path.basename(src))
    with open(path, "w") as fh:
        fh.write(text.replace(old, new))
    return path


def mutant_flow(paths, group, comps, max_time, n_jobs):
    """Every mutant must fail formal (first formal configuration, SV) and the VCS
    simulation of the SV bench (default set). PASS = killed by every tool present."""
    cv = _vcf()
    vcf = cv.find_vcf()
    results, todo = [], []
    for comp in comps:
        c = group["components"][comp]
        for m in c.get("mutants", []):
            name, src, old, new = m[:4]
            # {"set": sim set, "formal": formal cfg index; None = simulation only, e.g. a
            # reset mutant: formal holds the resets inactive}
            opt = m[4] if len(m) > 4 else {}
            path = make_mutant(paths, comp, name, src, old, new)
            if path is None:
                results.append((False, f"FAIL: mutant {comp}/{name}  (original text not found "
                                       "exactly once)"))
                continue
            todo.append((comp, name, {src: path}, opt))
    wf = os.path.join(paths.gdir, "formal", "formal_waivers.txt")
    waivers = cv.load_waivers(wf) if (vcf and os.path.isfile(wf)) else []

    def one(t):
        comp, name, rtl, opt = t
        c = group["components"][comp]
        killed = []
        if vcf and c.get("formal") and opt.get("formal", 0) is not None:
            job = formal_jobs(paths, cv, group, [comp], ["sv"], max_time, rtl=rtl,
                              cfgs=[c["formal"][opt.get("formal", 0)]], tag=f"_mut_{name}")[0]
            r = cv.run_job(job, os.path.join(paths.work, "formal", job.name), waivers, vcf=vcf)
            killed.append(("formal", r.ran and not r.passed,
                           ", ".join(p.name.split(".")[-1] for p, _ in r.failures[:3])))
        sim = "vcs" if shutil.which("vcs") else ("icarus" if shutil.which("iverilog") else None)
        if sim:
            wdir = fresh_dir(os.path.join(paths.work, "mutants", comp, f"sim_{name}"))
            ok, why = SIMS[sim][1](paths, c, "sv-sv",
                                   params_of(c, opt.get("set", c.get("mutant_set", "default"))),
                                   wdir, rtl=rtl)
            killed.append((f"sim {sim}", not ok, why[:80]))
        if not killed:
            return (None, f"SKIPPED: mutant {comp}/{name}  (no vcf, vcs or iverilog)")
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

def dc_variants(group, comps):
    """[(netlist name, comp, lang, params)]."""
    out = []
    for comp in comps:
        c = group["components"][comp]
        for lang in LANGS:
            for sfx, params in c.get("dc", []):
                out.append((c["dc_top"] + sfx + ("_vhdl" if lang == "vhdl" else ""), comp, lang,
                            params))
    return out


def macro_dbs(paths, pdk):
    """SRAM macro .db files of a PDK (as IP/system/sram/synthesis/run_vendor_synth.py)."""
    sys.path.insert(0, os.path.join(paths.common, "synthesis", "designcompiler"))
    if pdk == "saed90":
        return sorted(glob.glob(f"{vm.SAED90_PDK}/Memories/synopsys/models/SRAM*_max.db"))
    if pdk == "saed32":
        import build_saed32_sram_libs  # noqa: E402
        db = build_saed32_sram_libs.ensure_saed32_sram_db("ss0p95v125c_i0p95v")
        return [db] if db else []
    if pdk == "saed14":
        return [f"{vm.SAED14_EDK}/SAED14nm_EDK_SRAM/liberty/nldm/saed14sram_ss0p72v125c.db"]
    if pdk == "sky130":
        import build_sky130_libs  # noqa: E402
        return build_sky130_libs.ensure_sky130_sram_dbs(build_sky130_libs.SKY130_PDK) or []
    return []


TECH_OF = {"saed90": 3, "saed32": 4, "saed14": 5, "sky130": 6}

# Vendor SRAM macros inside a component (sram_macro_dp / sram_macro_dp_sky130, instance
# u_leaf, macros u_prim*): design-rule rows on the nets their read-data pins drive and
# their dft_drc TEST-451 black boxes are not part of PASS, as in the sram
# (IP/system/sram/synthesis/known_issues.md: macro-pin limits are vendor limits, left to
# physical design; a macro has no test model). Names as DC writes them for SV and VHDL.
MACRO_NET_RE = r"u_leaf/[ab]_row_rdata\["
MACRO_CELL_RE = r"u_leaf/(?:.*\.)?u_prim[^/]*$"
MACRO_PIN_RE = r"u_leaf/(?:.*\.)?u_prim[^/]*/[^/]+$"


def link_extra(group, comps, pdk):
    """Extra link libraries of a PDK for the components run ("dc_link_libs")."""
    out = []
    for comp in comps:
        fn = group["components"][comp].get("dc_link_libs")
        for db in (fn(pdk) if fn else []):
            if db not in out:
                out.append(db)
    return out


def has_macros(group, comp, p):
    c = group["components"][comp]
    return bool(c.get("macros") and c["macros"](dict(c["defaults"], **dict(p))))


# Accepted known failures ("known_failures" component key): a list of
# {"pdks": (...), "flows": ("dc", "sta", "gls"), "variants": <regex on the netlist name>,
#  "why": <text, with the known_issues.md that records the decision>}.
# Only a timing failure is accepted: dc with "timing VIOLATED" as its only reason, sta with
# setup (and its setup violators) only, gls when it compiled and annotated but the bench
# failed (the consequence of the missed timing, as sim_sram.py POSTSYN_KNOWN_FAILURES).
# Any other reason (DRV, latches, hold, dft, compile, SDF) still fails. Lines read "KNOWN:".
KNOWN_REASON_RE = {
    "dc": r"  \(timing VIOLATED\)$",
    "sta": r"  \(setup(?:, \d+ violators)?\)$",
    "gls": r"  \((?!compile failed|netlist|cell models|models not found|no SDF|Error-\[SDF).*\)$",
}


def accept_known(group, comp, flow, pdk, name, res):
    ok, line = res
    if ok:
        return res
    for k in group["components"][comp].get("known_failures", []):
        if (pdk in k["pdks"] and flow in k["flows"] and re.search(k["variants"], name)
                and re.search(KNOWN_REASON_RE[flow], line)):
            return (True, "KNOWN:" + line[len("FAIL:"):] + f"  [accepted: {k['why']}]")
    return res


def dc_flow(paths, group, comps, pdks, jobs):
    if not shutil.which("dc_shell"):
        return [(False, "FAIL: dc  (dc_shell not in PATH: Design Compiler is a csun.edu tool)")]
    tcl = os.path.join(paths.synth, "designcompiler", "synth.tcl")
    libs = dict(vm.PDKS)
    if "sky130" in pdks:
        dbs, b = vm.sky130_dbs(paths)
        libs["sky130"] = dbs[b.SKY130_SYNTH_CORNER] if dbs else None
    variants = dc_variants(group, comps)

    def spec(pdk):
        out, need_macros = [], False
        for n, comp, lang, p in variants:
            c = group["components"][comp]
            pp = dict(p)
            if c.get("macros") and c["macros"](dict(c["defaults"], **pp)):
                pp["TECH"] = TECH_OF[pdk]
                need_macros = True
            if c.get("dc_tech"):
                pp["TECH"] = TECH_OF[pdk]
            files = c["dc_rtl"](lang, dict(c["defaults"], **pp))
            out.append(f"{n}|{c['dc_top']}|{lang}|"
                       + (",".join(f"{k}={v}" for k, v in pp.items()) or "-") + "|"
                       + ",".join(files))
        return " ".join(out), need_macros

    def one(pdk):
        out = fresh_dir(os.path.join(paths.work, "dc", pdk))
        run_dir = fresh_dir(os.path.join(out, "run"))
        log = os.path.join(out, "dc.log")
        if not libs[pdk] or not os.path.isfile(libs[pdk]):
            return [(False, f"FAIL: dc {pdk}  (library not found: {libs[pdk]})")]
        sp, need = spec(pdk)
        macros = macro_dbs(paths, pdk) if need else []
        if need and not macros:
            return [(False, f"FAIL: dc {pdk}  (no SRAM macro libraries)")]
        # Intended combinational input-to-output paths ("dc_in2out_ok": [(from glob, to glob)]),
        # per variant: synth.tcl counts them apart (IN2OUT_OK) and only the rest in IN2OUT.
        ok_pairs = " ".join(
            f"{n}|" + ";".join(f"{a}>{b}" for a, b in group["components"][comp]["dc_in2out_ok"])
            for n, comp, _, _ in variants if group["components"][comp].get("dc_in2out_ok"))
        # Optional extra timing-driven incremental compiles ("dc_timing_passes": n), run by
        # synth.tcl only while setup is violated: a netlist that meets timing is unchanged.
        t_passes = " ".join(
            f"{n}|{group['components'][comp]['dc_timing_passes']}"
            for n, comp, _, _ in variants if group["components"][comp].get("dc_timing_passes"))
        # Optional per-cell constraint files ("dc_sdc") and extra link libraries
        # ("dc_link_libs"); absent for every component but the clock cells.
        sdcs = " ".join(f"{n}|{group['components'][comp]['dc_sdc']}"
                        for n, comp, _, _ in variants if group["components"][comp].get("dc_sdc"))
        env = dict(os.environ, COMP_PDK=pdk, COMP_LIB=libs[pdk], COMP_OUT_DIR=out,
                   COMP_VARIANTS=sp, COMP_MACROS=" ".join(macros), IP_COMMON_PATH=paths.common,
                   COMP_IN2OUT_OK=ok_pairs, COMP_TIMING_PASSES=t_passes, COMP_SDC=sdcs,
                   COMP_LINK_EXTRA=" ".join(link_extra(group, comps, pdk)))
        print(f"  [dc/{pdk}] running ...", flush=True)
        rc, text = run(["dc_shell", "-f", tcl], run_dir, log, timeout=vm.DC_TIMEOUT_S, env=env)
        done = rc == 0 and "Synthesis complete" in text
        lines = [accept_known(group, comp, "dc", pdk, n,
                              vm.judge_dc(out, pdk, n, done, text,
                                          *((MACRO_NET_RE, MACRO_CELL_RE)
                                            if has_macros(group, comp, p) else ("", "")),
                                          dft_ok=group["components"][comp].get("dc_dft_ok",
                                                                               ()),
                                          no_paths=group["components"][comp].get(
                                              "dc_no_paths", False)))
                 for n, comp, _, p in variants]
        for ok, line in lines:
            print("  " + line, flush=True)
        return lines

    return [r for rs in run_parallel(one, pdks, jobs) for r in rs]


def sta_flow(paths, group, comps, pdks, jobs):
    if not shutil.which("pt_shell"):
        return [(False, "FAIL: sta  (pt_shell not in PATH: PrimeTime is a csun.edu tool)")]
    tcl = os.path.join(paths.synth, "primetime", "sta.tcl")
    variants = dc_variants(group, comps)
    names = [n for n, _, _, _ in variants]
    need = any(group["components"][c].get("macros") and
               group["components"][c]["macros"](dict(group["components"][c]["defaults"], **p))
               for _, c, _, p in variants)

    def one(t):
        target, pdk, lib = t
        out = fresh_dir(os.path.join(paths.work, "sta", target))
        run_dir = fresh_dir(os.path.join(out, "run"))
        if not lib or not os.path.isfile(lib):
            return [(False, f"FAIL: sta {target}  (library not found: {lib})")]
        macros = macro_dbs(paths, pdk) if need else []
        env = dict(os.environ, PT_TARGET=target, PT_LIB=lib, PT_MACROS=" ".join(macros),
                   PT_LINK_EXTRA=" ".join(link_extra(group, comps, pdk)),
                   PT_NET_DIR=os.path.join(paths.work, "dc", pdk, "netlists"),
                   PT_RPT_DIR=os.path.join(out, "reports"), PT_VARIANTS=" ".join(names))
        print(f"  [sta/{target}] running ...", flush=True)
        rc, text = run(["pt_shell", "-f", tcl], run_dir, os.path.join(out, "pt.log"),
                       timeout=vm.DC_TIMEOUT_S, env=env)
        done = "PrimeTime STA complete" in text
        lines = [accept_known(group, comp, "sta", pdk, n,
                              vm.judge_sta(out, target, n, done,
                                           MACRO_PIN_RE if has_macros(group, comp, p) else "",
                                           no_paths=group["components"][comp].get(
                                               "dc_no_paths", False)))
                 for n, comp, _, p in variants]
        for ok, line in lines:
            print("  " + line, flush=True)
        return lines

    return [r for rs in run_parallel(one, vm.sta_targets(paths, pdks), jobs) for r in rs]


# Clock gates in an SDF simulation (user decision 2026-12-09, fifo_sync_<proto>): the gate's
# AND cell (DC's discrete gate, instance clk_gate_*/main_gate) delays its clock branch by
# 0.1-0.3 ns. STA signs off with an ideal clock (pre-CTS; clock-tree synthesis balances the
# branches at the SoC), so it does not see that skew, but an SDF simulation does: short paths
# from ungated flops then race the gated flops (propagated-clock PrimeTime on
# fifo_sync_ahb_opts SAED32: 24 hold violators, -0.07 ns). The gate-level run therefore
# simulates the clock STA assumed: a copy of the SDF with every delay of the gates' AND cells
# set to 0. Every other cell, the gates' latches included, keeps its SDF delay.
# Extended 2026-12-10 (user, after the SAED90 analysis): the same holds for the wires.
#  - Gated clock nets (INTERCONNECT from clk_gate_*/main_gate/<out>): part of the ideal
#    clock network in STA. SAED90's wire-load model gives them up to 166 ns, so VCS
#    swallowed the 5 ns clock pulses and the gated flops never clocked.
#  - The test-enable net (INTERCONNECT from u_cg_te_or/<out>, synth.tcl hookup_clock_gate_te):
#    constant 0 in STA (set_case_analysis), so never timed, and placed after compile, so
#    unbuffered (137 ns on SAED90); every gate's enable was X through reset. DFT insertion
#    buffers it in a SoC.
#  Both are set to 0; every other INTERCONNECT keeps its delay.
CG_AND_RE = re.compile(r"\(INSTANCE [^)]*clk_gate_[^)/]*/main_gate\)")
IDEAL_WIRE_RE = re.compile(r"^(\s*\(INTERCONNECT\s+(?:\S*clk_gate_[^/\s]*/main_gate/\S+|"
                           r"(?:\S*/)?u_cg_te_or/\S+)\s+\S+)(.*)$", re.M)
SDF_VALUE_RE = re.compile(r"\(\s*-?[0-9.]+(?:\s*:\s*-?[0-9.]*){0,2}\s*\)")


def sdf_ideal_clock_gates(src, dst):
    """Copy SDF *src* to *dst* with the clock-gate AND cells' delays (CG_AND_RE) and the
    gated-clock and test-enable wires (IDEAL_WIRE_RE) set to 0.
    Returns the number of cells and wires changed."""
    with open(src) as fh:
        parts = fh.read().split("(CELL")
    n = 0
    for i in range(1, len(parts)):
        if CG_AND_RE.search(parts[i]):
            parts[i] = SDF_VALUE_RE.sub("(0:0:0)", parts[i])
            n += 1
        else:
            parts[i], k = IDEAL_WIRE_RE.subn(
                lambda m: m.group(1) + SDF_VALUE_RE.sub("(0:0:0)", m.group(2)), parts[i])
            n += k
    with open(dst, "w") as fh:
        fh.write("(CELL".join(parts))
    return n


def run_gls(paths, group, name, comp, params, pdk, sdf, wdir):
    c = group["components"][comp]
    top = c["gls_tb"]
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
    p = dict(c["defaults"], **params)
    extra = c["gls_files"](p, pdk, wdir) if c.get("gls_files") else []
    missing = [f for f in cells + v_libs[1::2] + extra if not os.path.isfile(f)]
    if missing:
        return (False, f"FAIL: {tag}  (models not found: {missing[0]})")
    gp = [f"-pvalue+{top}.{k}={v}" for k, v in params_of(c, params).items()
          if k in c.get("gls_params", c["params"])]
    simv = os.path.join(wdir, "simv")
    if sdf:   # the clock STA assumed: a copy without the gates' AND / gated-clock / TE wire delays
        sdf_cg = os.path.join(wdir, f"{name}_ideal_cg.sdf")
        if sdf_ideal_clock_gates(sdf_file, sdf_cg):
            sdf_file = sdf_cg
    cmd = (["vcs", "-full64", "-sverilog", "-timescale=1ns/1ps", "-o", simv,
            "+notimingcheck", "+neg_tchk", "+vcs+initreg+random",
            "+define+CLAUDE_POSTSYN", f"+define+CLAUDE_DUT={name}"]
           + _incs(paths, c, "+incdir+", join=True)
           + (["-sdf", f"typ:{top}.u_dut:{sdf_file}"] if sdf else ["+delay_mode_zero"])
           + gp + cells + extra + [netlist] + c.get("gls_bench", lambda p: [])(p)
           + [c["gls_tb_file"]] + v_libs + ["-top", top])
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
    return (ok, f"{'PASS' if ok else 'FAIL'}: {tag}" + ("" if ok else f"  ({why})"))


def gls_flow(paths, group, comps, pdks, jobs, sdf=True):
    if not shutil.which("vcs"):
        return [(False, "FAIL: gls  (vcs not in PATH: gate-level simulation runs on csun.edu)")]
    # A component with "gls": False has no gate-level bench (claude_clk_pll: the netlist is
    # the wrapper around the PLL macro's pin model, nothing to simulate).
    runs = [(pdk, n, c, p) for pdk in pdks for n, c, _, p in dc_variants(group, comps)
            if group["components"][c].get("gls", True)]

    def one(r):
        pdk, name, comp, p = r
        wdir = fresh_dir(os.path.join(paths.work, "gls" if sdf else "gls_nosdf", pdk, name))
        res = run_gls(paths, group, name, comp, p, pdk, sdf, wdir)
        if sdf:   # without SDF the netlist is checked functionally: no timing to excuse
            res = accept_known(group, comp, "gls", pdk, name, res)
        print("  " + res[1], flush=True)
        return res

    return run_parallel(one, runs, jobs)


# ---------------------------------------------------------------------------
# FPGA (Vivado / Quartus, out of context)
# ---------------------------------------------------------------------------

def fpga_flow(paths, group, comps):
    results = []
    for comp in comps:
        c = group["components"][comp]
        for tag, top, files_fn, params, check in c.get("fpga", []):
            for lang in LANGS:
                tool_params = {t: dict(params, **fn(dict(c["defaults"], **params)))
                               for t, fn in c.get("fpga_tool_params", {}).items()}
                vparams = tool_params.get("vivado", params)
                qparams = tool_params.get("quartus", params)
                if shutil.which("vivado"):
                    files = files_fn(lang, dict(c["defaults"], **vparams))
                    w = fresh_dir(os.path.join(paths.work, "fpga", "vivado", f"{tag}_{lang}"))
                    rd = "\n".join((f"read_verilog -sv {f}" if f.endswith(".sv") else
                                    f"read_vhdl -vhdl2008 {f}") for f in files)
                    gen = " ".join(f"-generic {k}={v}" for k, v in vparams.items())
                    with open(os.path.join(w, "synth.tcl"), "w") as fh:
                        fh.write(f"{rd}\nsynth_design -top {top} -part xc7z010clg400-1 "
                                 f"-mode out_of_context {gen}\n"
                                 "report_utilization -file util.rpt\n")
                    log = os.path.join(w, "vivado.log")
                    run(["vivado", "-mode", "batch", "-nojournal", "-nolog", "-source",
                         "synth.tcl"], w, log)
                    with open(log, errors="replace") as fh:
                        ok = "synth_design completed successfully" in fh.read()
                    why = ""
                    if ok and check and check.get("vivado"):
                        u = os.path.join(w, "util.rpt")
                        txt = open(u, errors="replace").read() if os.path.isfile(u) else ""
                        if not re.search(check["vivado"], txt):
                            ok, why = False, f"utilisation does not match {check['vivado']!r}"
                    results.append((ok, f"{'PASS' if ok else 'FAIL'}: synth vivado {tag} ({lang})"
                                    + (f"  ({why})" if why else "")))
                else:
                    results.append((None, f"SKIPPED: synth vivado {tag} ({lang})  (not in PATH)"))
                if shutil.which("quartus_map"):
                    w = fresh_dir(os.path.join(paths.work, "fpga", "quartus", f"{tag}_{lang}"))
                    files = files_fn(lang, dict(c["defaults"], **qparams))
                    if lang == "sv" and c.get("fpga_quartus_sv2005"):
                        import quartus_sv  # noqa: E402  (same directory as this module)
                        files = quartus_sv.write_sources(files, os.path.join(w, "src"))
                    with open(os.path.join(w, "m.qsf"), "w") as fh:
                        fh.write('set_global_assignment -name FAMILY "Cyclone V"\n'
                                 "set_global_assignment -name DEVICE 5CSEMA4U23C6\n"
                                 f"set_global_assignment -name TOP_LEVEL_ENTITY {top}\n")
                        for f in files:
                            kind = ("SYSTEMVERILOG_FILE " + f) if f.endswith(".sv") else \
                                   ("VHDL_FILE " + f + " -hdl_version VHDL_2008")
                            fh.write(f"set_global_assignment -name {kind}\n")
                        for k, v in qparams.items():
                            fh.write(f"set_parameter -name {k} {v}\n")
                    rc, _ = run(["quartus_map", "m"], w, os.path.join(w, "quartus.log"))
                    ok, why = rc == 0, ""
                    if ok and check and check.get("quartus"):
                        rpt = os.path.join(w, "output_files", "m.map.summary")
                        if not os.path.isfile(rpt):
                            rpt = os.path.join(w, "m.map.summary")
                        txt = open(rpt, errors="replace").read() if os.path.isfile(rpt) else ""
                        if not re.search(check["quartus"], txt):
                            ok, why = False, f"summary does not match {check['quartus']!r}"
                    results.append((ok, f"{'PASS' if ok else 'FAIL'}: synth quartus {tag} ({lang})"
                                    + (f"  ({why})" if why else "")))
                else:
                    results.append((None, f"SKIPPED: synth quartus {tag} ({lang})  (not in PATH)"))
    for ok, line in results:
        print("  " + line, flush=True)
    return results


# ---------------------------------------------------------------------------
# UVM (xsim / VCS)
# ---------------------------------------------------------------------------

def uvm_build(sim, files, params, top, wdir, log):
    vhdl, sv = files
    if sim == "xsim":
        if vhdl:
            if run(["xvhdl", "-2008"] + _uniq(vhdl), wdir, log)[0] != 0:
                return "xvhdl failed"
        if run(["xvlog", "--sv", "-L", "uvm"] + _uniq(sv), wdir, log)[0] != 0:
            return "xvlog failed"
        gp = sum((["-generic_top", f"{k}={v}"] for k, v in params.items()), [])
        rc, _ = run(["xelab", "--O0", "-debug", "off", "-L", "uvm", "-timescale", "1ns/1ps"]
                    + gp + [top, "-s", "snap"], wdir, log)
        return None if rc == 0 else "xelab failed"
    _vcs_setup(wdir)
    # The UVM library first, on its own (as uvm_common.py / uvm_sram.py): uvm_pkg
    # must be analyzed before the bench packages import it.
    if run(["vlogan", "-full64", "-sverilog", "-ntb_opts", "uvm-1.2"], wdir, log)[0] != 0:
        return "vlogan (uvm-1.2 library) failed"
    if vhdl and run(["vhdlan", "-full64", "-vhdl08"] + _uniq(vhdl), wdir, log)[0] != 0:
        return "vhdlan failed"
    if run(["vlogan", "-full64", "-sverilog", "-ntb_opts", "uvm-1.2", "-timescale=1ns/1ps"]
           + _uniq(sv), wdir, log)[0] != 0:
        return "vlogan failed"
    pv = [f"-pvalue+{top}.{k}={v}" for k, v in params.items()]
    rc, _ = run(["vcs", "-full64", "-ntb_opts", "uvm-1.2", "-timescale=1ns/1ps"] + pv
                + [top, "-o", "simv"], wdir, log)
    return None if rc == 0 else "vcs elaboration failed"


def uvm_judge(text):
    if "TEST FAILED" in text:
        line = next((l for l in text.splitlines() if "UVM_ERROR" in l and "@" in l), "")
        return False, (line.strip()[:200] or "TEST FAILED")
    if "TEST PASSED" in text:
        return True, ""
    line = next((l for l in text.splitlines() if "ERROR" in l or "FATAL" in l), "")
    return False, (line.strip()[:200] or "no TEST PASSED line")


def uvm_run(sim, wdir, test, log):
    if sim == "xsim":
        _, out = run(["xsim", "snap", "-R", "-testplusarg", f"UVM_TESTNAME={test}"], wdir, log)
    else:
        _, out = run([os.path.join(wdir, "simv"), f"+UVM_TESTNAME={test}"], wdir, log)
    return uvm_judge(out)


def uvm_flow(paths, group, comps, langs, sim, sets, jobs):
    tool = "xvlog" if sim == "xsim" else "vcs"
    if not shutil.which(tool):
        return [(None, f"SKIPPED: uvm {sim}  ({tool} not in PATH)")]
    items = []
    for comp in comps:
        c = group["components"][comp]
        u = c.get("uvm")
        if not u:
            continue
        for s in u["sets"]:
            if sets and s not in sets:
                continue
            for lang in langs:
                items.append((comp, s, lang))

    def one(it):
        comp, s, lang = it
        c = group["components"][comp]
        u = c["uvm"]
        p = params_of(c, s)
        tag = f"uvm {sim}/{comp}/{s}/{lang}"
        wdir = fresh_dir(os.path.join(paths.work, "uvm", sim, comp, s, lang))
        why = uvm_build(sim, u["files"](lang, p), p, u["top"], wdir,
                        os.path.join(wdir, "build.log"))
        lines = []
        for t in u["tests"]:
            ok, w = (False, why) if why else uvm_run(sim, wdir, t, os.path.join(wdir, f"{t}.log"))
            line = f"{'PASS' if ok else 'FAIL'}: {tag}/{t}" + ("" if ok else f"  ({w})")
            print("  " + line, flush=True)
            lines.append((ok, line))
        return lines

    return [r for rs in run_parallel(one, items, jobs) for r in rs]


def uvm_mutant_flow(paths, group, comps, sim, jobs):
    tool = "xvlog" if sim == "xsim" else "vcs"
    if not shutil.which(tool):
        return [(None, f"SKIPPED: uvm-mutant {sim}  ({tool} not in PATH)")]
    items = []
    for comp in comps:
        c = group["components"][comp]
        for m in c.get("uvm_mutants", []):
            items.append((comp,) + m)

    def one(it):
        comp, s, name, src, old, new = it
        c = group["components"][comp]
        u = c["uvm"]
        tag = f"uvm-mutant {sim}/{comp}/{name}"
        path = make_mutant(paths, comp, f"uvm_{name}", src, old, new)
        if path is None:
            return (False, f"FAIL: {tag}  (mutation point not found once)")
        p = params_of(c, s)
        vhdl, sv = u["files"]("sv", p)
        wdir = fresh_dir(os.path.join(paths.work, "uvm", sim, "mutants", comp, name))
        why = uvm_build(sim, (vhdl, subst(sv, {src: path})), p, u["top"], wdir,
                        os.path.join(wdir, "build.log"))
        if why:
            return (False, f"FAIL: {tag}  (mutant did not build: {why})")
        killers = [t for t in u["tests"]
                   if not uvm_run(sim, wdir, t, os.path.join(wdir, f"{t}.log"))[0]]
        ok = bool(killers)
        line = (f"PASS: {tag}  (killed by {', '.join(killers)})" if ok
                else f"FAIL: {tag}  (survived every test)")
        print("  " + line, flush=True)
        return (ok, line)

    return run_parallel(one, items, jobs)


# ---------------------------------------------------------------------------

def main(group) -> int:
    common = vm.guard_env()
    enter_memory_scope()
    paths = Paths(common, group)
    ap = argparse.ArgumentParser(description=group.get("doc", __doc__),
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    comps_all = list(group["components"])
    ap.add_argument("--sim", choices=list(SIMS) + ["local", "all", "none"], default="none")
    ap.add_argument("--comp", choices=comps_all + ["all"], default="all")
    ap.add_argument("--pair", choices=PAIRS + ["all"], default="all")
    ap.add_argument("--set", default=None, help="comma-separated parameter sets")
    ap.add_argument("--coverage", action="store_true")
    ap.add_argument("--lint", action="store_true")
    ap.add_argument("--formal", action="store_true")
    ap.add_argument("--mutants", action="store_true")
    ap.add_argument("--lang", choices=LANGS + ["all"], default="all")
    ap.add_argument("--max-time", default="30M")
    ap.add_argument("--formal-job", action="append", metavar="GLOB",
                    help="with --formal: run only the formal jobs whose name matches (repeatable)")
    ap.add_argument("--jobs", type=int, default=3 if ON_CSUN else 1,
                    help="parallel jobs (default 1 on the standard host, 3 on csun.edu)")
    ap.add_argument("--traces", action="store_true")
    ap.add_argument("--dc", action="store_true")
    ap.add_argument("--sta", action="store_true")
    ap.add_argument("--gls", action="store_true")
    ap.add_argument("--no-sdf", action="store_true")
    ap.add_argument("--fpga", action="store_true")
    ap.add_argument("--uvm", action="store_true")
    ap.add_argument("--pdk", default="all")
    ap.add_argument("--clean", action="store_true")
    args = ap.parse_args()
    if args.clean:
        shutil.rmtree(paths.work, ignore_errors=True)
        print(f"Removed {paths.work}")
        return 0
    # --coverage alone (--sim none) re-judges the VCS databases of the last --sim vcs
    # --coverage run with the current waivers / generate map (urg only, no simulation).
    if args.sim == "none" and not (args.lint or args.formal or args.mutants or args.dc
                                   or args.sta or args.gls or args.fpga or args.uvm
                                   or args.coverage):
        ap.error("nothing to do")
    comps = comps_all if args.comp == "all" else [args.comp]
    pairs = PAIRS if args.pair == "all" else [args.pair]
    sets = args.set.split(",") if args.set else None
    pdks = list(vm.PDKS) if args.pdk == "all" else args.pdk.split(",")
    for pk in pdks:
        if pk not in vm.PDKS:
            ap.error(f"unknown PDK '{pk}'")
    sims = {"local": ["icarus", "verilator", "ghdl", "xsim", "modelsim"], "all": list(SIMS),
            "none": []}.get(args.sim, [args.sim])
    if args.coverage and sims and "vcs" not in sims:
        ap.error("--coverage needs --sim vcs (or --sim all; --sim none re-judges the last run)")
    STATE["coverage"] = args.coverage
    langs = LANGS if args.lang == "all" else [args.lang]

    results = []
    if args.lint:
        print("=== Lint ===")
        results += lint_flow(paths, group, comps)
    if args.fpga:
        print("=== FPGA synthesis ===")
        results += fpga_flow(paths, group, comps)
    if args.dc:
        print("=== Design Compiler ===")
        results += dc_flow(paths, group, comps, pdks, args.jobs)
    if args.sta:
        print("=== PrimeTime STA ===")
        results += sta_flow(paths, group, comps, pdks, args.jobs)
    if args.gls:
        print("=== Gate-level simulation ===")
        results += gls_flow(paths, group, comps, pdks, args.jobs, sdf=not args.no_sdf)
    if sims:
        print("=== Simulation ===")
        results += sim_flow(paths, group, sims, comps, pairs, sets, args.jobs)
    if args.coverage:
        print("=== Code coverage ===")
        results += coverage_flow(paths, group, comps, args.jobs)
    if args.uvm:
        print("=== UVM ===")
        usim = [s for s in sims if s in ("xsim", "vcs")] or [
            "xsim" if shutil.which("xvlog") else "vcs"]
        for s in usim:
            results += uvm_flow(paths, group, comps, langs, s, sets, args.jobs)
            results += uvm_mutant_flow(paths, group, comps, s, args.jobs)
    if args.formal:
        print("=== Formal ===")
        results += formal_flow(paths, group, comps, langs, args.max_time, args.traces, args.jobs,
                               args.formal_job)
    if args.mutants:
        print("=== Mutants ===")
        results += mutant_flow(paths, group, comps, args.max_time, args.jobs)

    ran = [(ok, l) for ok, l in results if ok is not None]
    n_pass = sum(1 for ok, _ in ran if ok)
    stamp = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
    os.makedirs(paths.gdir, exist_ok=True)
    with open(paths.results, "w") as fh:
        fh.write(f"# {group['runner']} {' '.join(sys.argv[1:])}  ({stamp})\n")
        for _, line in results:
            fh.write(line + "\n")
        fh.write(f"# {n_pass}/{len(ran)} PASS ({len(results) - len(ran)} skipped)\n")
    print(f"\n{n_pass}/{len(ran)} PASS, {len(results) - len(ran)} skipped "
          f"(summary in {paths.results})")
    return 0 if ran and n_pass == len(ran) else 1
