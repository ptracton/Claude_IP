#!/usr/bin/env python3
"""verify_fifo.py - Verify claude_fifo_sync (.agents/IP_SPEC_fifo.md, native interface).

Component (IP/common/verification/fifo/):
  fifo_sync  claude_fifo_sync: any width and depth, FWFT or standard read, flops / inferred
             RAM / sram macro storage, optional SECDED (claude_ecc_*).
             SV bench tb/tb_claude_fifo_sync.sv (RTL and gate level) and pure-VHDL bench
             tb/tb_claude_fifo_sync.vhd: reference model checked at every edge plus the
             spec's directed tests (fill / drain, refused accesses, simultaneous access when
             full / empty, full rate, thresholds, latency, ECC injection, clr, reset, random)

The bus versions (fifo_sync_<proto>, IP/system/fifo) are verified by that IP's own flow.

Flows and options: verify_comp.py (shared runner core). Standard host: run one flow per
invocation with the default --jobs 1 (the runner caps itself at 10 GB in a cgroup):

  python3 verify_fifo.py --sim icarus
  python3 verify_fifo.py --sim local --lint --fpga --uvm --mutants        # whole host run
  python3 verify_fifo.py --sim all --coverage --lint --formal --mutants --dc --sta --gls \\
          --uvm --jobs 3                                                  # csun.edu

Results: IP/common/verification/fifo/results.log. Requires IP_COMMON_PATH.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import verify_comp as vc        # noqa: E402

COMMON = os.environ.get("IP_COMMON_PATH", os.path.normpath(os.path.join(HERE, "..", "..")))
SRAM = os.path.normpath(os.path.join(COMMON, "..", "system", "sram", "design", "rtl"))
RSV = os.path.join(COMMON, "design", "rtl", "verilog")
RVH = os.path.join(COMMON, "design", "rtl", "vhdl")
FDIR = os.path.join(COMMON, "verification", "fifo")
FIFO_SV = os.path.join(RSV, "claude_fifo_sync.sv")

SRAM_DP_LEAVES = ["generic", "saed90", "saed32", "saed14", "sky130", "xilinx", "altera"]


def vhdl_generates(p):
    """Which if-generate branches of claude_fifo_sync.vhd a parameter set elaborates (the
    conditions as in the VHDL; verify_comp.py drops the others from VCS-MX coverage)."""
    ecc_on, ms, fwft = p["ECC_EN"] != 0, p["MEM_STYLE"], p["FWFT"] != 0
    direct = ms == 0 and not ecc_on
    pref = fwft and not direct
    return {"g_enc": ecc_on, "g_no_enc": not ecc_on,
            "g_flops": ms == 0, "g_ram": ms == 1, "g_sram": ms == 2,
            "g_dec": ecc_on, "g_no_dec": not ecc_on,
            "g_prefetch": pref, "g_direct_read": not pref,
            "g_fwft_flops": not pref and fwft,
            "g_hold_self": not pref and not fwft and (ecc_on or ms == 0),
            "g_hold_mux": not pref and not fwft and not ecc_on and ms != 0}


def ecc(lang):
    ext = "sv" if lang == "sv" else "vhd"
    d = RSV if lang == "sv" else RVH
    return [os.path.join(d, f"claude_ecc_{n}.{ext}") for n in ("pkg", "enc", "dec")]


def fifo_rtl(lang, p, synth=False):
    """DUT files in analysis order. MEM_STYLE 2 adds the sram's two-port macro: in
    simulation the generic model (VHDL through sram_macro_dp_sim.vhd, see that file); in
    synthesis the real dispatcher and every technology leaf."""
    sram = []
    if p.get("MEM_STYLE", 0) == 2:
        if lang == "sv":
            d = os.path.join(SRAM, "verilog")
            leaves = SRAM_DP_LEAVES if synth else ["generic"]
            sram = [os.path.join(d, "sram_pkg.sv"), os.path.join(d, "sram_macro_dp.sv")] + \
                   [os.path.join(d, f"sram_macro_dp_{t}.sv") for t in leaves]
        else:
            d = os.path.join(SRAM, "vhdl")
            if synth:
                sram = [os.path.join(d, "sram_pkg.vhd")] + \
                       [os.path.join(d, f"sram_macro_dp_{t}.vhd") for t in SRAM_DP_LEAVES] + \
                       [os.path.join(d, "sram_macro_dp.vhd")]
            else:
                sram = [os.path.join(d, "sram_pkg.vhd"), os.path.join(d, "sram_macro_dp_generic.vhd"),
                        os.path.join(FDIR, "tb", "sram_macro_dp_sim.vhd")]
    if lang == "sv":
        return ecc("sv") + sram + [FIFO_SV]
    return ecc("vhdl") + [os.path.join(RVH, "claude_fifo_pkg.vhd")] + sram + \
        [os.path.join(RVH, "claude_fifo_sync.vhd")]


def lint_rtl(lang, p):
    """Lint file list: the FIFO with the lint-only black box of sram_macro_dp
    (fifo/lint/blackbox/sram_macro_dp.*) instead of the sram files. The VHDL stub is always
    included, so the component is bound in every configuration (fifo/lint/waivers.md)."""
    base = fifo_rtl(lang, dict(p, MEM_STYLE=0))
    stub = os.path.join(FDIR, "lint", "blackbox", "sram_macro_dp." + ("sv" if lang == "sv" else "vhd"))
    if lang == "vhdl":
        return base[:-1] + [stub, base[-1]]
    return base[:-1] + ([stub] if p.get("MEM_STYLE", 0) == 2 else []) + [base[-1]]


def gls_files(p, pdk, wdir):
    """Gate-level models of the sram macros (MEM_STYLE 2 netlists)."""
    if p.get("MEM_STYLE", 0) != 2:
        return []
    import pdk_sram_models  # noqa: E402
    return pdk_sram_models.model_files(pdk, wdir, gate_level=True)


DEF = {"W": 16, "DEPTH": 16, "FWFT": 0, "MEM_STYLE": 0, "TECH": 0, "ECC_EN": 0}

# Spec "Verification plan": DEPTH 1, 2, 3, 16, 17, 1000; W 1, 8, 32, 129, 1024; FWFT x
# MEM_STYLE x ECC_EN (SRAM style with the generic macro model).
SETS = {
    "default":       {},
    "d1":            {"DEPTH": 1},
    "d2":            {"DEPTH": 2},
    "d3":            {"DEPTH": 3},
    "d17":           {"DEPTH": 17},
    "d1000_ram":     {"DEPTH": 1000, "MEM_STYLE": 1},
    "w1":            {"W": 1},
    "w8":            {"W": 8},
    "w32":           {"W": 32},
    "w129_d17":      {"W": 129, "DEPTH": 17},
    "w1024_d4":      {"W": 1024, "DEPTH": 4},
    "fwft":          {"FWFT": 1},
    "fwft_d1":       {"FWFT": 1, "DEPTH": 1},
    "ram":           {"MEM_STYLE": 1},
    "fwft_ram":      {"FWFT": 1, "MEM_STYLE": 1},
    "fwft_ram_d3":   {"FWFT": 1, "MEM_STYLE": 1, "DEPTH": 3},
    "sram":          {"MEM_STYLE": 2},
    "fwft_sram":     {"FWFT": 1, "MEM_STYLE": 2, "DEPTH": 17},
    "ecc":           {"ECC_EN": 1},
    "ecc_fwft":      {"ECC_EN": 1, "FWFT": 1},
    "ecc_ram":       {"ECC_EN": 1, "MEM_STYLE": 1},
    "ecc_fwft_ram":  {"ECC_EN": 1, "FWFT": 1, "MEM_STYLE": 1, "DEPTH": 5},
    "ecc_sram":      {"ECC_EN": 1, "MEM_STYLE": 2, "W": 32},
    "ecc_fwft_sram": {"ECC_EN": 1, "FWFT": 1, "MEM_STYLE": 2, "DEPTH": 4},
    "ecc_w1":        {"ECC_EN": 1, "W": 1},
    "ecc_fwft_ram_d4": {"ECC_EN": 1, "FWFT": 1, "MEM_STYLE": 1, "DEPTH": 4},
}

# Spec mutants: each must fail formal and simulation (opt: the set / formal configuration
# where the mutated logic exists).
MUTANTS = [
    ("wrap_off_by_one",    # pointer wraps one entry early
     FIFO_SV, "        if (wr_ptr_q == LastAddr) wr_ptr_d = '0;",
     "        if (wr_ptr_q == LastAddr - 1'b1) wr_ptr_d = '0;",
     {"set": "d17", "formal": 0}),
    ("full_from_pointers",  # full decoded from the pointers instead of the count
     FIFO_SV, "full_q         <= (count_d == DepthCnt);",
     "full_q         <= (wr_ptr_q == rd_ptr_q) && (count_q != '0);",
     {"set": "default", "formal": 0}),
    ("prefetch_not_counted",  # FWFT prefetch ignores the reads in flight
     FIFO_SV, "((32'(ob_cnt_q) + 32'(infl_q) - 32'(rd_acc)) < OBD);",
     "((32'(ob_cnt_q) - 32'(rd_acc)) < OBD);",
     {"set": "fwft_ram", "formal": 2}),
    ("decoder_bypassed",   # ECC decoder output not used
     FIFO_SV, "          dec_q <= dec_data;", "          dec_q <= st_rdata[W-1:0];",
     {"set": "ecc", "formal": 3}),
]

GROUP = {
    "name": "claude_fifo_sync", "dir": "fifo", "runner": "verify_fifo.py", "doc": __doc__,
    "components": {
        "fifo_sync": {
            "top": "claude_fifo_sync", "tb": "tb_claude_fifo_sync",
            "params": ["W", "DEPTH", "FWFT", "MEM_STYLE", "TECH", "ECC_EN"],
            "defaults": DEF, "sets": SETS,
            "rtl": lambda lang, p: fifo_rtl(lang, p),
            "tb_sv": os.path.join(FDIR, "tb", "tb_claude_fifo_sync.sv"),
            "tb_vhdl": os.path.join(FDIR, "tb", "tb_claude_fifo_sync.vhd"),
            "vhdl_generates": vhdl_generates,
            "vhdl_gen_src": os.path.join(RVH, "claude_fifo_sync.vhd"),
            "lint": [("claude_fifo_sync", lint_rtl)],
            "bad": [{"W": 0}, {"W": 65537}, {"DEPTH": 0}, {"DEPTH": 65536}, {"FWFT": 2},
                    {"MEM_STYLE": 3}, {"TECH": 7}, {"ECC_EN": 2},
                    {"MEM_STYLE": 2, "W": 129}, {"ECC_EN": 1, "W": 4097},
                    # FWFT prefetch below DEPTH 2 + RL (full and empty would overlap)
                    {"FWFT": 1, "MEM_STYLE": 1, "DEPTH": 2},
                    {"FWFT": 1, "ECC_EN": 1, "DEPTH": 3}],
            "formal": [{"W": 8, "DEPTH": 3},
                       {"W": 8, "DEPTH": 4, "FWFT": 1},
                       {"W": 8, "DEPTH": 5, "FWFT": 1, "MEM_STYLE": 1},
                       {"W": 8, "DEPTH": 3, "ECC_EN": 1},
                       # DEPTH 4: the smallest depth above the ECC prefetch buffer (OBD = 3);
                       # DEPTH 5 reached only bounded depth 26 / 27 in 4 h (user decision
                       # 2026-12-06, formal/formal_waivers.txt).
                       {"W": 8, "DEPTH": 4, "FWFT": 1, "MEM_STYLE": 1, "ECC_EN": 1},
                       {"W": 8, "DEPTH": 4, "MEM_STYLE": 2, "ECC_EN": 1}],
            "formal_top": "claude_fifo_sync",
            "formal_rtl": lambda lang, p: fifo_rtl(lang, p),
            "formal_sva": lambda p: [os.path.join(FDIR, "formal", "claude_fifo_sync_fv.sv"),
                                     os.path.join(FDIR, "formal", "claude_fifo_sync_fv_bind.sv")],
            "formal_bind": "claude_fifo_sync_fv_bind",
            "formal_cfg": "CLAUDE_FIFO_FV", "formal_cfg_file": "claude_fifo_sync_fv_cfg.svh",
            # The harness's l_* lemmas, once proven, help a_order (fml_enable_assume_proof).
            "formal_assume_proven": True,
            # FWFT + RAM + ECC has the deepest read pipeline (WLAT 4): at DEPTH 5 the bounded
            # search of a_order reached depth 20 in 30 min, below the waiver floor of 32
            # (formal/formal_waivers.txt), so it gets 4 hours (2026-12-06).
            # ECC with standard read (DEPTH 3; SRAM DEPTH 4): a_order reached bounded depth
            # 27 - 31 in 30 min with three jobs in parallel on csun.edu (2026-12-09), below
            # the floor of 32, so 1 hour (user decision 2026-12-11). First match wins.
            "formal_max_time": [("*_fwft1_mem_style1_ecc_en1", "4H"), ("*_ecc_en1", "1H")],
            # DC: flops W 32 x DEPTH 16 / 17 with and without ECC; SRAM W 32 x 256 with ECC
            # (TECH is set per PDK by the runner).
            "dc": [("_w32d16", {"W": 32}), ("_w32d17", {"W": 32, "DEPTH": 17}),
                   ("_w32d16_ecc", {"W": 32, "ECC_EN": 1}),
                   ("_w32d17_ecc", {"W": 32, "DEPTH": 17, "ECC_EN": 1}),
                   ("_sram_w32d256_ecc", {"W": 32, "DEPTH": 256, "MEM_STYLE": 2, "ECC_EN": 1})],
            # SAED90 misses 100 MHz with ECC (wire-load model; user decision 2026-12-06,
            # IP/common/synthesis/comp/known_issues.md): timing-only failures accepted.
            "known_failures": [{"pdks": ("saed90",), "flows": ("dc", "sta", "gls"),
                                "variants": r"_ecc(_vhdl)?$",
                                "why": "SAED90 ECC timing, IP/common/synthesis/comp/"
                                       "known_issues.md"}],
            "dc_top": "claude_fifo_sync",
            "dc_rtl": lambda lang, p: fifo_rtl(lang, p, synth=True),
            "macros": lambda p: p.get("MEM_STYLE", 0) == 2,
            "gls_tb": "tb_claude_fifo_sync",
            "gls_tb_file": os.path.join(FDIR, "tb", "tb_claude_fifo_sync.sv"),
            "gls_files": gls_files,
            "gls_params": ["W", "DEPTH", "FWFT", "MEM_STYLE", "ECC_EN"],
            "mutants": MUTANTS,
            "uvm": {
                "top": "tb_fifo_uvm",
                "tests": ["fifo_random_test", "fifo_full_rate_test", "fifo_fill_drain_test",
                          "fifo_clr_reset_test", "fifo_ecc_test"],
                "sets": ["default", "d3", "fwft", "fwft_ram", "ecc", "ecc_fwft_ram", "sram"],
                "files": lambda lang, p: (
                    fifo_rtl("vhdl", p) if lang == "vhdl" else [],
                    (fifo_rtl("sv", p) if lang == "sv" else [])
                    + [os.path.join(FDIR, "uvm", f) for f in
                       ("fifo_uvm_if.sv", "fifo_uvm_pkg.sv", "tb_fifo_uvm.sv")]),
            },
            "uvm_mutants": [(m[4]["set"],) + m[:4] for m in MUTANTS],
            "fpga": [("fifo_flops", "claude_fifo_sync", lambda lang, p: fifo_rtl(lang, p),
                      {"W": 32, "DEPTH": 16}, None),
                     # MEM_STYLE 1 must map to RAM: Vivado block or distributed RAM, Quartus
                     # RAM bits (spec "Verification plan / Synthesis").
                     ("fifo_ram", "claude_fifo_sync", lambda lang, p: fifo_rtl(lang, p),
                      {"W": 32, "DEPTH": 512, "MEM_STYLE": 1},
                      {"vivado": r"\|\s*(RAMB18|RAMB36/FIFO\*|LUT as Memory)\s*\|\s*[1-9]",
                       "quartus": r"Total block memory bits\s*:\s*[1-9]"}),
                     ("fifo_ram_ecc_fwft", "claude_fifo_sync", lambda lang, p: fifo_rtl(lang, p),
                      {"W": 32, "DEPTH": 512, "MEM_STYLE": 1, "ECC_EN": 1, "FWFT": 1},
                      {"vivado": r"\|\s*(RAMB18|RAMB36/FIFO\*|LUT as Memory)\s*\|\s*[1-9]",
                       "quartus": r"Total block memory bits\s*:\s*[1-9]"})],
        },
    },
}

if __name__ == "__main__":
    sys.exit(vc.main(GROUP))
