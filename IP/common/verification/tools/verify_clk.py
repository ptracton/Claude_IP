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
    },
}

if __name__ == "__main__":
    sys.exit(vc.main(GROUP))
