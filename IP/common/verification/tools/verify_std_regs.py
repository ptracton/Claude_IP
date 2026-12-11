#!/usr/bin/env python3
"""verify_std_regs.py - Verify claude_std_regs, the standard register block of every new
register IP (.agents/IP_SPEC_sideband.md v1.1; layouts .agents/IP_SPEC_fifo.md v1.2 notes).

Component (IP/common/verification/std_regs/):
  std_regs  claude_std_regs through the verification wrapper synth/claude_std_regs_syn.{sv,vhd}
            (integer parameters: IRQ_STICKY = STICKY_HI:STICKY_LO, EVT_MISS_MASK =
            MISS_HI:MISS_LO; fixed STD_ID / VERSION / PARAMS test patterns), used by every
            flow below.
            SV bench tb/tb_claude_std_regs.sv (RTL and gate level) and pure-VHDL bench
            tb/tb_claude_std_regs.vhd: a reference model of the whole block checked at every
            clock (rd_val for the current rd_addr, error decode, every control output),
            directed tests (reset values, decode, strobes, interrupts, soft reset and test
            mode, halt / abort, events, DMA, reset mid-run) and random traffic, with
            coverage counters for every feature the parameters enable.

Formal (VC Formal, csun.edu): formal/claude_std_regs_fv.sv bound into the wrapper: a miter
against the same reference model (every output, every cycle, free inputs) plus properties
stated directly from the spec (set wins, soft reset clears, no pulses in test mode, outside
addresses, level causes, constants). Configurations FORMAL below, SV and VHDL DUT.

UVM (xsim on the standard host, VCS on csun.edu; uvm/): driver / monitor / scoreboard with the
benches' model; coverage of every block offset written and read plus feature counters. Tests
std_random_test, std_irq_test, std_soft_test, std_decode_test, std_reset_test; sets UVM_SETS;
the spec mutants again as UVM mutants.

Synthesis (DC / PrimeTime / gate level, csun.edu) and FPGA (Vivado / Quartus) synthesize the
wrapper: the FIFO's configuration and every feature on. The input-to-output gate allows the
documented combinational paths (IN2OUT_OK: rd_val is combinational from rd_addr and the live
inputs it shows, wr_bad / rd_bad from the addresses, freeze_o from dbg_freeze_i, the pulses
gated by test_mode_i).

Flows and options: verify_comp.py (shared runner core). Standard host: one flow per invocation
with the default --jobs 1 (the runner caps itself at 10 GB in a cgroup):

  python3 verify_std_regs.py --sim icarus
  python3 verify_std_regs.py --sim local --lint --fpga --uvm --mutants     # whole host run
  python3 verify_std_regs.py --sim all --coverage --lint --formal --mutants --dc --sta \\
          --gls --uvm --jobs 3                                             # csun.edu
  python3 verify_std_regs.py --sim ghdl --set full                         # one run

Results: IP/common/verification/std_regs/results.log. Requires IP_COMMON_PATH.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import verify_comp as vc        # noqa: E402

COMMON = os.environ.get("IP_COMMON_PATH", os.path.normpath(os.path.join(HERE, "..", "..")))
RSV = os.path.join(COMMON, "design", "rtl", "verilog")
RVH = os.path.join(COMMON, "design", "rtl", "vhdl")
SDIR = os.path.join(COMMON, "verification", "std_regs")
STD_SV = os.path.join(RSV, "claude_std_regs.sv")

PARAMS = ["IRQ_N", "STICKY_LO", "STICKY_HI", "HAS_DMA", "HAS_FREEZE_ACT", "HAS_HALT",
          "HAS_FRAME_ERR", "EVT_N", "MISS_LO", "MISS_HI"]

# Default: the FIFO's configuration (7 causes, [6:3] sticky, DMA).
DEF = {"IRQ_N": 7, "STICKY_LO": 0x0078, "STICKY_HI": 0, "HAS_DMA": 1, "HAS_FREEZE_ACT": 0,
       "HAS_HALT": 0, "HAS_FRAME_ERR": 0, "EVT_N": 0, "MISS_LO": 0, "MISS_HI": 0}

# Every feature on, 32 causes (bit 31 sticky), every event bit.
FULL = {"IRQ_N": 32, "STICKY_LO": 0x5555, "STICKY_HI": 0x8000, "HAS_DMA": 1,
        "HAS_FREEZE_ACT": 1, "HAS_HALT": 1, "HAS_FRAME_ERR": 1, "EVT_N": 32,
        "MISS_LO": 0xFFFF, "MISS_HI": 0xFFFF}

SETS = {
    "default":      {},
    "full":         FULL,
    "nodma":        {"HAS_DMA": 0},
    "irq1_level":   {"IRQ_N": 1, "STICKY_LO": 0},
    "irq1_sticky":  {"IRQ_N": 1, "STICKY_LO": 1},
    "irq32_sticky": {"IRQ_N": 32, "STICKY_LO": 0xFFFF, "STICKY_HI": 0xFFFF},
    "irq32_level":  {"IRQ_N": 32, "STICKY_LO": 0},
    "irq32_mixed":  {"IRQ_N": 32, "STICKY_LO": 0xAAAA, "STICKY_HI": 0x5555},
    "fa":           {"HAS_FREEZE_ACT": 1},
    "halt_fe":      {"HAS_HALT": 1, "HAS_FRAME_ERR": 1, "HAS_DMA": 0},
    "evt5":         {"EVT_N": 5, "MISS_LO": 0x0003},
    "evt32_miss_hi": {"EVT_N": 32, "MISS_HI": 0xF00F},
}

BAD = [{"IRQ_N": 0}, {"IRQ_N": 33}, {"EVT_N": 33}, {"HAS_DMA": 2}, {"HAS_FREEZE_ACT": 2},
       {"HAS_HALT": 2}, {"HAS_FRAME_ERR": 2}]

# Intended combinational input -> output paths (DC IN2OUT gate; globs on DC port names).
IN2OUT_OK = ([(i, "rd_val*") for i in ("rd_addr*", "irq_level_i*", "dma_level_i*",
                                       "soft_busy_i", "halted_i", "test_mode_i")]
             + [("rd_addr*", "rd_bad"), ("wr_addr*", "wr_bad"), ("dbg_freeze_i", "freeze_o"),
                ("test_mode_i", "soft_rst_o"), ("test_mode_i", "abort_o")])

FORMAL = [{}, FULL, {"IRQ_N": 1, "STICKY_LO": 0}, {"HAS_DMA": 0, "EVT_N": 5, "MISS_LO": 3}]

# Spec mutants (claude_std_regs.sv): each must fail formal (configuration index), simulation
# and a UVM test.
MUTANTS = [
    ("clear_wins",          # W1C beats a same-cycle event
     "irq_stk_q <= (irq_stk_q & ~irq_w1c) | irq_hw | irq_swset;",
     "irq_stk_q <= (irq_stk_q | irq_hw | irq_swset) & ~irq_w1c;", "default", 0),
    ("ovf_not_pending",     # IRQ_OVF set without the cause already pending
     "irq_ovf_q <= (irq_ovf_q & ~ovf_w1c) | (irq_hw & irq_stk_q);",
     "irq_ovf_q <= (irq_ovf_q & ~ovf_w1c) | irq_hw;", "default", 0),
    ("soft_in_test_mode",   # soft reset pulse not gated by test_mode_i (DFT rule 2)
     "assign soft_g          = soft_q & ~test_mode_i;",
     "assign soft_g          = soft_q;", "default", 0),
    ("params_writable_ok",  # a write to STD_PARAMS not reported as an error
     "                           (wr_addr == StdParamsOffset));",
     "                           1'b0);", "default", 0),
    ("strobes_ignored",     # byte strobes ignored
     "assign wm     = {{8{wr_strb[3]}}, {8{wr_strb[2]}}, {8{wr_strb[1]}}, {8{wr_strb[0]}}};",
     "assign wm     = 32'hFFFF_FFFF;", "default", 0),
    ("evt_mask_ignored",    # EVT_EN bits above EVT_N stored
     "evt_en_q <= ((evt_en_q & ~wm) | w1) & EvtMask;",
     "evt_en_q <= ((evt_en_q & ~wm) | w1);", "default", 0),
    ("miss_clear_wins",     # EVT_MISS W1C beats a same-cycle miss
     "evt_miss_q <= (evt_miss_q & ~miss_clr) | miss_set;",
     "evt_miss_q <= (evt_miss_q | miss_set) & ~miss_clr;", "full", 1),
    ("irq_unregistered_en",  # irq_o ignores IRQ_ENABLE
     "irq_q <= |(irq_status & irq_en_q);", "irq_q <= |irq_status;", "default", 0),
]


def std_rtl(lang, p=None):
    """DUT files in analysis order: the generated package, the block, the wrapper."""
    if lang == "sv":
        return [os.path.join(RSV, "claude_std_regs_pkg.sv"), STD_SV,
                os.path.join(SDIR, "synth", "claude_std_regs_syn.sv")]
    return [os.path.join(RVH, "claude_std_regs_pkg.vhd"), os.path.join(RVH, "claude_std_regs.vhd"),
            os.path.join(SDIR, "synth", "claude_std_regs_syn.vhd")]


def vhdl_generates(p):
    """If-generate branches of claude_std_regs.vhd elaborated per set (VCS-MX coverage)."""
    return {"gen_dma": p["HAS_DMA"] != 0, "gen_no_dma": p["HAS_DMA"] == 0}


UVM_TESTS = ["std_random_test", "std_irq_test", "std_soft_test", "std_decode_test",
             "std_reset_test"]
UVM_SETS = ["default", "full", "irq1_level", "nodma"]

GROUP = {
    "name": "claude_std_regs", "dir": "std_regs", "runner": "verify_std_regs.py", "doc": __doc__,
    "components": {
        "std_regs": {
            "top": "claude_std_regs_syn", "tb": "tb_claude_std_regs",
            "params": PARAMS, "defaults": DEF, "sets": SETS, "bad": BAD,
            "rtl": std_rtl,
            "tb_sv": os.path.join(SDIR, "tb", "tb_claude_std_regs.sv"),
            "tb_vhdl": os.path.join(SDIR, "tb", "tb_claude_std_regs.vhd"),
            "cov_duts": ["claude_std_regs"],
            "vhdl_generates": vhdl_generates,
            "vhdl_gen_src": os.path.join(RVH, "claude_std_regs.vhd"),
            "lint": [("claude_std_regs_syn", std_rtl)],
            "formal": FORMAL,
            "formal_top": "claude_std_regs_syn",
            "formal_rtl": std_rtl,
            "formal_sva": lambda p: [os.path.join(SDIR, "formal", "claude_std_regs_fv.sv"),
                                     os.path.join(SDIR, "formal", "claude_std_regs_fv_bind.sv")],
            "formal_bind": "claude_std_regs_fv_bind",
            "formal_cfg": "CLAUDE_STDREGS_FV", "formal_cfg_file": "claude_std_regs_fv_cfg.svh",
            "dc": [("_fifo", {}), ("_full", FULL)],
            # SAED90 "full" VHDL missed 100 MHz by 0.12 ns on rd_addr -> rd_val with the
            # standard two compiles (2026-12-08): up to three more, only while violated.
            "dc_timing_passes": 3,
            "dc_top": "claude_std_regs_syn",
            "dc_rtl": std_rtl,
            "dc_in2out_ok": IN2OUT_OK,
            "gls_tb": "tb_claude_std_regs",
            "gls_tb_file": os.path.join(SDIR, "tb", "tb_claude_std_regs.sv"),
            "gls_params": PARAMS,
            "mutants": [(n, STD_SV, a, b, {"set": s, "formal": f}) for n, a, b, s, f in MUTANTS],
            "uvm": {
                "top": "tb_std_regs_uvm",
                "tests": UVM_TESTS,
                "sets": UVM_SETS,
                "files": lambda lang, p: (
                    std_rtl("vhdl") if lang == "vhdl" else [],
                    (std_rtl("sv") if lang == "sv" else [])
                    + [os.path.join(SDIR, "uvm", f) for f in
                       ("std_regs_uvm_if.sv", "std_regs_uvm_pkg.sv", "tb_std_regs_uvm.sv")]),
            },
            "uvm_mutants": [(s, n, STD_SV, a, b) for n, a, b, s, f in MUTANTS],
            "fpga": [("std_regs_fifo", "claude_std_regs_syn", std_rtl, {}, None),
                     ("std_regs_full", "claude_std_regs_syn", std_rtl, FULL, None)],
        },
    },
}

if __name__ == "__main__":
    sys.exit(vc.main(GROUP))
