#!/usr/bin/env python3
"""verify_if_err.py - Verify the error-capable bus bridges claude_<proto>_if_err
(.agents/IP_SPEC_if_err.md).

Components (IP/common/verification/if_err/), one per protocol: apb, ahb, axi4l, wb.
  SV bench tb/tb_claude_<proto>_if_err.sv (RTL and gate level) and pure-VHDL bench
  tb/tb_claude_<proto>_if_err.vhd. Each drives its bus with its own DATA_W-wide master into
  the DUT and, on the same bus, the signed-off claude_<proto>_if (old bridge); behind the DUT
  the regfile model tb/claude_regfile_model.{sv,vhd} (address map RW / RO / WO / unmapped,
  err_en). A monitor feeds the shared scoreboard (tb/if_err_common.svh; VHDL
  tb/if_err_tb_pkg.vhd + tb/if_err_seq.vhd): response and read data per transfer, one
  wr_en / rd_en per transfer, the protocol's error timing, outputs never X, and the old
  bridge's outputs equal to the DUT's every cycle until the first error response since
  reset. Tests: okay_rw, err_unmapped, err_ro, err_wo, err_en_off, b2b, random (4 seeds),
  reset_mid.

Formal (VC Formal, csun.edu): formal/claude_<proto>_if_err_fv.sv bound into the wrapper,
with the shared protocol checker (formal/claude_<proto>_fv.sv: master assumed, slave
asserted), the regfile-side properties (formal/if_err_fv_common.svh: response <=> error input
of the access, address / data / strobe paths, one wr_en / rd_en per transfer) and the miter
against the old bridge (outputs equal until the first error used). DATA_W 8 / ADDR_W 2 and
DATA_W 32 / ADDR_W 4, SV and VHDL DUT.

UVM (xsim on the standard host, VCS on csun.edu; uvm/): the shared bus master agent
(tasks/uvm/claude_uvm_bus_pkg) -> the DUT (SV or VHDL) -> the regfile model, map / err_en
from the test (uvm/if_err_uvm_ctl_if.sv). Scoreboard: response per the map and err_en, read
data against a shadow of the regfile, the model's counters and sticky reg_err at every check
point; coverage of direction x word class x err_en and error / OKAY neighbours. Tests
iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test; sets UVM_SETS; the
spec mutants again as UVM mutants.

Synthesis (DC / PrimeTime / gate level) goes through the pass-through wrappers
synth/claude_<proto>_if_err_syn.{sv,vhd} (ports clk / rst_n); the input-to-output gate
allows exactly the documented combinational paths (spec "Verification plan", dc_in2out_ok
below; AXI4-Lite has none).

Flows and options: verify_comp.py (shared runner core). Standard host: one flow per
invocation with the default --jobs 1 (the runner caps itself at 10 GB in a cgroup):

  python3 verify_if_err.py --sim icarus
  python3 verify_if_err.py --sim local --lint --fpga --mutants --uvm    # whole host run
  python3 verify_if_err.py --sim all --coverage --lint --formal --mutants --dc --sta \\
          --gls --uvm --jobs 3                                          # csun.edu
  python3 verify_if_err.py --sim ghdl --comp ahb --set d8_a1              # one run

Results: IP/common/verification/if_err/results.log. Requires IP_COMMON_PATH.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import verify_comp as vc        # noqa: E402

COMMON = os.environ.get("IP_COMMON_PATH", os.path.normpath(os.path.join(HERE, "..", "..")))
RSV = os.path.join(COMMON, "design", "rtl", "verilog")
RVH = os.path.join(COMMON, "design", "rtl", "vhdl")
EDIR = os.path.join(COMMON, "verification", "if_err")
TB = os.path.join(EDIR, "tb")
SYN = os.path.join(EDIR, "synth")
FV = os.path.join(EDIR, "formal")
FV_COMMON = os.path.join(COMMON, "verification", "formal")
UVM = os.path.join(EDIR, "uvm")
UVM_TASKS = os.path.join(COMMON, "verification", "tasks", "uvm")

PROTOS = ["apb", "ahb", "axi4l", "wb"]


def bridge(proto, lang, old=False):
    name = f"claude_{proto}_if" + ("" if old else "_err")
    return os.path.join(RSV, name + ".sv") if lang == "sv" else os.path.join(RVH, name + ".vhd")


def wrapper(proto, lang):
    return os.path.join(SYN, f"claude_{proto}_if_err_syn." + ("sv" if lang == "sv" else "vhd"))


DEF = {"DATA_W": 32, "ADDR_W": 4}

# Spec "Verification plan": DATA_W 32 / ADDR_W 4 (default), ADDR_W 10 (full window), DATA_W 8,
# 16, 64; plus the smallest map (ADDR_W 1) and the widest corner.
SETS = {
    "default": {},
    "a10":     {"ADDR_W": 10},
    "a1":      {"ADDR_W": 1},
    "d8":      {"DATA_W": 8},
    "d16":     {"DATA_W": 16},
    "d64":     {"DATA_W": 64},
    "d8_a1":   {"DATA_W": 8, "ADDR_W": 1},
    "d64_a10": {"DATA_W": 64, "ADDR_W": 10},
}

BAD = [{"DATA_W": 24}, {"DATA_W": 128}, {"ADDR_W": 11}]

# Intended combinational input -> output port paths (DC IN2OUT gate), from the RTL and the
# spec's timing tables. Globs on DC port names (no brackets).
IN2OUT_OK = {
    "apb": [(i, o) for i in ("PSEL", "PENABLE", "PWRITE") for o in ("wr_en", "rd_en", "PSLVERR")]
           + [("PADDR*", "wr_addr*"), ("PADDR*", "rd_addr*"), ("PWDATA*", "wr_data*"),
              ("PSTRB*", "wr_strb*"), ("rd_data*", "PRDATA*"), ("wr_err", "PSLVERR"),
              ("rd_err", "PSLVERR")],
    "ahb": [("HWDATA*", "wr_data*"), ("HWSTRB*", "wr_strb*"), ("rd_data*", "HRDATA*"),
            ("wr_err", "HREADY"), ("wr_err", "HRESP"), ("rd_err", "HREADY"), ("rd_err", "HRESP")],
    "axi4l": [],
    "wb": [(i, o) for i in ("CYC_I", "STB_I", "WE_I") for o in ("wr_en", "rd_en")]
          + [("ADR_I*", "wr_addr*"), ("ADR_I*", "rd_addr*"), ("DAT_I*", "wr_data*"),
             ("SEL_I*", "wr_strb*"), ("rd_data*", "DAT_O*"), ("rd_err", "ACK_O"),
             ("rd_err", "ERR_O")],
}


# Spec mutants (one SV file each): every one must fail formal and simulation (the runner's
# mutant flow: VC Formal on the first formal configuration, VCS or Icarus on the default set).
MUTANTS = {
    "apb": [
        ("wr_err_ignored", "assign PSLVERR = PSEL & PENABLE & (PWRITE ? wr_err : rd_err);",
         "assign PSLVERR = PSEL & PENABLE & (PWRITE ? 1'b0 : rd_err);"),
        ("rd_err_ignored", "assign PSLVERR = PSEL & PENABLE & (PWRITE ? wr_err : rd_err);",
         "assign PSLVERR = PSEL & PENABLE & (PWRITE ? wr_err : 1'b0);"),
    ],
    "ahb": [
        ("wr_err_ignored", "assign wr_err_now = wr_en & wr_err;", "assign wr_err_now = 1'b0;"),
        ("rd_err_ignored", "assign rd_err_now = rd_data_q & rd_err;", "assign rd_err_now = 1'b0;"),
        ("error_one_cycle",    # ERROR without its HREADY = 0 cycle
         "assign HREADY = ~rd_wait_q & ~wr_err_now & ~rd_err_now;",
         "assign HREADY = ~rd_wait_q;"),
    ],
    "axi4l": [
        ("wr_err_ignored", "bslverr_q <= wr_err;", "bslverr_q <= 1'b0;"),
        ("rd_err_ignored", "rslverr_q <= rd_err;", "rslverr_q <= 1'b0;"),
        ("rresp_from_wr_err", "rslverr_q <= rd_err;", "rslverr_q <= wr_err;"),
    ],
    "wb": [
        ("wr_err_ignored", "werr_q <= wr_en & wr_err;", "werr_q <= 1'b0;"),
        ("rd_err_ignored", "assign err   = we_q ? werr_q : rd_err;",
         "assign err   = we_q ? werr_q : 1'b0;"),
        ("ack_with_err", "assign ACK_O = term_q & ~err;", "assign ACK_O = term_q;"),
    ],
}


# UVM tests (if_err/uvm/if_err_uvm_pkg.sv) and parameter sets.
UVM_TESTS = ["iferr_random_test", "iferr_error_test", "iferr_b2b_test", "iferr_reset_test"]
UVM_SETS = ["default", "a1", "d8", "d64_a10"]


def component(proto):
    top = f"claude_{proto}_if_err"
    tb = f"tb_claude_{proto}_if_err"
    return {
        "top": top, "tb": tb,
        "params": ["DATA_W", "ADDR_W"], "defaults": DEF, "sets": SETS, "bad": BAD,
        # DUT language: the new and the old bridge (both in the DUT language).
        "rtl": lambda lang, p: [bridge(proto, lang, old=True), bridge(proto, lang)],
        "bench_sv": lambda p: [os.path.join(TB, "claude_regfile_model.sv")],
        "bench_vhdl": lambda p: [os.path.join(TB, f) for f in
                                 ("claude_regfile_model.vhd", "if_err_tb_pkg.vhd", "if_err_seq.vhd")],
        "tb_sv": os.path.join(TB, tb + ".sv"),
        "tb_vhdl": os.path.join(TB, tb + ".vhd"),
        "incdirs": [TB],
        "cov_duts": [top],
        "lint": [(top, lambda lang, p: [bridge(proto, lang)])],
        # DC / PrimeTime / gate level: the wrapper at DATA_W 32 / ADDR_W 10 (spec).
        "dc": [("_d32a10", {"DATA_W": 32, "ADDR_W": 10})],
        "dc_top": f"claude_{proto}_if_err_syn",
        "dc_rtl": lambda lang, p: [bridge(proto, lang), wrapper(proto, lang)],
        "dc_in2out_ok": IN2OUT_OK[proto],
        "gls_tb": tb,
        "gls_tb_file": os.path.join(TB, tb + ".sv"),
        "gls_bench": lambda p: [bridge(proto, "sv", old=True),
                                os.path.join(TB, "claude_regfile_model.sv")],
        "gls_params": ["DATA_W", "ADDR_W"],
        # VC Formal: the harness bound into the wrapper (ports clk / rst_n), with the shared
        # protocol checker and the old bridge (SV, inside the harness: miter).
        "formal": [{"DATA_W": 8, "ADDR_W": 2}, {"DATA_W": 32, "ADDR_W": 4}],
        "formal_top": f"claude_{proto}_if_err_syn",
        "formal_rtl": lambda lang, p: [bridge(proto, lang), wrapper(proto, lang)],
        "formal_sva": lambda p: [bridge(proto, "sv", old=True),
                                 os.path.join(FV_COMMON, f"claude_{proto}_fv.sv"),
                                 os.path.join(FV, f"claude_{proto}_if_err_fv.sv"),
                                 os.path.join(FV, f"claude_{proto}_if_err_fv_bind.sv")],
        "formal_bind": f"claude_{proto}_if_err_fv_bind",
        "formal_cfg": "CLAUDE_IFERR_FV", "formal_cfg_file": "claude_if_err_fv_cfg.svh",
        "mutants": [(n, bridge(proto, "sv"), a, b, {"set": "default", "formal": 0})
                    for n, a, b in MUTANTS[proto]],
        # UVM (xsim / VCS): the shared bus agent -> DUT (SV or VHDL) -> regfile model.
        "uvm": {
            "top": f"tb_if_err_uvm_{proto}",
            "tests": UVM_TESTS,
            "sets": UVM_SETS,
            "files": lambda lang, p: (
                [bridge(proto, "vhdl")] if lang == "vhdl" else [],
                ([bridge(proto, "sv")] if lang == "sv" else [])
                + [os.path.join(TB, "claude_regfile_model.sv"),
                   os.path.join(UVM_TASKS, "claude_uvm_bus_if.sv"),
                   os.path.join(UVM_TASKS, "claude_uvm_bus_pkg.sv")]
                + [os.path.join(UVM, f) for f in
                   ("if_err_uvm_ctl_if.sv", "if_err_uvm_pkg.sv", f"tb_if_err_uvm_{proto}.sv")]),
        },
        "uvm_mutants": [("default", n, bridge(proto, "sv"), a, b) for n, a, b in MUTANTS[proto]],
        "fpga": [(f"{proto}_if_err", top, lambda lang, p: [bridge(proto, lang)],
                  {"DATA_W": 32, "ADDR_W": 10}, None)],
    }


GROUP = {
    "name": "claude_<proto>_if_err", "dir": "if_err", "runner": "verify_if_err.py",
    "doc": __doc__,
    "components": {p: component(p) for p in PROTOS},
}

if __name__ == "__main__":
    sys.exit(vc.main(GROUP))
