#!/usr/bin/env python3
"""verify_ecc.py - Verify claude_ecc_enc / claude_ecc_dec (.agents/IP_SPEC_ecc.md).

Components (IP/common/verification/ecc/):
  ecc       claude_ecc_enc + claude_ecc_dec (SECDED, combinational)
            SV bench tb/tb_claude_ecc.sv and pure-VHDL bench tb/tb_claude_ecc.vhd:
            clean, every single flip, double flips, all-zero, the sram's cells as a
            bit-exact reference (K <= 128), and the claude_ecc.py golden pass
  ecc_pipe  claude_ecc_pipe (synth/): input registers -> enc -> error mask -> dec ->
            output registers. The cells are combinational, so synthesis, STA, gate-level
            simulation and formal use this registered wrapper (spec "Verification").
            SV bench tb/tb_claude_ecc_pipe.sv (RTL and gate level); pairs sv-sv, sv-vhdl

Flows and options: verify_comp.py (the shared runner core), e.g.

  python3 verify_ecc.py --sim icarus      # standard host: one simulator per run, --jobs 1
  (the runner caps itself at 10 GB of RAM in a cgroup, CLAUDE_MEM_MAX)
  python3 verify_ecc.py --sim all --coverage --lint --formal --mutants --dc --sta --gls \\
          --uvm --jobs 3                                          # csun.edu

Results: IP/common/verification/ecc/results.log. Requires IP_COMMON_PATH.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import verify_comp as vc        # noqa: E402
import claude_ecc               # noqa: E402

COMMON = os.environ.get("IP_COMMON_PATH", os.path.normpath(os.path.join(HERE, "..", "..")))
SRAM = os.path.normpath(os.path.join(COMMON, "..", "system", "sram", "design", "rtl"))
RSV = os.path.join(COMMON, "design", "rtl", "verilog")
RVH = os.path.join(COMMON, "design", "rtl", "vhdl")
EDIR = os.path.join(COMMON, "verification", "ecc")


def ecc_rtl(lang, p=None):
    if lang == "sv":
        return [os.path.join(RSV, f) for f in
                ("claude_ecc_pkg.sv", "claude_ecc_enc.sv", "claude_ecc_dec.sv")]
    return [os.path.join(RVH, f) for f in
            ("claude_ecc_pkg.vhd", "claude_ecc_enc.vhd", "claude_ecc_dec.vhd")]


def pipe_rtl(lang, p=None):
    return ecc_rtl(lang) + [os.path.join(EDIR, "synth",
                                         "claude_ecc_pipe." + ("sv" if lang == "sv" else "vhd"))]


def sram_ref(lang):
    """The sram's original SECDED cells, frozen in ecc/ref/ when the sram switched to
    claude_ecc_* (2026-12-01): the bit-exact reference (spec "sram_equiv"). They use the
    sram's sram_pkg."""
    ref = os.path.join(EDIR, "ref")
    if lang == "sv":
        return [os.path.join(SRAM, "verilog", "sram_pkg.sv")] + \
               [os.path.join(ref, f) for f in ("sram_ecc_enc.sv", "sram_ecc_dec.sv")]
    return [os.path.join(SRAM, "vhdl", "sram_pkg.vhd")] + \
           [os.path.join(ref, f) for f in ("sram_ecc_enc.vhd", "sram_ecc_dec.vhd")]


def golden(p, wdir):
    path = os.path.join(wdir, "golden.txt")
    claude_ecc.write_vectors(path, p["K"], 600, seed=p["K"])
    return path


SETS = {f"k{k}": {"K": k} for k in (1, 2, 4, 8, 11, 26, 57, 64, 120, 128, 247, 1024, 4096)}
SETS = dict({"default": {}}, **SETS)    # default: K = 32

ENC_SV, DEC_SV = os.path.join(RSV, "claude_ecc_enc.sv"), os.path.join(RSV, "claude_ecc_dec.sv")

# Spec mutants: each must fail formal (ecc_pipe harness) and simulation (both benches).
MUTANTS = [
    ("cover_mask_bit",     # one cover-mask bit wrong in the encoder
     ENC_SV, "assign check[i] = ^(data_i & COVER[i*K +: K]);",
     "assign check[i] = ^(data_i & (COVER[i*K +: K] ^ ((i == 0) ? 1 : 0)));"),
    ("parity_omitted",     # overall parity not computed
     ENC_SV, "assign overall = (^data_i) ^ (^check);", "assign overall = 1'b0;"),
    ("correct_on_double",  # correction applied without the parity condition
     DEC_SV, "assign data_o[j] = data[j] ^ (parity && (syndrome == POS[j*R +: R]));",
     "assign data_o[j] = data[j] ^ (syndrome == POS[j*R +: R]);"),
]

GROUP = {
    "name": "claude_ecc", "dir": "ecc", "runner": "verify_ecc.py", "doc": __doc__,
    "components": {
        "ecc": {
            "top": "claude_ecc_dec", "tb": "tb_claude_ecc",
            "cov_duts": ["claude_ecc_enc", "claude_ecc_dec"],
            "cov_inst": ["u_enc", "u_dec"],
            "params": ["K"], "defaults": {"K": 32}, "sets": SETS,
            # Not built by Verilator / xsim / ModelSim or synthesized by Yosys (memory):
            # Icarus, GHDL (and VCS / Xcelium on csun.edu) simulate them; lint covers them.
            "heavy_sets": ["k1024", "k4096"],
            "rtl": ecc_rtl,
            "bench_sv": lambda p: sram_ref("sv") if p["K"] <= 128 else [],
            "bench_vhdl": lambda p: sram_ref("vhdl"),
            "tb_sv": os.path.join(EDIR, "tb", "tb_claude_ecc.sv"),
            "tb_vhdl": os.path.join(EDIR, "tb", "tb_claude_ecc.vhd"),
            "golden": golden,
            "lint": [("claude_ecc_enc", lambda lang, p: ecc_rtl(lang)[:2]),
                     ("claude_ecc_dec", lambda lang, p: ecc_rtl(lang)[::2])],
            "bad": [{"K": 0}, {"K": 4097}],
            "mutants": MUTANTS,
            "uvm": {
                "top": "tb_ecc_uvm",
                "tests": ["ecc_random_test", "ecc_single_test", "ecc_double_test",
                          "ecc_corner_test"],
                "sets": ["k1", "k8", "default", "k64", "k128"],
                "files": lambda lang, p: (
                    ecc_rtl("vhdl") if lang == "vhdl" else [],
                    (ecc_rtl("sv") if lang == "sv" else [])
                    + [os.path.join(EDIR, "uvm", f) for f in
                       ("ecc_uvm_if.sv", "ecc_uvm_pkg.sv", "tb_ecc_uvm.sv")]),
            },
            "uvm_mutants": [
                ("default", "cover_mask_bit", ENC_SV,
                 "assign check[i] = ^(data_i & COVER[i*K +: K]);",
                 "assign check[i] = ^(data_i & (COVER[i*K +: K] ^ ((i == 0) ? 1 : 0)));"),
                ("default", "parity_omitted", ENC_SV,
                 "assign overall = (^data_i) ^ (^check);", "assign overall = 1'b0;"),
                ("default", "correct_on_double", DEC_SV,
                 "assign data_o[j] = data[j] ^ (parity && (syndrome == POS[j*R +: R]));",
                 "assign data_o[j] = data[j] ^ (syndrome == POS[j*R +: R]);"),
            ],
            "fpga": [("claude_ecc_dec", "claude_ecc_dec", lambda lang, p: ecc_rtl(lang)[::2],
                      {}, None),
                     ("claude_ecc_enc", "claude_ecc_enc", lambda lang, p: ecc_rtl(lang)[:2],
                      {}, None)],
        },
        "ecc_pipe": {
            "top": "claude_ecc_pipe", "tb": "tb_claude_ecc_pipe",
            "pairs": ["sv-sv", "sv-vhdl"],
            "params": ["K"], "defaults": {"K": 32},
            "sets": {"default": {}, "k1": {"K": 1}, "k8": {"K": 8}, "k64": {"K": 64}},
            "rtl": pipe_rtl,
            "tb_sv": os.path.join(EDIR, "tb", "tb_claude_ecc_pipe.sv"),
            "tb_vhdl": None,
            "lint": [("claude_ecc_pipe", pipe_rtl)],
            "bad": [],
            "formal": [{"K": 8}, {}, {"K": 64}],
            "formal_top": "claude_ecc_pipe",
            "formal_rtl": pipe_rtl,
            "formal_sva": lambda p: sram_ref("sv") + [
                os.path.join(EDIR, "formal", "claude_ecc_fv.sv"),
                os.path.join(EDIR, "formal", "claude_ecc_fv_bind.sv")],
            "formal_bind": "claude_ecc_fv_bind",
            "formal_cfg": "CLAUDE_ECC_FV", "formal_cfg_file": "claude_ecc_fv_cfg.svh",
            "dc": [("_k32", {}), ("_k64", {"K": 64})],
            "dc_top": "claude_ecc_pipe", "dc_rtl": pipe_rtl,
            "gls_tb": "tb_claude_ecc_pipe",
            "gls_tb_file": os.path.join(EDIR, "tb", "tb_claude_ecc_pipe.sv"),
            "mutants": MUTANTS,
            "fpga": [("claude_ecc_pipe", "claude_ecc_pipe", pipe_rtl, {}, None)],
        },
    },
}

if __name__ == "__main__":
    sys.exit(vc.main(GROUP))
