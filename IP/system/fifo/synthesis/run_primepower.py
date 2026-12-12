#!/usr/bin/env python3
"""run_primepower.py - Power analysis of the FIFO register IP (fifo_sync_<proto>, Step 11).

Step rules: .agents/power.md (PrimePower on gate-level activity, typical corner, SAIF
annotation >= 99 %) and .agents/IP_SPEC_sideband.md "Clock- and power-gated IP" (idle power;
clock-gating saving). The FIFO has no gated branches and no power gating (spec "Clocks,
resets, idle"), so its clock gating is DC's level 1 gating (designcompiler/synth.tcl).

Reads the Step 10 netlists of run_vendor_synth.py --dc (work/dc/<pdk>/netlists: <name>.v,
.sdf, .sdc, .wlm; the D-F12 matrix, 32 per PDK) and, per netlist:

  active  the Step 4 bench (tb_fifo_sync_<proto>.sv, every directed test, as --gls) with
          SDF; a bound recorder (fifo_power_saif) writes a backward SAIF of u_dut from the
          end of the first reset to the end of the run. The bench files are not changed.
  idle    a bench generated from the netlist's port list: every input 0 (no bus access,
          no native push / pop, no DMA, test mode off), reset, then 2000 cycles recorded.
          BUS_SIDE 0 (base, opts): idle_o must be 1 through the window; BUS_SIDE 1 / 2
          (push, sram): idle_o must be 0 (spec: the native port may be used at any time).
          The leakage-plus-clock floor a power manager removes by stopping the clock.
  power   pt_shell (PrimePower, averaged) per SAIF: typical-corner libraries (SAED90
          typ, SAED32 tt1p05v25c, SAED14 tt0p8v25c, SKY130 tt_025C_1v80, SRAM macros at
          typical too), the DC .sdc without its wire-load line and DC's wire-load model
          by name (.wlm). PASS = no Error:, non-empty reports, SAIF annotation >= 99 %.

--cg also synthesizes the base and opts configurations (SV, 4 protocols, 4 PDKs) once more
with level 1 clock gating off (synth.tcl with compile_ultra -gate_clock removed, into
work/power/nocg/dc) and runs active + idle power on those netlists: the clock-gating saving
per PDK, same stimulus.

A netlist whose gate-level run fails and is an accepted Step 10 failure (SAED90 timing,
known_issues.md) is SKIPPED: its activity is not valid (.agents/power.md, as the timer).

Outputs: work/power/<pdk>/<name>/{active,idle}/ (sim.log, power.saif, run_power.tcl,
pt_shell.log, power_*.rpt), work/power/nocg/...; result lines in power/results.log
(rewritten by each invocation, which is recorded at the top; committed, --clean keeps it).

Usage (source IP/system/fifo/setup.sh first; run_vendor_synth.py --dc before; csun.edu):
  python3 run_primepower.py --cg --jobs 3          # 128 netlists + clock-gating comparison
  python3 run_primepower.py --pdk saed32 --cfg base --proto apb --lang sv
  python3 run_primepower.py --clean
"""

import argparse
import glob
import os
import re
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import run_vendor_synth as rvs  # noqa: E402  (matrix, paths, results file)

vc, sf = rvs.vc, rvs.sf
vm = vc.vm

PWORK = os.path.join(rvs.WORK, "power")
IDLE_CYCLES = 2000
ANNOT_MIN = 99.0
PT_TIMEOUT_S = 1800

# Bus clock / reset ports of the tops (tb_fifo_sync_<proto>.sv); WB RST_I is active high.
CLK_PORT = {"apb": "PCLK", "ahb": "HCLK", "axi4l": "ACLK", "wb": "CLK_I"}
RST_PORT = {"apb": ("PRESETn", 0), "ahb": ("HRESETn", 0), "axi4l": ("ARESETn", 0),
            "wb": ("RST_I", 1)}
CG_CFGS = ["base", "opts"]      # BUS_SIDE 0: the configurations idle_o can gate


# ---------------------------------------------------------------------------
# Libraries (typical corner)
# ---------------------------------------------------------------------------

def power_libs(pdk, macros):
    """Typical-corner standard-cell .db files, plus the SRAM macro .db files if *macros*."""
    sys.path.insert(0, os.path.join(rvs.COMMON, "synthesis", "designcompiler"))
    if pdk == "saed90":
        libs = [f"{vm.SAED90_PDK}/Digital_Standard_cell_Library/synopsys/models/saed90nm_typ.db"]
        if macros:
            mdir = f"{vm.SAED90_PDK}/Memories/synopsys/models"
            libs += sorted(f for f in glob.glob(f"{mdir}/SRAM*_typ.db")
                           if re.search(r"/SRAM\d+x\d+(_1rw)?_typ\.db$", f))
        return libs
    if pdk == "saed32":
        libs = [f"{vm.SAED32_EDK}/lib/stdcell_rvt/db_nldm/saed32rvt_tt1p05v25c.db"]
        if macros:
            import build_saed32_sram_libs  # noqa: E402
            db = build_saed32_sram_libs.ensure_saed32_sram_db("tt1p05v25c_i1p05v")
            libs += [db] if db else []
        return libs
    if pdk == "saed14":
        base = f"{vm.SAED14_EDK}/SAED14nm_EDK_STD_RVT/liberty/nldm"
        libs = [f"{base}/base/saed14rvt_base_tt0p8v25c.db", f"{base}/cg/saed14rvt_cg_tt0p8v25c.db",
                f"{base}/dlvl/saed14rvt_dlvl_tt0p8v25c_i0p8v.db",
                f"{base}/iso/saed14rvt_iso_tt0p8v25c.db"]
        if macros:
            libs.append(f"{vm.SAED14_EDK}/SAED14nm_EDK_SRAM/liberty/nldm/saed14sram_tt0p8v25c.db")
        return libs
    import build_sky130_libs  # noqa: E402
    dbs = build_sky130_libs.ensure_sky130_dbs(build_sky130_libs.SKY130_PDK) or {}
    libs = [dbs["tt_025C_1v80"]] if "tt_025C_1v80" in dbs else []
    if macros:
        libs += list(build_sky130_libs.ensure_sky130_sram_dbs(build_sky130_libs.SKY130_PDK) or [])
    return libs


# ---------------------------------------------------------------------------
# Gate-level runs with SAIF
# ---------------------------------------------------------------------------

def saif_recorder(proto, wdir):
    """Bound into the Step 4 bench: SAIF of u_dut from the end of the first reset to the
    end of the simulation (final block), written as power.saif."""
    tb = f"tb_fifo_sync_{proto}"
    path = os.path.join(wdir, "fifo_power_saif.sv")
    with open(path, "w") as fh:
        fh.write(f"""// GENERATED by run_primepower.py (Step 11): SAIF recorder bound into {tb}
module fifo_power_saif;
  initial begin
    $set_gate_level_monitoring("on");
    $set_toggle_region({tb}.u_dut);
    @(posedge {tb}.rst_n);
    $toggle_start();
  end
  final begin
    $toggle_stop();
    $toggle_report("power.saif", 1.0e-9, {tb}.u_dut);
  end
endmodule
bind {tb} fifo_power_saif u_power_saif ();
""")
    return path


def netlist_ports(netlist, name):
    """[(direction, range or '', port)] of module *name* in a DC netlist."""
    with open(netlist, errors="replace") as fh:
        text = fh.read()
    m = re.search(rf"^module {re.escape(name)}\s*\((.*?)\);(.*?)^endmodule", text, re.S | re.M)
    if not m:
        return []
    order = [p.strip() for p in m.group(1).split(",") if p.strip()]
    kind = {}
    for d, rng, names in re.findall(r"^\s*(input|output|inout)\s*(\[[^\]]+\])?\s*([^;]+);",
                                    m.group(2), re.M):
        for n in names.split(","):
            n = n.strip()
            if n:
                kind[n] = (d, rng or "")
    return [(kind[p][0], kind[p][1], p) for p in order if p in kind]


def idle_bench(proto, name, netlist, bus_side, wdir):
    """Generated idle bench tb_fifo_power_idle for one netlist; None if the ports are not
    found."""
    ports = netlist_ports(netlist, name)
    if not ports:
        return None
    clk, (rst, rst_hi) = CLK_PORT[proto], RST_PORT[proto]
    decl, conn = [], []
    for d, rng, p in ports:
        if p == clk:
            conn.append(f".{p}(clk)")
        elif p == rst:
            conn.append(f".{p}({'~' if rst_hi else ''}rst_n)")
        elif d == "input":
            decl.append(f"  logic {rng} {p} = '0;")
            conn.append(f".{p}({p})")
        else:
            decl.append(f"  wire {rng} {p};")
            conn.append(f".{p}({p})")
    want = "1'b1" if bus_side == 0 else "1'b0"
    path = os.path.join(wdir, "tb_fifo_power_idle.sv")
    with open(path, "w") as fh:
        fh.write(f"""// GENERATED by run_primepower.py (Step 11): idle power bench of {name}
// Every input 0, reset, then {IDLE_CYCLES} cycles recorded (SAIF power.saif).
`timescale 1ns/1ps
module tb_fifo_power_idle;
  logic clk = 1'b0, rst_n = 1'b0;
  always #5 clk = ~clk;
{chr(10).join(decl)}
  int errs = 0;

  {name} u_dut ({", ".join(conn)});

  initial begin
    $set_gate_level_monitoring("on");
    $set_toggle_region(u_dut);
    repeat (10) @(posedge clk);
    #3 rst_n = 1'b1;
    repeat (20) @(posedge clk);
    $toggle_start();
    repeat ({IDLE_CYCLES}) begin
      @(posedge clk); #6;
      if (idle_o !== {want}) begin
        if (errs < 5) $display("FAIL idle_o = %b, expected %b at %0t", idle_o, {want}, $time);
        errs++;
      end
    end
    $toggle_stop();
    $toggle_report("power.saif", 1.0e-9, u_dut);
    if (errs == 0) $display("PASS tb_fifo_power_idle");
    else $display("FAIL tb_fifo_power_idle: %0d errors", errs);
    $finish;
  end
endmodule
""")
    return path


def gls_saif(paths, group, name, comp, params, pdk, net_dir, wdir, mode):
    """Gate-level run with SDF that writes wdir/power.saif. mode 'active' (Step 4 bench +
    recorder) or 'idle' (generated bench). Returns (ok, detail)."""
    c = group["components"][comp]
    netlist, sdf = os.path.join(net_dir, f"{name}.v"), os.path.join(net_dir, f"{name}.sdf")
    if not (os.path.isfile(netlist) and os.path.isfile(sdf)):
        return False, "netlist / SDF not found (run run_vendor_synth.py --dc first)"
    log = os.path.join(wdir, "sim.log")
    try:
        cells, v_libs = vm.gls_cell_files(paths, pdk, wdir)
    except OSError as e:
        return False, f"cell models: {e}"
    p = dict(c["defaults"], **params)
    extra = c["gls_files"](p, pdk, wdir) if c.get("gls_files") else []
    missing = [f for f in cells + v_libs[1::2] + extra if not os.path.isfile(f)]
    if missing:
        return False, f"models not found: {missing[0]}"
    sdf_cg = os.path.join(wdir, f"{name}_ideal_cg.sdf")     # GLS clock = STA clock (Step 10)
    if vc.sdf_ideal_clock_gates(sdf, sdf_cg):
        sdf = sdf_cg
    if mode == "active":
        top = c["gls_tb"]
        gp = [f"-pvalue+{top}.{k}={v}" for k, v in vc.params_of(c, params).items()
              if k in c.get("gls_params", c["params"])]
        bench = ([saif_recorder(comp, wdir)] + c.get("gls_bench", lambda p: [])(p)
                 + [c["gls_tb_file"]])
        incs = vc._incs(paths, c, "+incdir+", join=True)
        defs = ["+define+CLAUDE_POSTSYN", f"+define+CLAUDE_DUT={name}"]
    else:
        top = "tb_fifo_power_idle"
        tb = idle_bench(comp, name, netlist, p.get("BUS_SIDE", 0), wdir)
        if not tb:
            return False, f"ports of module {name} not found in the netlist"
        gp, bench, incs, defs = [], [tb], [], []
    simv = os.path.join(wdir, "simv")
    cmd = (["vcs", "-full64", "-sverilog", "-timescale=1ns/1ps", "-o", simv,
            "-debug_access+pp", "+notimingcheck", "+neg_tchk", "+vcs+initreg+random"]
           + defs + incs + ["-sdf", f"typ:{top}.u_dut:{sdf}"]
           + gp + cells + extra + [netlist] + bench + v_libs + ["-top", top])
    rc, out = vc.run(cmd, wdir, log, timeout=vm.GLS_TIMEOUT_S)
    if rc != 0:
        errs = [l for l in out.splitlines() if l.startswith("Error-")]
        return False, "compile failed" + (f": {errs[0]}" if errs else "")
    sdf_err = [l for l in out.splitlines() if re.match(r"\s*Error-\[SDF", l)]
    if sdf_err:
        return False, sdf_err[0].strip()
    saif = os.path.join(wdir, "power.saif")
    if os.path.exists(saif):
        os.remove(saif)
    vc.run([simv, "+vcs+initreg+0"], wdir, log, timeout=vm.GLS_TIMEOUT_S)
    ok, why = vc.judge_sim(log, top)
    if ok and not os.path.isfile(saif):
        ok, why = False, "no SAIF written"
    return ok, why


# ---------------------------------------------------------------------------
# PrimePower
# ---------------------------------------------------------------------------

def power_numbers(rpt):
    """Total / internal / switching / leakage (mW) and the memory group from report_power."""
    d = {}
    if not os.path.isfile(rpt):
        return d
    with open(rpt, errors="replace") as fh:
        text = fh.read()
    for label, key in (("Cell Internal Power", "internal"), ("Net Switching Power", "switching"),
                       ("Cell Leakage Power", "leakage"), ("Total Power", "total")):
        m = re.search(rf"{label}\s*=\s*([-\d.eE+]+)", text)
        if m:
            d[key] = float(m.group(1))
    grp = {}
    for m in re.finditer(r"^(clock_network|register|combinational|sequential|memory)\s+"
                         r"([-\d.eE+]+)\s+([-\d.eE+]+)\s+([-\d.eE+]+)\s+([-\d.eE+]+)", text, re.M):
        grp[m.group(1)] = float(m.group(5))
    if grp:
        d["memory"] = grp.get("memory", 0.0)
        d["clock"] = grp.get("clock_network", 0.0)
    return d


def annotation_pct(rpt):
    """Percentage of nets annotated from the SAIF (report_switching_activity)."""
    if not os.path.isfile(rpt):
        return -1.0
    with open(rpt, errors="replace") as fh:
        for line in fh:
            m = re.match(r"\s*Nets\s+\d+\(\s*([\d.]+)%\)", line)
            if m:
                return float(m.group(1))
    return -1.0


def primepower(pdk, name, net_dir, macros, wdir, strip):
    """pt_shell on wdir/power.saif. Returns (ok, numbers, detail)."""
    netlist, sdc = os.path.join(net_dir, f"{name}.v"), os.path.join(net_dir, f"{name}.sdc")
    saif = os.path.join(wdir, "power.saif")
    libs = power_libs(pdk, macros)
    missing = [f for f in [saif, netlist, sdc] + libs if not os.path.isfile(f)]
    if missing or not libs:
        return False, {}, "missing: " + (", ".join(missing) or "libraries")
    rpts = {k: os.path.join(wdir, f"power_{k}.rpt")
            for k in ("annotation", "overall", "hierarchy", "top_cells", "top_nets")}
    for r in rpts.values():
        if os.path.exists(r):
            os.remove(r)
    # DC's .sdc names the synthesis-corner library on its wire-load line: drop it and apply
    # DC's model (.wlm) by name from the typical library (.agents/power.md).
    sdc_pw = os.path.join(wdir, f"{name}_power.sdc")
    with open(sdc) as fi, open(sdc_pw, "w") as fo:
        fo.writelines(l for l in fi if not l.startswith("set_wire_load_model"))
    wlm_f = os.path.join(net_dir, f"{name}.wlm")
    wlm = open(wlm_f).read().strip() if os.path.isfile(wlm_f) else ""
    tcl = os.path.join(wdir, "run_power.tcl")
    with open(tcl, "w") as fh:
        fh.write("\n".join([
            f"# PrimePower - GENERATED by run_primepower.py ({pdk} {name})",
            "set_app_var power_enable_analysis true",
            "set_app_var power_analysis_mode averaged",
            f"set_app_var link_path [list * {' '.join(libs)}]",
            f"read_verilog {netlist}",
            f"current_design {name}",
            "link_design",
            f"read_sdc {sdc_pw}",
            *(["set_wire_load_mode top", f"set_wire_load_model -name {wlm}"] if wlm else []),
            f"read_saif {saif} -strip_path {strip}",
            "update_power",
            f"redirect {rpts['annotation']} {{ report_switching_activity -list_not_annotated }}",
            f"redirect {rpts['overall']} {{ report_power -nosplit -unit mW }}",
            f"redirect {rpts['hierarchy']} {{ report_power -nosplit -unit mW -hierarchy -levels 2 }}",
            f"redirect {rpts['top_cells']} {{ report_power -nosplit -unit mW -cell_power -leaf "
            "-nworst 10 -sort_by total_power }",
            f"redirect {rpts['top_nets']} {{ report_power -nosplit -unit mW -net_power -leaf "
            "-nworst 10 -sort_by net_switching_power }",
            "exit", ""]))
    log = os.path.join(wdir, "pt_shell.log")
    rc, out = vc.run(["pt_shell", "-f", tcl], wdir, log, timeout=PT_TIMEOUT_S)
    # pt_shell exits 0 even when the script aborts: judge by the log and the reports.
    # PT-063 (Library Compiler path unset) is printed at every start (.agents/power.md).
    errors = [l for l in out.splitlines() if l.startswith("Error:") and "(PT-063)" not in l]
    nums = power_numbers(rpts["overall"])
    nums["annot"] = annotation_pct(rpts["annotation"])
    empty = [k for k, r in rpts.items() if k != "annotation"
             and (not os.path.isfile(r) or os.path.getsize(r) == 0)]
    ok = rc == 0 and not errors and not empty and "total" in nums
    detail = errors[0] if errors else (f"empty reports: {', '.join(empty)}" if empty else "")
    if ok and nums["annot"] < ANNOT_MIN:
        ok, detail = False, f"SAIF annotation {nums['annot']:.1f} % < {ANNOT_MIN:.0f} %"
    if ok and nums.get("memory", 0.0) < 0.0:
        # SAED32 SRAM liberty: negative input-pin internal power (vendor data, sram finding)
        nums["memory_invalid"] = True
        detail = "macro power negative (vendor liberty), total not usable"
    return ok, nums, detail


def fmt(n):
    if not n:
        return "-"
    tot = "n/a" if n.get("memory_invalid") else f"{n['total']:.4f}"
    return (f"{tot} mW (int {n.get('internal', 0):.4f}, sw {n.get('switching', 0):.4f}, "
            f"leak {n.get('leakage', 0):.2e}, SAIF {n.get('annot', -1):.1f} %)")


def power_one(paths, group, pdk, name, comp, params, net_dir, out_dir, known_ok):
    """Active + idle power of one netlist. Returns (ok or None for SKIP, line, numbers)."""
    c = group["components"][comp]
    macros = bool(c.get("macros") and c["macros"](dict(c["defaults"], **params)))
    res, nums = {}, {}
    for mode in ("active", "idle"):
        wdir = vc.fresh_dir(os.path.join(out_dir, mode))
        ok, why = gls_saif(paths, group, name, comp, params, pdk, net_dir, wdir, mode)
        if not ok:
            if known_ok and why != "no SAIF written" and vc.accept_known(group, comp, "gls", pdk, name,
                                            (False, f"FAIL: x  ({why})"))[0]:
                return None, f"SKIPPED: power {pdk} {name}  (gate-level {mode} run fails: " \
                             f"accepted Step 10 timing failure, activity not valid)", {}
            return False, f"FAIL: power {pdk} {name}  ({mode} gate-level run: {why})", {}
        strip = f"{c['gls_tb']}/u_dut" if mode == "active" else "tb_fifo_power_idle/u_dut"
        pok, n, det = primepower(pdk, name, net_dir, macros, wdir, strip)
        res[mode], nums[mode] = (pok, det), n
        if not pok and not n.get("memory_invalid"):
            return False, f"FAIL: power {pdk} {name}  ({mode}: {det})", nums
    note = "; ".join(d for _, d in res.values() if d)
    line = (f"PASS: power {pdk} {name}  active {fmt(nums['active'])}  idle {fmt(nums['idle'])}"
            + (f"  ({note})" if note else ""))
    return True, line, nums


def nocg_paths(group):
    """Paths whose synth.tcl is designcompiler/synth.tcl without -gate_clock."""
    p = rvs.SynthPaths(rvs.COMMON, group)
    p.synth = os.path.join(PWORK, "nocg", "synth")
    p.work = os.path.join(PWORK, "nocg")
    os.makedirs(os.path.join(p.synth, "designcompiler"), exist_ok=True)
    with open(os.path.join(HERE, "designcompiler", "synth.tcl")) as fh:
        tcl = fh.read()
    n = tcl.count(" -gate_clock")
    with open(os.path.join(p.synth, "designcompiler", "synth.tcl"), "w") as fh:
        fh.write("# GENERATED by run_primepower.py --cg: designcompiler/synth.tcl with level 1\n"
                 f"# clock gating off ({n} x compile_ultra -gate_clock removed)\n"
                 + tcl.replace(" -gate_clock", ""))
    return p


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--pdk", default="all", help="comma-separated PDKs (default all)")
    ap.add_argument("--cfg", default="all", help="comma-separated configurations")
    ap.add_argument("--proto", choices=sf.PROTOS + ["all"], default="all")
    ap.add_argument("--lang", choices=["sv", "vhdl", "all"], default="all")
    ap.add_argument("--cg", action="store_true",
                    help="also the clock-gating comparison (ungated DC of base / opts, SV)")
    ap.add_argument("--no-dc", action="store_true",
                    help="with --cg: reuse the ungated netlists of an earlier run")
    ap.add_argument("--jobs", type=int, default=3)
    ap.add_argument("--clean", action="store_true", help="remove work/power (keeps power/results.log)")
    args = ap.parse_args()

    if args.clean:
        shutil.rmtree(PWORK, ignore_errors=True)
        print(f"Removed {PWORK} (power/results.log is kept)")
        return 0
    pdks = rvs.PDKS if args.pdk == "all" else args.pdk.split(",")
    cfgs = list(rvs.CONFIGS) if args.cfg == "all" else args.cfg.split(",")
    for x, allowed, what in ((pdks, rvs.PDKS, "PDK"), (cfgs, rvs.CONFIGS, "configuration")):
        bad = [v for v in x if v not in allowed]
        if bad:
            ap.error(f"unknown {what} {bad[0]!r}")
    for tool in ("vcs", "pt_shell") + (("dc_shell",) if args.cg and not args.no_dc else ()):
        if not shutil.which(tool):
            print(f"ERROR: {tool} not in PATH (Step 11 runs on csun.edu)")
            return 1
    protos = sf.PROTOS if args.proto == "all" else [args.proto]
    langs = vc.LANGS if args.lang == "all" else [args.lang]
    vc.LANGS = langs

    def mk_group(cf):
        return {"name": "fifo_sync_<proto>", "dir": "fifo", "runner": "run_primepower.py",
                "doc": __doc__, "components": {p: rvs.component(p, cf) for p in protos}}

    group = mk_group(cfgs)
    vc.enter_memory_scope()
    paths = rvs.SynthPaths(rvs.COMMON, group)
    results, gated = [], {}

    print("=== PrimePower: Step 10 netlists (active + idle) ===", flush=True)
    runs = [(pdk, n, comp, p) for pdk in pdks for n, comp, _, p in vc.dc_variants(group, protos)]

    def one(r):
        pdk, name, comp, p = r
        net_dir = os.path.join(rvs.WORK, "dc", pdk, "netlists")
        ok, line, nums = power_one(paths, group, pdk, name, comp, p, net_dir,
                                   os.path.join(PWORK, pdk, name), True)
        print("  " + line, flush=True)
        return (pdk, name), (ok, line), nums

    for key, res, nums in vc.run_parallel(one, runs, args.jobs):
        results.append(res)
        gated[key] = nums

    if args.cg:
        cg_cfgs = [c for c in CG_CFGS if c in cfgs]
        vc.LANGS = ["sv"] if "sv" in langs else []
        g2 = mk_group(cg_cfgs)
        p2 = nocg_paths(g2)
        if cg_cfgs and vc.LANGS:
            if not args.no_dc:
                print("=== Design Compiler, clock gating off (base / opts, SV) ===", flush=True)
                for ok, line in vc.dc_flow(p2, g2, protos, pdks, min(args.jobs, len(pdks))):
                    # The ungated netlists only feed the comparison; their DC result is
                    # informational (Step 10's gated netlists are the signed-off ones).
                    results.append((None, "INFO: nocg " + line))
            print("=== PrimePower: ungated netlists ===", flush=True)
            runs2 = [(pdk, n, comp, p) for pdk in pdks
                     for n, comp, _, p in vc.dc_variants(g2, protos)]

            def two(r):
                pdk, name, comp, p = r
                net_dir = os.path.join(p2.work, "dc", pdk, "netlists")
                ok, line, nums = power_one(p2, g2, pdk, name, comp, p, net_dir,
                                           os.path.join(PWORK, "nocg", pdk, name), True)
                line = line.replace(f"power {pdk} {name}", f"power-nocg {pdk} {name}", 1)
                g = gated.get((pdk, name), {})
                if ok and g:
                    sav = []
                    for mode in ("active", "idle"):
                        a, b = g.get(mode, {}), nums.get(mode, {})
                        if "total" in a and "total" in b and b["total"] > 0 and \
                                not (a.get("memory_invalid") or b.get("memory_invalid")):
                            sav.append(f"{mode} {100.0 * (b['total'] - a['total']) / b['total']:+.1f} %")
                    line += "  clock-gating saving: " + (", ".join(sav) or "n/a")
                print("  " + line, flush=True)
                return ok, line

            results += vc.run_parallel(two, runs2, args.jobs)
        vc.LANGS = langs

    n, t = rvs.write_results(os.path.join(HERE, "power"), results)
    rec = os.path.join(HERE, "power", "results.log")
    with open(rec) as fh:
        text = fh.read()
    with open(rec, "w") as fh:     # write_results names run_vendor_synth.py in its header
        fh.write(text.replace("# run_vendor_synth.py", "# run_primepower.py", 1))
    print(f"power: {n}/{t} PASS")
    return 0 if t and n == t else 1


if __name__ == "__main__":
    sys.exit(main())
