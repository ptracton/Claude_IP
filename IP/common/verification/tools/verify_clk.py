#!/usr/bin/env python3
"""verify_clk.py - Verify the claude_clk_* clock cells (.agents/IP_SPEC_clk.md).

Group 1 (enable generators: plain RTL, no clock is created; spec decision D-C7):

  clk_en_div   claude_clk_en_div: a pulse every div_i enabled cycles (0 and 1 = every cycle)
               W 1, 2, 3, 16 (default), 32
  clk_en_frac  claude_clk_en_frac: num_i pulses per den_i enabled cycles, exact
               W 2, 3, 8, 32 (default), 48
  clk_en_tick  claude_clk_en_tick: microsecond / millisecond ticks from CLK_HZ
               CLK_HZ 1 MHz, 3 MHz, 25.000001 MHz, 33.333 MHz, 100 MHz (default), 2 GHz

Each component: SV bench clk/tb/tb_<cell>.sv (RTL and gate level) and pure-VHDL bench
clk/tb/tb_<cell>.vhd, a cycle model from the spec checked every cycle plus the spec's
spacing / window checks; VC Formal harness clk/formal/<cell>_fv.sv bound into the cell
(SV and VHDL); mutants; DC / PrimeTime / gate level on the cell itself (the outputs come
from flops, no input-to-output path); Vivado / Quartus out of context.

Group 2 (clock gate and its technology primitives, D-C2):

  clk_gate     claude_clk_gate on claude_clk_icg (claude_tech_pkg TECH selects the leaf)
               CLK_GATE_EN 1 (default), 0 (pass-through)

Simulation, lint and coverage use the TECH_GENERIC leaf (latch + AND), plus the port-only
black boxes clk/lint/blackbox/claude_clk_leaf_stubs.vhd for the VHDL components of the
other leaves. Benches: tb_claude_clk_gate.{sv,vhd} with the shared clock checker
clk/tb/claude_clk_checker.{sv,vhd} (no runt high / low phase, pulse count = model).
No formal (spec: formal covers the enable generators, clk_div and clk_mux2); mutants are
killed by the simulation. DC / PrimeTime / gate level: TECH = the PDK (the library
clock-gating cell, pre-control), constraints IP/common/synthesis/clk/claude_clk_gate.sdc;
SAED90 and SAED14 link their clock-gating libraries as well. Vivado (TECH_XILINX: BUFGCE)
and Quartus (TECH_ALTERA: altclkctrl) out of context.

Group 3 (integer clock divider):

  clk_div      claude_clk_div on claude_clk_mux_cell (test bypass) and claude_clk_or_cell
               (odd N: a_q | its falling-edge copy b_q)
               N 2 (default), 1 (pass-through), 3, 4, 5, 7, 16, 255

Benches tb_claude_clk_div.{sv,vhd}: a period model from the spec checked in both halves of
every clk_i cycle (exact high / low lengths to a half period), the clock checker, reset at
random points of the period, test mode. VC Formal (N 2, 3, 4, 5, 7; clock clk_i, both
edges): the same model in both halves, test_mode_i free. Mutants killed by formal and VCS.
DC / PrimeTime / gate level: N 2, 3, 255, constraints IP/common/synthesis/clk/
claude_clk_div.sdc (-edges {1 N+1 2N+1}); dft_drc D14 on odd N's b_q accepted (user
2026-12-22, clk/lint/waivers.md). VHDL coverage: untaken if-generates dropped
(vhdl_generates). Vivado / Quartus out of context with N 3.

Group 4 (glitch-free clock mux):

  clk_mux2     claude_clk_mux2 on claude_clk_icg (one per side), claude_clk_or_cell and
               claude_clk_mux_cell (test clock); TECH_XILINX: BUFGMUX_CTRL
               SYNC_STAGES 2 / RST_SEL 0 (default), 3 / 1, 4; clock ratios 1:1, 1:7, 13:3,
               unrelated with jitter (bench parameters T0_PS, T1_PS, JIT_PS)

Benches tb_claude_clk_mux2.{sv,vhd}: every high phase of clk_o is one source's high phase,
no runt low phase, the settled source and sel_o follow the selection; switches held and
toggled mid-switch, reset in either state (both resets, each alone), test mode. VC Formal
(clk0_i fixed, clk1_i random; SV and VHDL): the side handshake (never both busy, a side
clears only after its trailing cycle), sel_o, the test bypass. Mutants: formal and VCS (the
reset mutant: VCS only). DC / PrimeTime / gate level: default and SYNC_STAGES 3 / RST_SEL 1,
constraints IP/common/synthesis/clk/claude_clk_mux2.sdc.

Flows and options: verify_comp.py (the shared runner core), e.g.

  python3 verify_clk.py --sim icarus      # standard host: one simulator per run, --jobs 1
  python3 verify_clk.py --sim all --coverage --lint --formal --mutants --dc --sta --gls \\
          --jobs 3                                                # csun.edu

Results: IP/common/verification/clk/results.log. Requires IP_COMMON_PATH.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import verify_comp as vc        # noqa: E402

COMMON = os.environ.get("IP_COMMON_PATH", os.path.normpath(os.path.join(HERE, "..", "..")))
RSV = os.path.join(COMMON, "design", "rtl", "verilog")
RVH = os.path.join(COMMON, "design", "rtl", "vhdl")
CDIR = os.path.join(COMMON, "verification", "clk")


def cell_rtl(cell):
    """DUT files of a self-contained cell (no package, no sub-modules)."""
    def files(lang, p=None):
        if lang == "sv":
            return [os.path.join(RSV, f"{cell}.sv")]
        return [os.path.join(RVH, f"{cell}.vhd")]
    return files


TECHS = {0: "generic", 1: "xilinx", 2: "altera", 3: "saed90", 4: "saed32", 5: "saed14",
         6: "sky130"}
# Clock-gating cells outside the main library of the PDK (linked for DC and PrimeTime,
# same corner as the main library): SAED90 clock_gating/, SAED14 cg/.
CG_DBS = {
    "saed90": ("/opt/ECE_Lib/SAED90nm_EDK_10072017/SAED90_EDK/SAED_EDK90nm/"
               "Digital_Standard_cell_Library/synopsys/models/clock_gating/saed90nm_max_cg.db"),
    "saed14": ("/opt/ECE_Lib/SAED14nm_EDK_03_2025/SAED14nm_EDK_STD_RVT/liberty/nldm/cg/"
               "saed14rvt_cg_ss0p72v125c.db"),
}
LEAF_STUBS = os.path.join(CDIR, "lint", "blackbox", "claude_clk_leaf_stubs.vhd")


def prim_rtl(prims, top):
    """Files of a clock cell built on the primitives prims (e.g. ["icg"]), per language and
    TECH (p["TECH"], default generic). Simulation / lint (generic): the VHDL list carries
    the leaf black boxes. SKY130 VHDL: the SV leaf (mixed language in Design Compiler)."""
    def files(lang, p=None):
        tech = TECHS.get((p or {}).get("TECH", 0), "generic")  # out of range: param-check
        out = []
        if lang == "sv":
            out.append(os.path.join(RSV, "claude_tech_pkg.sv"))
            for pr in prims:
                kind = "generic" if (pr == "or_cell" and tech in ("xilinx", "altera")) else tech
                out += [os.path.join(RSV, f"claude_clk_{pr}_{kind}.sv"),
                        os.path.join(RSV, f"claude_clk_{pr}.sv")]
            return out + [os.path.join(RSV, f"{top}.sv")]
        out.append(os.path.join(RVH, "claude_tech_pkg.vhd"))
        if tech == "generic":
            out.append(LEAF_STUBS)
        for pr in prims:
            kind = "generic" if (pr == "or_cell" and tech in ("xilinx", "altera")) else tech
            out += [os.path.join(RSV if kind == "sky130" else RVH,
                                 f"claude_clk_{pr}_{kind}.{'sv' if kind == 'sky130' else 'vhd'}"),
                    os.path.join(RVH, f"claude_clk_{pr}.vhd")]
        return out + [os.path.join(RVH, f"{top}.vhd")]
    return files


def clock_cell(cell, prims, params, defaults, sets, bad, dc, mutants, fpga_params,
               in2out, mutant_set=None, latches=False, formal=None, dft_ok=None,
               vhdl_generates=None, formal_clock="clk_i", formal_extra=None, extra=None):
    """Component entry of a clock cell (group 2 on): technology leaves, own SDC, the shared
    clock checker in the benches. in2out: intended input-to-clk_o paths; dft_ok: accepted
    dft_drc findings (verify_comp.py "dc_dft_ok"); vhdl_generates: if-generate map of the
    VHDL cell for VCS-MX coverage (verify_comp.py); formal_clock / formal_extra: the formal
    clock port and {"formal_extra_clocks": ..., "formal_extra_resets": ...}; latches: GHDL
    synthesis checks with --latches (the generic ICG); formal: VC Formal configurations
    (harness clk/formal/<cell>_fv.sv, clock clk_i), None = no formal; extra: further
    component keys (e.g. vcs_vhdl_time_res)."""
    rtl = prim_rtl(prims, cell)
    checker_sv = [os.path.join(CDIR, "tb", "claude_clk_checker.sv")]
    checker_vhdl = [os.path.join(CDIR, "tb", "claude_clk_checker.vhd")]
    c = {
        "top": cell, "tb": f"tb_{cell}",
        "params": params, "defaults": defaults, "sets": sets,
        "rtl": rtl,
        "bench_sv": lambda p: checker_sv,
        "bench_vhdl": lambda p: checker_vhdl,
        "tb_sv": os.path.join(CDIR, "tb", f"tb_{cell}.sv"),
        "tb_vhdl": os.path.join(CDIR, "tb", f"tb_{cell}.vhd"),
        "lint": [(cell, rtl)],
        "bad": bad,
        "ghdl_synth_flags": ["--latches"] if latches else [],  # generic ICG (waivers.md)
        "dc": dc, "dc_top": cell, "dc_rtl": rtl, "dc_tech": True,
        "dc_sdc": os.path.join(COMMON, "synthesis", "clk", f"{cell}.sdc"),
        "dc_link_libs": lambda pdk: [CG_DBS[pdk]] if pdk in CG_DBS else [],
        "dc_in2out_ok": in2out,
        "gls_tb": f"tb_{cell}",
        "gls_tb_file": os.path.join(CDIR, "tb", f"tb_{cell}.sv"),
        "gls_bench": lambda p: checker_sv,
        "mutants": mutants,
        "fpga": [(cell, cell, rtl, fpga_params, None)],
        "fpga_tool_params": {"vivado": lambda p: {"TECH": 1}, "quartus": lambda p: {"TECH": 2}},
    }
    if mutant_set:
        c["mutant_set"] = mutant_set
    if dft_ok:
        c["dc_dft_ok"] = dft_ok
    if vhdl_generates:
        c["vhdl_generates"] = vhdl_generates
        c["vhdl_gen_src"] = os.path.join(RVH, f"{cell}.vhd")
    if formal:
        c.update({
            "formal": formal, "formal_top": cell, "formal_rtl": rtl,
            "formal_sva": formal_sva(cell), "formal_bind": f"{cell}_fv_bind",
            "formal_cfg": f"{cell.upper()}_FV", "formal_cfg_file": f"{cell}_fv_cfg.svh",
            "formal_clock": formal_clock,
        })
        c.update(formal_extra or {})
    c.update(extra or {})
    return c


def formal_sva(cell):
    return lambda p: [os.path.join(CDIR, "formal", f"{cell}_fv.sv"),
                      os.path.join(CDIR, "formal", f"{cell}_fv_bind.sv")]


def comp(cell, params, defaults, sets, bad, formal, dc, mutants, fpga_params, mutant_set=None,
         known_failures=None):
    """Component entry of a self-contained enable generator."""
    rtl = cell_rtl(cell)
    c = {
        "top": cell, "tb": f"tb_{cell}",
        "params": params, "defaults": defaults, "sets": sets,
        "rtl": rtl,
        "tb_sv": os.path.join(CDIR, "tb", f"tb_{cell}.sv"),
        "tb_vhdl": os.path.join(CDIR, "tb", f"tb_{cell}.vhd"),
        "lint": [(cell, rtl)],
        "bad": bad,
        "formal": formal,
        "formal_top": cell,
        "formal_rtl": rtl,
        "formal_sva": formal_sva(cell),
        "formal_bind": f"{cell}_fv_bind",
        "formal_cfg": f"{cell.upper()}_FV", "formal_cfg_file": f"{cell}_fv_cfg.svh",
        "dc": dc, "dc_top": cell, "dc_rtl": rtl,
        "gls_tb": f"tb_{cell}",
        "gls_tb_file": os.path.join(CDIR, "tb", f"tb_{cell}.sv"),
        "mutants": mutants,
        "fpga": [(cell, cell, rtl, fpga_params, None)],
    }
    if mutant_set:
        c["mutant_set"] = mutant_set
    if known_failures:
        c["known_failures"] = known_failures
    return c


EN_DIV_SV = os.path.join(RSV, "claude_clk_en_div.sv")
EN_FRAC_SV = os.path.join(RSV, "claude_clk_en_frac.sv")
EN_TICK_SV = os.path.join(RSV, "claude_clk_en_tick.sv")
ICG_GENERIC_SV = os.path.join(RSV, "claude_clk_icg_generic.sv")
GATE_SV = os.path.join(RSV, "claude_clk_gate.sv")
DIV_SV = os.path.join(RSV, "claude_clk_div.sv")
MUX2_SV = os.path.join(RSV, "claude_clk_mux2.sv")

# Mutants: each must fail formal (the configuration given) and the VCS simulation of the
# SV bench (the set given).
EN_DIV_MUTANTS = [
    ("reload_n",            # counter reloads N instead of N - 1: every interval one too long
     EN_DIV_SV, "assign reload = (div_i == '0) ? '0 : (div_i - 1'b1);",
     "assign reload = div_i;", {"set": "default", "formal": 1}),
    ("count_when_disabled",  # en_i ignored by the counter
     EN_DIV_SV, "    if (en_i) begin", "    if (1'b1) begin", {"set": "default", "formal": 1}),
]
EN_FRAC_MUTANTS = [
    ("pulse_above_den",     # pulse only when acc + num > den: rate too low
     EN_FRAC_SV, "end else if (sum >= {1'b0, den_i}) begin",
     "end else if (sum > {1'b0, den_i}) begin", {"set": "default", "formal": 1}),
    ("remainder_dropped",   # accumulator cleared at a pulse: phase lost, rate wrong
     EN_FRAC_SV, "acc_d  = diff_lo;", "acc_d  = '0;", {"set": "default", "formal": 1}),
]
EN_TICK_MUTANTS = [
    ("ms_after_999_us",     # millisecond tick one microsecond early
     EN_TICK_SV, "if (ms_q == 10'd999) begin", "if (ms_q == 10'd998) begin",
     {"set": "hz3m", "formal": 1}),
    # NUM > 1 needed (33.333 MHz: 1000 / 33333): with NUM = 1 the remainder is always 0.
    ("remainder_dropped",   # accumulator cleared at a tick: microsecond rate wrong
     EN_TICK_SV, "acc_d = diff_lo;", "acc_d = '0;", {"set": "hz33m333", "formal": 2}),
]

# Mutants of the gate (no formal: killed by the simulation of the SV bench).
GATE_MUTANTS = [
    ("no_latch",            # enable not latched: clk_o glitches when en_i changes while high
     ICG_GENERIC_SV, "    if (!clk_i) en_l = en_i | te_i;", "    en_l = en_i | te_i;",
     {"set": "default"}),
    ("latch_wrong_phase",   # latch open while clk_i = 1: glitches, enable taken late
     ICG_GENERIC_SV, "    if (!clk_i) en_l = en_i | te_i;", "    if (clk_i) en_l = en_i | te_i;",
     {"set": "default"}),
    ("te_ignored",          # te_i does not force the clock on
     ICG_GENERIC_SV, "    if (!clk_i) en_l = en_i | te_i;", "    if (!clk_i) en_l = en_i;",
     {"set": "default"}),
    ("pass_stuck_low",      # CLK_GATE_EN = 0 drives no clock
     GATE_SV, "      assign clk_o = clk_i;", "      assign clk_o = 1'b0;", {"set": "pass"}),
]

# Mutants of the divider: each must fail formal (the configuration given: N 2, 3, 4, 5, 7)
# and the VCS simulation of the SV bench (the set given).
DIV_MUTANTS = [
    ("no_half_period",      # odd N without the falling-edge copy: high (N - 1) / 2 periods
     DIV_SV, "          .b_i   (b_q),", "          .b_i   (a_q),", {"set": "n3", "formal": 1}),
    ("copy_on_rising",      # the copy taken at the rising edge: high a whole period too long
     DIV_SV, "always_ff @(negedge clk_i) begin : p_half",
     "always_ff @(posedge clk_i) begin : p_half",
     {"set": "n5", "formal": 3}),
    ("period_n_plus_1",     # counter reloads N instead of N - 1
     DIV_SV, "localparam logic [CW-1:0] TOP = CW'(N - 1);",
     "localparam logic [CW-1:0] TOP = CW'(N);", {"set": "n4", "formal": 2}),
    ("duty_short",          # a_q one cycle too short
     DIV_SV, "localparam logic [CW-1:0] AON = CW'(N - HA);",
     "localparam logic [CW-1:0] AON = CW'(N - HA + 1);", {"set": "n16", "formal": 2}),
    ("bypass_stuck",        # test_mode_i ignored: no clk_i in test mode
     DIV_SV, "        .s_i    (test_mode_i),", "        .s_i    (1'b0),",
     {"set": "default", "formal": 0}),
]

# Mutants of the clock mux: formal (configuration index) and the VCS simulation of the SV
# bench; "formal": None = simulation only (formal holds the resets inactive).
MUX2_MUTANTS = [
    ("no_busy_wait",        # side 1 starts without waiting for side 0: both clocks on
     MUX2_SV, "      assign req1 = (rst1_n ?  sel_i : (RST_SEL == 1)) && !busy0_q;",
     "      assign req1 = (rst1_n ?  sel_i : (RST_SEL == 1));", {"set": "default", "formal": 0}),
    ("no_trailing_cycle",   # busy0 clears with en0: side 1 may start inside clk0's last pulse
     MUX2_SV, "          busy0_q <= req0 || (s0_q != '0);",
     "          busy0_q <= req0 || (s0_q[SS-2:0] != '0);", {"set": "r13_3", "formal": 0}),
    ("bypass_stuck",        # test_mode_i ignored: no test clock
     MUX2_SV, "        .s_i    (test_mode_i),", "        .s_i    (1'b0),",
     {"set": "default", "formal": 0}),
    ("sel_o_side0",         # sel_o reports side 0
     MUX2_SV, "      assign sel_o = en1;", "      assign sel_o = en0;",
     {"set": "default", "formal": 0}),
    ("reset_no_handshake",  # in reset the RST_SEL side comes on without waiting: overlap
     MUX2_SV, "      assign req0 = (rst0_n ? !sel_i : (RST_SEL == 0)) && !busy1_q;",
     "      assign req0 = rst0_n ? (!sel_i && !busy1_q) : (RST_SEL == 0);",
     {"set": "ss4", "formal": None}),
]

GROUP = {
    "name": "claude_clk", "dir": "clk", "runner": "verify_clk.py", "doc": __doc__,
    "components": {
        "clk_en_div": comp(
            "claude_clk_en_div", ["W"], {"W": 16},
            {"default": {}, "w1": {"W": 1}, "w2": {"W": 2}, "w3": {"W": 3}, "w32": {"W": 32}},
            [{"W": 0}, {"W": 33}],
            [{"W": 3}, {"W": 4}, {"W": 6}],
            [("_w16", {}), ("_w32", {"W": 32})],
            EN_DIV_MUTANTS, {"W": 16}),
        "clk_en_frac": comp(
            "claude_clk_en_frac", ["W"], {"W": 32},
            {"default": {}, "w2": {"W": 2}, "w3": {"W": 3}, "w8": {"W": 8}, "w48": {"W": 48}},
            [{"W": 1}, {"W": 49}],
            [{"W": 3}, {"W": 4}, {"W": 5}],
            [("_w32", {}), ("_w48", {"W": 48})],
            EN_FRAC_MUTANTS, {"W": 32},
            # SAED90 misses 100 MHz on num_i / den_i -> acc_q (user decision 2026-12-21,
            # IP/common/synthesis/comp/known_issues.md): timing-only failures accepted.
            known_failures=[{"pdks": ("saed90",), "flows": ("dc", "sta", "gls"),
                             "variants": r"^claude_clk_en_frac_",
                             "why": "SAED90 en_frac input timing, IP/common/synthesis/comp/"
                                    "known_issues.md"}]),
        "clk_en_tick": comp(
            "claude_clk_en_tick", ["CLK_HZ"], {"CLK_HZ": 100000000},
            {"default": {}, "hz1m": {"CLK_HZ": 1000000}, "hz3m": {"CLK_HZ": 3000000},
             "hz25m000001": {"CLK_HZ": 25000001}, "hz33m333": {"CLK_HZ": 33333000},
             "hz2g": {"CLK_HZ": 2000000000}},
            [{"CLK_HZ": 999999}, {"CLK_HZ": 2000000001}],
            [{"CLK_HZ": 1000000}, {"CLK_HZ": 3000000}, {"CLK_HZ": 33333000}, {}],
            [("_100m", {}), ("_33m333", {"CLK_HZ": 33333000})],
            EN_TICK_MUTANTS, {"CLK_HZ": 100000000}),
        "clk_gate": clock_cell(
            "claude_clk_gate", ["icg"], ["CLK_GATE_EN"], {"CLK_GATE_EN": 1},
            {"default": {}, "pass": {"CLK_GATE_EN": 0}},
            [{"CLK_GATE_EN": 2}, {"TECH": 7}],
            [("", {})],
            GATE_MUTANTS, {"CLK_GATE_EN": 1},
            # The clock passes from the inputs to clk_o through the gating cell by design
            # (the library cells report an enable-to-GCLK arc): intended, not a data path.
            [("en_i", "clk_o"), ("te_i", "clk_o")], latches=True),
        "clk_div": clock_cell(
            "claude_clk_div", ["mux_cell", "or_cell"], ["N"], {"N": 2},
            {"default": {}, "n1": {"N": 1}, "n3": {"N": 3}, "n4": {"N": 4}, "n5": {"N": 5},
             "n7": {"N": 7}, "n16": {"N": 16}, "n255": {"N": 255}},
            [{"N": 0}, {"N": 65536}, {"TECH": 7}],
            [("_n2", {}), ("_n3", {"N": 3}), ("_n255", {"N": 255})],
            DIV_MUTANTS, {"N": 3},
            # test_mode_i selects clk_i through the mux cell (DFT bypass; case analysis 0).
            [("test_mode_i", "clk_o")],
            formal=[{}, {"N": 3}, {"N": 4}, {"N": 5}, {"N": 7}],
            # Odd N: the falling-edge copy b_q captures a_q of the same clock pulse (D14,
            # not scannable); it only feeds the functional clk_o path, bypassed in test mode
            # (user decision 2026-12-22, lint/waivers.md).
            dft_ok=[("D14", r"(^|[./])b_q_reg$")],
            vhdl_generates=lambda p: {"g_pass": p["N"] <= 1, "g_div": p["N"] >= 2,
                                      "g_odd": p["N"] >= 2 and p["N"] % 2 == 1,
                                      "g_even": p["N"] >= 2 and p["N"] % 2 == 0}),
        "clk_mux2": clock_cell(
            "claude_clk_mux2", ["icg", "or_cell", "mux_cell"], ["SYNC_STAGES", "RST_SEL"],
            # T*_PS / JIT_PS: bench clocks only (not RTL parameters)
            {"SYNC_STAGES": 2, "RST_SEL": 0, "T0_PS": 10000, "T1_PS": 10000, "JIT_PS": 0,
             "TT_PS": 8000},
            {"default": {}, "r1_7": {"T1_PS": 70000},
             "r13_3": {"T0_PS": 13000, "T1_PS": 3000},
             "jitter": {"T1_PS": 7300, "JIT_PS": 800},
             "ss3_rst1": {"SYNC_STAGES": 3, "RST_SEL": 1, "T0_PS": 7000, "T1_PS": 11000},
             "ss4": {"SYNC_STAGES": 4, "T0_PS": 4000, "T1_PS": 9000, "JIT_PS": 500}},
            [{"SYNC_STAGES": 1}, {"SYNC_STAGES": 5}, {"RST_SEL": 2}, {"TECH": 7}],
            [("", {}), ("_ss3_rst1", {"SYNC_STAGES": 3, "RST_SEL": 1})],
            MUX2_MUTANTS, {},
            # test_mode_i selects test_clk_i through the mux cell (DFT; case analysis 0).
            [("test_mode_i", "clk_o")], latches=True,
            formal=[{}, {"SYNC_STAGES": 3, "RST_SEL": 1}, {"SYNC_STAGES": 4}],
            formal_clock="clk0_i",
            formal_extra={"formal_reset": "rst0_n",
                          "formal_extra_clocks": [("clk1_i", 70, True)],
                          "formal_extra_resets": [("rst1_n", "low")]},
            vhdl_generates=lambda p: {"g_gen": True, "g_xilinx": False},
            # The VHDL bench clocks are in ps (VCS-MX default resolution 1 NS hangs it).
            extra={"vcs_vhdl_time_res": "1 PS"}),
    },
}

if __name__ == "__main__":
    sys.exit(vc.main(GROUP))
