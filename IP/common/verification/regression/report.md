FAIL

# IP/common Regression Report

**Generated:** 2026-12-08 21:24 on csun.edu (collect only: no runner was started), 0 min

**Overall Result:** FAIL — 1163/1198 entries pass

Required flows on this host, stale-result guard and entry format: `verification/tools/regression_common.py`. SKIPPED entries (tool not on this host) are listed, not counted.

## Components

| Component | Entries | Pass | Result | Flows (pass/run) | Source (time) |
|---|---|---|---|---|---|
| skid_buffer | 64 | 56 | FAIL | gls 16/16, sim 25/25 (+5 skipped), coverage 12/12, mutant 3/3, lint 0/1, param-check 0/1, formal 0/1, dc 0/1, sta 0/1, uvm 0/1, uvm-mutant 0/1, stale 0/1 | `verification/stream/results.log` (2026-12-05 21:04) |
| mst_if | 43 | 32 | FAIL | sys 32/32 (+4 skipped), sim 0/1, coverage 0/1, lint 0/1, param-check 0/1, formal 0/1, dc 0/1, sta 0/1, gls 0/1, uvm 0/1, uvm-mutant 0/1, stale 0/1 | `verification/mst_if/results.log` (2026-12-05 21:06) |
| mem_if | 35 | 32 | FAIL | lint 4/4 (+8 skipped), synth 0/0 (+4 skipped), sim 20/20 (+4 skipped), formal 8/8, uvm 0/1, uvm-mutant 0/1, stale 0/1 | `verification/mem_if/results.log` (2026-12-05 12:32) |
| ecc | 307 | 306 | FAIL | lint 32/32 (+67 skipped), synth 0/0 (+32 skipped), param-check 7/7, dc 16/16, sta 24/24, gls 16/16, sim 86/86 (+5 skipped), coverage 70/70, uvm 40/40 (+1 skipped), uvm-mutant 3/3 (+1 skipped), formal 6/6, mutant 6/6, stale 0/1 | `verification/ecc/results.log` (2026-12-06 05:44) |
| fifo_sync | 447 | 443 | FAIL | lint 26/26 (+53 skipped), synth 0/0 (+26 skipped), param-check 11/11, dc 34/34, sta 54/54, gls 34/34, sim 130/130 (+5 skipped), coverage 54/54, uvm 70/70 (+1 skipped), uvm-mutant 4/4 (+1 skipped), formal 22/25, mutant 4/4, stale 0/1 | `verification/fifo/results.log` (2026-12-06 18:57) |
| if_err | 76 | 68 | FAIL | gls 8/8, sim 40/40 (+5 skipped), coverage 18/18, mutant 2/2, lint 0/1, param-check 0/1, formal 0/1, dc 0/1, sta 0/1, uvm 0/1, uvm-mutant 0/1, stale 0/1 | `verification/if_err/results.log` (2026-12-06 00:34) |
| std_regs | 226 | 226 | PASS | lint 12/12 (+25 skipped), synth 0/0 (+12 skipped), param-check 8/8, dc 16/16, sta 24/24, gls 16/16, sim 60/60 (+5 skipped), uvm 40/40 (+1 skipped), uvm-mutant 8/8 (+1 skipped), mutant 8/8, formal 8/8, coverage 26/26 | `verification/std_regs/results.log` (2026-12-08 21:23) |

## All Entries

### skid_buffer

Run: `verify_stream.py --sim all --coverage --mutants --gls --jobs 2  (2026-12-05 21:04)`

| Entry | Result |
|---|---|
| gls saed90 claude_skid_buffer  (6898 beats) | PASS |
| gls saed90 claude_skid_buffer_dw128  (7346 beats) | PASS |
| gls saed90 claude_skid_buffer_vhdl  (6898 beats) | PASS |
| gls saed90 claude_skid_buffer_dw128_vhdl  (7346 beats) | PASS |
| gls saed32 claude_skid_buffer  (6898 beats) | PASS |
| gls saed32 claude_skid_buffer_dw128  (7346 beats) | PASS |
| gls saed32 claude_skid_buffer_vhdl  (6898 beats) | PASS |
| gls saed32 claude_skid_buffer_dw128_vhdl  (7346 beats) | PASS |
| gls saed14 claude_skid_buffer  (6898 beats) | PASS |
| gls saed14 claude_skid_buffer_dw128  (7346 beats) | PASS |
| gls saed14 claude_skid_buffer_vhdl  (6898 beats) | PASS |
| gls saed14 claude_skid_buffer_dw128_vhdl  (7346 beats) | PASS |
| gls sky130 claude_skid_buffer  (6898 beats) | PASS |
| gls sky130 claude_skid_buffer_dw128  (7346 beats) | PASS |
| gls sky130 claude_skid_buffer_vhdl  (6898 beats) | PASS |
| gls sky130 claude_skid_buffer_dw128_vhdl  (7346 beats) | PASS |
| sim icarus  (iverilog not in PATH) | SKIPPED |
| sim verilator  (verilator not in PATH) | SKIPPED |
| sim ghdl  (ghdl not in PATH) | SKIPPED |
| sim xsim  (xvlog not in PATH) | SKIPPED |
| sim modelsim  (vsim not in PATH) | SKIPPED |
| sim vcs/skid_buffer/sv-sv/default  (tests + vectors) | PASS |
| sim vcs/skid_buffer/sv-sv/dw1_uw0  (tests + vectors) | PASS |
| sim vcs/skid_buffer/sv-sv/keep  (tests + vectors) | PASS |
| sim vcs/skid_buffer/sv-sv/dw128  (tests + vectors) | PASS |
| sim vcs/skid_buffer/sv-sv/reg0  (tests + vectors) | PASS |
| sim vcs/skid_buffer/sv-vhdl/default  (tests + vectors) | PASS |
| sim vcs/skid_buffer/sv-vhdl/dw1_uw0  (tests + vectors) | PASS |
| sim vcs/skid_buffer/sv-vhdl/keep  (tests + vectors) | PASS |
| sim vcs/skid_buffer/sv-vhdl/dw128  (tests + vectors) | PASS |
| sim vcs/skid_buffer/sv-vhdl/reg0  (tests + vectors) | PASS |
| sim vcs_vhdl/skid_buffer/vhdl-vhdl/default  (tests + vectors) | PASS |
| sim vcs_vhdl/skid_buffer/vhdl-vhdl/dw1_uw0  (tests + vectors) | PASS |
| sim vcs_vhdl/skid_buffer/vhdl-vhdl/keep  (tests + vectors) | PASS |
| sim vcs_vhdl/skid_buffer/vhdl-vhdl/dw128  (tests + vectors) | PASS |
| sim vcs_vhdl/skid_buffer/vhdl-vhdl/reg0  (tests + vectors) | PASS |
| sim xcelium/skid_buffer/sv-sv/default  (tests + vectors) | PASS |
| sim xcelium/skid_buffer/sv-sv/dw1_uw0  (tests + vectors) | PASS |
| sim xcelium/skid_buffer/sv-sv/keep  (tests + vectors) | PASS |
| sim xcelium/skid_buffer/sv-sv/dw128  (tests + vectors) | PASS |
| sim xcelium/skid_buffer/sv-sv/reg0  (tests + vectors) | PASS |
| sim xcelium/skid_buffer/sv-vhdl/default  (tests + vectors) | PASS |
| sim xcelium/skid_buffer/sv-vhdl/dw1_uw0  (tests + vectors) | PASS |
| sim xcelium/skid_buffer/sv-vhdl/keep  (tests + vectors) | PASS |
| sim xcelium/skid_buffer/sv-vhdl/dw128  (tests + vectors) | PASS |
| sim xcelium/skid_buffer/sv-vhdl/reg0  (tests + vectors) | PASS |
| coverage skid_buffer/sv-sv/default  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage skid_buffer/sv-sv/dw128  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage skid_buffer/sv-sv/dw1_uw0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage skid_buffer/sv-sv/keep  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage skid_buffer/sv-sv/reg0  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage skid_buffer/sv-vhdl/default  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 92.87, 10 waived, 0 open | PASS |
| coverage skid_buffer/sv-vhdl/dw128  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 93.26, 10 waived, 0 open | PASS |
| coverage skid_buffer/sv-vhdl/dw1_uw0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 90.33, 12 waived, 0 open | PASS |
| coverage skid_buffer/sv-vhdl/keep  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 93.33, 6 waived, 0 open | PASS |
| coverage skid_buffer/sv-vhdl/reg0  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 43.67, 31 waived, 0 open | PASS |
| coverage skid_buffer/sv merged (5 runs)  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00) | PASS |
| coverage skid_buffer/vhdl merged (5 runs)  score 93.56 (target 90; line 100.00, cond 72.22, toggle 95.57, fsm 100.00, branch 100.00) | PASS |
| mutant skid_buffer/ready_decode  (formal killed (a_data, a_held_max, a_ready_exact); sim killed (FAIL [monitor] t=20000: in reset m_data_tvalid = 0, s_data_tready = 1)) | PASS |
| mutant skid_buffer/skid_not_first  (formal killed (a_data); sim killed (FAIL [tasks_stream] t=2260000: beat 201 got 0x8373, expected 0x26a14)) | PASS |
| mutant skid_buffer/tlast_wrong_entry  (formal killed (a_data, p_hold); sim killed (FAIL [tasks_stream] t=150000: beat 6 got 0x473dc, expected 0x573dc)) | PASS |
| lint: not run (required on the csun.edu) | FAIL |
| param-check: not run (required on the csun.edu) | FAIL |
| formal: not run (required on the csun.edu) | FAIL |
| dc: not run (required on the csun.edu) | FAIL |
| sta: not run (required on the csun.edu) | FAIL |
| uvm: not run (required on the csun.edu) | FAIL |
| uvm-mutant: not run (required on the csun.edu) | FAIL |
| results older than verification/stream/uvm/skid_buffer_uvm_pkg.sv (2026-12-05 21:13): re-run | FAIL |

### mst_if

Run: `verify_mst_if.py --sys --jobs 2  (2026-12-05 21:06)`

| Entry | Result |
|---|---|
| sys icarus  (iverilog not in PATH) | SKIPPED |
| sys verilator  (verilator not in PATH) | SKIPPED |
| sys xsim  (xvlog not in PATH) | SKIPPED |
| sys modelsim  (vsim not in PATH) | SKIPPED |
| sys vcs/apb/adapters-sv_bus_matrix-sv | PASS |
| sys vcs/apb/adapters-vhdl_bus_matrix-vhdl | PASS |
| sys vcs/apb/adapters-sv_bus_matrix-vhdl | PASS |
| sys vcs/apb/adapters-vhdl_bus_matrix-sv | PASS |
| sys vcs/ahb/adapters-sv_bus_matrix-sv | PASS |
| sys vcs/ahb/adapters-vhdl_bus_matrix-vhdl | PASS |
| sys vcs/ahb/adapters-sv_bus_matrix-vhdl | PASS |
| sys vcs/ahb/adapters-vhdl_bus_matrix-sv | PASS |
| sys vcs/axi4l/adapters-sv_bus_matrix-sv | PASS |
| sys vcs/axi4l/adapters-vhdl_bus_matrix-vhdl | PASS |
| sys vcs/axi4l/adapters-sv_bus_matrix-vhdl | PASS |
| sys vcs/axi4l/adapters-vhdl_bus_matrix-sv | PASS |
| sys vcs/wb/adapters-sv_bus_matrix-sv | PASS |
| sys vcs/wb/adapters-vhdl_bus_matrix-vhdl | PASS |
| sys vcs/wb/adapters-sv_bus_matrix-vhdl | PASS |
| sys vcs/wb/adapters-vhdl_bus_matrix-sv | PASS |
| sys xcelium/apb/adapters-sv_bus_matrix-sv | PASS |
| sys xcelium/apb/adapters-vhdl_bus_matrix-vhdl | PASS |
| sys xcelium/apb/adapters-sv_bus_matrix-vhdl | PASS |
| sys xcelium/apb/adapters-vhdl_bus_matrix-sv | PASS |
| sys xcelium/ahb/adapters-sv_bus_matrix-sv | PASS |
| sys xcelium/ahb/adapters-vhdl_bus_matrix-vhdl | PASS |
| sys xcelium/ahb/adapters-sv_bus_matrix-vhdl | PASS |
| sys xcelium/ahb/adapters-vhdl_bus_matrix-sv | PASS |
| sys xcelium/axi4l/adapters-sv_bus_matrix-sv | PASS |
| sys xcelium/axi4l/adapters-vhdl_bus_matrix-vhdl | PASS |
| sys xcelium/axi4l/adapters-sv_bus_matrix-vhdl | PASS |
| sys xcelium/axi4l/adapters-vhdl_bus_matrix-sv | PASS |
| sys xcelium/wb/adapters-sv_bus_matrix-sv | PASS |
| sys xcelium/wb/adapters-vhdl_bus_matrix-vhdl | PASS |
| sys xcelium/wb/adapters-sv_bus_matrix-vhdl | PASS |
| sys xcelium/wb/adapters-vhdl_bus_matrix-sv | PASS |
| sim: not run (required on the csun.edu) | FAIL |
| coverage: not run (required on the csun.edu) | FAIL |
| lint: not run (required on the csun.edu) | FAIL |
| param-check: not run (required on the csun.edu) | FAIL |
| formal: not run (required on the csun.edu) | FAIL |
| dc: not run (required on the csun.edu) | FAIL |
| sta: not run (required on the csun.edu) | FAIL |
| gls: not run (required on the csun.edu) | FAIL |
| uvm: not run (required on the csun.edu) | FAIL |
| uvm-mutant: not run (required on the csun.edu) | FAIL |
| results older than verification/tools/verify_mst_if.py (2026-12-08 21:09): re-run | FAIL |

### mem_if

Run: `verify_mem_if.py --sim all --formal --lint  (2026-12-05 12:32)`

| Entry | Result |
|---|---|
| lint verilator claude_apb_mem_if  (not in PATH) | SKIPPED |
| lint ghdl claude_apb_mem_if  (not in PATH) | SKIPPED |
| synth yosys claude_apb_mem_if  (not in PATH) | SKIPPED |
| lint verilator claude_ahb_mem_if  (not in PATH) | SKIPPED |
| lint ghdl claude_ahb_mem_if  (not in PATH) | SKIPPED |
| synth yosys claude_ahb_mem_if  (not in PATH) | SKIPPED |
| lint verilator claude_axi4l_mem_if  (not in PATH) | SKIPPED |
| lint ghdl claude_axi4l_mem_if  (not in PATH) | SKIPPED |
| synth yosys claude_axi4l_mem_if  (not in PATH) | SKIPPED |
| lint verilator claude_wb_mem_if  (not in PATH) | SKIPPED |
| lint ghdl claude_wb_mem_if  (not in PATH) | SKIPPED |
| synth yosys claude_wb_mem_if  (not in PATH) | SKIPPED |
| lint claude_apb_mem_if  (0 finding(s)) | PASS |
| lint claude_ahb_mem_if  (0 finding(s)) | PASS |
| lint claude_axi4l_mem_if  (0 finding(s)) | PASS |
| lint claude_wb_mem_if  (0 finding(s)) | PASS |
| sim icarus  (iverilog not in PATH) | SKIPPED |
| sim verilator  (verilator not in PATH) | SKIPPED |
| sim xsim  (xvlog not in PATH) | SKIPPED |
| sim modelsim  (vsim not in PATH) | SKIPPED |
| sim vcs/tb_claude_apb_mem_if_sv | PASS |
| sim vcs/tb_claude_apb_mem_if_vhdl | PASS |
| sim vcs/tb_claude_ahb_mem_if_sv | PASS |
| sim vcs/tb_claude_ahb_mem_if_vhdl | PASS |
| sim vcs/tb_claude_axi4l_mem_if_sv | PASS |
| sim vcs/tb_claude_axi4l_mem_if_vhdl | PASS |
| sim vcs/tb_claude_wb_mem_if_sv | PASS |
| sim vcs/tb_claude_wb_mem_if_vhdl | PASS |
| sim vcs/claude_mem_if_elab_sv | PASS |
| sim vcs/claude_mem_if_elab_vhdl | PASS |
| sim xcelium/tb_claude_apb_mem_if_sv | PASS |
| sim xcelium/tb_claude_apb_mem_if_vhdl | PASS |
| sim xcelium/tb_claude_ahb_mem_if_sv | PASS |
| sim xcelium/tb_claude_ahb_mem_if_vhdl | PASS |
| sim xcelium/tb_claude_axi4l_mem_if_sv | PASS |
| sim xcelium/tb_claude_axi4l_mem_if_vhdl | PASS |
| sim xcelium/tb_claude_wb_mem_if_sv | PASS |
| sim xcelium/tb_claude_wb_mem_if_vhdl | PASS |
| sim xcelium/claude_mem_if_elab_sv | PASS |
| sim xcelium/claude_mem_if_elab_vhdl | PASS |
| formal claude_apb_mem_if_sv  asserts 13/13 proven, covers 14/14 covered, 0 waived, 0 failing | PASS |
| formal claude_apb_mem_if_vhdl  asserts 13/13 proven, covers 14/14 covered, 0 waived, 0 failing | PASS |
| formal claude_ahb_mem_if_sv  asserts 14/14 proven, covers 19/19 covered, 0 waived, 0 failing | PASS |
| formal claude_ahb_mem_if_vhdl  asserts 14/14 proven, covers 19/19 covered, 0 waived, 0 failing | PASS |
| formal claude_axi4l_mem_if_sv  asserts 29/29 proven, covers 18/18 covered, 0 waived, 0 failing | PASS |
| formal claude_axi4l_mem_if_vhdl  asserts 29/29 proven, covers 18/18 covered, 0 waived, 0 failing | PASS |
| formal claude_wb_mem_if_sv  asserts 14/14 proven, covers 14/14 covered, 0 waived, 0 failing | PASS |
| formal claude_wb_mem_if_vhdl  asserts 14/14 proven, covers 14/14 covered, 0 waived, 0 failing | PASS |
| uvm: not run (required on the csun.edu) | FAIL |
| uvm-mutant: not run (required on the csun.edu) | FAIL |
| results older than verification/tools/uvm_common.py (2026-12-05 21:10): re-run | FAIL |

### ecc

Run: `verify_ecc.py --sim all --coverage --lint --formal --mutants --dc --sta --gls --uvm --jobs 1  (2026-12-06 05:44)`

| Entry | Result |
|---|---|
| lint verilator claude_ecc_enc/default  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_enc/default  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_enc/default  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_enc_default  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k1  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_enc/k1  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_enc/k1  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_enc_k1  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k2  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_enc/k2  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_enc/k2  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_enc_k2  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k4  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_enc/k4  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_enc/k4  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_enc_k4  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k8  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_enc/k8  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_enc/k8  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_enc_k8  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k11  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_enc/k11  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_enc/k11  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_enc_k11  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k26  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_enc/k26  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_enc/k26  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_enc_k26  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k57  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_enc/k57  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_enc/k57  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_enc_k57  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k64  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_enc/k64  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_enc/k64  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_enc_k64  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k120  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_enc/k120  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_enc/k120  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_enc_k120  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k128  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_enc/k128  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_enc/k128  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_enc_k128  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k247  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_enc/k247  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_enc/k247  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_enc_k247  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k1024  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_enc/k1024  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_enc/k1024  (heavy set) | SKIPPED |
| lint spyglass claude_ecc_enc_k1024  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k4096  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_enc/k4096  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_enc/k4096  (heavy set) | SKIPPED |
| lint spyglass claude_ecc_enc_k4096  (0 finding(s)) | PASS |
| lint claude_ecc_enc (vhdl)  (csun.edu: no GHDL, and SpyGlass has no VHDL-2008 mode) | SKIPPED |
| param-check claude_ecc_enc defaults accepted (control, vcs) | PASS |
| param-check claude_ecc_enc K=0 | PASS |
| param-check claude_ecc_enc K=4097 | PASS |
| lint verilator claude_ecc_dec/default  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_dec/default  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_dec/default  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_dec_default  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k1  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_dec/k1  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_dec/k1  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_dec_k1  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k2  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_dec/k2  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_dec/k2  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_dec_k2  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k4  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_dec/k4  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_dec/k4  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_dec_k4  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k8  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_dec/k8  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_dec/k8  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_dec_k8  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k11  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_dec/k11  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_dec/k11  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_dec_k11  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k26  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_dec/k26  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_dec/k26  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_dec_k26  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k57  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_dec/k57  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_dec/k57  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_dec_k57  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k64  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_dec/k64  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_dec/k64  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_dec_k64  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k120  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_dec/k120  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_dec/k120  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_dec_k120  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k128  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_dec/k128  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_dec/k128  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_dec_k128  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k247  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_dec/k247  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_dec/k247  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_dec_k247  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k1024  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_dec/k1024  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_dec/k1024  (heavy set) | SKIPPED |
| lint spyglass claude_ecc_dec_k1024  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k4096  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_dec/k4096  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_dec/k4096  (heavy set) | SKIPPED |
| lint spyglass claude_ecc_dec_k4096  (0 finding(s)) | PASS |
| lint claude_ecc_dec (vhdl)  (csun.edu: no GHDL, and SpyGlass has no VHDL-2008 mode) | SKIPPED |
| param-check claude_ecc_dec defaults accepted (control, vcs) | PASS |
| param-check claude_ecc_dec K=0 | PASS |
| param-check claude_ecc_dec K=4097 | PASS |
| lint verilator claude_ecc_pipe/default  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_pipe/default  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_pipe/default  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_pipe_default  (0 finding(s)) | PASS |
| lint verilator claude_ecc_pipe/k1  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_pipe/k1  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_pipe/k1  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_pipe_k1  (0 finding(s)) | PASS |
| lint verilator claude_ecc_pipe/k8  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_pipe/k8  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_pipe/k8  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_pipe_k8  (0 finding(s)) | PASS |
| lint verilator claude_ecc_pipe/k64  (not in PATH) | SKIPPED |
| lint ghdl claude_ecc_pipe/k64  (not in PATH) | SKIPPED |
| synth yosys claude_ecc_pipe/k64  (not in PATH) | SKIPPED |
| lint spyglass claude_ecc_pipe_k64  (0 finding(s)) | PASS |
| lint claude_ecc_pipe (vhdl)  (csun.edu: no GHDL, and SpyGlass has no VHDL-2008 mode) | SKIPPED |
| param-check claude_ecc_pipe defaults accepted (control, vcs) | PASS |
| dc saed90 claude_ecc_pipe_k32  cells 584, FFs 144, area 7931.289621, WNS +0.000 ns, dft_drc 0 violations, 144/144 scan-ready | PASS |
| dc saed90 claude_ecc_pipe_k64  cells 1146, FFs 274, area 15473.664049, WNS +0.000 ns, dft_drc 0 violations, 274/274 scan-ready | PASS |
| dc saed90 claude_ecc_pipe_k32_vhdl  cells 582, FFs 144, area 7945.113624, WNS +0.000 ns, dft_drc 0 violations, 144/144 scan-ready | PASS |
| dc saed90 claude_ecc_pipe_k64_vhdl  cells 1165, FFs 274, area 15669.043248, WNS +0.000 ns, dft_drc 0 violations, 274/274 scan-ready | PASS |
| dc saed32 claude_ecc_pipe_k32  cells 522, FFs 144, area 2028.323314, WNS +6.820 ns, dft_drc 0 violations, 144/144 scan-ready | PASS |
| dc saed32 claude_ecc_pipe_k64  cells 1003, FFs 274, area 3903.651925, WNS +6.820 ns, dft_drc 0 violations, 274/274 scan-ready | PASS |
| dc saed32 claude_ecc_pipe_k32_vhdl  cells 520, FFs 144, area 2043.826094, WNS +6.820 ns, dft_drc 0 violations, 144/144 scan-ready | PASS |
| dc saed32 claude_ecc_pipe_k64_vhdl  cells 1001, FFs 274, area 3898.060757, WNS +6.820 ns, dft_drc 0 violations, 274/274 scan-ready | PASS |
| dc saed14 claude_ecc_pipe_k32  cells 409, FFs 144, area 252.591602, WNS +6.870 ns, dft_drc 0 violations, 144/144 scan-ready | PASS |
| dc saed14 claude_ecc_pipe_k64  cells 771, FFs 274, area 483.693603, WNS +5.960 ns, dft_drc 0 violations, 274/274 scan-ready | PASS |
| dc saed14 claude_ecc_pipe_k32_vhdl  cells 409, FFs 144, area 253.168802, WNS +6.870 ns, dft_drc 0 violations, 144/144 scan-ready | PASS |
| dc saed14 claude_ecc_pipe_k64_vhdl  cells 772, FFs 274, area 484.004403, WNS +6.170 ns, dft_drc 0 violations, 274/274 scan-ready | PASS |
| dc sky130 claude_ecc_pipe_k32  cells 571, FFs 144, area 5906.915093, WNS +1.880 ns, dft_drc 0 violations, 144/144 scan-ready | PASS |
| dc sky130 claude_ecc_pipe_k64  cells 1143, FFs 274, area 11364.649397, WNS +0.370 ns, dft_drc 0 violations, 274/274 scan-ready | PASS |
| dc sky130 claude_ecc_pipe_k32_vhdl  cells 568, FFs 144, area 5908.166293, WNS +2.110 ns, dft_drc 0 violations, 144/144 scan-ready | PASS |
| dc sky130 claude_ecc_pipe_k64_vhdl  cells 1110, FFs 274, area 11390.924595, WNS +0.030 ns, dft_drc 0 violations, 274/274 scan-ready | PASS |
| sta saed90 claude_ecc_pipe_k32  setup +0.000 ns, hold +1.570 ns, violators 0 | PASS |
| sta saed90 claude_ecc_pipe_k64  setup +0.000 ns, hold +1.370 ns, violators 0 | PASS |
| sta saed90 claude_ecc_pipe_k32_vhdl  setup +0.000 ns, hold +1.580 ns, violators 0 | PASS |
| sta saed90 claude_ecc_pipe_k64_vhdl  setup +0.000 ns, hold +1.400 ns, violators 0 | PASS |
| sta saed32 claude_ecc_pipe_k32  setup +6.820 ns, hold +0.220 ns, violators 0 | PASS |
| sta saed32 claude_ecc_pipe_k64  setup +6.820 ns, hold +0.220 ns, violators 0 | PASS |
| sta saed32 claude_ecc_pipe_k32_vhdl  setup +6.820 ns, hold +0.220 ns, violators 0 | PASS |
| sta saed32 claude_ecc_pipe_k64_vhdl  setup +6.820 ns, hold +0.220 ns, violators 0 | PASS |
| sta saed14 claude_ecc_pipe_k32  setup +6.870 ns, hold +0.200 ns, violators 0 | PASS |
| sta saed14 claude_ecc_pipe_k64  setup +5.960 ns, hold +0.200 ns, violators 0 | PASS |
| sta saed14 claude_ecc_pipe_k32_vhdl  setup +6.870 ns, hold +0.200 ns, violators 0 | PASS |
| sta saed14 claude_ecc_pipe_k64_vhdl  setup +6.170 ns, hold +0.200 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_ecc_pipe_k32  setup +1.880 ns, hold +1.030 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_ecc_pipe_k64  setup +0.370 ns, hold +1.010 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_ecc_pipe_k32_vhdl  setup +2.110 ns, hold +1.030 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_ecc_pipe_k64_vhdl  setup +0.030 ns, hold +1.010 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_ecc_pipe_k32  setup +5.800 ns, hold +0.520 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_ecc_pipe_k64  setup +4.950 ns, hold +0.510 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_ecc_pipe_k32_vhdl  setup +5.950 ns, hold +0.520 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_ecc_pipe_k64_vhdl  setup +4.750 ns, hold +0.510 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_ecc_pipe_k32  setup +6.430 ns, hold +0.340 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_ecc_pipe_k64  setup +6.470 ns, hold +0.330 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_ecc_pipe_k32_vhdl  setup +6.430 ns, hold +0.340 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_ecc_pipe_k64_vhdl  setup +6.470 ns, hold +0.330 ns, violators 0 | PASS |
| gls saed90 claude_ecc_pipe_k32 | PASS |
| gls saed90 claude_ecc_pipe_k64 | PASS |
| gls saed90 claude_ecc_pipe_k32_vhdl | PASS |
| gls saed90 claude_ecc_pipe_k64_vhdl | PASS |
| gls saed32 claude_ecc_pipe_k32 | PASS |
| gls saed32 claude_ecc_pipe_k64 | PASS |
| gls saed32 claude_ecc_pipe_k32_vhdl | PASS |
| gls saed32 claude_ecc_pipe_k64_vhdl | PASS |
| gls saed14 claude_ecc_pipe_k32 | PASS |
| gls saed14 claude_ecc_pipe_k64 | PASS |
| gls saed14 claude_ecc_pipe_k32_vhdl | PASS |
| gls saed14 claude_ecc_pipe_k64_vhdl | PASS |
| gls sky130 claude_ecc_pipe_k32 | PASS |
| gls sky130 claude_ecc_pipe_k64 | PASS |
| gls sky130 claude_ecc_pipe_k32_vhdl | PASS |
| gls sky130 claude_ecc_pipe_k64_vhdl | PASS |
| sim icarus  (iverilog not in PATH) | SKIPPED |
| sim verilator  (verilator not in PATH) | SKIPPED |
| sim ghdl  (ghdl not in PATH) | SKIPPED |
| sim xsim  (xvlog not in PATH) | SKIPPED |
| sim modelsim  (vsim not in PATH) | SKIPPED |
| sim vcs/ecc/sv-sv/default | PASS |
| sim vcs/ecc/sv-sv/k1 | PASS |
| sim vcs/ecc/sv-sv/k2 | PASS |
| sim vcs/ecc/sv-sv/k4 | PASS |
| sim vcs/ecc/sv-sv/k8 | PASS |
| sim vcs/ecc/sv-sv/k11 | PASS |
| sim vcs/ecc/sv-sv/k26 | PASS |
| sim vcs/ecc/sv-sv/k57 | PASS |
| sim vcs/ecc/sv-sv/k64 | PASS |
| sim vcs/ecc/sv-sv/k120 | PASS |
| sim vcs/ecc/sv-sv/k128 | PASS |
| sim vcs/ecc/sv-sv/k247 | PASS |
| sim vcs/ecc/sv-sv/k1024 | PASS |
| sim vcs/ecc/sv-sv/k4096 | PASS |
| sim vcs/ecc/sv-vhdl/default | PASS |
| sim vcs/ecc/sv-vhdl/k1 | PASS |
| sim vcs/ecc/sv-vhdl/k2 | PASS |
| sim vcs/ecc/sv-vhdl/k4 | PASS |
| sim vcs/ecc/sv-vhdl/k8 | PASS |
| sim vcs/ecc/sv-vhdl/k11 | PASS |
| sim vcs/ecc/sv-vhdl/k26 | PASS |
| sim vcs/ecc/sv-vhdl/k57 | PASS |
| sim vcs/ecc/sv-vhdl/k64 | PASS |
| sim vcs/ecc/sv-vhdl/k120 | PASS |
| sim vcs/ecc/sv-vhdl/k128 | PASS |
| sim vcs/ecc/sv-vhdl/k247 | PASS |
| sim vcs/ecc/sv-vhdl/k1024 | PASS |
| sim vcs/ecc/sv-vhdl/k4096 | PASS |
| sim vcs/ecc_pipe/sv-sv/default | PASS |
| sim vcs/ecc_pipe/sv-sv/k1 | PASS |
| sim vcs/ecc_pipe/sv-sv/k8 | PASS |
| sim vcs/ecc_pipe/sv-sv/k64 | PASS |
| sim vcs/ecc_pipe/sv-vhdl/default | PASS |
| sim vcs/ecc_pipe/sv-vhdl/k1 | PASS |
| sim vcs/ecc_pipe/sv-vhdl/k8 | PASS |
| sim vcs/ecc_pipe/sv-vhdl/k64 | PASS |
| sim vcs_vhdl/ecc/vhdl-vhdl/default | PASS |
| sim vcs_vhdl/ecc/vhdl-vhdl/k1 | PASS |
| sim vcs_vhdl/ecc/vhdl-vhdl/k2 | PASS |
| sim vcs_vhdl/ecc/vhdl-vhdl/k4 | PASS |
| sim vcs_vhdl/ecc/vhdl-vhdl/k8 | PASS |
| sim vcs_vhdl/ecc/vhdl-vhdl/k11 | PASS |
| sim vcs_vhdl/ecc/vhdl-vhdl/k26 | PASS |
| sim vcs_vhdl/ecc/vhdl-vhdl/k57 | PASS |
| sim vcs_vhdl/ecc/vhdl-vhdl/k64 | PASS |
| sim vcs_vhdl/ecc/vhdl-vhdl/k120 | PASS |
| sim vcs_vhdl/ecc/vhdl-vhdl/k128 | PASS |
| sim vcs_vhdl/ecc/vhdl-vhdl/k247 | PASS |
| sim vcs_vhdl/ecc/vhdl-vhdl/k1024 | PASS |
| sim vcs_vhdl/ecc/vhdl-vhdl/k4096 | PASS |
| sim xcelium/ecc/sv-sv/default | PASS |
| sim xcelium/ecc/sv-sv/k1 | PASS |
| sim xcelium/ecc/sv-sv/k2 | PASS |
| sim xcelium/ecc/sv-sv/k4 | PASS |
| sim xcelium/ecc/sv-sv/k8 | PASS |
| sim xcelium/ecc/sv-sv/k11 | PASS |
| sim xcelium/ecc/sv-sv/k26 | PASS |
| sim xcelium/ecc/sv-sv/k57 | PASS |
| sim xcelium/ecc/sv-sv/k64 | PASS |
| sim xcelium/ecc/sv-sv/k120 | PASS |
| sim xcelium/ecc/sv-sv/k128 | PASS |
| sim xcelium/ecc/sv-sv/k247 | PASS |
| sim xcelium/ecc/sv-sv/k1024 | PASS |
| sim xcelium/ecc/sv-sv/k4096 | PASS |
| sim xcelium/ecc/sv-vhdl/default | PASS |
| sim xcelium/ecc/sv-vhdl/k1 | PASS |
| sim xcelium/ecc/sv-vhdl/k2 | PASS |
| sim xcelium/ecc/sv-vhdl/k4 | PASS |
| sim xcelium/ecc/sv-vhdl/k8 | PASS |
| sim xcelium/ecc/sv-vhdl/k11 | PASS |
| sim xcelium/ecc/sv-vhdl/k26 | PASS |
| sim xcelium/ecc/sv-vhdl/k57 | PASS |
| sim xcelium/ecc/sv-vhdl/k64 | PASS |
| sim xcelium/ecc/sv-vhdl/k120 | PASS |
| sim xcelium/ecc/sv-vhdl/k128 | PASS |
| sim xcelium/ecc/sv-vhdl/k247 | PASS |
| sim xcelium/ecc/sv-vhdl/k1024 | PASS |
| sim xcelium/ecc/sv-vhdl/k4096 | PASS |
| sim xcelium/ecc_pipe/sv-sv/default | PASS |
| sim xcelium/ecc_pipe/sv-sv/k1 | PASS |
| sim xcelium/ecc_pipe/sv-sv/k8 | PASS |
| sim xcelium/ecc_pipe/sv-sv/k64 | PASS |
| sim xcelium/ecc_pipe/sv-vhdl/default | PASS |
| sim xcelium/ecc_pipe/sv-vhdl/k1 | PASS |
| sim xcelium/ecc_pipe/sv-vhdl/k8 | PASS |
| sim xcelium/ecc_pipe/sv-vhdl/k64 | PASS |
| coverage ecc/sv-sv/default/claude_ecc_enc  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage ecc/sv-sv/default/claude_ecc_dec  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage ecc/sv-sv/k1/claude_ecc_enc  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 75.00, 2 waived, 0 open | PASS |
| coverage ecc/sv-sv/k1/claude_ecc_dec  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage ecc/sv-sv/k1024/claude_ecc_enc  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage ecc/sv-sv/k1024/claude_ecc_dec  score 96.77 (target 90; cond 93.55, toggle 100.00); urg 96.77, 0 waived, 598 open | PASS |
| coverage ecc/sv-sv/k11/claude_ecc_enc  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage ecc/sv-sv/k11/claude_ecc_dec  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage ecc/sv-sv/k120/claude_ecc_enc  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage ecc/sv-sv/k120/claude_ecc_dec  score 99.87 (target 90; cond 99.73, toggle 100.00); urg 99.87, 0 waived, 3 open | PASS |
| coverage ecc/sv-sv/k128/claude_ecc_enc  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage ecc/sv-sv/k128/claude_ecc_dec  score 99.79 (target 90; cond 99.58, toggle 100.00); urg 99.79, 0 waived, 5 open | PASS |
| coverage ecc/sv-sv/k2/claude_ecc_enc  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 75.00, 2 waived, 0 open | PASS |
| coverage ecc/sv-sv/k2/claude_ecc_dec  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage ecc/sv-sv/k247/claude_ecc_enc  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage ecc/sv-sv/k247/claude_ecc_dec  score 99.65 (target 90; cond 99.29, toggle 100.00); urg 99.65, 0 waived, 16 open | PASS |
| coverage ecc/sv-sv/k26/claude_ecc_enc  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage ecc/sv-sv/k26/claude_ecc_dec  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage ecc/sv-sv/k4/claude_ecc_enc  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage ecc/sv-sv/k4/claude_ecc_dec  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage ecc/sv-sv/k4096/claude_ecc_enc  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage ecc/sv-sv/k4096/claude_ecc_dec  score 94.69 (target 90; cond 89.38, toggle 100.00); urg 94.69, 0 waived, 3920 open | PASS |
| coverage ecc/sv-sv/k57/claude_ecc_enc  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage ecc/sv-sv/k57/claude_ecc_dec  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage ecc/sv-sv/k64/claude_ecc_enc  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage ecc/sv-sv/k64/claude_ecc_dec  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage ecc/sv-sv/k8/claude_ecc_enc  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage ecc/sv-sv/k8/claude_ecc_dec  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/default/claude_ecc_enc  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 83.33, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/default/claude_ecc_dec  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 93.75, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k1/claude_ecc_enc  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 67.71, 5 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k1/claude_ecc_dec  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 85.00, 4 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k1024/claude_ecc_enc  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 83.33, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k1024/claude_ecc_dec  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 93.75, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k11/claude_ecc_enc  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 83.33, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k11/claude_ecc_dec  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 93.75, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k120/claude_ecc_enc  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 83.33, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k120/claude_ecc_dec  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 93.75, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k128/claude_ecc_enc  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 83.33, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k128/claude_ecc_dec  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 93.75, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k2/claude_ecc_enc  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 83.33, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k2/claude_ecc_dec  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 93.75, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k247/claude_ecc_enc  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 83.33, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k247/claude_ecc_dec  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 93.75, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k26/claude_ecc_enc  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 83.33, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k26/claude_ecc_dec  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 93.75, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k4/claude_ecc_enc  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 83.33, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k4/claude_ecc_dec  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 93.75, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k4096/claude_ecc_enc  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 83.33, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k4096/claude_ecc_dec  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 93.75, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k57/claude_ecc_enc  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 83.33, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k57/claude_ecc_dec  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 93.75, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k64/claude_ecc_enc  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 83.33, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k64/claude_ecc_dec  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 93.75, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k8/claude_ecc_enc  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 83.33, 2 waived, 0 open | PASS |
| coverage ecc/sv-vhdl/k8/claude_ecc_dec  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 93.75, 2 waived, 0 open | PASS |
| coverage ecc_pipe/sv-sv/default  score 99.94 (target 90; line 100.00, toggle 99.83, branch 100.00); urg 99.94, 0 waived, 1 open | PASS |
| coverage ecc_pipe/sv-sv/k1  score 99.36 (target 90; line 100.00, toggle 98.08, branch 100.00); urg 99.36, 0 waived, 1 open | PASS |
| coverage ecc_pipe/sv-sv/k64  score 99.97 (target 90; line 100.00, toggle 99.91, branch 100.00); urg 99.97, 0 waived, 1 open | PASS |
| coverage ecc_pipe/sv-sv/k8  score 99.81 (target 90; line 100.00, toggle 99.44, branch 100.00); urg 99.81, 0 waived, 1 open | PASS |
| coverage ecc_pipe/sv-vhdl/default  score 99.95 (target 90; line 100.00, toggle 99.85, branch 100.00); urg 99.95, 0 waived, 1 open | PASS |
| coverage ecc_pipe/sv-vhdl/k1  score 99.44 (target 90; line 100.00, toggle 98.33, branch 100.00); urg 99.44, 0 waived, 1 open | PASS |
| coverage ecc_pipe/sv-vhdl/k64  score 99.97 (target 90; line 100.00, toggle 99.92, branch 100.00); urg 99.97, 0 waived, 1 open | PASS |
| coverage ecc_pipe/sv-vhdl/k8  score 99.84 (target 90; line 100.00, toggle 99.51, branch 100.00); urg 99.84, 0 waived, 1 open | PASS |
| coverage ecc/sv/claude_ecc_enc merged (14 runs)  score 100.00 (target 90; cond 100.00, toggle 100.00) | PASS |
| coverage ecc/sv/claude_ecc_dec merged (14 runs)  score 99.34 (target 90; cond 98.68, toggle 100.00) | PASS |
| coverage ecc/vhdl/claude_ecc_enc merged (14 runs)  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); 2 waived (in every run) | PASS |
| coverage ecc/vhdl/claude_ecc_dec merged (14 runs)  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); 2 waived (in every run) | PASS |
| coverage ecc_pipe/sv/claude_ecc_pipe merged (4 runs)  score 99.77 (target 90; line 100.00, toggle 99.31, branch 100.00) | PASS |
| coverage ecc_pipe/vhdl/claude_ecc_pipe merged (4 runs)  score 99.80 (target 90; line 100.00, toggle 99.40, branch 100.00) | PASS |
| uvm xsim  (xvlog not in PATH) | SKIPPED |
| uvm-mutant xsim  (xvlog not in PATH) | SKIPPED |
| uvm vcs/ecc/k1/sv/ecc_random_test | PASS |
| uvm vcs/ecc/k1/sv/ecc_single_test | PASS |
| uvm vcs/ecc/k1/sv/ecc_double_test | PASS |
| uvm vcs/ecc/k1/sv/ecc_corner_test | PASS |
| uvm vcs/ecc/k1/vhdl/ecc_random_test | PASS |
| uvm vcs/ecc/k1/vhdl/ecc_single_test | PASS |
| uvm vcs/ecc/k1/vhdl/ecc_double_test | PASS |
| uvm vcs/ecc/k1/vhdl/ecc_corner_test | PASS |
| uvm vcs/ecc/k8/sv/ecc_random_test | PASS |
| uvm vcs/ecc/k8/sv/ecc_single_test | PASS |
| uvm vcs/ecc/k8/sv/ecc_double_test | PASS |
| uvm vcs/ecc/k8/sv/ecc_corner_test | PASS |
| uvm vcs/ecc/k8/vhdl/ecc_random_test | PASS |
| uvm vcs/ecc/k8/vhdl/ecc_single_test | PASS |
| uvm vcs/ecc/k8/vhdl/ecc_double_test | PASS |
| uvm vcs/ecc/k8/vhdl/ecc_corner_test | PASS |
| uvm vcs/ecc/default/sv/ecc_random_test | PASS |
| uvm vcs/ecc/default/sv/ecc_single_test | PASS |
| uvm vcs/ecc/default/sv/ecc_double_test | PASS |
| uvm vcs/ecc/default/sv/ecc_corner_test | PASS |
| uvm vcs/ecc/default/vhdl/ecc_random_test | PASS |
| uvm vcs/ecc/default/vhdl/ecc_single_test | PASS |
| uvm vcs/ecc/default/vhdl/ecc_double_test | PASS |
| uvm vcs/ecc/default/vhdl/ecc_corner_test | PASS |
| uvm vcs/ecc/k64/sv/ecc_random_test | PASS |
| uvm vcs/ecc/k64/sv/ecc_single_test | PASS |
| uvm vcs/ecc/k64/sv/ecc_double_test | PASS |
| uvm vcs/ecc/k64/sv/ecc_corner_test | PASS |
| uvm vcs/ecc/k64/vhdl/ecc_random_test | PASS |
| uvm vcs/ecc/k64/vhdl/ecc_single_test | PASS |
| uvm vcs/ecc/k64/vhdl/ecc_double_test | PASS |
| uvm vcs/ecc/k64/vhdl/ecc_corner_test | PASS |
| uvm vcs/ecc/k128/sv/ecc_random_test | PASS |
| uvm vcs/ecc/k128/sv/ecc_single_test | PASS |
| uvm vcs/ecc/k128/sv/ecc_double_test | PASS |
| uvm vcs/ecc/k128/sv/ecc_corner_test | PASS |
| uvm vcs/ecc/k128/vhdl/ecc_random_test | PASS |
| uvm vcs/ecc/k128/vhdl/ecc_single_test | PASS |
| uvm vcs/ecc/k128/vhdl/ecc_double_test | PASS |
| uvm vcs/ecc/k128/vhdl/ecc_corner_test | PASS |
| uvm-mutant vcs/ecc/cover_mask_bit  (killed by ecc_random_test, ecc_single_test, ecc_double_test, ecc_corner_test) | PASS |
| uvm-mutant vcs/ecc/parity_omitted  (killed by ecc_random_test, ecc_double_test, ecc_corner_test) | PASS |
| uvm-mutant vcs/ecc/correct_on_double  (killed by ecc_random_test, ecc_double_test) | PASS |
| formal claude_ecc_pipe_k8_sv  asserts 5/5 proven, covers 4/4 covered, 0 waived, 0 failing | PASS |
| formal claude_ecc_pipe_k8_vhdl  asserts 5/5 proven, covers 4/4 covered, 0 waived, 0 failing | PASS |
| formal claude_ecc_pipe_default_sv  asserts 5/5 proven, covers 4/4 covered, 0 waived, 0 failing | PASS |
| formal claude_ecc_pipe_default_vhdl  asserts 5/5 proven, covers 4/4 covered, 0 waived, 0 failing | PASS |
| formal claude_ecc_pipe_k64_sv  asserts 5/5 proven, covers 4/4 covered, 0 waived, 0 failing | PASS |
| formal claude_ecc_pipe_k64_vhdl  asserts 5/5 proven, covers 4/4 covered, 0 waived, 0 failing | PASS |
| mutant ecc/cover_mask_bit  (sim vcs killed (FAIL [tb] clean decode (data ffffffff err 0000000000))) | PASS |
| mutant ecc/parity_omitted  (sim vcs killed (FAIL [tb] clean decode (data aaaaaaaa err 0000000000))) | PASS |
| mutant ecc/correct_on_double  (sim vcs killed (FAIL [tb] double not flagged / data changed (data 9ae0e5bb err 0000000003))) | PASS |
| mutant ecc_pipe/cover_mask_bit  (formal killed (a_clean, a_code, a_double); sim vcs killed (FAIL [tb] codeword 3e9a45e71d exp 7f9a45e71d (data 9a45e71d) at 70000)) | PASS |
| mutant ecc_pipe/parity_omitted  (formal killed (a_clean, a_code, a_double); sim vcs killed (FAIL [tb] codeword 3f9a45e71d exp 7f9a45e71d (data 9a45e71d) at 70000)) | PASS |
| mutant ecc_pipe/correct_on_double  (formal killed (a_double, a_sram); sim vcs killed (FAIL [tb] decode at 460000)) | PASS |
| results older than synthesis/comp/designcompiler/synth.tcl (2026-12-08 21:18): re-run | FAIL |

### fifo_sync

Run: `verify_fifo.py --sim all --coverage --lint --formal --mutants --dc --sta --gls --uvm --jobs 2  (2026-12-06 09:40)`

| Entry | Result |
|---|---|
| lint verilator claude_fifo_sync/default  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/default  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/default  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_default  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/d1  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/d1  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/d1  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_d1  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/d2  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/d2  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/d2  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_d2  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/d3  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/d3  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/d3  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_d3  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/d17  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/d17  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/d17  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_d17  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/d1000_ram  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/d1000_ram  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/d1000_ram  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_d1000_ram  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/w1  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/w1  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/w1  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_w1  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/w8  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/w8  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/w8  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_w8  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/w32  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/w32  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/w32  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_w32  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/w129_d17  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/w129_d17  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/w129_d17  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_w129_d17  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/w1024_d4  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/w1024_d4  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/w1024_d4  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_w1024_d4  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/fwft  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/fwft  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/fwft  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_fwft  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/fwft_d1  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/fwft_d1  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/fwft_d1  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_fwft_d1  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/ram  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/ram  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/ram  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_ram  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/fwft_ram  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/fwft_ram  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/fwft_ram  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_fwft_ram  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/fwft_ram_d3  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/fwft_ram_d3  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/fwft_ram_d3  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_fwft_ram_d3  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/sram  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/sram  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/sram  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_sram  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/fwft_sram  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/fwft_sram  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/fwft_sram  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_fwft_sram  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/ecc  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/ecc  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/ecc  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_ecc  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/ecc_fwft  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/ecc_fwft  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/ecc_fwft  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_ecc_fwft  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/ecc_ram  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/ecc_ram  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/ecc_ram  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_ecc_ram  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/ecc_fwft_ram  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/ecc_fwft_ram  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/ecc_fwft_ram  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_ecc_fwft_ram  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/ecc_sram  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/ecc_sram  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/ecc_sram  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_ecc_sram  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/ecc_fwft_sram  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/ecc_fwft_sram  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/ecc_fwft_sram  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_ecc_fwft_sram  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/ecc_w1  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/ecc_w1  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/ecc_w1  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_ecc_w1  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/ecc_fwft_d1  (not in PATH) | SKIPPED |
| lint ghdl claude_fifo_sync/ecc_fwft_d1  (not in PATH) | SKIPPED |
| synth yosys claude_fifo_sync/ecc_fwft_d1  (not in PATH) | SKIPPED |
| lint spyglass claude_fifo_sync_ecc_fwft_d1  (0 finding(s)) | PASS |
| lint claude_fifo_sync (vhdl)  (csun.edu: no GHDL, and SpyGlass has no VHDL-2008 mode) | SKIPPED |
| param-check claude_fifo_sync defaults accepted (control, vcs) | PASS |
| param-check claude_fifo_sync W=0 | PASS |
| param-check claude_fifo_sync W=65537 | PASS |
| param-check claude_fifo_sync DEPTH=0 | PASS |
| param-check claude_fifo_sync DEPTH=65536 | PASS |
| param-check claude_fifo_sync FWFT=2 | PASS |
| param-check claude_fifo_sync MEM_STYLE=3 | PASS |
| param-check claude_fifo_sync TECH=7 | PASS |
| param-check claude_fifo_sync ECC_EN=2 | PASS |
| param-check claude_fifo_sync MEM_STYLE=2,W=129 | PASS |
| param-check claude_fifo_sync ECC_EN=1,W=4097 | PASS |
| dc saed90 claude_fifo_sync_w32d16  cells 2167, FFs 563, area 27934.617612, WNS +0.010 ns, dft_drc 0 violations, 563/563 scan-ready | PASS |
| dc saed90 claude_fifo_sync_w32d17  cells 2233, FFs 597, area 29416.550387, WNS +0.030 ns, dft_drc 0 violations, 597/597 scan-ready | PASS |
| dc saed90 claude_fifo_sync_w32d16_vhdl  cells 2140, FFs 563, area 27771.494400, WNS +0.020 ns, dft_drc 0 violations, 563/563 scan-ready | PASS |
| dc saed90 claude_fifo_sync_w32d17_vhdl  cells 2245, FFs 597, area 29484.748789, WNS +0.030 ns, dft_drc 0 violations, 597/597 scan-ready | PASS |
| dc saed32 claude_fifo_sync_w32d16  cells 2388, FFs 563, area 6937.368851, WNS +5.750 ns, dft_drc 0 violations, 563/563 scan-ready | PASS |
| dc saed32 claude_fifo_sync_w32d17  cells 2519, FFs 597, area 7306.894229, WNS +5.740 ns, dft_drc 0 violations, 597/597 scan-ready | PASS |
| dc saed32 claude_fifo_sync_w32d16_ecc  cells 3282, FFs 719, area 9568.013422, WNS +5.760 ns, dft_drc 0 violations, 719/719 scan-ready | PASS |
| dc saed32 claude_fifo_sync_w32d17_ecc  cells 3432, FFs 760, area 10003.870384, WNS +5.730 ns, dft_drc 0 violations, 760/760 scan-ready | PASS |
| dc saed32 claude_fifo_sync_sram_w32d256_ecc  cells 693, FFs 69, area 264874.263050, WNS +5.530 ns, dft_drc 0 violations outside 10 SRAM macros (TEST-451), 69/69 scan-ready | PASS |
| dc saed32 claude_fifo_sync_w32d16_vhdl  cells 2397, FFs 563, area 6935.589842, WNS +5.760 ns, dft_drc 0 violations, 563/563 scan-ready | PASS |
| dc saed32 claude_fifo_sync_w32d17_vhdl  cells 2518, FFs 597, area 7312.739542, WNS +5.700 ns, dft_drc 0 violations, 597/597 scan-ready | PASS |
| dc saed32 claude_fifo_sync_w32d16_ecc_vhdl  cells 3282, FFs 719, area 9564.455405, WNS +5.740 ns, dft_drc 0 violations, 719/719 scan-ready | PASS |
| dc saed32 claude_fifo_sync_w32d17_ecc_vhdl  cells 3433, FFs 760, area 10025.218479, WNS +5.760 ns, dft_drc 0 violations, 760/760 scan-ready | PASS |
| dc saed32 claude_fifo_sync_sram_w32d256_ecc_vhdl  cells 689, FFs 69, area 264866.384586, WNS +5.040 ns, dft_drc 0 violations outside 10 SRAM macros (TEST-451), 69/69 scan-ready | PASS |
| dc saed14 claude_fifo_sync_w32d16  cells 1820, FFs 563, area 904.783186, WNS +2.200 ns, dft_drc 0 violations, 563/563 scan-ready | PASS |
| dc saed14 claude_fifo_sync_w32d17  cells 1976, FFs 597, area 958.462785, WNS +1.570 ns, dft_drc 0 violations, 597/597 scan-ready | PASS |
| dc saed14 claude_fifo_sync_w32d16_ecc  cells 2485, FFs 719, area 1228.503585, WNS +0.970 ns, dft_drc 0 violations, 719/719 scan-ready | PASS |
| dc saed14 claude_fifo_sync_w32d17_ecc  cells 2670, FFs 760, area 1302.873580, WNS +1.120 ns, dft_drc 0 violations, 760/760 scan-ready | PASS |
| dc saed14 claude_fifo_sync_sram_w32d256_ecc  cells 528, FFs 68, area 104274.688276, WNS +2.030 ns, dft_drc 0 violations outside 5 SRAM macros (TEST-451), 68/68 scan-ready | PASS |
| dc saed14 claude_fifo_sync_w32d16_vhdl  cells 1822, FFs 563, area 903.051588, WNS +0.220 ns, dft_drc 0 violations, 563/563 scan-ready | PASS |
| dc saed14 claude_fifo_sync_w32d17_vhdl  cells 1980, FFs 597, area 958.595985, WNS +0.330 ns, dft_drc 0 violations, 597/597 scan-ready | PASS |
| dc saed14 claude_fifo_sync_w32d16_ecc_vhdl  cells 2474, FFs 719, area 1237.516782, WNS +1.470 ns, dft_drc 0 violations, 719/719 scan-ready | PASS |
| dc saed14 claude_fifo_sync_w32d17_ecc_vhdl  cells 2576, FFs 760, area 1316.015982, WNS +2.210 ns, dft_drc 0 violations, 760/760 scan-ready | PASS |
| dc saed14 claude_fifo_sync_sram_w32d256_ecc_vhdl  cells 523, FFs 68, area 104276.597477, WNS +4.090 ns, dft_drc 0 violations outside 5 SRAM macros (TEST-451), 68/68 scan-ready | PASS |
| dc sky130 claude_fifo_sync_w32d16  cells 1732, FFs 563, area 19607.554722, WNS +1.350 ns, dft_drc 0 violations, 563/563 scan-ready | PASS |
| dc sky130 claude_fifo_sync_w32d17  cells 1890, FFs 597, area 20952.594698, WNS +2.400 ns, dft_drc 0 violations, 597/597 scan-ready | PASS |
| dc sky130 claude_fifo_sync_w32d16_ecc  cells 2391, FFs 719, area 26487.903377, WNS +1.710 ns, dft_drc 0 violations, 719/719 scan-ready | PASS |
| dc sky130 claude_fifo_sync_w32d17_ecc  cells 2574, FFs 760, area 28073.173749, WNS +2.020 ns, dft_drc 0 violations, 760/760 scan-ready | PASS |
| dc sky130 claude_fifo_sync_sram_w32d256_ecc  cells 799, FFs 68, area 1022958.744574, WNS +0.010 ns, dft_drc 0 violations outside 5 SRAM macros (TEST-451), 68/68 scan-ready | PASS |
| dc sky130 claude_fifo_sync_w32d16_vhdl  cells 1735, FFs 563, area 19605.052322, WNS +1.940 ns, dft_drc 0 violations, 563/563 scan-ready | PASS |
| dc sky130 claude_fifo_sync_w32d17_vhdl  cells 1896, FFs 597, area 20975.116295, WNS +1.930 ns, dft_drc 0 violations, 597/597 scan-ready | PASS |
| dc sky130 claude_fifo_sync_w32d16_ecc_vhdl  cells 2387, FFs 719, area 26480.396177, WNS +1.880 ns, dft_drc 0 violations, 719/719 scan-ready | PASS |
| dc sky130 claude_fifo_sync_w32d17_ecc_vhdl  cells 2576, FFs 760, area 28099.448947, WNS +1.650 ns, dft_drc 0 violations, 760/760 scan-ready | PASS |
| dc sky130 claude_fifo_sync_sram_w32d256_ecc_vhdl  cells 797, FFs 68, area 1022838.629379, WNS +0.000 ns, dft_drc 0 violations outside 5 SRAM macros (TEST-451), 68/68 scan-ready | PASS |
| sta saed90 claude_fifo_sync_w32d16  setup +0.010 ns, hold +0.910 ns, violators 0 | PASS |
| sta saed90 claude_fifo_sync_w32d17  setup +0.030 ns, hold +0.990 ns, violators 0 | PASS |
| sta saed90 claude_fifo_sync_w32d16_vhdl  setup +0.020 ns, hold +1.070 ns, violators 0 | PASS |
| sta saed90 claude_fifo_sync_w32d17_vhdl  setup +0.030 ns, hold +1.060 ns, violators 0 | PASS |
| sta saed32 claude_fifo_sync_w32d16  setup +5.750 ns, hold +0.250 ns, violators 0 | PASS |
| sta saed32 claude_fifo_sync_w32d17  setup +5.740 ns, hold +0.220 ns, violators 0 | PASS |
| sta saed32 claude_fifo_sync_w32d16_ecc  setup +5.760 ns, hold +0.220 ns, violators 0 | PASS |
| sta saed32 claude_fifo_sync_w32d17_ecc  setup +5.730 ns, hold +0.220 ns, violators 0 | PASS |
| sta saed32 claude_fifo_sync_sram_w32d256_ecc  setup +5.530 ns, hold +0.020 ns, violators 0 (+78 on SRAM macro pins) | PASS |
| sta saed32 claude_fifo_sync_w32d16_vhdl  setup +5.760 ns, hold +0.230 ns, violators 0 | PASS |
| sta saed32 claude_fifo_sync_w32d17_vhdl  setup +5.700 ns, hold +0.230 ns, violators 0 | PASS |
| sta saed32 claude_fifo_sync_w32d16_ecc_vhdl  setup +5.740 ns, hold +0.220 ns, violators 0 | PASS |
| sta saed32 claude_fifo_sync_w32d17_ecc_vhdl  setup +5.760 ns, hold +0.230 ns, violators 0 | PASS |
| sta saed32 claude_fifo_sync_sram_w32d256_ecc_vhdl  setup +5.040 ns, hold +0.020 ns, violators 0 (+78 on SRAM macro pins) | PASS |
| sta saed14 claude_fifo_sync_w32d16  setup +2.200 ns, hold +0.180 ns, violators 0 | PASS |
| sta saed14 claude_fifo_sync_w32d17  setup +1.570 ns, hold +0.180 ns, violators 0 | PASS |
| sta saed14 claude_fifo_sync_w32d16_ecc  setup +0.970 ns, hold +0.180 ns, violators 0 | PASS |
| sta saed14 claude_fifo_sync_w32d17_ecc  setup +1.120 ns, hold +0.180 ns, violators 0 | PASS |
| sta saed14 claude_fifo_sync_sram_w32d256_ecc  setup +2.030 ns, hold +0.170 ns, violators 0 (+1 on SRAM macro pins) | PASS |
| sta saed14 claude_fifo_sync_w32d16_vhdl  setup +0.220 ns, hold +0.180 ns, violators 0 | PASS |
| sta saed14 claude_fifo_sync_w32d17_vhdl  setup +0.330 ns, hold +0.180 ns, violators 0 | PASS |
| sta saed14 claude_fifo_sync_w32d16_ecc_vhdl  setup +1.470 ns, hold +0.180 ns, violators 0 | PASS |
| sta saed14 claude_fifo_sync_w32d17_ecc_vhdl  setup +2.210 ns, hold +0.180 ns, violators 0 | PASS |
| sta saed14 claude_fifo_sync_sram_w32d256_ecc_vhdl  setup +4.090 ns, hold +0.170 ns, violators 0 (+1 on SRAM macro pins) | PASS |
| sta ss_100C_1v60 claude_fifo_sync_w32d16  setup +1.350 ns, hold +0.910 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_fifo_sync_w32d17  setup +2.400 ns, hold +0.910 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_fifo_sync_w32d16_ecc  setup +1.710 ns, hold +0.910 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_fifo_sync_w32d17_ecc  setup +2.020 ns, hold +0.910 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_fifo_sync_sram_w32d256_ecc  setup +0.010 ns, hold +0.860 ns, violators 0 (+99 on SRAM macro pins) | PASS |
| sta ss_100C_1v60 claude_fifo_sync_w32d16_vhdl  setup +1.940 ns, hold +0.910 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_fifo_sync_w32d17_vhdl  setup +1.930 ns, hold +0.910 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_fifo_sync_w32d16_ecc_vhdl  setup +1.880 ns, hold +0.910 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_fifo_sync_w32d17_ecc_vhdl  setup +1.650 ns, hold +0.910 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_fifo_sync_sram_w32d256_ecc_vhdl  setup +0.000 ns, hold +0.860 ns, violators 0 (+99 on SRAM macro pins) | PASS |
| sta tt_025C_1v80 claude_fifo_sync_w32d16  setup +4.060 ns, hold +0.460 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_fifo_sync_w32d17  setup +4.700 ns, hold +0.460 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_fifo_sync_w32d16_ecc  setup +4.310 ns, hold +0.460 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_fifo_sync_w32d17_ecc  setup +4.470 ns, hold +0.460 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_fifo_sync_sram_w32d256_ecc  setup +2.140 ns, hold +0.440 ns, violators 0 (+1 on SRAM macro pins) | PASS |
| sta tt_025C_1v80 claude_fifo_sync_w32d16_vhdl  setup +4.380 ns, hold +0.460 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_fifo_sync_w32d17_vhdl  setup +4.490 ns, hold +0.460 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_fifo_sync_w32d16_ecc_vhdl  setup +4.320 ns, hold +0.460 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_fifo_sync_w32d17_ecc_vhdl  setup +4.360 ns, hold +0.460 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_fifo_sync_sram_w32d256_ecc_vhdl  setup +2.170 ns, hold +0.440 ns, violators 0 (+1 on SRAM macro pins) | PASS |
| sta ff_n40C_1v95 claude_fifo_sync_w32d16  setup +5.150 ns, hold +0.300 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_fifo_sync_w32d17  setup +5.600 ns, hold +0.300 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_fifo_sync_w32d16_ecc  setup +5.310 ns, hold +0.300 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_fifo_sync_w32d17_ecc  setup +5.350 ns, hold +0.300 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_fifo_sync_sram_w32d256_ecc  setup +3.050 ns, hold +0.290 ns, violators 0 (+1 on SRAM macro pins) | PASS |
| sta ff_n40C_1v95 claude_fifo_sync_w32d16_vhdl  setup +5.350 ns, hold +0.300 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_fifo_sync_w32d17_vhdl  setup +5.430 ns, hold +0.300 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_fifo_sync_w32d16_ecc_vhdl  setup +5.290 ns, hold +0.300 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_fifo_sync_w32d17_ecc_vhdl  setup +5.420 ns, hold +0.300 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_fifo_sync_sram_w32d256_ecc_vhdl  setup +3.060 ns, hold +0.300 ns, violators 0 (+1 on SRAM macro pins) | PASS |
| gls saed90 claude_fifo_sync_w32d16 | PASS |
| gls saed90 claude_fifo_sync_w32d17 | PASS |
| gls saed90 claude_fifo_sync_w32d16_vhdl | PASS |
| gls saed90 claude_fifo_sync_w32d17_vhdl | PASS |
| gls saed32 claude_fifo_sync_w32d16 | PASS |
| gls saed32 claude_fifo_sync_w32d17 | PASS |
| gls saed32 claude_fifo_sync_w32d16_ecc | PASS |
| gls saed32 claude_fifo_sync_w32d17_ecc | PASS |
| gls saed32 claude_fifo_sync_sram_w32d256_ecc | PASS |
| gls saed32 claude_fifo_sync_w32d16_vhdl | PASS |
| gls saed32 claude_fifo_sync_w32d17_vhdl | PASS |
| gls saed32 claude_fifo_sync_w32d16_ecc_vhdl | PASS |
| gls saed32 claude_fifo_sync_w32d17_ecc_vhdl | PASS |
| gls saed32 claude_fifo_sync_sram_w32d256_ecc_vhdl | PASS |
| gls saed14 claude_fifo_sync_w32d16 | PASS |
| gls saed14 claude_fifo_sync_w32d17 | PASS |
| gls saed14 claude_fifo_sync_w32d16_ecc | PASS |
| gls saed14 claude_fifo_sync_w32d17_ecc | PASS |
| gls saed14 claude_fifo_sync_sram_w32d256_ecc | PASS |
| gls saed14 claude_fifo_sync_w32d16_vhdl | PASS |
| gls saed14 claude_fifo_sync_w32d17_vhdl | PASS |
| gls saed14 claude_fifo_sync_w32d16_ecc_vhdl | PASS |
| gls saed14 claude_fifo_sync_w32d17_ecc_vhdl | PASS |
| gls saed14 claude_fifo_sync_sram_w32d256_ecc_vhdl | PASS |
| gls sky130 claude_fifo_sync_w32d16 | PASS |
| gls sky130 claude_fifo_sync_w32d17 | PASS |
| gls sky130 claude_fifo_sync_w32d16_ecc | PASS |
| gls sky130 claude_fifo_sync_w32d17_ecc | PASS |
| gls sky130 claude_fifo_sync_sram_w32d256_ecc | PASS |
| gls sky130 claude_fifo_sync_w32d16_vhdl | PASS |
| gls sky130 claude_fifo_sync_w32d17_vhdl | PASS |
| gls sky130 claude_fifo_sync_w32d16_ecc_vhdl | PASS |
| gls sky130 claude_fifo_sync_w32d17_ecc_vhdl | PASS |
| gls sky130 claude_fifo_sync_sram_w32d256_ecc_vhdl | PASS |
| sim icarus  (iverilog not in PATH) | SKIPPED |
| sim verilator  (verilator not in PATH) | SKIPPED |
| sim ghdl  (ghdl not in PATH) | SKIPPED |
| sim xsim  (xvlog not in PATH) | SKIPPED |
| sim modelsim  (vsim not in PATH) | SKIPPED |
| sim vcs/fifo_sync/sv-sv/default | PASS |
| sim vcs/fifo_sync/sv-sv/d1 | PASS |
| sim vcs/fifo_sync/sv-sv/d2 | PASS |
| sim vcs/fifo_sync/sv-sv/d3 | PASS |
| sim vcs/fifo_sync/sv-sv/d17 | PASS |
| sim vcs/fifo_sync/sv-sv/d1000_ram | PASS |
| sim vcs/fifo_sync/sv-sv/w1 | PASS |
| sim vcs/fifo_sync/sv-sv/w8 | PASS |
| sim vcs/fifo_sync/sv-sv/w32 | PASS |
| sim vcs/fifo_sync/sv-sv/w129_d17 | PASS |
| sim vcs/fifo_sync/sv-sv/w1024_d4 | PASS |
| sim vcs/fifo_sync/sv-sv/fwft | PASS |
| sim vcs/fifo_sync/sv-sv/fwft_d1 | PASS |
| sim vcs/fifo_sync/sv-sv/ram | PASS |
| sim vcs/fifo_sync/sv-sv/fwft_ram | PASS |
| sim vcs/fifo_sync/sv-sv/fwft_ram_d3 | PASS |
| sim vcs/fifo_sync/sv-sv/sram | PASS |
| sim vcs/fifo_sync/sv-sv/fwft_sram | PASS |
| sim vcs/fifo_sync/sv-sv/ecc | PASS |
| sim vcs/fifo_sync/sv-sv/ecc_fwft | PASS |
| sim vcs/fifo_sync/sv-sv/ecc_ram | PASS |
| sim vcs/fifo_sync/sv-sv/ecc_fwft_ram | PASS |
| sim vcs/fifo_sync/sv-sv/ecc_sram | PASS |
| sim vcs/fifo_sync/sv-sv/ecc_fwft_sram | PASS |
| sim vcs/fifo_sync/sv-sv/ecc_w1 | PASS |
| sim vcs/fifo_sync/sv-sv/ecc_fwft_d1 | PASS |
| sim vcs/fifo_sync/sv-vhdl/default | PASS |
| sim vcs/fifo_sync/sv-vhdl/d1 | PASS |
| sim vcs/fifo_sync/sv-vhdl/d2 | PASS |
| sim vcs/fifo_sync/sv-vhdl/d3 | PASS |
| sim vcs/fifo_sync/sv-vhdl/d17 | PASS |
| sim vcs/fifo_sync/sv-vhdl/d1000_ram | PASS |
| sim vcs/fifo_sync/sv-vhdl/w1 | PASS |
| sim vcs/fifo_sync/sv-vhdl/w8 | PASS |
| sim vcs/fifo_sync/sv-vhdl/w32 | PASS |
| sim vcs/fifo_sync/sv-vhdl/w129_d17 | PASS |
| sim vcs/fifo_sync/sv-vhdl/w1024_d4 | PASS |
| sim vcs/fifo_sync/sv-vhdl/fwft | PASS |
| sim vcs/fifo_sync/sv-vhdl/fwft_d1 | PASS |
| sim vcs/fifo_sync/sv-vhdl/ram | PASS |
| sim vcs/fifo_sync/sv-vhdl/fwft_ram | PASS |
| sim vcs/fifo_sync/sv-vhdl/fwft_ram_d3 | PASS |
| sim vcs/fifo_sync/sv-vhdl/sram | PASS |
| sim vcs/fifo_sync/sv-vhdl/fwft_sram | PASS |
| sim vcs/fifo_sync/sv-vhdl/ecc | PASS |
| sim vcs/fifo_sync/sv-vhdl/ecc_fwft | PASS |
| sim vcs/fifo_sync/sv-vhdl/ecc_ram | PASS |
| sim vcs/fifo_sync/sv-vhdl/ecc_fwft_ram | PASS |
| sim vcs/fifo_sync/sv-vhdl/ecc_sram | PASS |
| sim vcs/fifo_sync/sv-vhdl/ecc_fwft_sram | PASS |
| sim vcs/fifo_sync/sv-vhdl/ecc_w1 | PASS |
| sim vcs/fifo_sync/sv-vhdl/ecc_fwft_d1 | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/default | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/d1 | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/d2 | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/d3 | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/d17 | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/d1000_ram | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/w1 | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/w8 | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/w32 | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/w129_d17 | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/w1024_d4 | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/fwft | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/fwft_d1 | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/ram | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/fwft_ram | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/fwft_ram_d3 | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/sram | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/fwft_sram | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/ecc | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/ecc_fwft | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/ecc_ram | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/ecc_fwft_ram | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/ecc_sram | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/ecc_fwft_sram | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/ecc_w1 | PASS |
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/ecc_fwft_d1 | PASS |
| sim xcelium/fifo_sync/sv-sv/default | PASS |
| sim xcelium/fifo_sync/sv-sv/d1 | PASS |
| sim xcelium/fifo_sync/sv-sv/d2 | PASS |
| sim xcelium/fifo_sync/sv-sv/d3 | PASS |
| sim xcelium/fifo_sync/sv-sv/d17 | PASS |
| sim xcelium/fifo_sync/sv-sv/d1000_ram | PASS |
| sim xcelium/fifo_sync/sv-sv/w1 | PASS |
| sim xcelium/fifo_sync/sv-sv/w8 | PASS |
| sim xcelium/fifo_sync/sv-sv/w32 | PASS |
| sim xcelium/fifo_sync/sv-sv/w129_d17 | PASS |
| sim xcelium/fifo_sync/sv-sv/w1024_d4 | PASS |
| sim xcelium/fifo_sync/sv-sv/fwft | PASS |
| sim xcelium/fifo_sync/sv-sv/fwft_d1 | PASS |
| sim xcelium/fifo_sync/sv-sv/ram | PASS |
| sim xcelium/fifo_sync/sv-sv/fwft_ram | PASS |
| sim xcelium/fifo_sync/sv-sv/fwft_ram_d3 | PASS |
| sim xcelium/fifo_sync/sv-sv/sram | PASS |
| sim xcelium/fifo_sync/sv-sv/fwft_sram | PASS |
| sim xcelium/fifo_sync/sv-sv/ecc | PASS |
| sim xcelium/fifo_sync/sv-sv/ecc_fwft | PASS |
| sim xcelium/fifo_sync/sv-sv/ecc_ram | PASS |
| sim xcelium/fifo_sync/sv-sv/ecc_fwft_ram | PASS |
| sim xcelium/fifo_sync/sv-sv/ecc_sram | PASS |
| sim xcelium/fifo_sync/sv-sv/ecc_fwft_sram | PASS |
| sim xcelium/fifo_sync/sv-sv/ecc_w1 | PASS |
| sim xcelium/fifo_sync/sv-sv/ecc_fwft_d1 | PASS |
| sim xcelium/fifo_sync/sv-vhdl/default | PASS |
| sim xcelium/fifo_sync/sv-vhdl/d1 | PASS |
| sim xcelium/fifo_sync/sv-vhdl/d2 | PASS |
| sim xcelium/fifo_sync/sv-vhdl/d3 | PASS |
| sim xcelium/fifo_sync/sv-vhdl/d17 | PASS |
| sim xcelium/fifo_sync/sv-vhdl/d1000_ram | PASS |
| sim xcelium/fifo_sync/sv-vhdl/w1 | PASS |
| sim xcelium/fifo_sync/sv-vhdl/w8 | PASS |
| sim xcelium/fifo_sync/sv-vhdl/w32 | PASS |
| sim xcelium/fifo_sync/sv-vhdl/w129_d17 | PASS |
| sim xcelium/fifo_sync/sv-vhdl/w1024_d4 | PASS |
| sim xcelium/fifo_sync/sv-vhdl/fwft | PASS |
| sim xcelium/fifo_sync/sv-vhdl/fwft_d1 | PASS |
| sim xcelium/fifo_sync/sv-vhdl/ram | PASS |
| sim xcelium/fifo_sync/sv-vhdl/fwft_ram | PASS |
| sim xcelium/fifo_sync/sv-vhdl/fwft_ram_d3 | PASS |
| sim xcelium/fifo_sync/sv-vhdl/sram | PASS |
| sim xcelium/fifo_sync/sv-vhdl/fwft_sram | PASS |
| sim xcelium/fifo_sync/sv-vhdl/ecc | PASS |
| sim xcelium/fifo_sync/sv-vhdl/ecc_fwft | PASS |
| sim xcelium/fifo_sync/sv-vhdl/ecc_ram | PASS |
| sim xcelium/fifo_sync/sv-vhdl/ecc_fwft_ram | PASS |
| sim xcelium/fifo_sync/sv-vhdl/ecc_sram | PASS |
| sim xcelium/fifo_sync/sv-vhdl/ecc_fwft_sram | PASS |
| sim xcelium/fifo_sync/sv-vhdl/ecc_w1 | PASS |
| sim xcelium/fifo_sync/sv-vhdl/ecc_fwft_d1 | PASS |
| coverage fifo_sync/sv-sv/d1  score 98.18 (target 90; line 100.00, cond 92.73, toggle 100.00, branch 100.00); urg 93.05, 16 waived, 4 open | PASS |
| coverage fifo_sync/sv-sv/d1000_ram  score 99.56 (target 90; line 100.00, cond 98.25, toggle 100.00, branch 100.00); urg 99.56, 0 waived, 1 open | PASS |
| coverage fifo_sync/sv-sv/d17  score 99.58 (target 90; line 100.00, cond 98.31, toggle 100.00, branch 100.00); urg 99.58, 0 waived, 1 open | PASS |
| coverage fifo_sync/sv-sv/d2  score 99.15 (target 90; line 100.00, cond 96.61, toggle 100.00, branch 100.00); urg 99.15, 0 waived, 2 open | PASS |
| coverage fifo_sync/sv-sv/d3  score 99.58 (target 90; line 100.00, cond 98.31, toggle 100.00, branch 100.00); urg 99.58, 0 waived, 1 open | PASS |
| coverage fifo_sync/sv-sv/default  score 99.58 (target 90; line 100.00, cond 98.31, toggle 100.00, branch 100.00); urg 99.58, 0 waived, 1 open | PASS |
| coverage fifo_sync/sv-sv/ecc  score 99.69 (target 90; line 100.00, cond 98.77, toggle 100.00, branch 100.00); urg 99.69, 0 waived, 1 open | PASS |
| coverage fifo_sync/sv-sv/ecc_fwft  score 99.45 (target 90; line 100.00, cond 99.07, toggle 98.74, branch 100.00); urg 99.45, 0 waived, 9 open | PASS |
| coverage fifo_sync/sv-sv/ecc_fwft_d1  score 97.87 (target 90; line 100.00, cond 93.81, toggle 97.66, branch 100.00); urg 95.21, 16 waived, 12 open | PASS |
| coverage fifo_sync/sv-sv/ecc_fwft_ram  score 99.15 (target 90; line 100.00, cond 98.02, toggle 98.57, branch 100.00); urg 99.15, 0 waived, 10 open | PASS |
| coverage fifo_sync/sv-sv/ecc_fwft_sram  score 97.06 (target 90; line 100.00, cond 98.02, toggle 90.22, branch 100.00); urg 97.06, 0 waived, 12 open | PASS |
| coverage fifo_sync/sv-sv/ecc_ram  score 99.66 (target 90; line 100.00, cond 98.65, toggle 100.00, branch 100.00); urg 99.66, 0 waived, 1 open | PASS |
| coverage fifo_sync/sv-sv/ecc_sram  score 97.24 (target 90; line 100.00, cond 98.65, toggle 90.30, branch 100.00); urg 97.24, 0 waived, 3 open | PASS |
| coverage fifo_sync/sv-sv/ecc_w1  score 99.69 (target 90; line 100.00, cond 98.77, toggle 100.00, branch 100.00); urg 99.69, 0 waived, 1 open | PASS |
| coverage fifo_sync/sv-sv/fwft  score 98.64 (target 90; line 100.00, cond 94.55, toggle 100.00, branch 100.00); urg 92.01, 6 waived, 3 open | PASS |
| coverage fifo_sync/sv-sv/fwft_d1  score 98.04 (target 90; line 100.00, cond 92.16, toggle 100.00, branch 100.00); urg 84.79, 22 waived, 4 open | PASS |
| coverage fifo_sync/sv-sv/fwft_ram  score 97.33 (target 90; line 100.00, cond 93.67, toggle 95.63, branch 100.00); urg 96.87, 8 waived, 19 open | PASS |
| coverage fifo_sync/sv-sv/fwft_ram_d3  score 96.85 (target 90; line 100.00, cond 92.41, toggle 95.00, branch 100.00); urg 96.33, 8 waived, 20 open | PASS |
| coverage fifo_sync/sv-sv/fwft_sram  score 95.44 (target 90; line 100.00, cond 93.67, toggle 88.10, branch 100.00); urg 95.03, 8 waived, 21 open | PASS |
| coverage fifo_sync/sv-sv/ram  score 99.56 (target 90; line 100.00, cond 98.25, toggle 100.00, branch 100.00); urg 99.56, 0 waived, 1 open | PASS |
| coverage fifo_sync/sv-sv/sram  score 97.39 (target 90; line 100.00, cond 98.25, toggle 91.30, branch 100.00); urg 97.39, 0 waived, 3 open | PASS |
| coverage fifo_sync/sv-sv/w1  score 99.58 (target 90; line 100.00, cond 98.31, toggle 100.00, branch 100.00); urg 99.58, 0 waived, 1 open | PASS |
| coverage fifo_sync/sv-sv/w1024_d4  score 99.58 (target 90; line 100.00, cond 98.31, toggle 100.00, branch 100.00); urg 99.58, 0 waived, 1 open | PASS |
| coverage fifo_sync/sv-sv/w129_d17  score 99.58 (target 90; line 100.00, cond 98.31, toggle 100.00, branch 100.00); urg 99.58, 0 waived, 1 open | PASS |
| coverage fifo_sync/sv-sv/w32  score 99.58 (target 90; line 100.00, cond 98.31, toggle 100.00, branch 100.00); urg 99.58, 0 waived, 1 open | PASS |
| coverage fifo_sync/sv-sv/w8  score 99.58 (target 90; line 100.00, cond 98.31, toggle 100.00, branch 100.00); urg 99.58, 0 waived, 1 open | PASS |
| coverage fifo_sync/sv-vhdl/d1  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 58.93, 42 waived, 0 open | PASS |
| coverage fifo_sync/sv-vhdl/d1000_ram  score 98.17 (target 90; line 100.00, cond 100.00, toggle 92.69, branch 100.00); urg 61.03, 29 waived, 2 open | PASS |
| coverage fifo_sync/sv-vhdl/d17  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 60.99, 29 waived, 0 open | PASS |
| coverage fifo_sync/sv-vhdl/d2  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 60.82, 29 waived, 0 open | PASS |
| coverage fifo_sync/sv-vhdl/d3  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 60.84, 29 waived, 0 open | PASS |
| coverage fifo_sync/sv-vhdl/default  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 60.97, 29 waived, 0 open | PASS |
| coverage fifo_sync/sv-vhdl/ecc  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 68.35, 17 waived, 0 open | PASS |
| coverage fifo_sync/sv-vhdl/ecc_fwft  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 92.48, 16 waived, 0 open | PASS |
| coverage fifo_sync/sv-vhdl/ecc_fwft_d1  score 94.80 (target 90; line 100.00, cond 93.14, toggle 86.08, branch 100.00); urg 86.04, 27 waived, 9 open | PASS |
| coverage fifo_sync/sv-vhdl/ecc_fwft_ram  score 96.70 (target 90; line 100.00, cond 99.03, toggle 87.78, branch 100.00); urg 88.91, 16 waived, 3 open | PASS |
| coverage fifo_sync/sv-vhdl/ecc_fwft_sram  score 96.63 (target 90; line 100.00, cond 99.03, toggle 87.50, branch 100.00); urg 87.50, 16 waived, 3 open | PASS |
| coverage fifo_sync/sv-vhdl/ecc_ram  score 97.16 (target 90; line 100.00, cond 100.00, toggle 88.66, branch 100.00); urg 64.93, 17 waived, 2 open | PASS |
| coverage fifo_sync/sv-vhdl/ecc_sram  score 96.67 (target 90; line 100.00, cond 100.00, toggle 86.69, branch 100.00); urg 62.65, 17 waived, 2 open | PASS |
| coverage fifo_sync/sv-vhdl/ecc_w1  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 68.35, 17 waived, 0 open | PASS |
| coverage fifo_sync/sv-vhdl/fwft  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 56.22, 41 waived, 0 open | PASS |
| coverage fifo_sync/sv-vhdl/fwft_d1  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 53.08, 54 waived, 0 open | PASS |
| coverage fifo_sync/sv-vhdl/fwft_ram  score 96.51 (target 90; line 100.00, cond 95.45, toggle 90.59, branch 100.00); urg 84.46, 28 waived, 6 open | PASS |
| coverage fifo_sync/sv-vhdl/fwft_ram_d3  score 95.86 (target 90; line 100.00, cond 94.32, toggle 89.12, branch 100.00); urg 83.75, 28 waived, 7 open | PASS |
| coverage fifo_sync/sv-vhdl/fwft_sram  score 96.56 (target 90; line 100.00, cond 95.45, toggle 90.80, branch 100.00); urg 83.17, 28 waived, 6 open | PASS |
| coverage fifo_sync/sv-vhdl/ram  score 97.65 (target 90; line 100.00, cond 100.00, toggle 90.59, branch 100.00); urg 60.35, 29 waived, 2 open | PASS |
| coverage fifo_sync/sv-vhdl/sram  score 97.65 (target 90; line 100.00, cond 100.00, toggle 90.59, branch 100.00); urg 58.40, 29 waived, 2 open | PASS |
| coverage fifo_sync/sv-vhdl/w1  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 60.08, 29 waived, 0 open | PASS |
| coverage fifo_sync/sv-vhdl/w1024_d4  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 61.80, 29 waived, 0 open | PASS |
| coverage fifo_sync/sv-vhdl/w129_d17  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 61.65, 29 waived, 0 open | PASS |
| coverage fifo_sync/sv-vhdl/w32  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 61.27, 29 waived, 0 open | PASS |
| coverage fifo_sync/sv-vhdl/w8  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 60.65, 29 waived, 0 open | PASS |
| coverage fifo_sync/sv/claude_fifo_sync merged (26 runs)  score 98.86 (target 90; line 100.00, cond 98.12, toggle 97.33, branch 100.00) | PASS |
| coverage fifo_sync/vhdl/claude_fifo_sync merged (26 runs)  score 99.50 (target 90; line 100.00, cond 100.00, toggle 97.98, branch 100.00); 8 waived (in every run) | PASS |
| uvm xsim  (xvlog not in PATH) | SKIPPED |
| uvm-mutant xsim  (xvlog not in PATH) | SKIPPED |
| uvm vcs/fifo_sync/default/sv/fifo_random_test | PASS |
| uvm vcs/fifo_sync/default/sv/fifo_full_rate_test | PASS |
| uvm vcs/fifo_sync/default/sv/fifo_fill_drain_test | PASS |
| uvm vcs/fifo_sync/default/sv/fifo_clr_reset_test | PASS |
| uvm vcs/fifo_sync/default/sv/fifo_ecc_test | PASS |
| uvm vcs/fifo_sync/default/vhdl/fifo_random_test | PASS |
| uvm vcs/fifo_sync/default/vhdl/fifo_full_rate_test | PASS |
| uvm vcs/fifo_sync/default/vhdl/fifo_fill_drain_test | PASS |
| uvm vcs/fifo_sync/default/vhdl/fifo_clr_reset_test | PASS |
| uvm vcs/fifo_sync/default/vhdl/fifo_ecc_test | PASS |
| uvm vcs/fifo_sync/d3/sv/fifo_random_test | PASS |
| uvm vcs/fifo_sync/d3/sv/fifo_full_rate_test | PASS |
| uvm vcs/fifo_sync/d3/sv/fifo_fill_drain_test | PASS |
| uvm vcs/fifo_sync/d3/sv/fifo_clr_reset_test | PASS |
| uvm vcs/fifo_sync/d3/sv/fifo_ecc_test | PASS |
| uvm vcs/fifo_sync/d3/vhdl/fifo_random_test | PASS |
| uvm vcs/fifo_sync/d3/vhdl/fifo_full_rate_test | PASS |
| uvm vcs/fifo_sync/d3/vhdl/fifo_fill_drain_test | PASS |
| uvm vcs/fifo_sync/d3/vhdl/fifo_clr_reset_test | PASS |
| uvm vcs/fifo_sync/d3/vhdl/fifo_ecc_test | PASS |
| uvm vcs/fifo_sync/fwft/sv/fifo_random_test | PASS |
| uvm vcs/fifo_sync/fwft/sv/fifo_full_rate_test | PASS |
| uvm vcs/fifo_sync/fwft/sv/fifo_fill_drain_test | PASS |
| uvm vcs/fifo_sync/fwft/sv/fifo_clr_reset_test | PASS |
| uvm vcs/fifo_sync/fwft/sv/fifo_ecc_test | PASS |
| uvm vcs/fifo_sync/fwft/vhdl/fifo_random_test | PASS |
| uvm vcs/fifo_sync/fwft/vhdl/fifo_full_rate_test | PASS |
| uvm vcs/fifo_sync/fwft/vhdl/fifo_fill_drain_test | PASS |
| uvm vcs/fifo_sync/fwft/vhdl/fifo_clr_reset_test | PASS |
| uvm vcs/fifo_sync/fwft/vhdl/fifo_ecc_test | PASS |
| uvm vcs/fifo_sync/fwft_ram/sv/fifo_random_test | PASS |
| uvm vcs/fifo_sync/fwft_ram/sv/fifo_full_rate_test | PASS |
| uvm vcs/fifo_sync/fwft_ram/sv/fifo_fill_drain_test | PASS |
| uvm vcs/fifo_sync/fwft_ram/sv/fifo_clr_reset_test | PASS |
| uvm vcs/fifo_sync/fwft_ram/sv/fifo_ecc_test | PASS |
| uvm vcs/fifo_sync/fwft_ram/vhdl/fifo_random_test | PASS |
| uvm vcs/fifo_sync/fwft_ram/vhdl/fifo_full_rate_test | PASS |
| uvm vcs/fifo_sync/fwft_ram/vhdl/fifo_fill_drain_test | PASS |
| uvm vcs/fifo_sync/fwft_ram/vhdl/fifo_clr_reset_test | PASS |
| uvm vcs/fifo_sync/fwft_ram/vhdl/fifo_ecc_test | PASS |
| uvm vcs/fifo_sync/ecc/sv/fifo_random_test | PASS |
| uvm vcs/fifo_sync/ecc/sv/fifo_full_rate_test | PASS |
| uvm vcs/fifo_sync/ecc/sv/fifo_fill_drain_test | PASS |
| uvm vcs/fifo_sync/ecc/sv/fifo_clr_reset_test | PASS |
| uvm vcs/fifo_sync/ecc/sv/fifo_ecc_test | PASS |
| uvm vcs/fifo_sync/ecc/vhdl/fifo_random_test | PASS |
| uvm vcs/fifo_sync/ecc/vhdl/fifo_full_rate_test | PASS |
| uvm vcs/fifo_sync/ecc/vhdl/fifo_fill_drain_test | PASS |
| uvm vcs/fifo_sync/ecc/vhdl/fifo_clr_reset_test | PASS |
| uvm vcs/fifo_sync/ecc/vhdl/fifo_ecc_test | PASS |
| uvm vcs/fifo_sync/ecc_fwft_ram/sv/fifo_random_test | PASS |
| uvm vcs/fifo_sync/ecc_fwft_ram/sv/fifo_full_rate_test | PASS |
| uvm vcs/fifo_sync/ecc_fwft_ram/sv/fifo_fill_drain_test | PASS |
| uvm vcs/fifo_sync/ecc_fwft_ram/sv/fifo_clr_reset_test | PASS |
| uvm vcs/fifo_sync/ecc_fwft_ram/sv/fifo_ecc_test | PASS |
| uvm vcs/fifo_sync/ecc_fwft_ram/vhdl/fifo_random_test | PASS |
| uvm vcs/fifo_sync/ecc_fwft_ram/vhdl/fifo_full_rate_test | PASS |
| uvm vcs/fifo_sync/ecc_fwft_ram/vhdl/fifo_fill_drain_test | PASS |
| uvm vcs/fifo_sync/ecc_fwft_ram/vhdl/fifo_clr_reset_test | PASS |
| uvm vcs/fifo_sync/ecc_fwft_ram/vhdl/fifo_ecc_test | PASS |
| uvm vcs/fifo_sync/sram/sv/fifo_random_test | PASS |
| uvm vcs/fifo_sync/sram/sv/fifo_full_rate_test | PASS |
| uvm vcs/fifo_sync/sram/sv/fifo_fill_drain_test | PASS |
| uvm vcs/fifo_sync/sram/sv/fifo_clr_reset_test | PASS |
| uvm vcs/fifo_sync/sram/sv/fifo_ecc_test | PASS |
| uvm vcs/fifo_sync/sram/vhdl/fifo_random_test | PASS |
| uvm vcs/fifo_sync/sram/vhdl/fifo_full_rate_test | PASS |
| uvm vcs/fifo_sync/sram/vhdl/fifo_fill_drain_test | PASS |
| uvm vcs/fifo_sync/sram/vhdl/fifo_clr_reset_test | PASS |
| uvm vcs/fifo_sync/sram/vhdl/fifo_ecc_test | PASS |
| uvm-mutant vcs/fifo_sync/wrap_off_by_one  (killed by fifo_random_test, fifo_full_rate_test, fifo_fill_drain_test, fifo_ecc_test) | PASS |
| uvm-mutant vcs/fifo_sync/full_from_pointers  (killed by fifo_random_test, fifo_fill_drain_test, fifo_ecc_test) | PASS |
| uvm-mutant vcs/fifo_sync/prefetch_not_counted  (killed by fifo_random_test, fifo_full_rate_test, fifo_fill_drain_test, fifo_clr_reset_test, fifo_ecc_test) | PASS |
| uvm-mutant vcs/fifo_sync/decoder_bypassed  (killed by fifo_random_test, fifo_ecc_test) | PASS |
| formal claude_fifo_sync_w8_depth3_sv  asserts 12/12 proven, covers 3/3 covered, 0 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth3_vhdl  asserts 12/12 proven, covers 3/3 covered, 0 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth4_fwft1_sv  asserts 13/13 proven, covers 3/3 covered, 0 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth4_fwft1_vhdl  asserts 13/13 proven, covers 3/3 covered, 0 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth5_fwft1_mem_style1_sv  asserts 12/13 proven, covers 3/3 covered, 1 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth5_fwft1_mem_style1_vhdl  asserts 12/13 proven, covers 3/3 covered, 1 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth3_ecc_en1_sv  asserts 11/12 proven, covers 4/4 covered, 1 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth3_ecc_en1_vhdl  asserts 11/12 proven, covers 4/4 covered, 1 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth5_fwft1_mem_style1_ecc_en1_sv  asserts 12/13 proven, covers 4/4 covered, 0 waived, 1 failing | FAIL |
| formal claude_fifo_sync_w8_depth5_fwft1_mem_style1_ecc_en1_vhdl  asserts 12/13 proven, covers 4/4 covered, 0 waived, 1 failing | FAIL |
| formal claude_fifo_sync_w8_depth4_mem_style2_ecc_en1_sv  asserts 12/12 proven, covers 4/4 covered, 0 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth4_mem_style2_ecc_en1_vhdl  asserts 12/12 proven, covers 4/4 covered, 0 waived, 0 failing | PASS |
| mutant fifo_sync/wrap_off_by_one  (formal killed (a_order); sim vcs killed (FAIL [tb] 290000: rd_data ea8a, model 4619)) | PASS |
| mutant fifo_sync/full_from_pointers  (formal killed (a_full, a_not_both, a_order); sim vcs killed (FAIL [tb] 220000: full 0 at size 16)) | PASS |
| mutant fifo_sync/prefetch_not_counted  (formal killed (a_order); sim vcs killed (FAIL [tb] 110000: head 8f3a, model 4619)) | PASS |
| mutant fifo_sync/decoder_bypassed  (formal killed (a_order); sim vcs killed (FAIL [tb] 4700000: rd_data 5679, model 5678)) | PASS |
| formal claude_fifo_sync_w8_depth4_fwft1_mem_style1_ecc_en1_sv  asserts 13/13 proven, covers 4/4 covered, 0 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth4_fwft1_mem_style1_ecc_en1_vhdl  asserts 13/13 proven, covers 4/4 covered, 0 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth3_sv  asserts 12/12 proven, covers 3/3 covered, 0 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth3_vhdl  asserts 12/12 proven, covers 3/3 covered, 0 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth4_fwft1_sv  asserts 13/13 proven, covers 3/3 covered, 0 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth4_fwft1_vhdl  asserts 13/13 proven, covers 3/3 covered, 0 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth5_fwft1_mem_style1_sv  asserts 12/13 proven, covers 3/3 covered, 1 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth5_fwft1_mem_style1_vhdl  asserts 12/13 proven, covers 3/3 covered, 1 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth3_ecc_en1_sv  asserts 11/12 proven, covers 4/4 covered, 1 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth3_ecc_en1_vhdl  asserts 11/12 proven, covers 4/4 covered, 1 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth4_mem_style2_ecc_en1_sv  asserts 11/12 proven, covers 4/4 covered, 0 waived, 1 failing | FAIL |
| formal claude_fifo_sync_w8_depth4_mem_style2_ecc_en1_vhdl  asserts 12/12 proven, covers 4/4 covered, 0 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth4_mem_style2_ecc_en1_sv  asserts 12/12 proven, covers 4/4 covered, 0 waived, 0 failing | PASS |
| results older than synthesis/comp/designcompiler/synth.tcl (2026-12-08 21:18): re-run | FAIL |

### if_err

Run: `verify_if_err.py --comp apb --sim all --coverage --mutants --gls --jobs 2  (2026-12-06 00:34)`

| Entry | Result |
|---|---|
| gls saed90 claude_apb_if_err_syn_d32a10 | PASS |
| gls saed90 claude_apb_if_err_syn_d32a10_vhdl | PASS |
| gls saed32 claude_apb_if_err_syn_d32a10 | PASS |
| gls saed32 claude_apb_if_err_syn_d32a10_vhdl | PASS |
| gls saed14 claude_apb_if_err_syn_d32a10 | PASS |
| gls saed14 claude_apb_if_err_syn_d32a10_vhdl | PASS |
| gls sky130 claude_apb_if_err_syn_d32a10 | PASS |
| gls sky130 claude_apb_if_err_syn_d32a10_vhdl | PASS |
| sim icarus  (iverilog not in PATH) | SKIPPED |
| sim verilator  (verilator not in PATH) | SKIPPED |
| sim ghdl  (ghdl not in PATH) | SKIPPED |
| sim xsim  (xvlog not in PATH) | SKIPPED |
| sim modelsim  (vsim not in PATH) | SKIPPED |
| sim vcs/apb/sv-sv/default | PASS |
| sim vcs/apb/sv-sv/a10 | PASS |
| sim vcs/apb/sv-sv/a1 | PASS |
| sim vcs/apb/sv-sv/d8 | PASS |
| sim vcs/apb/sv-sv/d16 | PASS |
| sim vcs/apb/sv-sv/d64 | PASS |
| sim vcs/apb/sv-sv/d8_a1 | PASS |
| sim vcs/apb/sv-sv/d64_a10 | PASS |
| sim vcs/apb/sv-vhdl/default | PASS |
| sim vcs/apb/sv-vhdl/a10 | PASS |
| sim vcs/apb/sv-vhdl/a1 | PASS |
| sim vcs/apb/sv-vhdl/d8 | PASS |
| sim vcs/apb/sv-vhdl/d16 | PASS |
| sim vcs/apb/sv-vhdl/d64 | PASS |
| sim vcs/apb/sv-vhdl/d8_a1 | PASS |
| sim vcs/apb/sv-vhdl/d64_a10 | PASS |
| sim vcs_vhdl/apb/vhdl-vhdl/default | PASS |
| sim vcs_vhdl/apb/vhdl-vhdl/a10 | PASS |
| sim vcs_vhdl/apb/vhdl-vhdl/a1 | PASS |
| sim vcs_vhdl/apb/vhdl-vhdl/d8 | PASS |
| sim vcs_vhdl/apb/vhdl-vhdl/d16 | PASS |
| sim vcs_vhdl/apb/vhdl-vhdl/d64 | PASS |
| sim vcs_vhdl/apb/vhdl-vhdl/d8_a1 | PASS |
| sim vcs_vhdl/apb/vhdl-vhdl/d64_a10 | PASS |
| sim xcelium/apb/sv-sv/default | PASS |
| sim xcelium/apb/sv-sv/a10 | PASS |
| sim xcelium/apb/sv-sv/a1 | PASS |
| sim xcelium/apb/sv-sv/d8 | PASS |
| sim xcelium/apb/sv-sv/d16 | PASS |
| sim xcelium/apb/sv-sv/d64 | PASS |
| sim xcelium/apb/sv-sv/d8_a1 | PASS |
| sim xcelium/apb/sv-sv/d64_a10 | PASS |
| sim xcelium/apb/sv-vhdl/default | PASS |
| sim xcelium/apb/sv-vhdl/a10 | PASS |
| sim xcelium/apb/sv-vhdl/a1 | PASS |
| sim xcelium/apb/sv-vhdl/d8 | PASS |
| sim xcelium/apb/sv-vhdl/d16 | PASS |
| sim xcelium/apb/sv-vhdl/d64 | PASS |
| sim xcelium/apb/sv-vhdl/d8_a1 | PASS |
| sim xcelium/apb/sv-vhdl/d64_a10 | PASS |
| coverage apb/sv-sv/a1  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 92.86, 2 waived, 0 open | PASS |
| coverage apb/sv-sv/a10  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 92.86, 2 waived, 0 open | PASS |
| coverage apb/sv-sv/d16  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 92.86, 2 waived, 0 open | PASS |
| coverage apb/sv-sv/d64  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 92.86, 2 waived, 0 open | PASS |
| coverage apb/sv-sv/d64_a10  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 92.86, 2 waived, 0 open | PASS |
| coverage apb/sv-sv/d8  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 92.86, 2 waived, 0 open | PASS |
| coverage apb/sv-sv/d8_a1  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 92.86, 2 waived, 0 open | PASS |
| coverage apb/sv-sv/default  score 100.00 (target 90; cond 100.00, toggle 100.00); urg 92.86, 2 waived, 0 open | PASS |
| coverage apb/sv-vhdl/a1  score 100.00 (target 90; cond 100.00, toggle 100.00, branch 100.00); urg 88.25, 11 waived, 0 open | PASS |
| coverage apb/sv-vhdl/a10  score 100.00 (target 90; cond 100.00, toggle 100.00, branch 100.00); urg 88.28, 11 waived, 0 open | PASS |
| coverage apb/sv-vhdl/d16  score 100.00 (target 90; cond 100.00, toggle 100.00, branch 100.00); urg 88.12, 11 waived, 0 open | PASS |
| coverage apb/sv-vhdl/d64  score 100.00 (target 90; cond 100.00, toggle 100.00, branch 100.00); urg 88.35, 11 waived, 0 open | PASS |
| coverage apb/sv-vhdl/d64_a10  score 100.00 (target 90; cond 100.00, toggle 100.00, branch 100.00); urg 88.36, 11 waived, 0 open | PASS |
| coverage apb/sv-vhdl/d8  score 100.00 (target 90; cond 100.00, toggle 100.00, branch 100.00); urg 87.95, 11 waived, 0 open | PASS |
| coverage apb/sv-vhdl/d8_a1  score 100.00 (target 90; cond 100.00, toggle 100.00, branch 100.00); urg 87.90, 11 waived, 0 open | PASS |
| coverage apb/sv-vhdl/default  score 100.00 (target 90; cond 100.00, toggle 100.00, branch 100.00); urg 88.26, 11 waived, 0 open | PASS |
| coverage apb/sv/claude_apb_if_err merged (8 runs)  score 100.00 (target 90; cond 100.00, toggle 100.00); 2 waived (in every run) | PASS |
| coverage apb/vhdl/claude_apb_if_err merged (8 runs)  score 100.00 (target 90; cond 100.00, toggle 100.00, branch 100.00); 22 waived (in every run) | PASS |
| mutant apb/wr_err_ignored  (formal killed (a_wr_resp, c_wr_error); sim vcs killed (FAIL [err_unmapped] write word 1 (map 11, err_en 1): response OKAY, expected ERR)) | PASS |
| mutant apb/rd_err_ignored  (formal killed (a_rd_resp, c_rd_error); sim vcs killed (FAIL [err_unmapped] read word 1 (map 11, err_en 1): response OKAY, expected ERRO)) | PASS |
| lint: not run (required on the csun.edu) | FAIL |
| param-check: not run (required on the csun.edu) | FAIL |
| formal: not run (required on the csun.edu) | FAIL |
| dc: not run (required on the csun.edu) | FAIL |
| sta: not run (required on the csun.edu) | FAIL |
| uvm: not run (required on the csun.edu) | FAIL |
| uvm-mutant: not run (required on the csun.edu) | FAIL |
| results older than synthesis/comp/designcompiler/synth.tcl (2026-12-08 21:18): re-run | FAIL |

### std_regs

Run: `verify_std_regs.py --sim all --coverage --lint --formal --mutants --dc --sta --gls --uvm --jobs 2  (2026-12-08 21:02)`

| Entry | Result |
|---|---|
| lint verilator claude_std_regs_syn/default  (not in PATH) | SKIPPED |
| lint ghdl claude_std_regs_syn/default  (not in PATH) | SKIPPED |
| synth yosys claude_std_regs_syn/default  (not in PATH) | SKIPPED |
| lint spyglass claude_std_regs_syn_default  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/full  (not in PATH) | SKIPPED |
| lint ghdl claude_std_regs_syn/full  (not in PATH) | SKIPPED |
| synth yosys claude_std_regs_syn/full  (not in PATH) | SKIPPED |
| lint spyglass claude_std_regs_syn_full  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/nodma  (not in PATH) | SKIPPED |
| lint ghdl claude_std_regs_syn/nodma  (not in PATH) | SKIPPED |
| synth yosys claude_std_regs_syn/nodma  (not in PATH) | SKIPPED |
| lint spyglass claude_std_regs_syn_nodma  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/irq1_level  (not in PATH) | SKIPPED |
| lint ghdl claude_std_regs_syn/irq1_level  (not in PATH) | SKIPPED |
| synth yosys claude_std_regs_syn/irq1_level  (not in PATH) | SKIPPED |
| lint spyglass claude_std_regs_syn_irq1_level  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/irq1_sticky  (not in PATH) | SKIPPED |
| lint ghdl claude_std_regs_syn/irq1_sticky  (not in PATH) | SKIPPED |
| synth yosys claude_std_regs_syn/irq1_sticky  (not in PATH) | SKIPPED |
| lint spyglass claude_std_regs_syn_irq1_sticky  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/irq32_sticky  (not in PATH) | SKIPPED |
| lint ghdl claude_std_regs_syn/irq32_sticky  (not in PATH) | SKIPPED |
| synth yosys claude_std_regs_syn/irq32_sticky  (not in PATH) | SKIPPED |
| lint spyglass claude_std_regs_syn_irq32_sticky  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/irq32_level  (not in PATH) | SKIPPED |
| lint ghdl claude_std_regs_syn/irq32_level  (not in PATH) | SKIPPED |
| synth yosys claude_std_regs_syn/irq32_level  (not in PATH) | SKIPPED |
| lint spyglass claude_std_regs_syn_irq32_level  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/irq32_mixed  (not in PATH) | SKIPPED |
| lint ghdl claude_std_regs_syn/irq32_mixed  (not in PATH) | SKIPPED |
| synth yosys claude_std_regs_syn/irq32_mixed  (not in PATH) | SKIPPED |
| lint spyglass claude_std_regs_syn_irq32_mixed  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/fa  (not in PATH) | SKIPPED |
| lint ghdl claude_std_regs_syn/fa  (not in PATH) | SKIPPED |
| synth yosys claude_std_regs_syn/fa  (not in PATH) | SKIPPED |
| lint spyglass claude_std_regs_syn_fa  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/halt_fe  (not in PATH) | SKIPPED |
| lint ghdl claude_std_regs_syn/halt_fe  (not in PATH) | SKIPPED |
| synth yosys claude_std_regs_syn/halt_fe  (not in PATH) | SKIPPED |
| lint spyglass claude_std_regs_syn_halt_fe  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/evt5  (not in PATH) | SKIPPED |
| lint ghdl claude_std_regs_syn/evt5  (not in PATH) | SKIPPED |
| synth yosys claude_std_regs_syn/evt5  (not in PATH) | SKIPPED |
| lint spyglass claude_std_regs_syn_evt5  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/evt32_miss_hi  (not in PATH) | SKIPPED |
| lint ghdl claude_std_regs_syn/evt32_miss_hi  (not in PATH) | SKIPPED |
| synth yosys claude_std_regs_syn/evt32_miss_hi  (not in PATH) | SKIPPED |
| lint spyglass claude_std_regs_syn_evt32_miss_hi  (0 finding(s)) | PASS |
| lint claude_std_regs_syn (vhdl)  (csun.edu: no GHDL, and SpyGlass has no VHDL-2008 mode) | SKIPPED |
| param-check claude_std_regs_syn defaults accepted (control, vcs) | PASS |
| param-check claude_std_regs_syn IRQ_N=0 | PASS |
| param-check claude_std_regs_syn IRQ_N=33 | PASS |
| param-check claude_std_regs_syn EVT_N=33 | PASS |
| param-check claude_std_regs_syn HAS_DMA=2 | PASS |
| param-check claude_std_regs_syn HAS_FREEZE_ACT=2 | PASS |
| param-check claude_std_regs_syn HAS_HALT=2 | PASS |
| param-check claude_std_regs_syn HAS_FRAME_ERR=2 | PASS |
| dc saed32 claude_std_regs_syn_fifo  cells 307, FFs 50, area 818.343687, WNS +3.360 ns, dft_drc 0 violations, 50/50 scan-ready | PASS |
| dc saed32 claude_std_regs_syn_full  cells 873, FFs 154, area 2361.760213, WNS +3.220 ns, dft_drc 0 violations, 154/154 scan-ready | PASS |
| dc saed32 claude_std_regs_syn_fifo_vhdl  cells 334, FFs 50, area 836.133767, WNS +3.350 ns, dft_drc 0 violations, 50/50 scan-ready | PASS |
| dc saed32 claude_std_regs_syn_full_vhdl  cells 900, FFs 154, area 2376.500566, WNS +3.250 ns, dft_drc 0 violations, 154/154 scan-ready | PASS |
| dc saed14 claude_std_regs_syn_fifo  cells 294, FFs 50, area 117.082800, WNS +1.190 ns, dft_drc 0 violations, 50/50 scan-ready | PASS |
| dc saed14 claude_std_regs_syn_full  cells 776, FFs 154, area 317.681997, WNS +0.770 ns, dft_drc 0 violations, 154/154 scan-ready | PASS |
| dc saed14 claude_std_regs_syn_fifo_vhdl  cells 329, FFs 50, area 121.567200, WNS +2.110 ns, dft_drc 0 violations, 50/50 scan-ready | PASS |
| dc saed14 claude_std_regs_syn_full_vhdl  cells 775, FFs 154, area 313.419597, WNS +0.370 ns, dft_drc 0 violations, 154/154 scan-ready | PASS |
| dc sky130 claude_std_regs_syn_fifo  cells 301, FFs 50, area 2353.507145, WNS +0.560 ns, dft_drc 0 violations, 50/50 scan-ready | PASS |
| dc sky130 claude_std_regs_syn_full  cells 810, FFs 154, area 6580.060637, WNS +0.210 ns, dft_drc 0 violations, 154/154 scan-ready | PASS |
| dc sky130 claude_std_regs_syn_fifo_vhdl  cells 302, FFs 50, area 2347.251144, WNS +0.800 ns, dft_drc 0 violations, 50/50 scan-ready | PASS |
| dc sky130 claude_std_regs_syn_full_vhdl  cells 822, FFs 154, area 6606.335834, WNS +0.720 ns, dft_drc 0 violations, 154/154 scan-ready | PASS |
| sta saed32 claude_std_regs_syn_fifo  setup +3.360 ns, hold +0.260 ns, violators 0 | PASS |
| sta saed32 claude_std_regs_syn_full  setup +3.220 ns, hold +0.220 ns, violators 0 | PASS |
| sta saed32 claude_std_regs_syn_fifo_vhdl  setup +3.350 ns, hold +0.220 ns, violators 0 | PASS |
| sta saed32 claude_std_regs_syn_full_vhdl  setup +3.250 ns, hold +0.240 ns, violators 0 | PASS |
| sta saed14 claude_std_regs_syn_fifo  setup +1.190 ns, hold +0.180 ns, violators 0 | PASS |
| sta saed14 claude_std_regs_syn_full  setup +0.770 ns, hold +0.170 ns, violators 0 | PASS |
| sta saed14 claude_std_regs_syn_fifo_vhdl  setup +2.110 ns, hold +0.200 ns, violators 0 | PASS |
| sta saed14 claude_std_regs_syn_full_vhdl  setup +0.370 ns, hold +0.170 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_std_regs_syn_fifo  setup +0.560 ns, hold +0.900 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_std_regs_syn_full  setup +0.210 ns, hold +0.890 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_std_regs_syn_fifo_vhdl  setup +0.800 ns, hold +0.900 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_std_regs_syn_full_vhdl  setup +0.720 ns, hold +0.900 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_std_regs_syn_fifo  setup +2.300 ns, hold +0.470 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_std_regs_syn_full  setup +2.080 ns, hold +0.460 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_std_regs_syn_fifo_vhdl  setup +2.330 ns, hold +0.470 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_std_regs_syn_full_vhdl  setup +2.310 ns, hold +0.470 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_std_regs_syn_fifo  setup +2.950 ns, hold +0.300 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_std_regs_syn_full  setup +2.810 ns, hold +0.300 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_std_regs_syn_fifo_vhdl  setup +2.950 ns, hold +0.300 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_std_regs_syn_full_vhdl  setup +2.930 ns, hold +0.300 ns, violators 0 | PASS |
| gls saed32 claude_std_regs_syn_fifo | PASS |
| gls saed32 claude_std_regs_syn_full | PASS |
| gls saed32 claude_std_regs_syn_fifo_vhdl | PASS |
| gls saed32 claude_std_regs_syn_full_vhdl | PASS |
| gls saed14 claude_std_regs_syn_fifo | PASS |
| gls saed14 claude_std_regs_syn_full | PASS |
| gls saed14 claude_std_regs_syn_fifo_vhdl | PASS |
| gls saed14 claude_std_regs_syn_full_vhdl | PASS |
| gls sky130 claude_std_regs_syn_fifo | PASS |
| gls sky130 claude_std_regs_syn_full | PASS |
| gls sky130 claude_std_regs_syn_fifo_vhdl | PASS |
| gls sky130 claude_std_regs_syn_full_vhdl | PASS |
| sim icarus  (iverilog not in PATH) | SKIPPED |
| sim verilator  (verilator not in PATH) | SKIPPED |
| sim ghdl  (ghdl not in PATH) | SKIPPED |
| sim xsim  (xvlog not in PATH) | SKIPPED |
| sim modelsim  (vsim not in PATH) | SKIPPED |
| sim vcs/std_regs/sv-sv/default | PASS |
| sim vcs/std_regs/sv-sv/full | PASS |
| sim vcs/std_regs/sv-sv/nodma | PASS |
| sim vcs/std_regs/sv-sv/irq1_level | PASS |
| sim vcs/std_regs/sv-sv/irq1_sticky | PASS |
| sim vcs/std_regs/sv-sv/irq32_sticky | PASS |
| sim vcs/std_regs/sv-sv/irq32_level | PASS |
| sim vcs/std_regs/sv-sv/irq32_mixed | PASS |
| sim vcs/std_regs/sv-sv/fa | PASS |
| sim vcs/std_regs/sv-sv/halt_fe | PASS |
| sim vcs/std_regs/sv-sv/evt5 | PASS |
| sim vcs/std_regs/sv-sv/evt32_miss_hi | PASS |
| sim vcs/std_regs/sv-vhdl/default | PASS |
| sim vcs/std_regs/sv-vhdl/full | PASS |
| sim vcs/std_regs/sv-vhdl/nodma | PASS |
| sim vcs/std_regs/sv-vhdl/irq1_level | PASS |
| sim vcs/std_regs/sv-vhdl/irq1_sticky | PASS |
| sim vcs/std_regs/sv-vhdl/irq32_sticky | PASS |
| sim vcs/std_regs/sv-vhdl/irq32_level | PASS |
| sim vcs/std_regs/sv-vhdl/irq32_mixed | PASS |
| sim vcs/std_regs/sv-vhdl/fa | PASS |
| sim vcs/std_regs/sv-vhdl/halt_fe | PASS |
| sim vcs/std_regs/sv-vhdl/evt5 | PASS |
| sim vcs/std_regs/sv-vhdl/evt32_miss_hi | PASS |
| sim vcs_vhdl/std_regs/vhdl-vhdl/default | PASS |
| sim vcs_vhdl/std_regs/vhdl-vhdl/full | PASS |
| sim vcs_vhdl/std_regs/vhdl-vhdl/nodma | PASS |
| sim vcs_vhdl/std_regs/vhdl-vhdl/irq1_level | PASS |
| sim vcs_vhdl/std_regs/vhdl-vhdl/irq1_sticky | PASS |
| sim vcs_vhdl/std_regs/vhdl-vhdl/irq32_sticky | PASS |
| sim vcs_vhdl/std_regs/vhdl-vhdl/irq32_level | PASS |
| sim vcs_vhdl/std_regs/vhdl-vhdl/irq32_mixed | PASS |
| sim vcs_vhdl/std_regs/vhdl-vhdl/fa | PASS |
| sim vcs_vhdl/std_regs/vhdl-vhdl/halt_fe | PASS |
| sim vcs_vhdl/std_regs/vhdl-vhdl/evt5 | PASS |
| sim vcs_vhdl/std_regs/vhdl-vhdl/evt32_miss_hi | PASS |
| sim xcelium/std_regs/sv-sv/default | PASS |
| sim xcelium/std_regs/sv-sv/full | PASS |
| sim xcelium/std_regs/sv-sv/nodma | PASS |
| sim xcelium/std_regs/sv-sv/irq1_level | PASS |
| sim xcelium/std_regs/sv-sv/irq1_sticky | PASS |
| sim xcelium/std_regs/sv-sv/irq32_sticky | PASS |
| sim xcelium/std_regs/sv-sv/irq32_level | PASS |
| sim xcelium/std_regs/sv-sv/irq32_mixed | PASS |
| sim xcelium/std_regs/sv-sv/fa | PASS |
| sim xcelium/std_regs/sv-sv/halt_fe | PASS |
| sim xcelium/std_regs/sv-sv/evt5 | PASS |
| sim xcelium/std_regs/sv-sv/evt32_miss_hi | PASS |
| sim xcelium/std_regs/sv-vhdl/default | PASS |
| sim xcelium/std_regs/sv-vhdl/full | PASS |
| sim xcelium/std_regs/sv-vhdl/nodma | PASS |
| sim xcelium/std_regs/sv-vhdl/irq1_level | PASS |
| sim xcelium/std_regs/sv-vhdl/irq1_sticky | PASS |
| sim xcelium/std_regs/sv-vhdl/irq32_sticky | PASS |
| sim xcelium/std_regs/sv-vhdl/irq32_level | PASS |
| sim xcelium/std_regs/sv-vhdl/irq32_mixed | PASS |
| sim xcelium/std_regs/sv-vhdl/fa | PASS |
| sim xcelium/std_regs/sv-vhdl/halt_fe | PASS |
| sim xcelium/std_regs/sv-vhdl/evt5 | PASS |
| sim xcelium/std_regs/sv-vhdl/evt32_miss_hi | PASS |
| uvm xsim  (xvlog not in PATH) | SKIPPED |
| uvm-mutant xsim  (xvlog not in PATH) | SKIPPED |
| uvm vcs/std_regs/default/sv/std_random_test | PASS |
| uvm vcs/std_regs/default/sv/std_irq_test | PASS |
| uvm vcs/std_regs/default/sv/std_soft_test | PASS |
| uvm vcs/std_regs/default/sv/std_decode_test | PASS |
| uvm vcs/std_regs/default/sv/std_reset_test | PASS |
| uvm vcs/std_regs/default/vhdl/std_random_test | PASS |
| uvm vcs/std_regs/default/vhdl/std_irq_test | PASS |
| uvm vcs/std_regs/default/vhdl/std_soft_test | PASS |
| uvm vcs/std_regs/default/vhdl/std_decode_test | PASS |
| uvm vcs/std_regs/default/vhdl/std_reset_test | PASS |
| uvm vcs/std_regs/full/sv/std_random_test | PASS |
| uvm vcs/std_regs/full/sv/std_irq_test | PASS |
| uvm vcs/std_regs/full/sv/std_soft_test | PASS |
| uvm vcs/std_regs/full/sv/std_decode_test | PASS |
| uvm vcs/std_regs/full/sv/std_reset_test | PASS |
| uvm vcs/std_regs/full/vhdl/std_random_test | PASS |
| uvm vcs/std_regs/full/vhdl/std_irq_test | PASS |
| uvm vcs/std_regs/full/vhdl/std_soft_test | PASS |
| uvm vcs/std_regs/full/vhdl/std_decode_test | PASS |
| uvm vcs/std_regs/full/vhdl/std_reset_test | PASS |
| uvm vcs/std_regs/irq1_level/sv/std_random_test | PASS |
| uvm vcs/std_regs/irq1_level/sv/std_irq_test | PASS |
| uvm vcs/std_regs/irq1_level/sv/std_soft_test | PASS |
| uvm vcs/std_regs/irq1_level/sv/std_decode_test | PASS |
| uvm vcs/std_regs/irq1_level/sv/std_reset_test | PASS |
| uvm vcs/std_regs/irq1_level/vhdl/std_random_test | PASS |
| uvm vcs/std_regs/irq1_level/vhdl/std_irq_test | PASS |
| uvm vcs/std_regs/irq1_level/vhdl/std_soft_test | PASS |
| uvm vcs/std_regs/irq1_level/vhdl/std_decode_test | PASS |
| uvm vcs/std_regs/irq1_level/vhdl/std_reset_test | PASS |
| uvm vcs/std_regs/nodma/sv/std_random_test | PASS |
| uvm vcs/std_regs/nodma/sv/std_irq_test | PASS |
| uvm vcs/std_regs/nodma/sv/std_soft_test | PASS |
| uvm vcs/std_regs/nodma/sv/std_decode_test | PASS |
| uvm vcs/std_regs/nodma/sv/std_reset_test | PASS |
| uvm vcs/std_regs/nodma/vhdl/std_random_test | PASS |
| uvm vcs/std_regs/nodma/vhdl/std_irq_test | PASS |
| uvm vcs/std_regs/nodma/vhdl/std_soft_test | PASS |
| uvm vcs/std_regs/nodma/vhdl/std_decode_test | PASS |
| uvm vcs/std_regs/nodma/vhdl/std_reset_test | PASS |
| uvm-mutant vcs/std_regs/clear_wins  (killed by std_random_test, std_irq_test, std_soft_test, std_decode_test, std_reset_test) | PASS |
| uvm-mutant vcs/std_regs/ovf_not_pending  (killed by std_random_test, std_irq_test, std_soft_test, std_decode_test, std_reset_test) | PASS |
| uvm-mutant vcs/std_regs/soft_in_test_mode  (killed by std_soft_test) | PASS |
| uvm-mutant vcs/std_regs/params_writable_ok  (killed by std_random_test, std_irq_test, std_soft_test, std_decode_test, std_reset_test) | PASS |
| uvm-mutant vcs/std_regs/strobes_ignored  (killed by std_random_test, std_irq_test, std_soft_test, std_decode_test, std_reset_test) | PASS |
| uvm-mutant vcs/std_regs/evt_mask_ignored  (killed by std_random_test, std_irq_test, std_soft_test, std_decode_test, std_reset_test) | PASS |
| uvm-mutant vcs/std_regs/miss_clear_wins  (killed by std_random_test, std_irq_test, std_soft_test, std_reset_test) | PASS |
| uvm-mutant vcs/std_regs/irq_unregistered_en  (killed by std_random_test, std_irq_test, std_soft_test, std_decode_test, std_reset_test) | PASS |
| mutant std_regs/clear_wins  (formal killed (a_irq, a_rd_val, a_set_wins); sim vcs killed (FAIL [tb] 1160000: rd_val @3f4 = 00000000, model 00000008)) | PASS |
| mutant std_regs/ovf_not_pending  (formal killed (a_rd_val); sim vcs killed (FAIL [tb] 18280000: rd_val @3f7 = 00000078, model 00000058)) | PASS |
| mutant std_regs/soft_in_test_mode  (formal killed (a_irq, a_rd_val, a_soft); sim vcs killed (FAIL [tb] 1490000: soft_rst_o 1)) | PASS |
| mutant std_regs/params_writable_ok  (formal killed (a_wr_bad); sim vcs killed (FAIL [tb] 380000: wr_bad 0 @3f2)) | PASS |
| mutant std_regs/strobes_ignored  (formal killed (a_dma, a_err_en, a_freeze); sim vcs killed (FAIL [tb] 990000: dma_tx_en_o)) | PASS |
| mutant std_regs/evt_mask_ignored  (formal killed (a_evt_en, a_rd_val); sim vcs killed (FAIL [tb] 1840000: evt_en_o ffffffff, model 00000000)) | PASS |
| mutant std_regs/miss_clear_wins  (formal killed (a_rd_val); sim vcs killed (FAIL [tb] 1910000: rd_val @3f9 = 00000000, model ffffffff)) | PASS |
| mutant std_regs/irq_unregistered_en  (formal killed (a_irq); sim vcs killed (FAIL [tb] 2740000: irq_o 1, model 0)) | PASS |
| dc saed90 claude_std_regs_syn_fifo  cells 329, FFs 50, area 3494.707179, WNS +0.040 ns, dft_drc 0 violations, 50/50 scan-ready | PASS |
| dc saed90 claude_std_regs_syn_full  cells 898, FFs 154, area 10005.811141, WNS +0.010 ns, dft_drc 0 violations, 154/154 scan-ready | PASS |
| dc saed90 claude_std_regs_syn_fifo_vhdl  cells 357, FFs 50, area 3527.884796, WNS +0.010 ns, dft_drc 0 violations, 50/50 scan-ready | PASS |
| dc saed90 claude_std_regs_syn_full_vhdl  cells 888, FFs 154, area 9883.238351, WNS +0.020 ns, dft_drc 0 violations, 154/154 scan-ready | PASS |
| sta saed90 claude_std_regs_syn_fifo  setup +0.040 ns, hold +1.020 ns, violators 0 | PASS |
| sta saed90 claude_std_regs_syn_full  setup +0.010 ns, hold +0.940 ns, violators 0 | PASS |
| sta saed90 claude_std_regs_syn_fifo_vhdl  setup +0.010 ns, hold +1.120 ns, violators 0 | PASS |
| sta saed90 claude_std_regs_syn_full_vhdl  setup +0.020 ns, hold +0.920 ns, violators 0 | PASS |
| gls saed90 claude_std_regs_syn_fifo | PASS |
| gls saed90 claude_std_regs_syn_full | PASS |
| gls saed90 claude_std_regs_syn_fifo_vhdl | PASS |
| gls saed90 claude_std_regs_syn_full_vhdl | PASS |
| formal claude_std_regs_syn_default_sv  asserts 23/23 proven, covers 4/4 covered, 0 waived, 0 failing | PASS |
| formal claude_std_regs_syn_default_vhdl  asserts 23/23 proven, covers 4/4 covered, 0 waived, 0 failing | PASS |
| formal claude_std_regs_syn_irq_n32_sticky_lo21845_sticky_hi32768_has_freeze_act1_has_halt1_has_frame_err1_evt_n32_miss_lo65535_miss_hi65535_sv  asserts 48/48 proven, covers 6/6 covered, 0 waived, 0 failing | PASS |
| formal claude_std_regs_syn_irq_n32_sticky_lo21845_sticky_hi32768_has_freeze_act1_has_halt1_has_frame_err1_evt_n32_miss_lo65535_miss_hi65535_vhdl  asserts 48/48 proven, covers 6/6 covered, 0 waived, 0 failing | PASS |
| formal claude_std_regs_syn_irq_n1_sticky_lo0_sv  asserts 17/17 proven, covers 2/2 covered, 0 waived, 0 failing | PASS |
| formal claude_std_regs_syn_irq_n1_sticky_lo0_vhdl  asserts 17/17 proven, covers 2/2 covered, 0 waived, 0 failing | PASS |
| formal claude_std_regs_syn_has_dma0_evt_n5_miss_lo3_sv  asserts 23/23 proven, covers 5/5 covered, 0 waived, 0 failing | PASS |
| formal claude_std_regs_syn_has_dma0_evt_n5_miss_lo3_vhdl  asserts 23/23 proven, covers 5/5 covered, 0 waived, 0 failing | PASS |
| coverage std_regs/sv-sv/default  score 96.57 (target 90; line 100.00, cond 95.74, toggle 90.55, branch 100.00); urg 96.57, 0 waived, 22 open | PASS |
| coverage std_regs/sv-sv/evt32_miss_hi  score 97.28 (target 90; line 100.00, cond 95.77, toggle 93.35, branch 100.00); urg 97.28, 0 waived, 24 open | PASS |
| coverage std_regs/sv-sv/evt5  score 96.75 (target 90; line 100.00, cond 95.77, toggle 91.22, branch 100.00); urg 96.75, 0 waived, 22 open | PASS |
| coverage std_regs/sv-sv/fa  score 96.80 (target 90; line 100.00, cond 95.83, toggle 91.39, branch 100.00); urg 96.80, 0 waived, 18 open | PASS |
| coverage std_regs/sv-sv/full  score 98.05 (target 90; line 100.00, cond 98.14, toggle 94.08, branch 100.00); urg 98.05, 0 waived, 35 open | PASS |
| coverage std_regs/sv-sv/halt_fe  score 94.65 (target 90; line 100.00, cond 92.86, toggle 85.75, branch 100.00); urg 94.65, 0 waived, 33 open | PASS |
| coverage std_regs/sv-sv/irq1_level  score 96.56 (target 90; line 100.00, cond 95.92, toggle 90.33, branch 100.00); urg 96.56, 0 waived, 22 open | PASS |
| coverage std_regs/sv-sv/irq1_sticky  score 96.57 (target 90; line 100.00, cond 95.38, toggle 90.89, branch 100.00); urg 96.57, 0 waived, 20 open | PASS |
| coverage std_regs/sv-sv/irq32_level  score 94.68 (target 90; line 100.00, cond 95.62, toggle 83.11, branch 100.00); urg 94.68, 0 waived, 22 open | PASS |
| coverage std_regs/sv-sv/irq32_mixed  score 96.30 (target 90; line 100.00, cond 95.74, toggle 89.47, branch 100.00); urg 96.30, 0 waived, 82 open | PASS |
| coverage std_regs/sv-sv/irq32_sticky  score 97.60 (target 90; line 100.00, cond 95.68, toggle 94.72, branch 100.00); urg 97.60, 0 waived, 18 open | PASS |
| coverage std_regs/sv-sv/nodma  score 93.80 (target 90; line 100.00, cond 90.36, toggle 84.82, branch 100.00); urg 93.80, 0 waived, 42 open | PASS |
| coverage std_regs/sv-vhdl/default  score 97.45 (target 90; line 100.00, cond 100.00, toggle 89.82, branch 100.00); urg 85.07, 52 waived, 16 open | PASS |
| coverage std_regs/sv-vhdl/evt32_miss_hi  score 98.23 (target 90; line 100.00, cond 100.00, toggle 92.91, branch 100.00); urg 89.67, 49 waived, 18 open | PASS |
| coverage std_regs/sv-vhdl/evt5  score 97.64 (target 90; line 100.00, cond 100.00, toggle 90.57, branch 100.00); urg 87.01, 48 waived, 16 open | PASS |
| coverage std_regs/sv-vhdl/fa  score 97.68 (target 90; line 100.00, cond 100.00, toggle 90.72, branch 100.00); urg 85.61, 51 waived, 12 open | PASS |
| coverage std_regs/sv-vhdl/full  score 98.45 (target 90; line 100.00, cond 100.00, toggle 93.81, branch 100.00); urg 92.91, 79 waived, 32 open | PASS |
| coverage std_regs/sv-vhdl/halt_fe  score 96.43 (target 90; line 100.00, cond 100.00, toggle 85.71, branch 100.00); urg 80.96, 45 waived, 20 open | PASS |
| coverage std_regs/sv-vhdl/irq1_level  score 97.37 (target 90; line 100.00, cond 100.00, toggle 89.49, branch 100.00); urg 83.41, 56 waived, 16 open | PASS |
| coverage std_regs/sv-vhdl/irq1_sticky  score 97.53 (target 90; line 100.00, cond 100.00, toggle 90.10, branch 100.00); urg 84.96, 44 waived, 12 open | PASS |
| coverage std_regs/sv-vhdl/irq32_level  score 95.53 (target 90; line 100.00, cond 100.00, toggle 82.12, branch 100.00); urg 81.20, 56 waived, 16 open | PASS |
| coverage std_regs/sv-vhdl/irq32_mixed  score 97.23 (target 90; line 100.00, cond 100.00, toggle 88.91, branch 100.00); urg 85.29, 172 waived, 76 open | PASS |
| coverage std_regs/sv-vhdl/irq32_sticky  score 98.62 (target 90; line 100.00, cond 100.00, toggle 94.46, branch 100.00); urg 88.10, 44 waived, 12 open | PASS |
| coverage std_regs/sv-vhdl/nodma  score 96.20 (target 90; line 100.00, cond 100.00, toggle 84.78, branch 100.00); urg 78.02, 62 waived, 26 open | PASS |
| coverage std_regs/sv/claude_std_regs merged (12 runs)  score 96.88 (target 90; line 100.00, cond 94.98, toggle 92.53, branch 100.00) | PASS |
| coverage std_regs/vhdl/claude_std_regs merged (12 runs)  score 96.74 (target 90; line 100.00, cond 100.00, toggle 86.94, branch 100.00); 20 waived (in every run) | PASS |
