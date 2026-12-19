PASS

# IP/common Regression Report

**Generated:** 2026-12-18 20:12 on standard host (collect only: no runner was started), 0 min

**Overall Result:** PASS — 2143/2143 entries pass

Required flows on this host, stale-result guard and entry format: `verification/tools/regression_common.py`. SKIPPED entries (tool not on this host) are listed, not counted.

## Components

| Component | Entries | Pass | Result | Flows (pass/run) | Source (time) |
|---|---|---|---|---|---|
| skid_buffer | 118 | 118 | PASS | lint 10/10, synth 14/14, param-check 6/6, sim 35/35, uvm 50/50, uvm-mutant 3/3 | `verification/stream/results.log` (2026-12-07 20:32) |
| mst_if | 420 | 420 | PASS | lint 8/8, param-check 14/14, synth 24/24, sys 40/40, uvm 120/120, uvm-mutant 5/5, sim 209/209 | `verification/mst_if/results.log` (2026-12-18 20:12) |
| mem_if | 187 | 187 | PASS | lint 8/8 (+1 skipped), synth 24/24, sim 30/30, uvm 120/120, uvm-mutant 5/5 | `verification/mem_if/results.log` (2026-12-07 20:43) |
| ecc | 297 | 297 | PASS | lint 64/64, synth 68/68 (+4 skipped), param-check 4/4, sim 112/112 (+10 skipped), uvm 40/40, uvm-mutant 3/3, mutant 6/6 | `verification/ecc/results.log` (2026-12-18 18:19) |
| fifo_sync | 388 | 388 | PASS | lint 52/52, synth 64/64, param-check 12/12, sim 182/182, uvm 70/70, uvm-mutant 4/4, mutant 4/4 | `verification/fifo/results.log` (2026-12-18 18:46) |
| if_err | 530 | 530 | PASS | lint 64/64, synth 80/80, param-check 12/12, sim 224/224, uvm 128/128, uvm-mutant 11/11, mutant 11/11 | `verification/if_err/results.log` (2026-12-18 19:29) |
| std_regs | 203 | 203 | PASS | lint 24/24, synth 32/32, param-check 7/7, sim 84/84, uvm 40/40, uvm-mutant 8/8, mutant 8/8 | `verification/std_regs/results.log` (2026-12-18 19:47) |

## All Entries

### skid_buffer

Run: `verify_stream.py --sim local --lint --fpga --uvm  (2026-12-07 20:32)`

| Entry | Result |
|---|---|
| lint verilator claude_skid_buffer/default | PASS |
| lint ghdl claude_skid_buffer/default | PASS |
| synth yosys claude_skid_buffer/default (sv) | PASS |
| synth yosys+ghdl claude_skid_buffer/default (vhdl) | PASS |
| lint verilator claude_skid_buffer/dw1_uw0 | PASS |
| lint ghdl claude_skid_buffer/dw1_uw0 | PASS |
| synth yosys claude_skid_buffer/dw1_uw0 (sv) | PASS |
| synth yosys+ghdl claude_skid_buffer/dw1_uw0 (vhdl) | PASS |
| lint verilator claude_skid_buffer/keep | PASS |
| lint ghdl claude_skid_buffer/keep | PASS |
| synth yosys claude_skid_buffer/keep (sv) | PASS |
| synth yosys+ghdl claude_skid_buffer/keep (vhdl) | PASS |
| lint verilator claude_skid_buffer/dw128 | PASS |
| lint ghdl claude_skid_buffer/dw128 | PASS |
| synth yosys claude_skid_buffer/dw128 (sv) | PASS |
| synth yosys+ghdl claude_skid_buffer/dw128 (vhdl) | PASS |
| lint verilator claude_skid_buffer/reg0 | PASS |
| lint ghdl claude_skid_buffer/reg0 | PASS |
| synth yosys claude_skid_buffer/reg0 (sv) | PASS |
| synth yosys+ghdl claude_skid_buffer/reg0 (vhdl) | PASS |
| param-check claude_skid_buffer DW=4097 | PASS |
| param-check claude_skid_buffer UW=65 | PASS |
| param-check claude_skid_buffer IW=17 | PASS |
| param-check claude_skid_buffer HAS_KEEP=2 | PASS |
| param-check claude_skid_buffer DW=12,HAS_KEEP=1 | PASS |
| param-check claude_skid_buffer REG=2 | PASS |
| synth vivado claude_skid_buffer (sv) | PASS |
| synth quartus claude_skid_buffer (sv) | PASS |
| synth vivado claude_skid_buffer (vhdl) | PASS |
| synth quartus claude_skid_buffer (vhdl) | PASS |
| sim icarus/skid_buffer/sv-sv/default  (tests + vectors) | PASS |
| sim icarus/skid_buffer/sv-sv/dw1_uw0  (tests + vectors) | PASS |
| sim icarus/skid_buffer/sv-sv/keep  (tests + vectors) | PASS |
| sim icarus/skid_buffer/sv-sv/dw128  (tests + vectors) | PASS |
| sim icarus/skid_buffer/sv-sv/reg0  (tests + vectors) | PASS |
| sim verilator/skid_buffer/sv-sv/default  (tests + vectors) | PASS |
| sim verilator/skid_buffer/sv-sv/dw1_uw0  (tests + vectors) | PASS |
| sim verilator/skid_buffer/sv-sv/keep  (tests + vectors) | PASS |
| sim verilator/skid_buffer/sv-sv/dw128  (tests + vectors) | PASS |
| sim verilator/skid_buffer/sv-sv/reg0  (tests + vectors) | PASS |
| sim ghdl/skid_buffer/vhdl-vhdl/default  (tests + vectors) | PASS |
| sim ghdl/skid_buffer/vhdl-vhdl/dw1_uw0  (tests + vectors) | PASS |
| sim ghdl/skid_buffer/vhdl-vhdl/keep  (tests + vectors) | PASS |
| sim ghdl/skid_buffer/vhdl-vhdl/dw128  (tests + vectors) | PASS |
| sim ghdl/skid_buffer/vhdl-vhdl/reg0  (tests + vectors) | PASS |
| sim xsim/skid_buffer/sv-sv/default  (tests + vectors) | PASS |
| sim xsim/skid_buffer/sv-sv/dw1_uw0  (tests + vectors) | PASS |
| sim xsim/skid_buffer/sv-sv/keep  (tests + vectors) | PASS |
| sim xsim/skid_buffer/sv-sv/dw128  (tests + vectors) | PASS |
| sim xsim/skid_buffer/sv-sv/reg0  (tests + vectors) | PASS |
| sim xsim/skid_buffer/sv-vhdl/default  (tests + vectors) | PASS |
| sim xsim/skid_buffer/sv-vhdl/dw1_uw0  (tests + vectors) | PASS |
| sim xsim/skid_buffer/sv-vhdl/keep  (tests + vectors) | PASS |
| sim xsim/skid_buffer/sv-vhdl/dw128  (tests + vectors) | PASS |
| sim xsim/skid_buffer/sv-vhdl/reg0  (tests + vectors) | PASS |
| sim modelsim/skid_buffer/sv-sv/default  (tests + vectors) | PASS |
| sim modelsim/skid_buffer/sv-sv/dw1_uw0  (tests + vectors) | PASS |
| sim modelsim/skid_buffer/sv-sv/keep  (tests + vectors) | PASS |
| sim modelsim/skid_buffer/sv-sv/dw128  (tests + vectors) | PASS |
| sim modelsim/skid_buffer/sv-sv/reg0  (tests + vectors) | PASS |
| sim modelsim/skid_buffer/sv-vhdl/default  (tests + vectors) | PASS |
| sim modelsim/skid_buffer/sv-vhdl/dw1_uw0  (tests + vectors) | PASS |
| sim modelsim/skid_buffer/sv-vhdl/keep  (tests + vectors) | PASS |
| sim modelsim/skid_buffer/sv-vhdl/dw128  (tests + vectors) | PASS |
| sim modelsim/skid_buffer/sv-vhdl/reg0  (tests + vectors) | PASS |
| uvm xsim/skid_buffer/default/sv/skid_random_test | PASS |
| uvm xsim/skid_buffer/default/sv/skid_full_rate_test | PASS |
| uvm xsim/skid_buffer/default/sv/skid_backpressure_test | PASS |
| uvm xsim/skid_buffer/default/sv/skid_ready_toggle_test | PASS |
| uvm xsim/skid_buffer/default/sv/skid_reset_test | PASS |
| uvm xsim/skid_buffer/default/vhdl/skid_random_test | PASS |
| uvm xsim/skid_buffer/default/vhdl/skid_full_rate_test | PASS |
| uvm xsim/skid_buffer/default/vhdl/skid_backpressure_test | PASS |
| uvm xsim/skid_buffer/default/vhdl/skid_ready_toggle_test | PASS |
| uvm xsim/skid_buffer/default/vhdl/skid_reset_test | PASS |
| uvm xsim/skid_buffer/dw1_uw0/sv/skid_random_test | PASS |
| uvm xsim/skid_buffer/dw1_uw0/sv/skid_full_rate_test | PASS |
| uvm xsim/skid_buffer/dw1_uw0/sv/skid_backpressure_test | PASS |
| uvm xsim/skid_buffer/dw1_uw0/sv/skid_ready_toggle_test | PASS |
| uvm xsim/skid_buffer/dw1_uw0/sv/skid_reset_test | PASS |
| uvm xsim/skid_buffer/dw1_uw0/vhdl/skid_random_test | PASS |
| uvm xsim/skid_buffer/dw1_uw0/vhdl/skid_full_rate_test | PASS |
| uvm xsim/skid_buffer/dw1_uw0/vhdl/skid_backpressure_test | PASS |
| uvm xsim/skid_buffer/dw1_uw0/vhdl/skid_ready_toggle_test | PASS |
| uvm xsim/skid_buffer/dw1_uw0/vhdl/skid_reset_test | PASS |
| uvm xsim/skid_buffer/keep/sv/skid_random_test | PASS |
| uvm xsim/skid_buffer/keep/sv/skid_full_rate_test | PASS |
| uvm xsim/skid_buffer/keep/sv/skid_backpressure_test | PASS |
| uvm xsim/skid_buffer/keep/sv/skid_ready_toggle_test | PASS |
| uvm xsim/skid_buffer/keep/sv/skid_reset_test | PASS |
| uvm xsim/skid_buffer/keep/vhdl/skid_random_test | PASS |
| uvm xsim/skid_buffer/keep/vhdl/skid_full_rate_test | PASS |
| uvm xsim/skid_buffer/keep/vhdl/skid_backpressure_test | PASS |
| uvm xsim/skid_buffer/keep/vhdl/skid_ready_toggle_test | PASS |
| uvm xsim/skid_buffer/keep/vhdl/skid_reset_test | PASS |
| uvm xsim/skid_buffer/dw128/sv/skid_random_test | PASS |
| uvm xsim/skid_buffer/dw128/sv/skid_full_rate_test | PASS |
| uvm xsim/skid_buffer/dw128/sv/skid_backpressure_test | PASS |
| uvm xsim/skid_buffer/dw128/sv/skid_ready_toggle_test | PASS |
| uvm xsim/skid_buffer/dw128/sv/skid_reset_test | PASS |
| uvm xsim/skid_buffer/dw128/vhdl/skid_random_test | PASS |
| uvm xsim/skid_buffer/dw128/vhdl/skid_full_rate_test | PASS |
| uvm xsim/skid_buffer/dw128/vhdl/skid_backpressure_test | PASS |
| uvm xsim/skid_buffer/dw128/vhdl/skid_ready_toggle_test | PASS |
| uvm xsim/skid_buffer/dw128/vhdl/skid_reset_test | PASS |
| uvm xsim/skid_buffer/reg0/sv/skid_random_test | PASS |
| uvm xsim/skid_buffer/reg0/sv/skid_full_rate_test | PASS |
| uvm xsim/skid_buffer/reg0/sv/skid_backpressure_test | PASS |
| uvm xsim/skid_buffer/reg0/sv/skid_ready_toggle_test | PASS |
| uvm xsim/skid_buffer/reg0/sv/skid_reset_test | PASS |
| uvm xsim/skid_buffer/reg0/vhdl/skid_random_test | PASS |
| uvm xsim/skid_buffer/reg0/vhdl/skid_full_rate_test | PASS |
| uvm xsim/skid_buffer/reg0/vhdl/skid_backpressure_test | PASS |
| uvm xsim/skid_buffer/reg0/vhdl/skid_ready_toggle_test | PASS |
| uvm xsim/skid_buffer/reg0/vhdl/skid_reset_test | PASS |
| uvm-mutant xsim/skid_buffer/ready_decode  (killed by skid_random_test, skid_backpressure_test, skid_ready_toggle_test, skid_reset_test) | PASS |
| uvm-mutant xsim/skid_buffer/skid_not_first  (killed by skid_random_test, skid_backpressure_test, skid_ready_toggle_test, skid_reset_test) | PASS |
| uvm-mutant xsim/skid_buffer/tlast_wrong_entry  (killed by skid_random_test, skid_full_rate_test, skid_backpressure_test, skid_ready_toggle_test, skid_reset_test) | PASS |

### mst_if

Run: `verify_mst_if.py --sim local --lint --fpga --sys --uvm --jobs 6  (2026-12-18 20:12)`

| Entry | Result |
|---|---|
| lint verilator claude_apb_mst_if | PASS |
| lint ghdl claude_apb_mst_if | PASS |
| param-check claude_apb_mst_if DATA_W=12 | PASS |
| param-check claude_apb_mst_if DATA_W=64 | PASS |
| param-check claude_apb_mst_if ADDR_W=33 | PASS |
| synth yosys claude_apb_mst_if (sv) | PASS |
| synth yosys+ghdl claude_apb_mst_if (vhdl) | PASS |
| lint verilator claude_ahb_mst_if | PASS |
| lint ghdl claude_ahb_mst_if | PASS |
| param-check claude_ahb_mst_if DATA_W=24 | PASS |
| param-check claude_ahb_mst_if DATA_W=2048 | PASS |
| param-check claude_ahb_mst_if ADDR_W=65 | PASS |
| param-check claude_ahb_mst_if HAS_HWSTRB=2 | PASS |
| synth yosys claude_ahb_mst_if (sv) | PASS |
| synth yosys+ghdl claude_ahb_mst_if (vhdl) | PASS |
| lint verilator claude_axi4l_mst_if | PASS |
| lint ghdl claude_axi4l_mst_if | PASS |
| param-check claude_axi4l_mst_if DATA_W=16 | PASS |
| param-check claude_axi4l_mst_if DATA_W=128 | PASS |
| param-check claude_axi4l_mst_if ADDR_W=65 | PASS |
| synth yosys claude_axi4l_mst_if (sv) | PASS |
| synth yosys+ghdl claude_axi4l_mst_if (vhdl) | PASS |
| lint verilator claude_wb_mst_if | PASS |
| lint ghdl claude_wb_mst_if | PASS |
| param-check claude_wb_mst_if DATA_W=24 | PASS |
| param-check claude_wb_mst_if DATA_W=128 | PASS |
| param-check claude_wb_mst_if ADDR_W=65 | PASS |
| param-check claude_wb_mst_if MAX_RETRY=256 | PASS |
| synth yosys claude_wb_mst_if (sv) | PASS |
| synth yosys+ghdl claude_wb_mst_if (vhdl) | PASS |
| synth vivado claude_apb_mst_if (sv) | PASS |
| synth quartus claude_apb_mst_if (sv) | PASS |
| synth vivado claude_apb_mst_if (vhdl) | PASS |
| synth quartus claude_apb_mst_if (vhdl) | PASS |
| synth vivado claude_ahb_mst_if (sv) | PASS |
| synth quartus claude_ahb_mst_if (sv) | PASS |
| synth vivado claude_ahb_mst_if (vhdl) | PASS |
| synth quartus claude_ahb_mst_if (vhdl) | PASS |
| synth vivado claude_axi4l_mst_if (sv) | PASS |
| synth quartus claude_axi4l_mst_if (sv) | PASS |
| synth vivado claude_axi4l_mst_if (vhdl) | PASS |
| synth quartus claude_axi4l_mst_if (vhdl) | PASS |
| synth vivado claude_wb_mst_if (sv) | PASS |
| synth quartus claude_wb_mst_if (sv) | PASS |
| synth vivado claude_wb_mst_if (vhdl) | PASS |
| synth quartus claude_wb_mst_if (vhdl) | PASS |
| sys icarus/apb/adapters-sv_bus_matrix-sv | PASS |
| sys icarus/ahb/adapters-sv_bus_matrix-sv | PASS |
| sys icarus/axi4l/adapters-sv_bus_matrix-sv | PASS |
| sys icarus/wb/adapters-sv_bus_matrix-sv | PASS |
| sys verilator/apb/adapters-sv_bus_matrix-sv | PASS |
| sys verilator/ahb/adapters-sv_bus_matrix-sv | PASS |
| sys verilator/axi4l/adapters-sv_bus_matrix-sv | PASS |
| sys verilator/wb/adapters-sv_bus_matrix-sv | PASS |
| sys xsim/apb/adapters-sv_bus_matrix-sv | PASS |
| sys xsim/apb/adapters-vhdl_bus_matrix-vhdl | PASS |
| sys xsim/apb/adapters-sv_bus_matrix-vhdl | PASS |
| sys xsim/apb/adapters-vhdl_bus_matrix-sv | PASS |
| sys xsim/ahb/adapters-sv_bus_matrix-sv | PASS |
| sys xsim/ahb/adapters-vhdl_bus_matrix-vhdl | PASS |
| sys xsim/ahb/adapters-sv_bus_matrix-vhdl | PASS |
| sys xsim/ahb/adapters-vhdl_bus_matrix-sv | PASS |
| sys xsim/axi4l/adapters-sv_bus_matrix-sv | PASS |
| sys xsim/axi4l/adapters-vhdl_bus_matrix-vhdl | PASS |
| sys xsim/axi4l/adapters-sv_bus_matrix-vhdl | PASS |
| sys xsim/axi4l/adapters-vhdl_bus_matrix-sv | PASS |
| sys xsim/wb/adapters-sv_bus_matrix-sv | PASS |
| sys xsim/wb/adapters-vhdl_bus_matrix-vhdl | PASS |
| sys xsim/wb/adapters-sv_bus_matrix-vhdl | PASS |
| sys xsim/wb/adapters-vhdl_bus_matrix-sv | PASS |
| sys modelsim/apb/adapters-sv_bus_matrix-sv | PASS |
| sys modelsim/apb/adapters-vhdl_bus_matrix-vhdl | PASS |
| sys modelsim/apb/adapters-sv_bus_matrix-vhdl | PASS |
| sys modelsim/apb/adapters-vhdl_bus_matrix-sv | PASS |
| sys modelsim/ahb/adapters-sv_bus_matrix-sv | PASS |
| sys modelsim/ahb/adapters-vhdl_bus_matrix-vhdl | PASS |
| sys modelsim/ahb/adapters-sv_bus_matrix-vhdl | PASS |
| sys modelsim/ahb/adapters-vhdl_bus_matrix-sv | PASS |
| sys modelsim/axi4l/adapters-sv_bus_matrix-sv | PASS |
| sys modelsim/axi4l/adapters-vhdl_bus_matrix-vhdl | PASS |
| sys modelsim/axi4l/adapters-sv_bus_matrix-vhdl | PASS |
| sys modelsim/axi4l/adapters-vhdl_bus_matrix-sv | PASS |
| sys modelsim/wb/adapters-sv_bus_matrix-sv | PASS |
| sys modelsim/wb/adapters-vhdl_bus_matrix-vhdl | PASS |
| sys modelsim/wb/adapters-sv_bus_matrix-vhdl | PASS |
| sys modelsim/wb/adapters-vhdl_bus_matrix-sv | PASS |
| uvm xsim/mst_if/apb/w32/sv/mst_rw_test | PASS |
| uvm xsim/mst_if/apb/w32/sv/mst_random_test | PASS |
| uvm xsim/mst_if/apb/w32/sv/mst_error_test | PASS |
| uvm xsim/mst_if/apb/w32/sv/mst_stall_test | PASS |
| uvm xsim/mst_if/apb/w32/sv/mst_b2b_test | PASS |
| uvm xsim/mst_if/apb/w32/vhdl/mst_rw_test | PASS |
| uvm xsim/mst_if/apb/w32/vhdl/mst_random_test | PASS |
| uvm xsim/mst_if/apb/w32/vhdl/mst_error_test | PASS |
| uvm xsim/mst_if/apb/w32/vhdl/mst_stall_test | PASS |
| uvm xsim/mst_if/apb/w32/vhdl/mst_b2b_test | PASS |
| uvm xsim/mst_if/apb/w16/sv/mst_rw_test | PASS |
| uvm xsim/mst_if/apb/w16/sv/mst_random_test | PASS |
| uvm xsim/mst_if/apb/w16/sv/mst_error_test | PASS |
| uvm xsim/mst_if/apb/w16/sv/mst_stall_test | PASS |
| uvm xsim/mst_if/apb/w16/sv/mst_b2b_test | PASS |
| uvm xsim/mst_if/apb/w16/vhdl/mst_rw_test | PASS |
| uvm xsim/mst_if/apb/w16/vhdl/mst_random_test | PASS |
| uvm xsim/mst_if/apb/w16/vhdl/mst_error_test | PASS |
| uvm xsim/mst_if/apb/w16/vhdl/mst_stall_test | PASS |
| uvm xsim/mst_if/apb/w16/vhdl/mst_b2b_test | PASS |
| uvm xsim/mst_if/apb/w8/sv/mst_rw_test | PASS |
| uvm xsim/mst_if/apb/w8/sv/mst_random_test | PASS |
| uvm xsim/mst_if/apb/w8/sv/mst_error_test | PASS |
| uvm xsim/mst_if/apb/w8/sv/mst_stall_test | PASS |
| uvm xsim/mst_if/apb/w8/sv/mst_b2b_test | PASS |
| uvm xsim/mst_if/apb/w8/vhdl/mst_rw_test | PASS |
| uvm xsim/mst_if/apb/w8/vhdl/mst_random_test | PASS |
| uvm xsim/mst_if/apb/w8/vhdl/mst_error_test | PASS |
| uvm xsim/mst_if/apb/w8/vhdl/mst_stall_test | PASS |
| uvm xsim/mst_if/apb/w8/vhdl/mst_b2b_test | PASS |
| uvm xsim/mst_if/ahb/w32/sv/mst_rw_test | PASS |
| uvm xsim/mst_if/ahb/w32/sv/mst_random_test | PASS |
| uvm xsim/mst_if/ahb/w32/sv/mst_error_test | PASS |
| uvm xsim/mst_if/ahb/w32/sv/mst_stall_test | PASS |
| uvm xsim/mst_if/ahb/w32/sv/mst_b2b_test | PASS |
| uvm xsim/mst_if/ahb/w32/vhdl/mst_rw_test | PASS |
| uvm xsim/mst_if/ahb/w32/vhdl/mst_random_test | PASS |
| uvm xsim/mst_if/ahb/w32/vhdl/mst_error_test | PASS |
| uvm xsim/mst_if/ahb/w32/vhdl/mst_stall_test | PASS |
| uvm xsim/mst_if/ahb/w32/vhdl/mst_b2b_test | PASS |
| uvm xsim/mst_if/ahb/w16/sv/mst_rw_test | PASS |
| uvm xsim/mst_if/ahb/w16/sv/mst_random_test | PASS |
| uvm xsim/mst_if/ahb/w16/sv/mst_error_test | PASS |
| uvm xsim/mst_if/ahb/w16/sv/mst_stall_test | PASS |
| uvm xsim/mst_if/ahb/w16/sv/mst_b2b_test | PASS |
| uvm xsim/mst_if/ahb/w16/vhdl/mst_rw_test | PASS |
| uvm xsim/mst_if/ahb/w16/vhdl/mst_random_test | PASS |
| uvm xsim/mst_if/ahb/w16/vhdl/mst_error_test | PASS |
| uvm xsim/mst_if/ahb/w16/vhdl/mst_stall_test | PASS |
| uvm xsim/mst_if/ahb/w16/vhdl/mst_b2b_test | PASS |
| uvm xsim/mst_if/ahb/w8/sv/mst_rw_test | PASS |
| uvm xsim/mst_if/ahb/w8/sv/mst_random_test | PASS |
| uvm xsim/mst_if/ahb/w8/sv/mst_error_test | PASS |
| uvm xsim/mst_if/ahb/w8/sv/mst_stall_test | PASS |
| uvm xsim/mst_if/ahb/w8/sv/mst_b2b_test | PASS |
| uvm xsim/mst_if/ahb/w8/vhdl/mst_rw_test | PASS |
| uvm xsim/mst_if/ahb/w8/vhdl/mst_random_test | PASS |
| uvm xsim/mst_if/ahb/w8/vhdl/mst_error_test | PASS |
| uvm xsim/mst_if/ahb/w8/vhdl/mst_stall_test | PASS |
| uvm xsim/mst_if/ahb/w8/vhdl/mst_b2b_test | PASS |
| uvm xsim/mst_if/ahb/w32_nohwstrb/sv/mst_rw_test | PASS |
| uvm xsim/mst_if/ahb/w32_nohwstrb/sv/mst_random_test | PASS |
| uvm xsim/mst_if/ahb/w32_nohwstrb/sv/mst_error_test | PASS |
| uvm xsim/mst_if/ahb/w32_nohwstrb/sv/mst_stall_test | PASS |
| uvm xsim/mst_if/ahb/w32_nohwstrb/sv/mst_b2b_test | PASS |
| uvm xsim/mst_if/ahb/w32_nohwstrb/vhdl/mst_rw_test | PASS |
| uvm xsim/mst_if/ahb/w32_nohwstrb/vhdl/mst_random_test | PASS |
| uvm xsim/mst_if/ahb/w32_nohwstrb/vhdl/mst_error_test | PASS |
| uvm xsim/mst_if/ahb/w32_nohwstrb/vhdl/mst_stall_test | PASS |
| uvm xsim/mst_if/ahb/w32_nohwstrb/vhdl/mst_b2b_test | PASS |
| uvm xsim/mst_if/axi4l/w32/sv/mst_rw_test | PASS |
| uvm xsim/mst_if/axi4l/w32/sv/mst_random_test | PASS |
| uvm xsim/mst_if/axi4l/w32/sv/mst_error_test | PASS |
| uvm xsim/mst_if/axi4l/w32/sv/mst_stall_test | PASS |
| uvm xsim/mst_if/axi4l/w32/sv/mst_b2b_test | PASS |
| uvm xsim/mst_if/axi4l/w32/vhdl/mst_rw_test | PASS |
| uvm xsim/mst_if/axi4l/w32/vhdl/mst_random_test | PASS |
| uvm xsim/mst_if/axi4l/w32/vhdl/mst_error_test | PASS |
| uvm xsim/mst_if/axi4l/w32/vhdl/mst_stall_test | PASS |
| uvm xsim/mst_if/axi4l/w32/vhdl/mst_b2b_test | PASS |
| uvm xsim/mst_if/axi4l/w64/sv/mst_rw_test | PASS |
| uvm xsim/mst_if/axi4l/w64/sv/mst_random_test | PASS |
| uvm xsim/mst_if/axi4l/w64/sv/mst_error_test | PASS |
| uvm xsim/mst_if/axi4l/w64/sv/mst_stall_test | PASS |
| uvm xsim/mst_if/axi4l/w64/sv/mst_b2b_test | PASS |
| uvm xsim/mst_if/axi4l/w64/vhdl/mst_rw_test | PASS |
| uvm xsim/mst_if/axi4l/w64/vhdl/mst_random_test | PASS |
| uvm xsim/mst_if/axi4l/w64/vhdl/mst_error_test | PASS |
| uvm xsim/mst_if/axi4l/w64/vhdl/mst_stall_test | PASS |
| uvm xsim/mst_if/axi4l/w64/vhdl/mst_b2b_test | PASS |
| uvm xsim/mst_if/wb/w32/sv/mst_rw_test | PASS |
| uvm xsim/mst_if/wb/w32/sv/mst_random_test | PASS |
| uvm xsim/mst_if/wb/w32/sv/mst_error_test | PASS |
| uvm xsim/mst_if/wb/w32/sv/mst_stall_test | PASS |
| uvm xsim/mst_if/wb/w32/sv/mst_b2b_test | PASS |
| uvm xsim/mst_if/wb/w32/vhdl/mst_rw_test | PASS |
| uvm xsim/mst_if/wb/w32/vhdl/mst_random_test | PASS |
| uvm xsim/mst_if/wb/w32/vhdl/mst_error_test | PASS |
| uvm xsim/mst_if/wb/w32/vhdl/mst_stall_test | PASS |
| uvm xsim/mst_if/wb/w32/vhdl/mst_b2b_test | PASS |
| uvm xsim/mst_if/wb/w16/sv/mst_rw_test | PASS |
| uvm xsim/mst_if/wb/w16/sv/mst_random_test | PASS |
| uvm xsim/mst_if/wb/w16/sv/mst_error_test | PASS |
| uvm xsim/mst_if/wb/w16/sv/mst_stall_test | PASS |
| uvm xsim/mst_if/wb/w16/sv/mst_b2b_test | PASS |
| uvm xsim/mst_if/wb/w16/vhdl/mst_rw_test | PASS |
| uvm xsim/mst_if/wb/w16/vhdl/mst_random_test | PASS |
| uvm xsim/mst_if/wb/w16/vhdl/mst_error_test | PASS |
| uvm xsim/mst_if/wb/w16/vhdl/mst_stall_test | PASS |
| uvm xsim/mst_if/wb/w16/vhdl/mst_b2b_test | PASS |
| uvm xsim/mst_if/wb/w8/sv/mst_rw_test | PASS |
| uvm xsim/mst_if/wb/w8/sv/mst_random_test | PASS |
| uvm xsim/mst_if/wb/w8/sv/mst_error_test | PASS |
| uvm xsim/mst_if/wb/w8/sv/mst_stall_test | PASS |
| uvm xsim/mst_if/wb/w8/sv/mst_b2b_test | PASS |
| uvm xsim/mst_if/wb/w8/vhdl/mst_rw_test | PASS |
| uvm xsim/mst_if/wb/w8/vhdl/mst_random_test | PASS |
| uvm xsim/mst_if/wb/w8/vhdl/mst_error_test | PASS |
| uvm xsim/mst_if/wb/w8/vhdl/mst_stall_test | PASS |
| uvm xsim/mst_if/wb/w8/vhdl/mst_b2b_test | PASS |
| uvm-mutant xsim/mst_if/apb_pslverr_dropped  (killed by mst_random_test, mst_error_test, mst_stall_test, mst_b2b_test) | PASS |
| uvm-mutant xsim/mst_if/apb_paddr_bit5  (killed by mst_rw_test, mst_random_test, mst_error_test, mst_stall_test, mst_b2b_test) | PASS |
| uvm-mutant xsim/mst_if/ahb_rule8_removed  (killed by mst_random_test, mst_error_test, mst_stall_test, mst_b2b_test) | PASS |
| uvm-mutant xsim/mst_if/axi4l_err_from_rresp0  (killed by mst_random_test, mst_error_test, mst_stall_test, mst_b2b_test) | PASS |
| uvm-mutant xsim/mst_if/wb_err_dropped  (killed by mst_random_test, mst_error_test, mst_stall_test, mst_b2b_test) | PASS |
| sim icarus/apb/sv-sv/w32 | PASS |
| sim icarus/apb/sv-sv/w16 | PASS |
| sim icarus/apb/sv-sv/w8 | PASS |
| sim icarus/ahb/sv-sv/w32_has_hwstrb1_has_hnonsec1 | PASS |
| sim icarus/ahb/sv-sv/w16_has_hwstrb1_has_hnonsec1 | PASS |
| sim icarus/ahb/sv-sv/w8_has_hwstrb1_has_hnonsec1 | PASS |
| sim icarus/ahb/sv-sv/w32_has_hwstrb0_has_hnonsec0 | PASS |
| sim icarus/ahb/sv-sv/w16_has_hwstrb0_has_hnonsec0 | PASS |
| sim icarus/ahb/sv-sv/w8_has_hwstrb0_has_hnonsec0 | PASS |
| sim icarus/axi4l/sv-sv/w32 | PASS |
| sim icarus/axi4l/sv-sv/w64 | PASS |
| sim icarus/wb/sv-sv/w32_max_retry4 | PASS |
| sim icarus/wb/sv-sv/w16_max_retry4 | PASS |
| sim icarus/wb/sv-sv/w8_max_retry4 | PASS |
| sim icarus/wb/sv-sv/w64_max_retry4 | PASS |
| sim icarus/wb/sv-sv/w32_max_retry0 | PASS |
| sim icarus/wb/sv-sv/w16_max_retry0 | PASS |
| sim icarus/wb/sv-sv/w8_max_retry0 | PASS |
| sim icarus/wb/sv-sv/w64_max_retry0 | PASS |
| sim verilator/apb/sv-sv/w32 | PASS |
| sim verilator/apb/sv-sv/w16 | PASS |
| sim verilator/apb/sv-sv/w8 | PASS |
| sim verilator/ahb/sv-sv/w32_has_hwstrb1_has_hnonsec1 | PASS |
| sim verilator/ahb/sv-sv/w16_has_hwstrb1_has_hnonsec1 | PASS |
| sim verilator/ahb/sv-sv/w8_has_hwstrb1_has_hnonsec1 | PASS |
| sim verilator/ahb/sv-sv/w32_has_hwstrb0_has_hnonsec0 | PASS |
| sim verilator/ahb/sv-sv/w16_has_hwstrb0_has_hnonsec0 | PASS |
| sim verilator/ahb/sv-sv/w8_has_hwstrb0_has_hnonsec0 | PASS |
| sim verilator/axi4l/sv-sv/w32 | PASS |
| sim verilator/axi4l/sv-sv/w64 | PASS |
| sim verilator/wb/sv-sv/w32_max_retry4 | PASS |
| sim verilator/wb/sv-sv/w16_max_retry4 | PASS |
| sim verilator/wb/sv-sv/w8_max_retry4 | PASS |
| sim verilator/wb/sv-sv/w64_max_retry4 | PASS |
| sim verilator/wb/sv-sv/w32_max_retry0 | PASS |
| sim verilator/wb/sv-sv/w16_max_retry0 | PASS |
| sim verilator/wb/sv-sv/w8_max_retry0 | PASS |
| sim verilator/wb/sv-sv/w64_max_retry0 | PASS |
| sim ghdl/apb/vhdl-vhdl/w32 | PASS |
| sim ghdl/apb/vhdl-vhdl/w16 | PASS |
| sim ghdl/apb/vhdl-vhdl/w8 | PASS |
| sim ghdl/ahb/vhdl-vhdl/w32_has_hwstrb1_has_hnonsec1 | PASS |
| sim ghdl/ahb/vhdl-vhdl/w16_has_hwstrb1_has_hnonsec1 | PASS |
| sim ghdl/ahb/vhdl-vhdl/w8_has_hwstrb1_has_hnonsec1 | PASS |
| sim ghdl/ahb/vhdl-vhdl/w32_has_hwstrb0_has_hnonsec0 | PASS |
| sim ghdl/ahb/vhdl-vhdl/w16_has_hwstrb0_has_hnonsec0 | PASS |
| sim ghdl/ahb/vhdl-vhdl/w8_has_hwstrb0_has_hnonsec0 | PASS |
| sim ghdl/axi4l/vhdl-vhdl/w32 | PASS |
| sim ghdl/axi4l/vhdl-vhdl/w64 | PASS |
| sim ghdl/wb/vhdl-vhdl/w32_max_retry4 | PASS |
| sim ghdl/wb/vhdl-vhdl/w16_max_retry4 | PASS |
| sim ghdl/wb/vhdl-vhdl/w8_max_retry4 | PASS |
| sim ghdl/wb/vhdl-vhdl/w64_max_retry4 | PASS |
| sim ghdl/wb/vhdl-vhdl/w32_max_retry0 | PASS |
| sim ghdl/wb/vhdl-vhdl/w16_max_retry0 | PASS |
| sim ghdl/wb/vhdl-vhdl/w8_max_retry0 | PASS |
| sim ghdl/wb/vhdl-vhdl/w64_max_retry0 | PASS |
| sim xsim/apb/sv-sv/w32 | PASS |
| sim xsim/apb/sv-sv/w16 | PASS |
| sim xsim/apb/sv-sv/w8 | PASS |
| sim xsim/apb/sv-vhdl/w32 | PASS |
| sim xsim/apb/sv-vhdl/w16 | PASS |
| sim xsim/apb/sv-vhdl/w8 | PASS |
| sim xsim/apb/vhdl-sv/w32 | PASS |
| sim xsim/apb/vhdl-sv/w16 | PASS |
| sim xsim/apb/vhdl-sv/w8 | PASS |
| sim xsim/apb/vhdl-vhdl/w32 | PASS |
| sim xsim/apb/vhdl-vhdl/w16 | PASS |
| sim xsim/apb/vhdl-vhdl/w8 | PASS |
| sim xsim/ahb/sv-sv/w32_has_hwstrb1_has_hnonsec1 | PASS |
| sim xsim/ahb/sv-sv/w16_has_hwstrb1_has_hnonsec1 | PASS |
| sim xsim/ahb/sv-sv/w8_has_hwstrb1_has_hnonsec1 | PASS |
| sim xsim/ahb/sv-sv/w32_has_hwstrb0_has_hnonsec0 | PASS |
| sim xsim/ahb/sv-sv/w16_has_hwstrb0_has_hnonsec0 | PASS |
| sim xsim/ahb/sv-sv/w8_has_hwstrb0_has_hnonsec0 | PASS |
| sim xsim/ahb/sv-vhdl/w32_has_hwstrb1_has_hnonsec1 | PASS |
| sim xsim/ahb/sv-vhdl/w16_has_hwstrb1_has_hnonsec1 | PASS |
| sim xsim/ahb/sv-vhdl/w8_has_hwstrb1_has_hnonsec1 | PASS |
| sim xsim/ahb/sv-vhdl/w32_has_hwstrb0_has_hnonsec0 | PASS |
| sim xsim/ahb/sv-vhdl/w16_has_hwstrb0_has_hnonsec0 | PASS |
| sim xsim/ahb/sv-vhdl/w8_has_hwstrb0_has_hnonsec0 | PASS |
| sim xsim/ahb/vhdl-sv/w32_has_hwstrb1_has_hnonsec1 | PASS |
| sim xsim/ahb/vhdl-sv/w16_has_hwstrb1_has_hnonsec1 | PASS |
| sim xsim/ahb/vhdl-sv/w8_has_hwstrb1_has_hnonsec1 | PASS |
| sim xsim/ahb/vhdl-sv/w32_has_hwstrb0_has_hnonsec0 | PASS |
| sim xsim/ahb/vhdl-sv/w16_has_hwstrb0_has_hnonsec0 | PASS |
| sim xsim/ahb/vhdl-sv/w8_has_hwstrb0_has_hnonsec0 | PASS |
| sim xsim/ahb/vhdl-vhdl/w32_has_hwstrb1_has_hnonsec1 | PASS |
| sim xsim/ahb/vhdl-vhdl/w16_has_hwstrb1_has_hnonsec1 | PASS |
| sim xsim/ahb/vhdl-vhdl/w8_has_hwstrb1_has_hnonsec1 | PASS |
| sim xsim/ahb/vhdl-vhdl/w32_has_hwstrb0_has_hnonsec0 | PASS |
| sim xsim/ahb/vhdl-vhdl/w16_has_hwstrb0_has_hnonsec0 | PASS |
| sim xsim/ahb/vhdl-vhdl/w8_has_hwstrb0_has_hnonsec0 | PASS |
| sim xsim/axi4l/sv-sv/w32 | PASS |
| sim xsim/axi4l/sv-sv/w64 | PASS |
| sim xsim/axi4l/sv-vhdl/w32 | PASS |
| sim xsim/axi4l/sv-vhdl/w64 | PASS |
| sim xsim/axi4l/vhdl-sv/w32 | PASS |
| sim xsim/axi4l/vhdl-sv/w64 | PASS |
| sim xsim/axi4l/vhdl-vhdl/w32 | PASS |
| sim xsim/axi4l/vhdl-vhdl/w64 | PASS |
| sim xsim/wb/sv-sv/w32_max_retry4 | PASS |
| sim xsim/wb/sv-sv/w16_max_retry4 | PASS |
| sim xsim/wb/sv-sv/w8_max_retry4 | PASS |
| sim xsim/wb/sv-sv/w64_max_retry4 | PASS |
| sim xsim/wb/sv-sv/w32_max_retry0 | PASS |
| sim xsim/wb/sv-sv/w16_max_retry0 | PASS |
| sim xsim/wb/sv-sv/w8_max_retry0 | PASS |
| sim xsim/wb/sv-sv/w64_max_retry0 | PASS |
| sim xsim/wb/sv-vhdl/w32_max_retry4 | PASS |
| sim xsim/wb/sv-vhdl/w16_max_retry4 | PASS |
| sim xsim/wb/sv-vhdl/w8_max_retry4 | PASS |
| sim xsim/wb/sv-vhdl/w64_max_retry4 | PASS |
| sim xsim/wb/sv-vhdl/w32_max_retry0 | PASS |
| sim xsim/wb/sv-vhdl/w16_max_retry0 | PASS |
| sim xsim/wb/sv-vhdl/w8_max_retry0 | PASS |
| sim xsim/wb/sv-vhdl/w64_max_retry0 | PASS |
| sim xsim/wb/vhdl-sv/w32_max_retry4 | PASS |
| sim xsim/wb/vhdl-sv/w16_max_retry4 | PASS |
| sim xsim/wb/vhdl-sv/w8_max_retry4 | PASS |
| sim xsim/wb/vhdl-sv/w64_max_retry4 | PASS |
| sim xsim/wb/vhdl-sv/w32_max_retry0 | PASS |
| sim xsim/wb/vhdl-sv/w16_max_retry0 | PASS |
| sim xsim/wb/vhdl-sv/w8_max_retry0 | PASS |
| sim xsim/wb/vhdl-sv/w64_max_retry0 | PASS |
| sim xsim/wb/vhdl-vhdl/w32_max_retry4 | PASS |
| sim xsim/wb/vhdl-vhdl/w16_max_retry4 | PASS |
| sim xsim/wb/vhdl-vhdl/w8_max_retry4 | PASS |
| sim xsim/wb/vhdl-vhdl/w64_max_retry4 | PASS |
| sim xsim/wb/vhdl-vhdl/w32_max_retry0 | PASS |
| sim xsim/wb/vhdl-vhdl/w16_max_retry0 | PASS |
| sim xsim/wb/vhdl-vhdl/w8_max_retry0 | PASS |
| sim xsim/wb/vhdl-vhdl/w64_max_retry0 | PASS |
| sim modelsim/apb/sv-sv/w32 | PASS |
| sim modelsim/apb/sv-sv/w16 | PASS |
| sim modelsim/apb/sv-sv/w8 | PASS |
| sim modelsim/apb/sv-vhdl/w32 | PASS |
| sim modelsim/apb/sv-vhdl/w16 | PASS |
| sim modelsim/apb/sv-vhdl/w8 | PASS |
| sim modelsim/apb/vhdl-sv/w32 | PASS |
| sim modelsim/apb/vhdl-sv/w16 | PASS |
| sim modelsim/apb/vhdl-sv/w8 | PASS |
| sim modelsim/apb/vhdl-vhdl/w32 | PASS |
| sim modelsim/apb/vhdl-vhdl/w16 | PASS |
| sim modelsim/apb/vhdl-vhdl/w8 | PASS |
| sim modelsim/ahb/sv-sv/w32_has_hwstrb1_has_hnonsec1 | PASS |
| sim modelsim/ahb/sv-sv/w16_has_hwstrb1_has_hnonsec1 | PASS |
| sim modelsim/ahb/sv-sv/w8_has_hwstrb1_has_hnonsec1 | PASS |
| sim modelsim/ahb/sv-sv/w32_has_hwstrb0_has_hnonsec0 | PASS |
| sim modelsim/ahb/sv-sv/w16_has_hwstrb0_has_hnonsec0 | PASS |
| sim modelsim/ahb/sv-sv/w8_has_hwstrb0_has_hnonsec0 | PASS |
| sim modelsim/ahb/sv-vhdl/w32_has_hwstrb1_has_hnonsec1 | PASS |
| sim modelsim/ahb/sv-vhdl/w16_has_hwstrb1_has_hnonsec1 | PASS |
| sim modelsim/ahb/sv-vhdl/w8_has_hwstrb1_has_hnonsec1 | PASS |
| sim modelsim/ahb/sv-vhdl/w32_has_hwstrb0_has_hnonsec0 | PASS |
| sim modelsim/ahb/sv-vhdl/w16_has_hwstrb0_has_hnonsec0 | PASS |
| sim modelsim/ahb/sv-vhdl/w8_has_hwstrb0_has_hnonsec0 | PASS |
| sim modelsim/ahb/vhdl-sv/w32_has_hwstrb1_has_hnonsec1 | PASS |
| sim modelsim/ahb/vhdl-sv/w16_has_hwstrb1_has_hnonsec1 | PASS |
| sim modelsim/ahb/vhdl-sv/w8_has_hwstrb1_has_hnonsec1 | PASS |
| sim modelsim/ahb/vhdl-sv/w32_has_hwstrb0_has_hnonsec0 | PASS |
| sim modelsim/ahb/vhdl-sv/w16_has_hwstrb0_has_hnonsec0 | PASS |
| sim modelsim/ahb/vhdl-sv/w8_has_hwstrb0_has_hnonsec0 | PASS |
| sim modelsim/ahb/vhdl-vhdl/w32_has_hwstrb1_has_hnonsec1 | PASS |
| sim modelsim/ahb/vhdl-vhdl/w16_has_hwstrb1_has_hnonsec1 | PASS |
| sim modelsim/ahb/vhdl-vhdl/w8_has_hwstrb1_has_hnonsec1 | PASS |
| sim modelsim/ahb/vhdl-vhdl/w32_has_hwstrb0_has_hnonsec0 | PASS |
| sim modelsim/ahb/vhdl-vhdl/w16_has_hwstrb0_has_hnonsec0 | PASS |
| sim modelsim/ahb/vhdl-vhdl/w8_has_hwstrb0_has_hnonsec0 | PASS |
| sim modelsim/axi4l/sv-sv/w32 | PASS |
| sim modelsim/axi4l/sv-sv/w64 | PASS |
| sim modelsim/axi4l/sv-vhdl/w32 | PASS |
| sim modelsim/axi4l/sv-vhdl/w64 | PASS |
| sim modelsim/axi4l/vhdl-sv/w32 | PASS |
| sim modelsim/axi4l/vhdl-sv/w64 | PASS |
| sim modelsim/axi4l/vhdl-vhdl/w32 | PASS |
| sim modelsim/axi4l/vhdl-vhdl/w64 | PASS |
| sim modelsim/wb/sv-sv/w32_max_retry4 | PASS |
| sim modelsim/wb/sv-sv/w16_max_retry4 | PASS |
| sim modelsim/wb/sv-sv/w8_max_retry4 | PASS |
| sim modelsim/wb/sv-sv/w64_max_retry4 | PASS |
| sim modelsim/wb/sv-sv/w32_max_retry0 | PASS |
| sim modelsim/wb/sv-sv/w16_max_retry0 | PASS |
| sim modelsim/wb/sv-sv/w8_max_retry0 | PASS |
| sim modelsim/wb/sv-sv/w64_max_retry0 | PASS |
| sim modelsim/wb/sv-vhdl/w32_max_retry4 | PASS |
| sim modelsim/wb/sv-vhdl/w16_max_retry4 | PASS |
| sim modelsim/wb/sv-vhdl/w8_max_retry4 | PASS |
| sim modelsim/wb/sv-vhdl/w64_max_retry4 | PASS |
| sim modelsim/wb/sv-vhdl/w32_max_retry0 | PASS |
| sim modelsim/wb/sv-vhdl/w16_max_retry0 | PASS |
| sim modelsim/wb/sv-vhdl/w8_max_retry0 | PASS |
| sim modelsim/wb/sv-vhdl/w64_max_retry0 | PASS |
| sim modelsim/wb/vhdl-sv/w32_max_retry4 | PASS |
| sim modelsim/wb/vhdl-sv/w16_max_retry4 | PASS |
| sim modelsim/wb/vhdl-sv/w8_max_retry4 | PASS |
| sim modelsim/wb/vhdl-sv/w64_max_retry4 | PASS |
| sim modelsim/wb/vhdl-sv/w32_max_retry0 | PASS |
| sim modelsim/wb/vhdl-sv/w16_max_retry0 | PASS |
| sim modelsim/wb/vhdl-sv/w8_max_retry0 | PASS |
| sim modelsim/wb/vhdl-sv/w64_max_retry0 | PASS |
| sim modelsim/wb/vhdl-vhdl/w32_max_retry4 | PASS |
| sim modelsim/wb/vhdl-vhdl/w16_max_retry4 | PASS |
| sim modelsim/wb/vhdl-vhdl/w8_max_retry4 | PASS |
| sim modelsim/wb/vhdl-vhdl/w64_max_retry4 | PASS |
| sim modelsim/wb/vhdl-vhdl/w32_max_retry0 | PASS |
| sim modelsim/wb/vhdl-vhdl/w16_max_retry0 | PASS |
| sim modelsim/wb/vhdl-vhdl/w8_max_retry0 | PASS |
| sim modelsim/wb/vhdl-vhdl/w64_max_retry0 | PASS |

### mem_if

Run: `verify_mem_if.py --sim local --lint --fpga --uvm  (2026-12-07 20:43)`

| Entry | Result |
|---|---|
| lint verilator claude_apb_mem_if | PASS |
| lint ghdl claude_apb_mem_if | PASS |
| synth yosys claude_apb_mem_if (sv) | PASS |
| synth yosys+ghdl claude_apb_mem_if (vhdl) | PASS |
| lint verilator claude_ahb_mem_if | PASS |
| lint ghdl claude_ahb_mem_if | PASS |
| synth yosys claude_ahb_mem_if (sv) | PASS |
| synth yosys+ghdl claude_ahb_mem_if (vhdl) | PASS |
| lint verilator claude_axi4l_mem_if | PASS |
| lint ghdl claude_axi4l_mem_if | PASS |
| synth yosys claude_axi4l_mem_if (sv) | PASS |
| synth yosys+ghdl claude_axi4l_mem_if (vhdl) | PASS |
| lint verilator claude_wb_mem_if | PASS |
| lint ghdl claude_wb_mem_if | PASS |
| synth yosys claude_wb_mem_if (sv) | PASS |
| synth yosys+ghdl claude_wb_mem_if (vhdl) | PASS |
| lint spyglass  (spyglass_vc not in PATH — a csun.edu tool) | SKIPPED |
| sim icarus/tb_claude_apb_mem_if_sv | PASS |
| sim icarus/tb_claude_ahb_mem_if_sv | PASS |
| sim icarus/tb_claude_axi4l_mem_if_sv | PASS |
| sim icarus/tb_claude_wb_mem_if_sv | PASS |
| sim icarus/claude_mem_if_elab_sv | PASS |
| sim verilator/tb_claude_apb_mem_if_sv | PASS |
| sim verilator/tb_claude_ahb_mem_if_sv | PASS |
| sim verilator/tb_claude_axi4l_mem_if_sv | PASS |
| sim verilator/tb_claude_wb_mem_if_sv | PASS |
| sim verilator/claude_mem_if_elab_sv | PASS |
| sim xsim/tb_claude_apb_mem_if_sv | PASS |
| sim xsim/tb_claude_apb_mem_if_vhdl | PASS |
| sim xsim/tb_claude_ahb_mem_if_sv | PASS |
| sim xsim/tb_claude_ahb_mem_if_vhdl | PASS |
| sim xsim/tb_claude_axi4l_mem_if_sv | PASS |
| sim xsim/tb_claude_axi4l_mem_if_vhdl | PASS |
| sim xsim/tb_claude_wb_mem_if_sv | PASS |
| sim xsim/tb_claude_wb_mem_if_vhdl | PASS |
| sim xsim/claude_mem_if_elab_sv | PASS |
| sim xsim/claude_mem_if_elab_vhdl | PASS |
| sim modelsim/tb_claude_apb_mem_if_sv | PASS |
| sim modelsim/tb_claude_apb_mem_if_vhdl | PASS |
| sim modelsim/tb_claude_ahb_mem_if_sv | PASS |
| sim modelsim/tb_claude_ahb_mem_if_vhdl | PASS |
| sim modelsim/tb_claude_axi4l_mem_if_sv | PASS |
| sim modelsim/tb_claude_axi4l_mem_if_vhdl | PASS |
| sim modelsim/tb_claude_wb_mem_if_sv | PASS |
| sim modelsim/tb_claude_wb_mem_if_vhdl | PASS |
| sim modelsim/claude_mem_if_elab_sv | PASS |
| sim modelsim/claude_mem_if_elab_vhdl | PASS |
| synth vivado claude_apb_mem_if (sv) | PASS |
| synth quartus claude_apb_mem_if (sv) | PASS |
| synth vivado claude_apb_mem_if (vhdl) | PASS |
| synth quartus claude_apb_mem_if (vhdl) | PASS |
| synth vivado claude_ahb_mem_if (sv) | PASS |
| synth quartus claude_ahb_mem_if (sv) | PASS |
| synth vivado claude_ahb_mem_if (vhdl) | PASS |
| synth quartus claude_ahb_mem_if (vhdl) | PASS |
| synth vivado claude_axi4l_mem_if (sv) | PASS |
| synth quartus claude_axi4l_mem_if (sv) | PASS |
| synth vivado claude_axi4l_mem_if (vhdl) | PASS |
| synth quartus claude_axi4l_mem_if (vhdl) | PASS |
| synth vivado claude_wb_mem_if (sv) | PASS |
| synth quartus claude_wb_mem_if (sv) | PASS |
| synth vivado claude_wb_mem_if (vhdl) | PASS |
| synth quartus claude_wb_mem_if (vhdl) | PASS |
| uvm xsim/mem_if/apb/w32/sv/memif_rw_test | PASS |
| uvm xsim/mem_if/apb/w32/sv/memif_random_test | PASS |
| uvm xsim/mem_if/apb/w32/sv/memif_error_test | PASS |
| uvm xsim/mem_if/apb/w32/sv/memif_stall_test | PASS |
| uvm xsim/mem_if/apb/w32/sv/memif_b2b_test | PASS |
| uvm xsim/mem_if/apb/w32/vhdl/memif_rw_test | PASS |
| uvm xsim/mem_if/apb/w32/vhdl/memif_random_test | PASS |
| uvm xsim/mem_if/apb/w32/vhdl/memif_error_test | PASS |
| uvm xsim/mem_if/apb/w32/vhdl/memif_stall_test | PASS |
| uvm xsim/mem_if/apb/w32/vhdl/memif_b2b_test | PASS |
| uvm xsim/mem_if/apb/w16/sv/memif_rw_test | PASS |
| uvm xsim/mem_if/apb/w16/sv/memif_random_test | PASS |
| uvm xsim/mem_if/apb/w16/sv/memif_error_test | PASS |
| uvm xsim/mem_if/apb/w16/sv/memif_stall_test | PASS |
| uvm xsim/mem_if/apb/w16/sv/memif_b2b_test | PASS |
| uvm xsim/mem_if/apb/w16/vhdl/memif_rw_test | PASS |
| uvm xsim/mem_if/apb/w16/vhdl/memif_random_test | PASS |
| uvm xsim/mem_if/apb/w16/vhdl/memif_error_test | PASS |
| uvm xsim/mem_if/apb/w16/vhdl/memif_stall_test | PASS |
| uvm xsim/mem_if/apb/w16/vhdl/memif_b2b_test | PASS |
| uvm xsim/mem_if/apb/w8/sv/memif_rw_test | PASS |
| uvm xsim/mem_if/apb/w8/sv/memif_random_test | PASS |
| uvm xsim/mem_if/apb/w8/sv/memif_error_test | PASS |
| uvm xsim/mem_if/apb/w8/sv/memif_stall_test | PASS |
| uvm xsim/mem_if/apb/w8/sv/memif_b2b_test | PASS |
| uvm xsim/mem_if/apb/w8/vhdl/memif_rw_test | PASS |
| uvm xsim/mem_if/apb/w8/vhdl/memif_random_test | PASS |
| uvm xsim/mem_if/apb/w8/vhdl/memif_error_test | PASS |
| uvm xsim/mem_if/apb/w8/vhdl/memif_stall_test | PASS |
| uvm xsim/mem_if/apb/w8/vhdl/memif_b2b_test | PASS |
| uvm xsim/mem_if/ahb/w32/sv/memif_rw_test | PASS |
| uvm xsim/mem_if/ahb/w32/sv/memif_random_test | PASS |
| uvm xsim/mem_if/ahb/w32/sv/memif_error_test | PASS |
| uvm xsim/mem_if/ahb/w32/sv/memif_stall_test | PASS |
| uvm xsim/mem_if/ahb/w32/sv/memif_b2b_test | PASS |
| uvm xsim/mem_if/ahb/w32/vhdl/memif_rw_test | PASS |
| uvm xsim/mem_if/ahb/w32/vhdl/memif_random_test | PASS |
| uvm xsim/mem_if/ahb/w32/vhdl/memif_error_test | PASS |
| uvm xsim/mem_if/ahb/w32/vhdl/memif_stall_test | PASS |
| uvm xsim/mem_if/ahb/w32/vhdl/memif_b2b_test | PASS |
| uvm xsim/mem_if/ahb/w16/sv/memif_rw_test | PASS |
| uvm xsim/mem_if/ahb/w16/sv/memif_random_test | PASS |
| uvm xsim/mem_if/ahb/w16/sv/memif_error_test | PASS |
| uvm xsim/mem_if/ahb/w16/sv/memif_stall_test | PASS |
| uvm xsim/mem_if/ahb/w16/sv/memif_b2b_test | PASS |
| uvm xsim/mem_if/ahb/w16/vhdl/memif_rw_test | PASS |
| uvm xsim/mem_if/ahb/w16/vhdl/memif_random_test | PASS |
| uvm xsim/mem_if/ahb/w16/vhdl/memif_error_test | PASS |
| uvm xsim/mem_if/ahb/w16/vhdl/memif_stall_test | PASS |
| uvm xsim/mem_if/ahb/w16/vhdl/memif_b2b_test | PASS |
| uvm xsim/mem_if/ahb/w8/sv/memif_rw_test | PASS |
| uvm xsim/mem_if/ahb/w8/sv/memif_random_test | PASS |
| uvm xsim/mem_if/ahb/w8/sv/memif_error_test | PASS |
| uvm xsim/mem_if/ahb/w8/sv/memif_stall_test | PASS |
| uvm xsim/mem_if/ahb/w8/sv/memif_b2b_test | PASS |
| uvm xsim/mem_if/ahb/w8/vhdl/memif_rw_test | PASS |
| uvm xsim/mem_if/ahb/w8/vhdl/memif_random_test | PASS |
| uvm xsim/mem_if/ahb/w8/vhdl/memif_error_test | PASS |
| uvm xsim/mem_if/ahb/w8/vhdl/memif_stall_test | PASS |
| uvm xsim/mem_if/ahb/w8/vhdl/memif_b2b_test | PASS |
| uvm xsim/mem_if/ahb/w64/sv/memif_rw_test | PASS |
| uvm xsim/mem_if/ahb/w64/sv/memif_random_test | PASS |
| uvm xsim/mem_if/ahb/w64/sv/memif_error_test | PASS |
| uvm xsim/mem_if/ahb/w64/sv/memif_stall_test | PASS |
| uvm xsim/mem_if/ahb/w64/sv/memif_b2b_test | PASS |
| uvm xsim/mem_if/ahb/w64/vhdl/memif_rw_test | PASS |
| uvm xsim/mem_if/ahb/w64/vhdl/memif_random_test | PASS |
| uvm xsim/mem_if/ahb/w64/vhdl/memif_error_test | PASS |
| uvm xsim/mem_if/ahb/w64/vhdl/memif_stall_test | PASS |
| uvm xsim/mem_if/ahb/w64/vhdl/memif_b2b_test | PASS |
| uvm xsim/mem_if/axi4l/w32/sv/memif_rw_test | PASS |
| uvm xsim/mem_if/axi4l/w32/sv/memif_random_test | PASS |
| uvm xsim/mem_if/axi4l/w32/sv/memif_error_test | PASS |
| uvm xsim/mem_if/axi4l/w32/sv/memif_stall_test | PASS |
| uvm xsim/mem_if/axi4l/w32/sv/memif_b2b_test | PASS |
| uvm xsim/mem_if/axi4l/w32/vhdl/memif_rw_test | PASS |
| uvm xsim/mem_if/axi4l/w32/vhdl/memif_random_test | PASS |
| uvm xsim/mem_if/axi4l/w32/vhdl/memif_error_test | PASS |
| uvm xsim/mem_if/axi4l/w32/vhdl/memif_stall_test | PASS |
| uvm xsim/mem_if/axi4l/w32/vhdl/memif_b2b_test | PASS |
| uvm xsim/mem_if/axi4l/w64/sv/memif_rw_test | PASS |
| uvm xsim/mem_if/axi4l/w64/sv/memif_random_test | PASS |
| uvm xsim/mem_if/axi4l/w64/sv/memif_error_test | PASS |
| uvm xsim/mem_if/axi4l/w64/sv/memif_stall_test | PASS |
| uvm xsim/mem_if/axi4l/w64/sv/memif_b2b_test | PASS |
| uvm xsim/mem_if/axi4l/w64/vhdl/memif_rw_test | PASS |
| uvm xsim/mem_if/axi4l/w64/vhdl/memif_random_test | PASS |
| uvm xsim/mem_if/axi4l/w64/vhdl/memif_error_test | PASS |
| uvm xsim/mem_if/axi4l/w64/vhdl/memif_stall_test | PASS |
| uvm xsim/mem_if/axi4l/w64/vhdl/memif_b2b_test | PASS |
| uvm xsim/mem_if/wb/w32/sv/memif_rw_test | PASS |
| uvm xsim/mem_if/wb/w32/sv/memif_random_test | PASS |
| uvm xsim/mem_if/wb/w32/sv/memif_error_test | PASS |
| uvm xsim/mem_if/wb/w32/sv/memif_stall_test | PASS |
| uvm xsim/mem_if/wb/w32/sv/memif_b2b_test | PASS |
| uvm xsim/mem_if/wb/w32/vhdl/memif_rw_test | PASS |
| uvm xsim/mem_if/wb/w32/vhdl/memif_random_test | PASS |
| uvm xsim/mem_if/wb/w32/vhdl/memif_error_test | PASS |
| uvm xsim/mem_if/wb/w32/vhdl/memif_stall_test | PASS |
| uvm xsim/mem_if/wb/w32/vhdl/memif_b2b_test | PASS |
| uvm xsim/mem_if/wb/w16/sv/memif_rw_test | PASS |
| uvm xsim/mem_if/wb/w16/sv/memif_random_test | PASS |
| uvm xsim/mem_if/wb/w16/sv/memif_error_test | PASS |
| uvm xsim/mem_if/wb/w16/sv/memif_stall_test | PASS |
| uvm xsim/mem_if/wb/w16/sv/memif_b2b_test | PASS |
| uvm xsim/mem_if/wb/w16/vhdl/memif_rw_test | PASS |
| uvm xsim/mem_if/wb/w16/vhdl/memif_random_test | PASS |
| uvm xsim/mem_if/wb/w16/vhdl/memif_error_test | PASS |
| uvm xsim/mem_if/wb/w16/vhdl/memif_stall_test | PASS |
| uvm xsim/mem_if/wb/w16/vhdl/memif_b2b_test | PASS |
| uvm xsim/mem_if/wb/w8/sv/memif_rw_test | PASS |
| uvm xsim/mem_if/wb/w8/sv/memif_random_test | PASS |
| uvm xsim/mem_if/wb/w8/sv/memif_error_test | PASS |
| uvm xsim/mem_if/wb/w8/sv/memif_stall_test | PASS |
| uvm xsim/mem_if/wb/w8/sv/memif_b2b_test | PASS |
| uvm xsim/mem_if/wb/w8/vhdl/memif_rw_test | PASS |
| uvm xsim/mem_if/wb/w8/vhdl/memif_random_test | PASS |
| uvm xsim/mem_if/wb/w8/vhdl/memif_error_test | PASS |
| uvm xsim/mem_if/wb/w8/vhdl/memif_stall_test | PASS |
| uvm xsim/mem_if/wb/w8/vhdl/memif_b2b_test | PASS |
| uvm-mutant xsim/mem_if/memif_apb_pslverr_dropped  (killed by memif_random_test, memif_error_test, memif_stall_test, memif_b2b_test) | PASS |
| uvm-mutant xsim/mem_if/memif_ahb_hwstrb_ignored  (killed by memif_random_test, memif_error_test, memif_stall_test, memif_b2b_test) | PASS |
| uvm-mutant xsim/mem_if/memif_ahb_addr_bit6  (killed by memif_rw_test, memif_random_test, memif_error_test, memif_stall_test, memif_b2b_test) | PASS |
| uvm-mutant xsim/mem_if/memif_axi4l_wstrb_ignored  (killed by memif_rw_test, memif_random_test, memif_error_test, memif_stall_test, memif_b2b_test) | PASS |
| uvm-mutant xsim/mem_if/memif_wb_err_dropped  (killed by memif_random_test, memif_error_test, memif_stall_test, memif_b2b_test) | PASS |

### ecc

Run: `verify_ecc.py --sim local --lint --fpga --uvm --mutants  (2026-12-18 18:19)`

| Entry | Result |
|---|---|
| lint verilator claude_ecc_enc/default | PASS |
| lint ghdl claude_ecc_enc/default | PASS |
| synth yosys claude_ecc_enc/default (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/default (vhdl) | PASS |
| lint verilator claude_ecc_enc/k1 | PASS |
| lint ghdl claude_ecc_enc/k1 | PASS |
| synth yosys claude_ecc_enc/k1 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k1 (vhdl) | PASS |
| lint verilator claude_ecc_enc/k2 | PASS |
| lint ghdl claude_ecc_enc/k2 | PASS |
| synth yosys claude_ecc_enc/k2 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k2 (vhdl) | PASS |
| lint verilator claude_ecc_enc/k4 | PASS |
| lint ghdl claude_ecc_enc/k4 | PASS |
| synth yosys claude_ecc_enc/k4 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k4 (vhdl) | PASS |
| lint verilator claude_ecc_enc/k8 | PASS |
| lint ghdl claude_ecc_enc/k8 | PASS |
| synth yosys claude_ecc_enc/k8 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k8 (vhdl) | PASS |
| lint verilator claude_ecc_enc/k11 | PASS |
| lint ghdl claude_ecc_enc/k11 | PASS |
| synth yosys claude_ecc_enc/k11 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k11 (vhdl) | PASS |
| lint verilator claude_ecc_enc/k26 | PASS |
| lint ghdl claude_ecc_enc/k26 | PASS |
| synth yosys claude_ecc_enc/k26 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k26 (vhdl) | PASS |
| lint verilator claude_ecc_enc/k57 | PASS |
| lint ghdl claude_ecc_enc/k57 | PASS |
| synth yosys claude_ecc_enc/k57 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k57 (vhdl) | PASS |
| lint verilator claude_ecc_enc/k64 | PASS |
| lint ghdl claude_ecc_enc/k64 | PASS |
| synth yosys claude_ecc_enc/k64 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k64 (vhdl) | PASS |
| lint verilator claude_ecc_enc/k120 | PASS |
| lint ghdl claude_ecc_enc/k120 | PASS |
| synth yosys claude_ecc_enc/k120 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k120 (vhdl) | PASS |
| lint verilator claude_ecc_enc/k128 | PASS |
| lint ghdl claude_ecc_enc/k128 | PASS |
| synth yosys claude_ecc_enc/k128 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k128 (vhdl) | PASS |
| lint verilator claude_ecc_enc/k247 | PASS |
| lint ghdl claude_ecc_enc/k247 | PASS |
| synth yosys claude_ecc_enc/k247 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k247 (vhdl) | PASS |
| lint verilator claude_ecc_enc/k1024 | PASS |
| lint ghdl claude_ecc_enc/k1024 | PASS |
| synth yosys claude_ecc_enc/k1024  (heavy set) | SKIPPED |
| lint verilator claude_ecc_enc/k4096 | PASS |
| lint ghdl claude_ecc_enc/k4096 | PASS |
| synth yosys claude_ecc_enc/k4096  (heavy set) | SKIPPED |
| param-check claude_ecc_enc K=0 | PASS |
| param-check claude_ecc_enc K=4097 | PASS |
| lint verilator claude_ecc_dec/default | PASS |
| lint ghdl claude_ecc_dec/default | PASS |
| synth yosys claude_ecc_dec/default (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/default (vhdl) | PASS |
| lint verilator claude_ecc_dec/k1 | PASS |
| lint ghdl claude_ecc_dec/k1 | PASS |
| synth yosys claude_ecc_dec/k1 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k1 (vhdl) | PASS |
| lint verilator claude_ecc_dec/k2 | PASS |
| lint ghdl claude_ecc_dec/k2 | PASS |
| synth yosys claude_ecc_dec/k2 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k2 (vhdl) | PASS |
| lint verilator claude_ecc_dec/k4 | PASS |
| lint ghdl claude_ecc_dec/k4 | PASS |
| synth yosys claude_ecc_dec/k4 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k4 (vhdl) | PASS |
| lint verilator claude_ecc_dec/k8 | PASS |
| lint ghdl claude_ecc_dec/k8 | PASS |
| synth yosys claude_ecc_dec/k8 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k8 (vhdl) | PASS |
| lint verilator claude_ecc_dec/k11 | PASS |
| lint ghdl claude_ecc_dec/k11 | PASS |
| synth yosys claude_ecc_dec/k11 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k11 (vhdl) | PASS |
| lint verilator claude_ecc_dec/k26 | PASS |
| lint ghdl claude_ecc_dec/k26 | PASS |
| synth yosys claude_ecc_dec/k26 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k26 (vhdl) | PASS |
| lint verilator claude_ecc_dec/k57 | PASS |
| lint ghdl claude_ecc_dec/k57 | PASS |
| synth yosys claude_ecc_dec/k57 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k57 (vhdl) | PASS |
| lint verilator claude_ecc_dec/k64 | PASS |
| lint ghdl claude_ecc_dec/k64 | PASS |
| synth yosys claude_ecc_dec/k64 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k64 (vhdl) | PASS |
| lint verilator claude_ecc_dec/k120 | PASS |
| lint ghdl claude_ecc_dec/k120 | PASS |
| synth yosys claude_ecc_dec/k120 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k120 (vhdl) | PASS |
| lint verilator claude_ecc_dec/k128 | PASS |
| lint ghdl claude_ecc_dec/k128 | PASS |
| synth yosys claude_ecc_dec/k128 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k128 (vhdl) | PASS |
| lint verilator claude_ecc_dec/k247 | PASS |
| lint ghdl claude_ecc_dec/k247 | PASS |
| synth yosys claude_ecc_dec/k247 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k247 (vhdl) | PASS |
| lint verilator claude_ecc_dec/k1024 | PASS |
| lint ghdl claude_ecc_dec/k1024 | PASS |
| synth yosys claude_ecc_dec/k1024  (heavy set) | SKIPPED |
| lint verilator claude_ecc_dec/k4096 | PASS |
| lint ghdl claude_ecc_dec/k4096 | PASS |
| synth yosys claude_ecc_dec/k4096  (heavy set) | SKIPPED |
| param-check claude_ecc_dec K=0 | PASS |
| param-check claude_ecc_dec K=4097 | PASS |
| lint verilator claude_ecc_pipe/default | PASS |
| lint ghdl claude_ecc_pipe/default | PASS |
| synth yosys claude_ecc_pipe/default (sv) | PASS |
| synth yosys+ghdl claude_ecc_pipe/default (vhdl) | PASS |
| lint verilator claude_ecc_pipe/k1 | PASS |
| lint ghdl claude_ecc_pipe/k1 | PASS |
| synth yosys claude_ecc_pipe/k1 (sv) | PASS |
| synth yosys+ghdl claude_ecc_pipe/k1 (vhdl) | PASS |
| lint verilator claude_ecc_pipe/k8 | PASS |
| lint ghdl claude_ecc_pipe/k8 | PASS |
| synth yosys claude_ecc_pipe/k8 (sv) | PASS |
| synth yosys+ghdl claude_ecc_pipe/k8 (vhdl) | PASS |
| lint verilator claude_ecc_pipe/k64 | PASS |
| lint ghdl claude_ecc_pipe/k64 | PASS |
| synth yosys claude_ecc_pipe/k64 (sv) | PASS |
| synth yosys+ghdl claude_ecc_pipe/k64 (vhdl) | PASS |
| synth vivado claude_ecc_dec (sv) | PASS |
| synth quartus claude_ecc_dec (sv) | PASS |
| synth vivado claude_ecc_dec (vhdl) | PASS |
| synth quartus claude_ecc_dec (vhdl) | PASS |
| synth vivado claude_ecc_enc (sv) | PASS |
| synth quartus claude_ecc_enc (sv) | PASS |
| synth vivado claude_ecc_enc (vhdl) | PASS |
| synth quartus claude_ecc_enc (vhdl) | PASS |
| synth vivado claude_ecc_pipe (sv) | PASS |
| synth quartus claude_ecc_pipe (sv) | PASS |
| synth vivado claude_ecc_pipe (vhdl) | PASS |
| synth quartus claude_ecc_pipe (vhdl) | PASS |
| sim icarus/ecc/sv-sv/default | PASS |
| sim icarus/ecc/sv-sv/k1 | PASS |
| sim icarus/ecc/sv-sv/k2 | PASS |
| sim icarus/ecc/sv-sv/k4 | PASS |
| sim icarus/ecc/sv-sv/k8 | PASS |
| sim icarus/ecc/sv-sv/k11 | PASS |
| sim icarus/ecc/sv-sv/k26 | PASS |
| sim icarus/ecc/sv-sv/k57 | PASS |
| sim icarus/ecc/sv-sv/k64 | PASS |
| sim icarus/ecc/sv-sv/k120 | PASS |
| sim icarus/ecc/sv-sv/k128 | PASS |
| sim icarus/ecc/sv-sv/k247 | PASS |
| sim icarus/ecc/sv-sv/k1024 | PASS |
| sim icarus/ecc/sv-sv/k4096 | PASS |
| sim icarus/ecc_pipe/sv-sv/default | PASS |
| sim icarus/ecc_pipe/sv-sv/k1 | PASS |
| sim icarus/ecc_pipe/sv-sv/k8 | PASS |
| sim icarus/ecc_pipe/sv-sv/k64 | PASS |
| sim verilator/ecc/sv-sv/k1024  (heavy set: Icarus / GHDL / VCS only) | SKIPPED |
| sim verilator/ecc/sv-sv/k4096  (heavy set: Icarus / GHDL / VCS only) | SKIPPED |
| sim verilator/ecc/sv-sv/default | PASS |
| sim verilator/ecc/sv-sv/k1 | PASS |
| sim verilator/ecc/sv-sv/k2 | PASS |
| sim verilator/ecc/sv-sv/k4 | PASS |
| sim verilator/ecc/sv-sv/k8 | PASS |
| sim verilator/ecc/sv-sv/k11 | PASS |
| sim verilator/ecc/sv-sv/k26 | PASS |
| sim verilator/ecc/sv-sv/k57 | PASS |
| sim verilator/ecc/sv-sv/k64 | PASS |
| sim verilator/ecc/sv-sv/k120 | PASS |
| sim verilator/ecc/sv-sv/k128 | PASS |
| sim verilator/ecc/sv-sv/k247 | PASS |
| sim verilator/ecc_pipe/sv-sv/default | PASS |
| sim verilator/ecc_pipe/sv-sv/k1 | PASS |
| sim verilator/ecc_pipe/sv-sv/k8 | PASS |
| sim verilator/ecc_pipe/sv-sv/k64 | PASS |
| sim ghdl/ecc/vhdl-vhdl/default | PASS |
| sim ghdl/ecc/vhdl-vhdl/k1 | PASS |
| sim ghdl/ecc/vhdl-vhdl/k2 | PASS |
| sim ghdl/ecc/vhdl-vhdl/k4 | PASS |
| sim ghdl/ecc/vhdl-vhdl/k8 | PASS |
| sim ghdl/ecc/vhdl-vhdl/k11 | PASS |
| sim ghdl/ecc/vhdl-vhdl/k26 | PASS |
| sim ghdl/ecc/vhdl-vhdl/k57 | PASS |
| sim ghdl/ecc/vhdl-vhdl/k64 | PASS |
| sim ghdl/ecc/vhdl-vhdl/k120 | PASS |
| sim ghdl/ecc/vhdl-vhdl/k128 | PASS |
| sim ghdl/ecc/vhdl-vhdl/k247 | PASS |
| sim ghdl/ecc/vhdl-vhdl/k1024 | PASS |
| sim ghdl/ecc/vhdl-vhdl/k4096 | PASS |
| sim xsim/ecc/sv-sv/k1024  (heavy set: Icarus / GHDL / VCS only) | SKIPPED |
| sim xsim/ecc/sv-sv/k4096  (heavy set: Icarus / GHDL / VCS only) | SKIPPED |
| sim xsim/ecc/sv-vhdl/k1024  (heavy set: Icarus / GHDL / VCS only) | SKIPPED |
| sim xsim/ecc/sv-vhdl/k4096  (heavy set: Icarus / GHDL / VCS only) | SKIPPED |
| sim xsim/ecc/sv-sv/default | PASS |
| sim xsim/ecc/sv-sv/k1 | PASS |
| sim xsim/ecc/sv-sv/k2 | PASS |
| sim xsim/ecc/sv-sv/k4 | PASS |
| sim xsim/ecc/sv-sv/k8 | PASS |
| sim xsim/ecc/sv-sv/k11 | PASS |
| sim xsim/ecc/sv-sv/k26 | PASS |
| sim xsim/ecc/sv-sv/k57 | PASS |
| sim xsim/ecc/sv-sv/k64 | PASS |
| sim xsim/ecc/sv-sv/k120 | PASS |
| sim xsim/ecc/sv-sv/k128 | PASS |
| sim xsim/ecc/sv-sv/k247 | PASS |
| sim xsim/ecc/sv-vhdl/default | PASS |
| sim xsim/ecc/sv-vhdl/k1 | PASS |
| sim xsim/ecc/sv-vhdl/k2 | PASS |
| sim xsim/ecc/sv-vhdl/k4 | PASS |
| sim xsim/ecc/sv-vhdl/k8 | PASS |
| sim xsim/ecc/sv-vhdl/k11 | PASS |
| sim xsim/ecc/sv-vhdl/k26 | PASS |
| sim xsim/ecc/sv-vhdl/k57 | PASS |
| sim xsim/ecc/sv-vhdl/k64 | PASS |
| sim xsim/ecc/sv-vhdl/k120 | PASS |
| sim xsim/ecc/sv-vhdl/k128 | PASS |
| sim xsim/ecc/sv-vhdl/k247 | PASS |
| sim xsim/ecc_pipe/sv-sv/default | PASS |
| sim xsim/ecc_pipe/sv-sv/k1 | PASS |
| sim xsim/ecc_pipe/sv-sv/k8 | PASS |
| sim xsim/ecc_pipe/sv-sv/k64 | PASS |
| sim xsim/ecc_pipe/sv-vhdl/default | PASS |
| sim xsim/ecc_pipe/sv-vhdl/k1 | PASS |
| sim xsim/ecc_pipe/sv-vhdl/k8 | PASS |
| sim xsim/ecc_pipe/sv-vhdl/k64 | PASS |
| sim modelsim/ecc/sv-sv/k1024  (heavy set: Icarus / GHDL / VCS only) | SKIPPED |
| sim modelsim/ecc/sv-sv/k4096  (heavy set: Icarus / GHDL / VCS only) | SKIPPED |
| sim modelsim/ecc/sv-vhdl/k1024  (heavy set: Icarus / GHDL / VCS only) | SKIPPED |
| sim modelsim/ecc/sv-vhdl/k4096  (heavy set: Icarus / GHDL / VCS only) | SKIPPED |
| sim modelsim/ecc/sv-sv/default | PASS |
| sim modelsim/ecc/sv-sv/k1 | PASS |
| sim modelsim/ecc/sv-sv/k2 | PASS |
| sim modelsim/ecc/sv-sv/k4 | PASS |
| sim modelsim/ecc/sv-sv/k8 | PASS |
| sim modelsim/ecc/sv-sv/k11 | PASS |
| sim modelsim/ecc/sv-sv/k26 | PASS |
| sim modelsim/ecc/sv-sv/k57 | PASS |
| sim modelsim/ecc/sv-sv/k64 | PASS |
| sim modelsim/ecc/sv-sv/k120 | PASS |
| sim modelsim/ecc/sv-sv/k128 | PASS |
| sim modelsim/ecc/sv-sv/k247 | PASS |
| sim modelsim/ecc/sv-vhdl/default | PASS |
| sim modelsim/ecc/sv-vhdl/k1 | PASS |
| sim modelsim/ecc/sv-vhdl/k2 | PASS |
| sim modelsim/ecc/sv-vhdl/k4 | PASS |
| sim modelsim/ecc/sv-vhdl/k8 | PASS |
| sim modelsim/ecc/sv-vhdl/k11 | PASS |
| sim modelsim/ecc/sv-vhdl/k26 | PASS |
| sim modelsim/ecc/sv-vhdl/k57 | PASS |
| sim modelsim/ecc/sv-vhdl/k64 | PASS |
| sim modelsim/ecc/sv-vhdl/k120 | PASS |
| sim modelsim/ecc/sv-vhdl/k128 | PASS |
| sim modelsim/ecc/sv-vhdl/k247 | PASS |
| sim modelsim/ecc_pipe/sv-sv/default | PASS |
| sim modelsim/ecc_pipe/sv-sv/k1 | PASS |
| sim modelsim/ecc_pipe/sv-sv/k8 | PASS |
| sim modelsim/ecc_pipe/sv-sv/k64 | PASS |
| sim modelsim/ecc_pipe/sv-vhdl/default | PASS |
| sim modelsim/ecc_pipe/sv-vhdl/k1 | PASS |
| sim modelsim/ecc_pipe/sv-vhdl/k8 | PASS |
| sim modelsim/ecc_pipe/sv-vhdl/k64 | PASS |
| uvm xsim/ecc/k1/sv/ecc_random_test | PASS |
| uvm xsim/ecc/k1/sv/ecc_single_test | PASS |
| uvm xsim/ecc/k1/sv/ecc_double_test | PASS |
| uvm xsim/ecc/k1/sv/ecc_corner_test | PASS |
| uvm xsim/ecc/k1/vhdl/ecc_random_test | PASS |
| uvm xsim/ecc/k1/vhdl/ecc_single_test | PASS |
| uvm xsim/ecc/k1/vhdl/ecc_double_test | PASS |
| uvm xsim/ecc/k1/vhdl/ecc_corner_test | PASS |
| uvm xsim/ecc/k8/sv/ecc_random_test | PASS |
| uvm xsim/ecc/k8/sv/ecc_single_test | PASS |
| uvm xsim/ecc/k8/sv/ecc_double_test | PASS |
| uvm xsim/ecc/k8/sv/ecc_corner_test | PASS |
| uvm xsim/ecc/k8/vhdl/ecc_random_test | PASS |
| uvm xsim/ecc/k8/vhdl/ecc_single_test | PASS |
| uvm xsim/ecc/k8/vhdl/ecc_double_test | PASS |
| uvm xsim/ecc/k8/vhdl/ecc_corner_test | PASS |
| uvm xsim/ecc/default/sv/ecc_random_test | PASS |
| uvm xsim/ecc/default/sv/ecc_single_test | PASS |
| uvm xsim/ecc/default/sv/ecc_double_test | PASS |
| uvm xsim/ecc/default/sv/ecc_corner_test | PASS |
| uvm xsim/ecc/default/vhdl/ecc_random_test | PASS |
| uvm xsim/ecc/default/vhdl/ecc_single_test | PASS |
| uvm xsim/ecc/default/vhdl/ecc_double_test | PASS |
| uvm xsim/ecc/default/vhdl/ecc_corner_test | PASS |
| uvm xsim/ecc/k64/sv/ecc_random_test | PASS |
| uvm xsim/ecc/k64/sv/ecc_single_test | PASS |
| uvm xsim/ecc/k64/sv/ecc_double_test | PASS |
| uvm xsim/ecc/k64/sv/ecc_corner_test | PASS |
| uvm xsim/ecc/k64/vhdl/ecc_random_test | PASS |
| uvm xsim/ecc/k64/vhdl/ecc_single_test | PASS |
| uvm xsim/ecc/k64/vhdl/ecc_double_test | PASS |
| uvm xsim/ecc/k64/vhdl/ecc_corner_test | PASS |
| uvm xsim/ecc/k128/sv/ecc_random_test | PASS |
| uvm xsim/ecc/k128/sv/ecc_single_test | PASS |
| uvm xsim/ecc/k128/sv/ecc_double_test | PASS |
| uvm xsim/ecc/k128/sv/ecc_corner_test | PASS |
| uvm xsim/ecc/k128/vhdl/ecc_random_test | PASS |
| uvm xsim/ecc/k128/vhdl/ecc_single_test | PASS |
| uvm xsim/ecc/k128/vhdl/ecc_double_test | PASS |
| uvm xsim/ecc/k128/vhdl/ecc_corner_test | PASS |
| uvm-mutant xsim/ecc/cover_mask_bit  (killed by ecc_random_test, ecc_single_test, ecc_double_test, ecc_corner_test) | PASS |
| uvm-mutant xsim/ecc/parity_omitted  (killed by ecc_random_test, ecc_single_test, ecc_double_test, ecc_corner_test) | PASS |
| uvm-mutant xsim/ecc/correct_on_double  (killed by ecc_random_test, ecc_double_test) | PASS |
| mutant ecc/cover_mask_bit  (sim icarus killed (FAIL [tb] clean decode (data ffffffff err 0000000000))) | PASS |
| mutant ecc/parity_omitted  (sim icarus killed (FAIL [tb] clean decode (data aaaaaaaa err 0000000000))) | PASS |
| mutant ecc/correct_on_double  (sim icarus killed (FAIL [tb] double not flagged / data changed (data 9ae0e5bb err 0000000003))) | PASS |
| mutant ecc_pipe/cover_mask_bit  (sim icarus killed (FAIL [tb] codeword 3e9a45e71d exp 7f9a45e71d (data 9a45e71d) at 70000)) | PASS |
| mutant ecc_pipe/parity_omitted  (sim icarus killed (FAIL [tb] codeword 3f9a45e71d exp 7f9a45e71d (data 9a45e71d) at 70000)) | PASS |
| mutant ecc_pipe/correct_on_double  (sim icarus killed (FAIL [tb] decode at 460000)) | PASS |

### fifo_sync

Run: `verify_fifo.py --sim local --lint --fpga --uvm --mutants  (2026-12-18 18:46)`

| Entry | Result |
|---|---|
| lint verilator claude_fifo_sync/default | PASS |
| lint ghdl claude_fifo_sync/default | PASS |
| synth yosys claude_fifo_sync/default (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/default (vhdl) | PASS |
| lint verilator claude_fifo_sync/d1 | PASS |
| lint ghdl claude_fifo_sync/d1 | PASS |
| synth yosys claude_fifo_sync/d1 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/d1 (vhdl) | PASS |
| lint verilator claude_fifo_sync/d2 | PASS |
| lint ghdl claude_fifo_sync/d2 | PASS |
| synth yosys claude_fifo_sync/d2 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/d2 (vhdl) | PASS |
| lint verilator claude_fifo_sync/d3 | PASS |
| lint ghdl claude_fifo_sync/d3 | PASS |
| synth yosys claude_fifo_sync/d3 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/d3 (vhdl) | PASS |
| lint verilator claude_fifo_sync/d17 | PASS |
| lint ghdl claude_fifo_sync/d17 | PASS |
| synth yosys claude_fifo_sync/d17 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/d17 (vhdl) | PASS |
| lint verilator claude_fifo_sync/d1000_ram | PASS |
| lint ghdl claude_fifo_sync/d1000_ram | PASS |
| synth yosys claude_fifo_sync/d1000_ram (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/d1000_ram (vhdl) | PASS |
| lint verilator claude_fifo_sync/w1 | PASS |
| lint ghdl claude_fifo_sync/w1 | PASS |
| synth yosys claude_fifo_sync/w1 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/w1 (vhdl) | PASS |
| lint verilator claude_fifo_sync/w8 | PASS |
| lint ghdl claude_fifo_sync/w8 | PASS |
| synth yosys claude_fifo_sync/w8 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/w8 (vhdl) | PASS |
| lint verilator claude_fifo_sync/w32 | PASS |
| lint ghdl claude_fifo_sync/w32 | PASS |
| synth yosys claude_fifo_sync/w32 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/w32 (vhdl) | PASS |
| lint verilator claude_fifo_sync/w129_d17 | PASS |
| lint ghdl claude_fifo_sync/w129_d17 | PASS |
| synth yosys claude_fifo_sync/w129_d17 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/w129_d17 (vhdl) | PASS |
| lint verilator claude_fifo_sync/w1024_d4 | PASS |
| lint ghdl claude_fifo_sync/w1024_d4 | PASS |
| synth yosys claude_fifo_sync/w1024_d4 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/w1024_d4 (vhdl) | PASS |
| lint verilator claude_fifo_sync/fwft | PASS |
| lint ghdl claude_fifo_sync/fwft | PASS |
| synth yosys claude_fifo_sync/fwft (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/fwft (vhdl) | PASS |
| lint verilator claude_fifo_sync/fwft_d1 | PASS |
| lint ghdl claude_fifo_sync/fwft_d1 | PASS |
| synth yosys claude_fifo_sync/fwft_d1 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/fwft_d1 (vhdl) | PASS |
| lint verilator claude_fifo_sync/ram | PASS |
| lint ghdl claude_fifo_sync/ram | PASS |
| synth yosys claude_fifo_sync/ram (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/ram (vhdl) | PASS |
| lint verilator claude_fifo_sync/fwft_ram | PASS |
| lint ghdl claude_fifo_sync/fwft_ram | PASS |
| synth yosys claude_fifo_sync/fwft_ram (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/fwft_ram (vhdl) | PASS |
| lint verilator claude_fifo_sync/fwft_ram_d3 | PASS |
| lint ghdl claude_fifo_sync/fwft_ram_d3 | PASS |
| synth yosys claude_fifo_sync/fwft_ram_d3 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/fwft_ram_d3 (vhdl) | PASS |
| lint verilator claude_fifo_sync/sram | PASS |
| lint ghdl claude_fifo_sync/sram | PASS |
| synth yosys claude_fifo_sync/sram (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/sram (vhdl) | PASS |
| lint verilator claude_fifo_sync/fwft_sram | PASS |
| lint ghdl claude_fifo_sync/fwft_sram | PASS |
| synth yosys claude_fifo_sync/fwft_sram (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/fwft_sram (vhdl) | PASS |
| lint verilator claude_fifo_sync/ecc | PASS |
| lint ghdl claude_fifo_sync/ecc | PASS |
| synth yosys claude_fifo_sync/ecc (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/ecc (vhdl) | PASS |
| lint verilator claude_fifo_sync/ecc_fwft | PASS |
| lint ghdl claude_fifo_sync/ecc_fwft | PASS |
| synth yosys claude_fifo_sync/ecc_fwft (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/ecc_fwft (vhdl) | PASS |
| lint verilator claude_fifo_sync/ecc_ram | PASS |
| lint ghdl claude_fifo_sync/ecc_ram | PASS |
| synth yosys claude_fifo_sync/ecc_ram (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/ecc_ram (vhdl) | PASS |
| lint verilator claude_fifo_sync/ecc_fwft_ram | PASS |
| lint ghdl claude_fifo_sync/ecc_fwft_ram | PASS |
| synth yosys claude_fifo_sync/ecc_fwft_ram (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/ecc_fwft_ram (vhdl) | PASS |
| lint verilator claude_fifo_sync/ecc_sram | PASS |
| lint ghdl claude_fifo_sync/ecc_sram | PASS |
| synth yosys claude_fifo_sync/ecc_sram (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/ecc_sram (vhdl) | PASS |
| lint verilator claude_fifo_sync/ecc_fwft_sram | PASS |
| lint ghdl claude_fifo_sync/ecc_fwft_sram | PASS |
| synth yosys claude_fifo_sync/ecc_fwft_sram (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/ecc_fwft_sram (vhdl) | PASS |
| lint verilator claude_fifo_sync/ecc_w1 | PASS |
| lint ghdl claude_fifo_sync/ecc_w1 | PASS |
| synth yosys claude_fifo_sync/ecc_w1 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/ecc_w1 (vhdl) | PASS |
| lint verilator claude_fifo_sync/ecc_fwft_ram_d4 | PASS |
| lint ghdl claude_fifo_sync/ecc_fwft_ram_d4 | PASS |
| synth yosys claude_fifo_sync/ecc_fwft_ram_d4 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/ecc_fwft_ram_d4 (vhdl) | PASS |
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
| param-check claude_fifo_sync FWFT=1,MEM_STYLE=1,DEPTH=2 | PASS |
| param-check claude_fifo_sync FWFT=1,ECC_EN=1,DEPTH=3 | PASS |
| synth vivado fifo_flops (sv) | PASS |
| synth quartus fifo_flops (sv) | PASS |
| synth vivado fifo_flops (vhdl) | PASS |
| synth quartus fifo_flops (vhdl) | PASS |
| synth vivado fifo_ram (sv) | PASS |
| synth quartus fifo_ram (sv) | PASS |
| synth vivado fifo_ram (vhdl) | PASS |
| synth quartus fifo_ram (vhdl) | PASS |
| synth vivado fifo_ram_ecc_fwft (sv) | PASS |
| synth quartus fifo_ram_ecc_fwft (sv) | PASS |
| synth vivado fifo_ram_ecc_fwft (vhdl) | PASS |
| synth quartus fifo_ram_ecc_fwft (vhdl) | PASS |
| sim icarus/fifo_sync/sv-sv/default | PASS |
| sim icarus/fifo_sync/sv-sv/d1 | PASS |
| sim icarus/fifo_sync/sv-sv/d2 | PASS |
| sim icarus/fifo_sync/sv-sv/d3 | PASS |
| sim icarus/fifo_sync/sv-sv/d17 | PASS |
| sim icarus/fifo_sync/sv-sv/d1000_ram | PASS |
| sim icarus/fifo_sync/sv-sv/w1 | PASS |
| sim icarus/fifo_sync/sv-sv/w8 | PASS |
| sim icarus/fifo_sync/sv-sv/w32 | PASS |
| sim icarus/fifo_sync/sv-sv/w129_d17 | PASS |
| sim icarus/fifo_sync/sv-sv/w1024_d4 | PASS |
| sim icarus/fifo_sync/sv-sv/fwft | PASS |
| sim icarus/fifo_sync/sv-sv/fwft_d1 | PASS |
| sim icarus/fifo_sync/sv-sv/ram | PASS |
| sim icarus/fifo_sync/sv-sv/fwft_ram | PASS |
| sim icarus/fifo_sync/sv-sv/fwft_ram_d3 | PASS |
| sim icarus/fifo_sync/sv-sv/sram | PASS |
| sim icarus/fifo_sync/sv-sv/fwft_sram | PASS |
| sim icarus/fifo_sync/sv-sv/ecc | PASS |
| sim icarus/fifo_sync/sv-sv/ecc_fwft | PASS |
| sim icarus/fifo_sync/sv-sv/ecc_ram | PASS |
| sim icarus/fifo_sync/sv-sv/ecc_fwft_ram | PASS |
| sim icarus/fifo_sync/sv-sv/ecc_sram | PASS |
| sim icarus/fifo_sync/sv-sv/ecc_fwft_sram | PASS |
| sim icarus/fifo_sync/sv-sv/ecc_w1 | PASS |
| sim icarus/fifo_sync/sv-sv/ecc_fwft_ram_d4 | PASS |
| sim verilator/fifo_sync/sv-sv/default | PASS |
| sim verilator/fifo_sync/sv-sv/d1 | PASS |
| sim verilator/fifo_sync/sv-sv/d2 | PASS |
| sim verilator/fifo_sync/sv-sv/d3 | PASS |
| sim verilator/fifo_sync/sv-sv/d17 | PASS |
| sim verilator/fifo_sync/sv-sv/d1000_ram | PASS |
| sim verilator/fifo_sync/sv-sv/w1 | PASS |
| sim verilator/fifo_sync/sv-sv/w8 | PASS |
| sim verilator/fifo_sync/sv-sv/w32 | PASS |
| sim verilator/fifo_sync/sv-sv/w129_d17 | PASS |
| sim verilator/fifo_sync/sv-sv/w1024_d4 | PASS |
| sim verilator/fifo_sync/sv-sv/fwft | PASS |
| sim verilator/fifo_sync/sv-sv/fwft_d1 | PASS |
| sim verilator/fifo_sync/sv-sv/ram | PASS |
| sim verilator/fifo_sync/sv-sv/fwft_ram | PASS |
| sim verilator/fifo_sync/sv-sv/fwft_ram_d3 | PASS |
| sim verilator/fifo_sync/sv-sv/sram | PASS |
| sim verilator/fifo_sync/sv-sv/fwft_sram | PASS |
| sim verilator/fifo_sync/sv-sv/ecc | PASS |
| sim verilator/fifo_sync/sv-sv/ecc_fwft | PASS |
| sim verilator/fifo_sync/sv-sv/ecc_ram | PASS |
| sim verilator/fifo_sync/sv-sv/ecc_fwft_ram | PASS |
| sim verilator/fifo_sync/sv-sv/ecc_sram | PASS |
| sim verilator/fifo_sync/sv-sv/ecc_fwft_sram | PASS |
| sim verilator/fifo_sync/sv-sv/ecc_w1 | PASS |
| sim verilator/fifo_sync/sv-sv/ecc_fwft_ram_d4 | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/default | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/d1 | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/d2 | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/d3 | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/d17 | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/d1000_ram | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/w1 | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/w8 | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/w32 | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/w129_d17 | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/w1024_d4 | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/fwft | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/fwft_d1 | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/ram | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/fwft_ram | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/fwft_ram_d3 | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/sram | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/fwft_sram | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/ecc | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/ecc_fwft | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/ecc_ram | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/ecc_fwft_ram | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/ecc_sram | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/ecc_fwft_sram | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/ecc_w1 | PASS |
| sim ghdl/fifo_sync/vhdl-vhdl/ecc_fwft_ram_d4 | PASS |
| sim xsim/fifo_sync/sv-sv/default | PASS |
| sim xsim/fifo_sync/sv-sv/d1 | PASS |
| sim xsim/fifo_sync/sv-sv/d2 | PASS |
| sim xsim/fifo_sync/sv-sv/d3 | PASS |
| sim xsim/fifo_sync/sv-sv/d17 | PASS |
| sim xsim/fifo_sync/sv-sv/d1000_ram | PASS |
| sim xsim/fifo_sync/sv-sv/w1 | PASS |
| sim xsim/fifo_sync/sv-sv/w8 | PASS |
| sim xsim/fifo_sync/sv-sv/w32 | PASS |
| sim xsim/fifo_sync/sv-sv/w129_d17 | PASS |
| sim xsim/fifo_sync/sv-sv/w1024_d4 | PASS |
| sim xsim/fifo_sync/sv-sv/fwft | PASS |
| sim xsim/fifo_sync/sv-sv/fwft_d1 | PASS |
| sim xsim/fifo_sync/sv-sv/ram | PASS |
| sim xsim/fifo_sync/sv-sv/fwft_ram | PASS |
| sim xsim/fifo_sync/sv-sv/fwft_ram_d3 | PASS |
| sim xsim/fifo_sync/sv-sv/sram | PASS |
| sim xsim/fifo_sync/sv-sv/fwft_sram | PASS |
| sim xsim/fifo_sync/sv-sv/ecc | PASS |
| sim xsim/fifo_sync/sv-sv/ecc_fwft | PASS |
| sim xsim/fifo_sync/sv-sv/ecc_ram | PASS |
| sim xsim/fifo_sync/sv-sv/ecc_fwft_ram | PASS |
| sim xsim/fifo_sync/sv-sv/ecc_sram | PASS |
| sim xsim/fifo_sync/sv-sv/ecc_fwft_sram | PASS |
| sim xsim/fifo_sync/sv-sv/ecc_w1 | PASS |
| sim xsim/fifo_sync/sv-sv/ecc_fwft_ram_d4 | PASS |
| sim xsim/fifo_sync/sv-vhdl/default | PASS |
| sim xsim/fifo_sync/sv-vhdl/d1 | PASS |
| sim xsim/fifo_sync/sv-vhdl/d2 | PASS |
| sim xsim/fifo_sync/sv-vhdl/d3 | PASS |
| sim xsim/fifo_sync/sv-vhdl/d17 | PASS |
| sim xsim/fifo_sync/sv-vhdl/d1000_ram | PASS |
| sim xsim/fifo_sync/sv-vhdl/w1 | PASS |
| sim xsim/fifo_sync/sv-vhdl/w8 | PASS |
| sim xsim/fifo_sync/sv-vhdl/w32 | PASS |
| sim xsim/fifo_sync/sv-vhdl/w129_d17 | PASS |
| sim xsim/fifo_sync/sv-vhdl/w1024_d4 | PASS |
| sim xsim/fifo_sync/sv-vhdl/fwft | PASS |
| sim xsim/fifo_sync/sv-vhdl/fwft_d1 | PASS |
| sim xsim/fifo_sync/sv-vhdl/ram | PASS |
| sim xsim/fifo_sync/sv-vhdl/fwft_ram | PASS |
| sim xsim/fifo_sync/sv-vhdl/fwft_ram_d3 | PASS |
| sim xsim/fifo_sync/sv-vhdl/sram | PASS |
| sim xsim/fifo_sync/sv-vhdl/fwft_sram | PASS |
| sim xsim/fifo_sync/sv-vhdl/ecc | PASS |
| sim xsim/fifo_sync/sv-vhdl/ecc_fwft | PASS |
| sim xsim/fifo_sync/sv-vhdl/ecc_ram | PASS |
| sim xsim/fifo_sync/sv-vhdl/ecc_fwft_ram | PASS |
| sim xsim/fifo_sync/sv-vhdl/ecc_sram | PASS |
| sim xsim/fifo_sync/sv-vhdl/ecc_fwft_sram | PASS |
| sim xsim/fifo_sync/sv-vhdl/ecc_w1 | PASS |
| sim xsim/fifo_sync/sv-vhdl/ecc_fwft_ram_d4 | PASS |
| sim modelsim/fifo_sync/sv-sv/default | PASS |
| sim modelsim/fifo_sync/sv-sv/d1 | PASS |
| sim modelsim/fifo_sync/sv-sv/d2 | PASS |
| sim modelsim/fifo_sync/sv-sv/d3 | PASS |
| sim modelsim/fifo_sync/sv-sv/d17 | PASS |
| sim modelsim/fifo_sync/sv-sv/d1000_ram | PASS |
| sim modelsim/fifo_sync/sv-sv/w1 | PASS |
| sim modelsim/fifo_sync/sv-sv/w8 | PASS |
| sim modelsim/fifo_sync/sv-sv/w32 | PASS |
| sim modelsim/fifo_sync/sv-sv/w129_d17 | PASS |
| sim modelsim/fifo_sync/sv-sv/w1024_d4 | PASS |
| sim modelsim/fifo_sync/sv-sv/fwft | PASS |
| sim modelsim/fifo_sync/sv-sv/fwft_d1 | PASS |
| sim modelsim/fifo_sync/sv-sv/ram | PASS |
| sim modelsim/fifo_sync/sv-sv/fwft_ram | PASS |
| sim modelsim/fifo_sync/sv-sv/fwft_ram_d3 | PASS |
| sim modelsim/fifo_sync/sv-sv/sram | PASS |
| sim modelsim/fifo_sync/sv-sv/fwft_sram | PASS |
| sim modelsim/fifo_sync/sv-sv/ecc | PASS |
| sim modelsim/fifo_sync/sv-sv/ecc_fwft | PASS |
| sim modelsim/fifo_sync/sv-sv/ecc_ram | PASS |
| sim modelsim/fifo_sync/sv-sv/ecc_fwft_ram | PASS |
| sim modelsim/fifo_sync/sv-sv/ecc_sram | PASS |
| sim modelsim/fifo_sync/sv-sv/ecc_fwft_sram | PASS |
| sim modelsim/fifo_sync/sv-sv/ecc_w1 | PASS |
| sim modelsim/fifo_sync/sv-sv/ecc_fwft_ram_d4 | PASS |
| sim modelsim/fifo_sync/sv-vhdl/default | PASS |
| sim modelsim/fifo_sync/sv-vhdl/d1 | PASS |
| sim modelsim/fifo_sync/sv-vhdl/d2 | PASS |
| sim modelsim/fifo_sync/sv-vhdl/d3 | PASS |
| sim modelsim/fifo_sync/sv-vhdl/d17 | PASS |
| sim modelsim/fifo_sync/sv-vhdl/d1000_ram | PASS |
| sim modelsim/fifo_sync/sv-vhdl/w1 | PASS |
| sim modelsim/fifo_sync/sv-vhdl/w8 | PASS |
| sim modelsim/fifo_sync/sv-vhdl/w32 | PASS |
| sim modelsim/fifo_sync/sv-vhdl/w129_d17 | PASS |
| sim modelsim/fifo_sync/sv-vhdl/w1024_d4 | PASS |
| sim modelsim/fifo_sync/sv-vhdl/fwft | PASS |
| sim modelsim/fifo_sync/sv-vhdl/fwft_d1 | PASS |
| sim modelsim/fifo_sync/sv-vhdl/ram | PASS |
| sim modelsim/fifo_sync/sv-vhdl/fwft_ram | PASS |
| sim modelsim/fifo_sync/sv-vhdl/fwft_ram_d3 | PASS |
| sim modelsim/fifo_sync/sv-vhdl/sram | PASS |
| sim modelsim/fifo_sync/sv-vhdl/fwft_sram | PASS |
| sim modelsim/fifo_sync/sv-vhdl/ecc | PASS |
| sim modelsim/fifo_sync/sv-vhdl/ecc_fwft | PASS |
| sim modelsim/fifo_sync/sv-vhdl/ecc_ram | PASS |
| sim modelsim/fifo_sync/sv-vhdl/ecc_fwft_ram | PASS |
| sim modelsim/fifo_sync/sv-vhdl/ecc_sram | PASS |
| sim modelsim/fifo_sync/sv-vhdl/ecc_fwft_sram | PASS |
| sim modelsim/fifo_sync/sv-vhdl/ecc_w1 | PASS |
| sim modelsim/fifo_sync/sv-vhdl/ecc_fwft_ram_d4 | PASS |
| uvm xsim/fifo_sync/default/sv/fifo_random_test | PASS |
| uvm xsim/fifo_sync/default/sv/fifo_full_rate_test | PASS |
| uvm xsim/fifo_sync/default/sv/fifo_fill_drain_test | PASS |
| uvm xsim/fifo_sync/default/sv/fifo_clr_reset_test | PASS |
| uvm xsim/fifo_sync/default/sv/fifo_ecc_test | PASS |
| uvm xsim/fifo_sync/default/vhdl/fifo_random_test | PASS |
| uvm xsim/fifo_sync/default/vhdl/fifo_full_rate_test | PASS |
| uvm xsim/fifo_sync/default/vhdl/fifo_fill_drain_test | PASS |
| uvm xsim/fifo_sync/default/vhdl/fifo_clr_reset_test | PASS |
| uvm xsim/fifo_sync/default/vhdl/fifo_ecc_test | PASS |
| uvm xsim/fifo_sync/d3/sv/fifo_random_test | PASS |
| uvm xsim/fifo_sync/d3/sv/fifo_full_rate_test | PASS |
| uvm xsim/fifo_sync/d3/sv/fifo_fill_drain_test | PASS |
| uvm xsim/fifo_sync/d3/sv/fifo_clr_reset_test | PASS |
| uvm xsim/fifo_sync/d3/sv/fifo_ecc_test | PASS |
| uvm xsim/fifo_sync/d3/vhdl/fifo_random_test | PASS |
| uvm xsim/fifo_sync/d3/vhdl/fifo_full_rate_test | PASS |
| uvm xsim/fifo_sync/d3/vhdl/fifo_fill_drain_test | PASS |
| uvm xsim/fifo_sync/d3/vhdl/fifo_clr_reset_test | PASS |
| uvm xsim/fifo_sync/d3/vhdl/fifo_ecc_test | PASS |
| uvm xsim/fifo_sync/fwft/sv/fifo_random_test | PASS |
| uvm xsim/fifo_sync/fwft/sv/fifo_full_rate_test | PASS |
| uvm xsim/fifo_sync/fwft/sv/fifo_fill_drain_test | PASS |
| uvm xsim/fifo_sync/fwft/sv/fifo_clr_reset_test | PASS |
| uvm xsim/fifo_sync/fwft/sv/fifo_ecc_test | PASS |
| uvm xsim/fifo_sync/fwft/vhdl/fifo_random_test | PASS |
| uvm xsim/fifo_sync/fwft/vhdl/fifo_full_rate_test | PASS |
| uvm xsim/fifo_sync/fwft/vhdl/fifo_fill_drain_test | PASS |
| uvm xsim/fifo_sync/fwft/vhdl/fifo_clr_reset_test | PASS |
| uvm xsim/fifo_sync/fwft/vhdl/fifo_ecc_test | PASS |
| uvm xsim/fifo_sync/fwft_ram/sv/fifo_random_test | PASS |
| uvm xsim/fifo_sync/fwft_ram/sv/fifo_full_rate_test | PASS |
| uvm xsim/fifo_sync/fwft_ram/sv/fifo_fill_drain_test | PASS |
| uvm xsim/fifo_sync/fwft_ram/sv/fifo_clr_reset_test | PASS |
| uvm xsim/fifo_sync/fwft_ram/sv/fifo_ecc_test | PASS |
| uvm xsim/fifo_sync/fwft_ram/vhdl/fifo_random_test | PASS |
| uvm xsim/fifo_sync/fwft_ram/vhdl/fifo_full_rate_test | PASS |
| uvm xsim/fifo_sync/fwft_ram/vhdl/fifo_fill_drain_test | PASS |
| uvm xsim/fifo_sync/fwft_ram/vhdl/fifo_clr_reset_test | PASS |
| uvm xsim/fifo_sync/fwft_ram/vhdl/fifo_ecc_test | PASS |
| uvm xsim/fifo_sync/ecc/sv/fifo_random_test | PASS |
| uvm xsim/fifo_sync/ecc/sv/fifo_full_rate_test | PASS |
| uvm xsim/fifo_sync/ecc/sv/fifo_fill_drain_test | PASS |
| uvm xsim/fifo_sync/ecc/sv/fifo_clr_reset_test | PASS |
| uvm xsim/fifo_sync/ecc/sv/fifo_ecc_test | PASS |
| uvm xsim/fifo_sync/ecc/vhdl/fifo_random_test | PASS |
| uvm xsim/fifo_sync/ecc/vhdl/fifo_full_rate_test | PASS |
| uvm xsim/fifo_sync/ecc/vhdl/fifo_fill_drain_test | PASS |
| uvm xsim/fifo_sync/ecc/vhdl/fifo_clr_reset_test | PASS |
| uvm xsim/fifo_sync/ecc/vhdl/fifo_ecc_test | PASS |
| uvm xsim/fifo_sync/ecc_fwft_ram/sv/fifo_random_test | PASS |
| uvm xsim/fifo_sync/ecc_fwft_ram/sv/fifo_full_rate_test | PASS |
| uvm xsim/fifo_sync/ecc_fwft_ram/sv/fifo_fill_drain_test | PASS |
| uvm xsim/fifo_sync/ecc_fwft_ram/sv/fifo_clr_reset_test | PASS |
| uvm xsim/fifo_sync/ecc_fwft_ram/sv/fifo_ecc_test | PASS |
| uvm xsim/fifo_sync/ecc_fwft_ram/vhdl/fifo_random_test | PASS |
| uvm xsim/fifo_sync/ecc_fwft_ram/vhdl/fifo_full_rate_test | PASS |
| uvm xsim/fifo_sync/ecc_fwft_ram/vhdl/fifo_fill_drain_test | PASS |
| uvm xsim/fifo_sync/ecc_fwft_ram/vhdl/fifo_clr_reset_test | PASS |
| uvm xsim/fifo_sync/ecc_fwft_ram/vhdl/fifo_ecc_test | PASS |
| uvm xsim/fifo_sync/sram/sv/fifo_random_test | PASS |
| uvm xsim/fifo_sync/sram/sv/fifo_full_rate_test | PASS |
| uvm xsim/fifo_sync/sram/sv/fifo_fill_drain_test | PASS |
| uvm xsim/fifo_sync/sram/sv/fifo_clr_reset_test | PASS |
| uvm xsim/fifo_sync/sram/sv/fifo_ecc_test | PASS |
| uvm xsim/fifo_sync/sram/vhdl/fifo_random_test | PASS |
| uvm xsim/fifo_sync/sram/vhdl/fifo_full_rate_test | PASS |
| uvm xsim/fifo_sync/sram/vhdl/fifo_fill_drain_test | PASS |
| uvm xsim/fifo_sync/sram/vhdl/fifo_clr_reset_test | PASS |
| uvm xsim/fifo_sync/sram/vhdl/fifo_ecc_test | PASS |
| uvm-mutant xsim/fifo_sync/wrap_off_by_one  (killed by fifo_random_test, fifo_full_rate_test, fifo_fill_drain_test, fifo_ecc_test) | PASS |
| uvm-mutant xsim/fifo_sync/full_from_pointers  (killed by fifo_random_test, fifo_fill_drain_test, fifo_ecc_test) | PASS |
| uvm-mutant xsim/fifo_sync/prefetch_not_counted  (killed by fifo_random_test, fifo_full_rate_test, fifo_fill_drain_test, fifo_clr_reset_test, fifo_ecc_test) | PASS |
| uvm-mutant xsim/fifo_sync/decoder_bypassed  (killed by fifo_random_test, fifo_ecc_test) | PASS |
| mutant fifo_sync/wrap_off_by_one  (sim icarus killed (FAIL [tb] 290000: rd_data ea8a, model 4619)) | PASS |
| mutant fifo_sync/full_from_pointers  (sim icarus killed (FAIL [tb] 220000: full 0 at size 16)) | PASS |
| mutant fifo_sync/prefetch_not_counted  (sim icarus killed (FAIL [tb] 110000: head 8f3a, model 4619)) | PASS |
| mutant fifo_sync/decoder_bypassed  (sim icarus killed (FAIL [tb] 4700000: rd_data 5679, model 5678)) | PASS |

### if_err

Run: `verify_if_err.py --sim local --lint --fpga --mutants --uvm  (2026-12-18 19:29)`

| Entry | Result |
|---|---|
| lint verilator claude_apb_if_err/default | PASS |
| lint ghdl claude_apb_if_err/default | PASS |
| synth yosys claude_apb_if_err/default (sv) | PASS |
| synth yosys+ghdl claude_apb_if_err/default (vhdl) | PASS |
| lint verilator claude_apb_if_err/a10 | PASS |
| lint ghdl claude_apb_if_err/a10 | PASS |
| synth yosys claude_apb_if_err/a10 (sv) | PASS |
| synth yosys+ghdl claude_apb_if_err/a10 (vhdl) | PASS |
| lint verilator claude_apb_if_err/a1 | PASS |
| lint ghdl claude_apb_if_err/a1 | PASS |
| synth yosys claude_apb_if_err/a1 (sv) | PASS |
| synth yosys+ghdl claude_apb_if_err/a1 (vhdl) | PASS |
| lint verilator claude_apb_if_err/d8 | PASS |
| lint ghdl claude_apb_if_err/d8 | PASS |
| synth yosys claude_apb_if_err/d8 (sv) | PASS |
| synth yosys+ghdl claude_apb_if_err/d8 (vhdl) | PASS |
| lint verilator claude_apb_if_err/d16 | PASS |
| lint ghdl claude_apb_if_err/d16 | PASS |
| synth yosys claude_apb_if_err/d16 (sv) | PASS |
| synth yosys+ghdl claude_apb_if_err/d16 (vhdl) | PASS |
| lint verilator claude_apb_if_err/d64 | PASS |
| lint ghdl claude_apb_if_err/d64 | PASS |
| synth yosys claude_apb_if_err/d64 (sv) | PASS |
| synth yosys+ghdl claude_apb_if_err/d64 (vhdl) | PASS |
| lint verilator claude_apb_if_err/d8_a1 | PASS |
| lint ghdl claude_apb_if_err/d8_a1 | PASS |
| synth yosys claude_apb_if_err/d8_a1 (sv) | PASS |
| synth yosys+ghdl claude_apb_if_err/d8_a1 (vhdl) | PASS |
| lint verilator claude_apb_if_err/d64_a10 | PASS |
| lint ghdl claude_apb_if_err/d64_a10 | PASS |
| synth yosys claude_apb_if_err/d64_a10 (sv) | PASS |
| synth yosys+ghdl claude_apb_if_err/d64_a10 (vhdl) | PASS |
| param-check claude_apb_if_err DATA_W=24 | PASS |
| param-check claude_apb_if_err DATA_W=128 | PASS |
| param-check claude_apb_if_err ADDR_W=11 | PASS |
| lint verilator claude_ahb_if_err/default | PASS |
| lint ghdl claude_ahb_if_err/default | PASS |
| synth yosys claude_ahb_if_err/default (sv) | PASS |
| synth yosys+ghdl claude_ahb_if_err/default (vhdl) | PASS |
| lint verilator claude_ahb_if_err/a10 | PASS |
| lint ghdl claude_ahb_if_err/a10 | PASS |
| synth yosys claude_ahb_if_err/a10 (sv) | PASS |
| synth yosys+ghdl claude_ahb_if_err/a10 (vhdl) | PASS |
| lint verilator claude_ahb_if_err/a1 | PASS |
| lint ghdl claude_ahb_if_err/a1 | PASS |
| synth yosys claude_ahb_if_err/a1 (sv) | PASS |
| synth yosys+ghdl claude_ahb_if_err/a1 (vhdl) | PASS |
| lint verilator claude_ahb_if_err/d8 | PASS |
| lint ghdl claude_ahb_if_err/d8 | PASS |
| synth yosys claude_ahb_if_err/d8 (sv) | PASS |
| synth yosys+ghdl claude_ahb_if_err/d8 (vhdl) | PASS |
| lint verilator claude_ahb_if_err/d16 | PASS |
| lint ghdl claude_ahb_if_err/d16 | PASS |
| synth yosys claude_ahb_if_err/d16 (sv) | PASS |
| synth yosys+ghdl claude_ahb_if_err/d16 (vhdl) | PASS |
| lint verilator claude_ahb_if_err/d64 | PASS |
| lint ghdl claude_ahb_if_err/d64 | PASS |
| synth yosys claude_ahb_if_err/d64 (sv) | PASS |
| synth yosys+ghdl claude_ahb_if_err/d64 (vhdl) | PASS |
| lint verilator claude_ahb_if_err/d8_a1 | PASS |
| lint ghdl claude_ahb_if_err/d8_a1 | PASS |
| synth yosys claude_ahb_if_err/d8_a1 (sv) | PASS |
| synth yosys+ghdl claude_ahb_if_err/d8_a1 (vhdl) | PASS |
| lint verilator claude_ahb_if_err/d64_a10 | PASS |
| lint ghdl claude_ahb_if_err/d64_a10 | PASS |
| synth yosys claude_ahb_if_err/d64_a10 (sv) | PASS |
| synth yosys+ghdl claude_ahb_if_err/d64_a10 (vhdl) | PASS |
| param-check claude_ahb_if_err DATA_W=24 | PASS |
| param-check claude_ahb_if_err DATA_W=128 | PASS |
| param-check claude_ahb_if_err ADDR_W=11 | PASS |
| lint verilator claude_axi4l_if_err/default | PASS |
| lint ghdl claude_axi4l_if_err/default | PASS |
| synth yosys claude_axi4l_if_err/default (sv) | PASS |
| synth yosys+ghdl claude_axi4l_if_err/default (vhdl) | PASS |
| lint verilator claude_axi4l_if_err/a10 | PASS |
| lint ghdl claude_axi4l_if_err/a10 | PASS |
| synth yosys claude_axi4l_if_err/a10 (sv) | PASS |
| synth yosys+ghdl claude_axi4l_if_err/a10 (vhdl) | PASS |
| lint verilator claude_axi4l_if_err/a1 | PASS |
| lint ghdl claude_axi4l_if_err/a1 | PASS |
| synth yosys claude_axi4l_if_err/a1 (sv) | PASS |
| synth yosys+ghdl claude_axi4l_if_err/a1 (vhdl) | PASS |
| lint verilator claude_axi4l_if_err/d8 | PASS |
| lint ghdl claude_axi4l_if_err/d8 | PASS |
| synth yosys claude_axi4l_if_err/d8 (sv) | PASS |
| synth yosys+ghdl claude_axi4l_if_err/d8 (vhdl) | PASS |
| lint verilator claude_axi4l_if_err/d16 | PASS |
| lint ghdl claude_axi4l_if_err/d16 | PASS |
| synth yosys claude_axi4l_if_err/d16 (sv) | PASS |
| synth yosys+ghdl claude_axi4l_if_err/d16 (vhdl) | PASS |
| lint verilator claude_axi4l_if_err/d64 | PASS |
| lint ghdl claude_axi4l_if_err/d64 | PASS |
| synth yosys claude_axi4l_if_err/d64 (sv) | PASS |
| synth yosys+ghdl claude_axi4l_if_err/d64 (vhdl) | PASS |
| lint verilator claude_axi4l_if_err/d8_a1 | PASS |
| lint ghdl claude_axi4l_if_err/d8_a1 | PASS |
| synth yosys claude_axi4l_if_err/d8_a1 (sv) | PASS |
| synth yosys+ghdl claude_axi4l_if_err/d8_a1 (vhdl) | PASS |
| lint verilator claude_axi4l_if_err/d64_a10 | PASS |
| lint ghdl claude_axi4l_if_err/d64_a10 | PASS |
| synth yosys claude_axi4l_if_err/d64_a10 (sv) | PASS |
| synth yosys+ghdl claude_axi4l_if_err/d64_a10 (vhdl) | PASS |
| param-check claude_axi4l_if_err DATA_W=24 | PASS |
| param-check claude_axi4l_if_err DATA_W=128 | PASS |
| param-check claude_axi4l_if_err ADDR_W=11 | PASS |
| lint verilator claude_wb_if_err/default | PASS |
| lint ghdl claude_wb_if_err/default | PASS |
| synth yosys claude_wb_if_err/default (sv) | PASS |
| synth yosys+ghdl claude_wb_if_err/default (vhdl) | PASS |
| lint verilator claude_wb_if_err/a10 | PASS |
| lint ghdl claude_wb_if_err/a10 | PASS |
| synth yosys claude_wb_if_err/a10 (sv) | PASS |
| synth yosys+ghdl claude_wb_if_err/a10 (vhdl) | PASS |
| lint verilator claude_wb_if_err/a1 | PASS |
| lint ghdl claude_wb_if_err/a1 | PASS |
| synth yosys claude_wb_if_err/a1 (sv) | PASS |
| synth yosys+ghdl claude_wb_if_err/a1 (vhdl) | PASS |
| lint verilator claude_wb_if_err/d8 | PASS |
| lint ghdl claude_wb_if_err/d8 | PASS |
| synth yosys claude_wb_if_err/d8 (sv) | PASS |
| synth yosys+ghdl claude_wb_if_err/d8 (vhdl) | PASS |
| lint verilator claude_wb_if_err/d16 | PASS |
| lint ghdl claude_wb_if_err/d16 | PASS |
| synth yosys claude_wb_if_err/d16 (sv) | PASS |
| synth yosys+ghdl claude_wb_if_err/d16 (vhdl) | PASS |
| lint verilator claude_wb_if_err/d64 | PASS |
| lint ghdl claude_wb_if_err/d64 | PASS |
| synth yosys claude_wb_if_err/d64 (sv) | PASS |
| synth yosys+ghdl claude_wb_if_err/d64 (vhdl) | PASS |
| lint verilator claude_wb_if_err/d8_a1 | PASS |
| lint ghdl claude_wb_if_err/d8_a1 | PASS |
| synth yosys claude_wb_if_err/d8_a1 (sv) | PASS |
| synth yosys+ghdl claude_wb_if_err/d8_a1 (vhdl) | PASS |
| lint verilator claude_wb_if_err/d64_a10 | PASS |
| lint ghdl claude_wb_if_err/d64_a10 | PASS |
| synth yosys claude_wb_if_err/d64_a10 (sv) | PASS |
| synth yosys+ghdl claude_wb_if_err/d64_a10 (vhdl) | PASS |
| param-check claude_wb_if_err DATA_W=24 | PASS |
| param-check claude_wb_if_err DATA_W=128 | PASS |
| param-check claude_wb_if_err ADDR_W=11 | PASS |
| synth vivado apb_if_err (sv) | PASS |
| synth quartus apb_if_err (sv) | PASS |
| synth vivado apb_if_err (vhdl) | PASS |
| synth quartus apb_if_err (vhdl) | PASS |
| synth vivado ahb_if_err (sv) | PASS |
| synth quartus ahb_if_err (sv) | PASS |
| synth vivado ahb_if_err (vhdl) | PASS |
| synth quartus ahb_if_err (vhdl) | PASS |
| synth vivado axi4l_if_err (sv) | PASS |
| synth quartus axi4l_if_err (sv) | PASS |
| synth vivado axi4l_if_err (vhdl) | PASS |
| synth quartus axi4l_if_err (vhdl) | PASS |
| synth vivado wb_if_err (sv) | PASS |
| synth quartus wb_if_err (sv) | PASS |
| synth vivado wb_if_err (vhdl) | PASS |
| synth quartus wb_if_err (vhdl) | PASS |
| sim icarus/apb/sv-sv/default | PASS |
| sim icarus/apb/sv-sv/a10 | PASS |
| sim icarus/apb/sv-sv/a1 | PASS |
| sim icarus/apb/sv-sv/d8 | PASS |
| sim icarus/apb/sv-sv/d16 | PASS |
| sim icarus/apb/sv-sv/d64 | PASS |
| sim icarus/apb/sv-sv/d8_a1 | PASS |
| sim icarus/apb/sv-sv/d64_a10 | PASS |
| sim icarus/ahb/sv-sv/default | PASS |
| sim icarus/ahb/sv-sv/a10 | PASS |
| sim icarus/ahb/sv-sv/a1 | PASS |
| sim icarus/ahb/sv-sv/d8 | PASS |
| sim icarus/ahb/sv-sv/d16 | PASS |
| sim icarus/ahb/sv-sv/d64 | PASS |
| sim icarus/ahb/sv-sv/d8_a1 | PASS |
| sim icarus/ahb/sv-sv/d64_a10 | PASS |
| sim icarus/axi4l/sv-sv/default | PASS |
| sim icarus/axi4l/sv-sv/a10 | PASS |
| sim icarus/axi4l/sv-sv/a1 | PASS |
| sim icarus/axi4l/sv-sv/d8 | PASS |
| sim icarus/axi4l/sv-sv/d16 | PASS |
| sim icarus/axi4l/sv-sv/d64 | PASS |
| sim icarus/axi4l/sv-sv/d8_a1 | PASS |
| sim icarus/axi4l/sv-sv/d64_a10 | PASS |
| sim icarus/wb/sv-sv/default | PASS |
| sim icarus/wb/sv-sv/a10 | PASS |
| sim icarus/wb/sv-sv/a1 | PASS |
| sim icarus/wb/sv-sv/d8 | PASS |
| sim icarus/wb/sv-sv/d16 | PASS |
| sim icarus/wb/sv-sv/d64 | PASS |
| sim icarus/wb/sv-sv/d8_a1 | PASS |
| sim icarus/wb/sv-sv/d64_a10 | PASS |
| sim verilator/apb/sv-sv/default | PASS |
| sim verilator/apb/sv-sv/a10 | PASS |
| sim verilator/apb/sv-sv/a1 | PASS |
| sim verilator/apb/sv-sv/d8 | PASS |
| sim verilator/apb/sv-sv/d16 | PASS |
| sim verilator/apb/sv-sv/d64 | PASS |
| sim verilator/apb/sv-sv/d8_a1 | PASS |
| sim verilator/apb/sv-sv/d64_a10 | PASS |
| sim verilator/ahb/sv-sv/default | PASS |
| sim verilator/ahb/sv-sv/a10 | PASS |
| sim verilator/ahb/sv-sv/a1 | PASS |
| sim verilator/ahb/sv-sv/d8 | PASS |
| sim verilator/ahb/sv-sv/d16 | PASS |
| sim verilator/ahb/sv-sv/d64 | PASS |
| sim verilator/ahb/sv-sv/d8_a1 | PASS |
| sim verilator/ahb/sv-sv/d64_a10 | PASS |
| sim verilator/axi4l/sv-sv/default | PASS |
| sim verilator/axi4l/sv-sv/a10 | PASS |
| sim verilator/axi4l/sv-sv/a1 | PASS |
| sim verilator/axi4l/sv-sv/d8 | PASS |
| sim verilator/axi4l/sv-sv/d16 | PASS |
| sim verilator/axi4l/sv-sv/d64 | PASS |
| sim verilator/axi4l/sv-sv/d8_a1 | PASS |
| sim verilator/axi4l/sv-sv/d64_a10 | PASS |
| sim verilator/wb/sv-sv/default | PASS |
| sim verilator/wb/sv-sv/a10 | PASS |
| sim verilator/wb/sv-sv/a1 | PASS |
| sim verilator/wb/sv-sv/d8 | PASS |
| sim verilator/wb/sv-sv/d16 | PASS |
| sim verilator/wb/sv-sv/d64 | PASS |
| sim verilator/wb/sv-sv/d8_a1 | PASS |
| sim verilator/wb/sv-sv/d64_a10 | PASS |
| sim ghdl/apb/vhdl-vhdl/default | PASS |
| sim ghdl/apb/vhdl-vhdl/a10 | PASS |
| sim ghdl/apb/vhdl-vhdl/a1 | PASS |
| sim ghdl/apb/vhdl-vhdl/d8 | PASS |
| sim ghdl/apb/vhdl-vhdl/d16 | PASS |
| sim ghdl/apb/vhdl-vhdl/d64 | PASS |
| sim ghdl/apb/vhdl-vhdl/d8_a1 | PASS |
| sim ghdl/apb/vhdl-vhdl/d64_a10 | PASS |
| sim ghdl/ahb/vhdl-vhdl/default | PASS |
| sim ghdl/ahb/vhdl-vhdl/a10 | PASS |
| sim ghdl/ahb/vhdl-vhdl/a1 | PASS |
| sim ghdl/ahb/vhdl-vhdl/d8 | PASS |
| sim ghdl/ahb/vhdl-vhdl/d16 | PASS |
| sim ghdl/ahb/vhdl-vhdl/d64 | PASS |
| sim ghdl/ahb/vhdl-vhdl/d8_a1 | PASS |
| sim ghdl/ahb/vhdl-vhdl/d64_a10 | PASS |
| sim ghdl/axi4l/vhdl-vhdl/default | PASS |
| sim ghdl/axi4l/vhdl-vhdl/a10 | PASS |
| sim ghdl/axi4l/vhdl-vhdl/a1 | PASS |
| sim ghdl/axi4l/vhdl-vhdl/d8 | PASS |
| sim ghdl/axi4l/vhdl-vhdl/d16 | PASS |
| sim ghdl/axi4l/vhdl-vhdl/d64 | PASS |
| sim ghdl/axi4l/vhdl-vhdl/d8_a1 | PASS |
| sim ghdl/axi4l/vhdl-vhdl/d64_a10 | PASS |
| sim ghdl/wb/vhdl-vhdl/default | PASS |
| sim ghdl/wb/vhdl-vhdl/a10 | PASS |
| sim ghdl/wb/vhdl-vhdl/a1 | PASS |
| sim ghdl/wb/vhdl-vhdl/d8 | PASS |
| sim ghdl/wb/vhdl-vhdl/d16 | PASS |
| sim ghdl/wb/vhdl-vhdl/d64 | PASS |
| sim ghdl/wb/vhdl-vhdl/d8_a1 | PASS |
| sim ghdl/wb/vhdl-vhdl/d64_a10 | PASS |
| sim xsim/apb/sv-sv/default | PASS |
| sim xsim/apb/sv-sv/a10 | PASS |
| sim xsim/apb/sv-sv/a1 | PASS |
| sim xsim/apb/sv-sv/d8 | PASS |
| sim xsim/apb/sv-sv/d16 | PASS |
| sim xsim/apb/sv-sv/d64 | PASS |
| sim xsim/apb/sv-sv/d8_a1 | PASS |
| sim xsim/apb/sv-sv/d64_a10 | PASS |
| sim xsim/apb/sv-vhdl/default | PASS |
| sim xsim/apb/sv-vhdl/a10 | PASS |
| sim xsim/apb/sv-vhdl/a1 | PASS |
| sim xsim/apb/sv-vhdl/d8 | PASS |
| sim xsim/apb/sv-vhdl/d16 | PASS |
| sim xsim/apb/sv-vhdl/d64 | PASS |
| sim xsim/apb/sv-vhdl/d8_a1 | PASS |
| sim xsim/apb/sv-vhdl/d64_a10 | PASS |
| sim xsim/ahb/sv-sv/default | PASS |
| sim xsim/ahb/sv-sv/a10 | PASS |
| sim xsim/ahb/sv-sv/a1 | PASS |
| sim xsim/ahb/sv-sv/d8 | PASS |
| sim xsim/ahb/sv-sv/d16 | PASS |
| sim xsim/ahb/sv-sv/d64 | PASS |
| sim xsim/ahb/sv-sv/d8_a1 | PASS |
| sim xsim/ahb/sv-sv/d64_a10 | PASS |
| sim xsim/ahb/sv-vhdl/default | PASS |
| sim xsim/ahb/sv-vhdl/a10 | PASS |
| sim xsim/ahb/sv-vhdl/a1 | PASS |
| sim xsim/ahb/sv-vhdl/d8 | PASS |
| sim xsim/ahb/sv-vhdl/d16 | PASS |
| sim xsim/ahb/sv-vhdl/d64 | PASS |
| sim xsim/ahb/sv-vhdl/d8_a1 | PASS |
| sim xsim/ahb/sv-vhdl/d64_a10 | PASS |
| sim xsim/axi4l/sv-sv/default | PASS |
| sim xsim/axi4l/sv-sv/a10 | PASS |
| sim xsim/axi4l/sv-sv/a1 | PASS |
| sim xsim/axi4l/sv-sv/d8 | PASS |
| sim xsim/axi4l/sv-sv/d16 | PASS |
| sim xsim/axi4l/sv-sv/d64 | PASS |
| sim xsim/axi4l/sv-sv/d8_a1 | PASS |
| sim xsim/axi4l/sv-sv/d64_a10 | PASS |
| sim xsim/axi4l/sv-vhdl/default | PASS |
| sim xsim/axi4l/sv-vhdl/a10 | PASS |
| sim xsim/axi4l/sv-vhdl/a1 | PASS |
| sim xsim/axi4l/sv-vhdl/d8 | PASS |
| sim xsim/axi4l/sv-vhdl/d16 | PASS |
| sim xsim/axi4l/sv-vhdl/d64 | PASS |
| sim xsim/axi4l/sv-vhdl/d8_a1 | PASS |
| sim xsim/axi4l/sv-vhdl/d64_a10 | PASS |
| sim xsim/wb/sv-sv/default | PASS |
| sim xsim/wb/sv-sv/a10 | PASS |
| sim xsim/wb/sv-sv/a1 | PASS |
| sim xsim/wb/sv-sv/d8 | PASS |
| sim xsim/wb/sv-sv/d16 | PASS |
| sim xsim/wb/sv-sv/d64 | PASS |
| sim xsim/wb/sv-sv/d8_a1 | PASS |
| sim xsim/wb/sv-sv/d64_a10 | PASS |
| sim xsim/wb/sv-vhdl/default | PASS |
| sim xsim/wb/sv-vhdl/a10 | PASS |
| sim xsim/wb/sv-vhdl/a1 | PASS |
| sim xsim/wb/sv-vhdl/d8 | PASS |
| sim xsim/wb/sv-vhdl/d16 | PASS |
| sim xsim/wb/sv-vhdl/d64 | PASS |
| sim xsim/wb/sv-vhdl/d8_a1 | PASS |
| sim xsim/wb/sv-vhdl/d64_a10 | PASS |
| sim modelsim/apb/sv-sv/default | PASS |
| sim modelsim/apb/sv-sv/a10 | PASS |
| sim modelsim/apb/sv-sv/a1 | PASS |
| sim modelsim/apb/sv-sv/d8 | PASS |
| sim modelsim/apb/sv-sv/d16 | PASS |
| sim modelsim/apb/sv-sv/d64 | PASS |
| sim modelsim/apb/sv-sv/d8_a1 | PASS |
| sim modelsim/apb/sv-sv/d64_a10 | PASS |
| sim modelsim/apb/sv-vhdl/default | PASS |
| sim modelsim/apb/sv-vhdl/a10 | PASS |
| sim modelsim/apb/sv-vhdl/a1 | PASS |
| sim modelsim/apb/sv-vhdl/d8 | PASS |
| sim modelsim/apb/sv-vhdl/d16 | PASS |
| sim modelsim/apb/sv-vhdl/d64 | PASS |
| sim modelsim/apb/sv-vhdl/d8_a1 | PASS |
| sim modelsim/apb/sv-vhdl/d64_a10 | PASS |
| sim modelsim/ahb/sv-sv/default | PASS |
| sim modelsim/ahb/sv-sv/a10 | PASS |
| sim modelsim/ahb/sv-sv/a1 | PASS |
| sim modelsim/ahb/sv-sv/d8 | PASS |
| sim modelsim/ahb/sv-sv/d16 | PASS |
| sim modelsim/ahb/sv-sv/d64 | PASS |
| sim modelsim/ahb/sv-sv/d8_a1 | PASS |
| sim modelsim/ahb/sv-sv/d64_a10 | PASS |
| sim modelsim/ahb/sv-vhdl/default | PASS |
| sim modelsim/ahb/sv-vhdl/a10 | PASS |
| sim modelsim/ahb/sv-vhdl/a1 | PASS |
| sim modelsim/ahb/sv-vhdl/d8 | PASS |
| sim modelsim/ahb/sv-vhdl/d16 | PASS |
| sim modelsim/ahb/sv-vhdl/d64 | PASS |
| sim modelsim/ahb/sv-vhdl/d8_a1 | PASS |
| sim modelsim/ahb/sv-vhdl/d64_a10 | PASS |
| sim modelsim/axi4l/sv-sv/default | PASS |
| sim modelsim/axi4l/sv-sv/a10 | PASS |
| sim modelsim/axi4l/sv-sv/a1 | PASS |
| sim modelsim/axi4l/sv-sv/d8 | PASS |
| sim modelsim/axi4l/sv-sv/d16 | PASS |
| sim modelsim/axi4l/sv-sv/d64 | PASS |
| sim modelsim/axi4l/sv-sv/d8_a1 | PASS |
| sim modelsim/axi4l/sv-sv/d64_a10 | PASS |
| sim modelsim/axi4l/sv-vhdl/default | PASS |
| sim modelsim/axi4l/sv-vhdl/a10 | PASS |
| sim modelsim/axi4l/sv-vhdl/a1 | PASS |
| sim modelsim/axi4l/sv-vhdl/d8 | PASS |
| sim modelsim/axi4l/sv-vhdl/d16 | PASS |
| sim modelsim/axi4l/sv-vhdl/d64 | PASS |
| sim modelsim/axi4l/sv-vhdl/d8_a1 | PASS |
| sim modelsim/axi4l/sv-vhdl/d64_a10 | PASS |
| sim modelsim/wb/sv-sv/default | PASS |
| sim modelsim/wb/sv-sv/a10 | PASS |
| sim modelsim/wb/sv-sv/a1 | PASS |
| sim modelsim/wb/sv-sv/d8 | PASS |
| sim modelsim/wb/sv-sv/d16 | PASS |
| sim modelsim/wb/sv-sv/d64 | PASS |
| sim modelsim/wb/sv-sv/d8_a1 | PASS |
| sim modelsim/wb/sv-sv/d64_a10 | PASS |
| sim modelsim/wb/sv-vhdl/default | PASS |
| sim modelsim/wb/sv-vhdl/a10 | PASS |
| sim modelsim/wb/sv-vhdl/a1 | PASS |
| sim modelsim/wb/sv-vhdl/d8 | PASS |
| sim modelsim/wb/sv-vhdl/d16 | PASS |
| sim modelsim/wb/sv-vhdl/d64 | PASS |
| sim modelsim/wb/sv-vhdl/d8_a1 | PASS |
| sim modelsim/wb/sv-vhdl/d64_a10 | PASS |
| uvm xsim/apb/default/sv/iferr_random_test | PASS |
| uvm xsim/apb/default/sv/iferr_error_test | PASS |
| uvm xsim/apb/default/sv/iferr_b2b_test | PASS |
| uvm xsim/apb/default/sv/iferr_reset_test | PASS |
| uvm xsim/apb/default/vhdl/iferr_random_test | PASS |
| uvm xsim/apb/default/vhdl/iferr_error_test | PASS |
| uvm xsim/apb/default/vhdl/iferr_b2b_test | PASS |
| uvm xsim/apb/default/vhdl/iferr_reset_test | PASS |
| uvm xsim/apb/a1/sv/iferr_random_test | PASS |
| uvm xsim/apb/a1/sv/iferr_error_test | PASS |
| uvm xsim/apb/a1/sv/iferr_b2b_test | PASS |
| uvm xsim/apb/a1/sv/iferr_reset_test | PASS |
| uvm xsim/apb/a1/vhdl/iferr_random_test | PASS |
| uvm xsim/apb/a1/vhdl/iferr_error_test | PASS |
| uvm xsim/apb/a1/vhdl/iferr_b2b_test | PASS |
| uvm xsim/apb/a1/vhdl/iferr_reset_test | PASS |
| uvm xsim/apb/d8/sv/iferr_random_test | PASS |
| uvm xsim/apb/d8/sv/iferr_error_test | PASS |
| uvm xsim/apb/d8/sv/iferr_b2b_test | PASS |
| uvm xsim/apb/d8/sv/iferr_reset_test | PASS |
| uvm xsim/apb/d8/vhdl/iferr_random_test | PASS |
| uvm xsim/apb/d8/vhdl/iferr_error_test | PASS |
| uvm xsim/apb/d8/vhdl/iferr_b2b_test | PASS |
| uvm xsim/apb/d8/vhdl/iferr_reset_test | PASS |
| uvm xsim/apb/d64_a10/sv/iferr_random_test | PASS |
| uvm xsim/apb/d64_a10/sv/iferr_error_test | PASS |
| uvm xsim/apb/d64_a10/sv/iferr_b2b_test | PASS |
| uvm xsim/apb/d64_a10/sv/iferr_reset_test | PASS |
| uvm xsim/apb/d64_a10/vhdl/iferr_random_test | PASS |
| uvm xsim/apb/d64_a10/vhdl/iferr_error_test | PASS |
| uvm xsim/apb/d64_a10/vhdl/iferr_b2b_test | PASS |
| uvm xsim/apb/d64_a10/vhdl/iferr_reset_test | PASS |
| uvm xsim/ahb/default/sv/iferr_random_test | PASS |
| uvm xsim/ahb/default/sv/iferr_error_test | PASS |
| uvm xsim/ahb/default/sv/iferr_b2b_test | PASS |
| uvm xsim/ahb/default/sv/iferr_reset_test | PASS |
| uvm xsim/ahb/default/vhdl/iferr_random_test | PASS |
| uvm xsim/ahb/default/vhdl/iferr_error_test | PASS |
| uvm xsim/ahb/default/vhdl/iferr_b2b_test | PASS |
| uvm xsim/ahb/default/vhdl/iferr_reset_test | PASS |
| uvm xsim/ahb/a1/sv/iferr_random_test | PASS |
| uvm xsim/ahb/a1/sv/iferr_error_test | PASS |
| uvm xsim/ahb/a1/sv/iferr_b2b_test | PASS |
| uvm xsim/ahb/a1/sv/iferr_reset_test | PASS |
| uvm xsim/ahb/a1/vhdl/iferr_random_test | PASS |
| uvm xsim/ahb/a1/vhdl/iferr_error_test | PASS |
| uvm xsim/ahb/a1/vhdl/iferr_b2b_test | PASS |
| uvm xsim/ahb/a1/vhdl/iferr_reset_test | PASS |
| uvm xsim/ahb/d8/sv/iferr_random_test | PASS |
| uvm xsim/ahb/d8/sv/iferr_error_test | PASS |
| uvm xsim/ahb/d8/sv/iferr_b2b_test | PASS |
| uvm xsim/ahb/d8/sv/iferr_reset_test | PASS |
| uvm xsim/ahb/d8/vhdl/iferr_random_test | PASS |
| uvm xsim/ahb/d8/vhdl/iferr_error_test | PASS |
| uvm xsim/ahb/d8/vhdl/iferr_b2b_test | PASS |
| uvm xsim/ahb/d8/vhdl/iferr_reset_test | PASS |
| uvm xsim/ahb/d64_a10/sv/iferr_random_test | PASS |
| uvm xsim/ahb/d64_a10/sv/iferr_error_test | PASS |
| uvm xsim/ahb/d64_a10/sv/iferr_b2b_test | PASS |
| uvm xsim/ahb/d64_a10/sv/iferr_reset_test | PASS |
| uvm xsim/ahb/d64_a10/vhdl/iferr_random_test | PASS |
| uvm xsim/ahb/d64_a10/vhdl/iferr_error_test | PASS |
| uvm xsim/ahb/d64_a10/vhdl/iferr_b2b_test | PASS |
| uvm xsim/ahb/d64_a10/vhdl/iferr_reset_test | PASS |
| uvm xsim/axi4l/default/sv/iferr_random_test | PASS |
| uvm xsim/axi4l/default/sv/iferr_error_test | PASS |
| uvm xsim/axi4l/default/sv/iferr_b2b_test | PASS |
| uvm xsim/axi4l/default/sv/iferr_reset_test | PASS |
| uvm xsim/axi4l/default/vhdl/iferr_random_test | PASS |
| uvm xsim/axi4l/default/vhdl/iferr_error_test | PASS |
| uvm xsim/axi4l/default/vhdl/iferr_b2b_test | PASS |
| uvm xsim/axi4l/default/vhdl/iferr_reset_test | PASS |
| uvm xsim/axi4l/a1/sv/iferr_random_test | PASS |
| uvm xsim/axi4l/a1/sv/iferr_error_test | PASS |
| uvm xsim/axi4l/a1/sv/iferr_b2b_test | PASS |
| uvm xsim/axi4l/a1/sv/iferr_reset_test | PASS |
| uvm xsim/axi4l/a1/vhdl/iferr_random_test | PASS |
| uvm xsim/axi4l/a1/vhdl/iferr_error_test | PASS |
| uvm xsim/axi4l/a1/vhdl/iferr_b2b_test | PASS |
| uvm xsim/axi4l/a1/vhdl/iferr_reset_test | PASS |
| uvm xsim/axi4l/d8/sv/iferr_random_test | PASS |
| uvm xsim/axi4l/d8/sv/iferr_error_test | PASS |
| uvm xsim/axi4l/d8/sv/iferr_b2b_test | PASS |
| uvm xsim/axi4l/d8/sv/iferr_reset_test | PASS |
| uvm xsim/axi4l/d8/vhdl/iferr_random_test | PASS |
| uvm xsim/axi4l/d8/vhdl/iferr_error_test | PASS |
| uvm xsim/axi4l/d8/vhdl/iferr_b2b_test | PASS |
| uvm xsim/axi4l/d8/vhdl/iferr_reset_test | PASS |
| uvm xsim/axi4l/d64_a10/sv/iferr_random_test | PASS |
| uvm xsim/axi4l/d64_a10/sv/iferr_error_test | PASS |
| uvm xsim/axi4l/d64_a10/sv/iferr_b2b_test | PASS |
| uvm xsim/axi4l/d64_a10/sv/iferr_reset_test | PASS |
| uvm xsim/axi4l/d64_a10/vhdl/iferr_random_test | PASS |
| uvm xsim/axi4l/d64_a10/vhdl/iferr_error_test | PASS |
| uvm xsim/axi4l/d64_a10/vhdl/iferr_b2b_test | PASS |
| uvm xsim/axi4l/d64_a10/vhdl/iferr_reset_test | PASS |
| uvm xsim/wb/default/sv/iferr_random_test | PASS |
| uvm xsim/wb/default/sv/iferr_error_test | PASS |
| uvm xsim/wb/default/sv/iferr_b2b_test | PASS |
| uvm xsim/wb/default/sv/iferr_reset_test | PASS |
| uvm xsim/wb/default/vhdl/iferr_random_test | PASS |
| uvm xsim/wb/default/vhdl/iferr_error_test | PASS |
| uvm xsim/wb/default/vhdl/iferr_b2b_test | PASS |
| uvm xsim/wb/default/vhdl/iferr_reset_test | PASS |
| uvm xsim/wb/a1/sv/iferr_random_test | PASS |
| uvm xsim/wb/a1/sv/iferr_error_test | PASS |
| uvm xsim/wb/a1/sv/iferr_b2b_test | PASS |
| uvm xsim/wb/a1/sv/iferr_reset_test | PASS |
| uvm xsim/wb/a1/vhdl/iferr_random_test | PASS |
| uvm xsim/wb/a1/vhdl/iferr_error_test | PASS |
| uvm xsim/wb/a1/vhdl/iferr_b2b_test | PASS |
| uvm xsim/wb/a1/vhdl/iferr_reset_test | PASS |
| uvm xsim/wb/d8/sv/iferr_random_test | PASS |
| uvm xsim/wb/d8/sv/iferr_error_test | PASS |
| uvm xsim/wb/d8/sv/iferr_b2b_test | PASS |
| uvm xsim/wb/d8/sv/iferr_reset_test | PASS |
| uvm xsim/wb/d8/vhdl/iferr_random_test | PASS |
| uvm xsim/wb/d8/vhdl/iferr_error_test | PASS |
| uvm xsim/wb/d8/vhdl/iferr_b2b_test | PASS |
| uvm xsim/wb/d8/vhdl/iferr_reset_test | PASS |
| uvm xsim/wb/d64_a10/sv/iferr_random_test | PASS |
| uvm xsim/wb/d64_a10/sv/iferr_error_test | PASS |
| uvm xsim/wb/d64_a10/sv/iferr_b2b_test | PASS |
| uvm xsim/wb/d64_a10/sv/iferr_reset_test | PASS |
| uvm xsim/wb/d64_a10/vhdl/iferr_random_test | PASS |
| uvm xsim/wb/d64_a10/vhdl/iferr_error_test | PASS |
| uvm xsim/wb/d64_a10/vhdl/iferr_b2b_test | PASS |
| uvm xsim/wb/d64_a10/vhdl/iferr_reset_test | PASS |
| uvm-mutant xsim/apb/wr_err_ignored  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| uvm-mutant xsim/apb/rd_err_ignored  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| uvm-mutant xsim/ahb/wr_err_ignored  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| uvm-mutant xsim/ahb/rd_err_ignored  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| uvm-mutant xsim/ahb/error_one_cycle  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| uvm-mutant xsim/axi4l/wr_err_ignored  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| uvm-mutant xsim/axi4l/rd_err_ignored  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| uvm-mutant xsim/axi4l/rresp_from_wr_err  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| uvm-mutant xsim/wb/wr_err_ignored  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| uvm-mutant xsim/wb/rd_err_ignored  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| uvm-mutant xsim/wb/ack_with_err  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| mutant apb/wr_err_ignored  (sim icarus killed (FAIL [err_unmapped] write word 1 (map 11, err_en 1): response OKAY, expected ERR)) | PASS |
| mutant apb/rd_err_ignored  (sim icarus killed (FAIL [err_unmapped] read word 1 (map 11, err_en 1): response OKAY, expected ERRO)) | PASS |
| mutant ahb/wr_err_ignored  (sim icarus killed (FAIL [err_unmapped] write word 1 (map 11, err_en 1): response OKAY, expected ERR)) | PASS |
| mutant ahb/rd_err_ignored  (sim icarus killed (FAIL [err_unmapped] read word 1 (map 11, err_en 1): response OKAY, expected ERRO)) | PASS |
| mutant ahb/error_one_cycle  (sim icarus killed (FAIL [err_unmapped] ERROR response: HRESP = 1 with HREADY = 1 without the HREADY)) | PASS |
| mutant axi4l/wr_err_ignored  (sim icarus killed (FAIL [err_unmapped] write word 1 (map 11, err_en 1): response OKAY, expected ERR)) | PASS |
| mutant axi4l/rd_err_ignored  (sim icarus killed (FAIL [err_unmapped] read word 1 (map 11, err_en 1): response OKAY, expected ERRO)) | PASS |
| mutant axi4l/rresp_from_wr_err  (sim icarus killed (FAIL [okay_rw] RRESP x0 (only OKAY / SLVERR) at 80000)) | PASS |
| mutant wb/wr_err_ignored  (sim icarus killed (FAIL [err_unmapped] write word 1 (map 11, err_en 1): response OKAY, expected ERR)) | PASS |
| mutant wb/rd_err_ignored  (sim icarus killed (FAIL [err_unmapped] read word 1 (map 11, err_en 1): response OKAY, expected ERRO)) | PASS |
| mutant wb/ack_with_err  (sim icarus killed (FAIL [err_unmapped] ACK_O and ERR_O together at 2410000)) | PASS |

### std_regs

Run: `verify_std_regs.py --sim local --lint --fpga --uvm --mutants  (2026-12-18 19:47)`

| Entry | Result |
|---|---|
| lint verilator claude_std_regs_syn/default | PASS |
| lint ghdl claude_std_regs_syn/default | PASS |
| synth yosys claude_std_regs_syn/default (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/default (vhdl) | PASS |
| lint verilator claude_std_regs_syn/full | PASS |
| lint ghdl claude_std_regs_syn/full | PASS |
| synth yosys claude_std_regs_syn/full (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/full (vhdl) | PASS |
| lint verilator claude_std_regs_syn/nodma | PASS |
| lint ghdl claude_std_regs_syn/nodma | PASS |
| synth yosys claude_std_regs_syn/nodma (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/nodma (vhdl) | PASS |
| lint verilator claude_std_regs_syn/irq1_level | PASS |
| lint ghdl claude_std_regs_syn/irq1_level | PASS |
| synth yosys claude_std_regs_syn/irq1_level (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/irq1_level (vhdl) | PASS |
| lint verilator claude_std_regs_syn/irq1_sticky | PASS |
| lint ghdl claude_std_regs_syn/irq1_sticky | PASS |
| synth yosys claude_std_regs_syn/irq1_sticky (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/irq1_sticky (vhdl) | PASS |
| lint verilator claude_std_regs_syn/irq32_sticky | PASS |
| lint ghdl claude_std_regs_syn/irq32_sticky | PASS |
| synth yosys claude_std_regs_syn/irq32_sticky (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/irq32_sticky (vhdl) | PASS |
| lint verilator claude_std_regs_syn/irq32_level | PASS |
| lint ghdl claude_std_regs_syn/irq32_level | PASS |
| synth yosys claude_std_regs_syn/irq32_level (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/irq32_level (vhdl) | PASS |
| lint verilator claude_std_regs_syn/irq32_mixed | PASS |
| lint ghdl claude_std_regs_syn/irq32_mixed | PASS |
| synth yosys claude_std_regs_syn/irq32_mixed (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/irq32_mixed (vhdl) | PASS |
| lint verilator claude_std_regs_syn/fa | PASS |
| lint ghdl claude_std_regs_syn/fa | PASS |
| synth yosys claude_std_regs_syn/fa (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/fa (vhdl) | PASS |
| lint verilator claude_std_regs_syn/halt_fe | PASS |
| lint ghdl claude_std_regs_syn/halt_fe | PASS |
| synth yosys claude_std_regs_syn/halt_fe (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/halt_fe (vhdl) | PASS |
| lint verilator claude_std_regs_syn/evt5 | PASS |
| lint ghdl claude_std_regs_syn/evt5 | PASS |
| synth yosys claude_std_regs_syn/evt5 (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/evt5 (vhdl) | PASS |
| lint verilator claude_std_regs_syn/evt32_miss_hi | PASS |
| lint ghdl claude_std_regs_syn/evt32_miss_hi | PASS |
| synth yosys claude_std_regs_syn/evt32_miss_hi (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/evt32_miss_hi (vhdl) | PASS |
| param-check claude_std_regs_syn IRQ_N=0 | PASS |
| param-check claude_std_regs_syn IRQ_N=33 | PASS |
| param-check claude_std_regs_syn EVT_N=33 | PASS |
| param-check claude_std_regs_syn HAS_DMA=2 | PASS |
| param-check claude_std_regs_syn HAS_FREEZE_ACT=2 | PASS |
| param-check claude_std_regs_syn HAS_HALT=2 | PASS |
| param-check claude_std_regs_syn HAS_FRAME_ERR=2 | PASS |
| synth vivado std_regs_fifo (sv) | PASS |
| synth quartus std_regs_fifo (sv) | PASS |
| synth vivado std_regs_fifo (vhdl) | PASS |
| synth quartus std_regs_fifo (vhdl) | PASS |
| synth vivado std_regs_full (sv) | PASS |
| synth quartus std_regs_full (sv) | PASS |
| synth vivado std_regs_full (vhdl) | PASS |
| synth quartus std_regs_full (vhdl) | PASS |
| sim icarus/std_regs/sv-sv/default | PASS |
| sim icarus/std_regs/sv-sv/full | PASS |
| sim icarus/std_regs/sv-sv/nodma | PASS |
| sim icarus/std_regs/sv-sv/irq1_level | PASS |
| sim icarus/std_regs/sv-sv/irq1_sticky | PASS |
| sim icarus/std_regs/sv-sv/irq32_sticky | PASS |
| sim icarus/std_regs/sv-sv/irq32_level | PASS |
| sim icarus/std_regs/sv-sv/irq32_mixed | PASS |
| sim icarus/std_regs/sv-sv/fa | PASS |
| sim icarus/std_regs/sv-sv/halt_fe | PASS |
| sim icarus/std_regs/sv-sv/evt5 | PASS |
| sim icarus/std_regs/sv-sv/evt32_miss_hi | PASS |
| sim verilator/std_regs/sv-sv/default | PASS |
| sim verilator/std_regs/sv-sv/full | PASS |
| sim verilator/std_regs/sv-sv/nodma | PASS |
| sim verilator/std_regs/sv-sv/irq1_level | PASS |
| sim verilator/std_regs/sv-sv/irq1_sticky | PASS |
| sim verilator/std_regs/sv-sv/irq32_sticky | PASS |
| sim verilator/std_regs/sv-sv/irq32_level | PASS |
| sim verilator/std_regs/sv-sv/irq32_mixed | PASS |
| sim verilator/std_regs/sv-sv/fa | PASS |
| sim verilator/std_regs/sv-sv/halt_fe | PASS |
| sim verilator/std_regs/sv-sv/evt5 | PASS |
| sim verilator/std_regs/sv-sv/evt32_miss_hi | PASS |
| sim ghdl/std_regs/vhdl-vhdl/default | PASS |
| sim ghdl/std_regs/vhdl-vhdl/full | PASS |
| sim ghdl/std_regs/vhdl-vhdl/nodma | PASS |
| sim ghdl/std_regs/vhdl-vhdl/irq1_level | PASS |
| sim ghdl/std_regs/vhdl-vhdl/irq1_sticky | PASS |
| sim ghdl/std_regs/vhdl-vhdl/irq32_sticky | PASS |
| sim ghdl/std_regs/vhdl-vhdl/irq32_level | PASS |
| sim ghdl/std_regs/vhdl-vhdl/irq32_mixed | PASS |
| sim ghdl/std_regs/vhdl-vhdl/fa | PASS |
| sim ghdl/std_regs/vhdl-vhdl/halt_fe | PASS |
| sim ghdl/std_regs/vhdl-vhdl/evt5 | PASS |
| sim ghdl/std_regs/vhdl-vhdl/evt32_miss_hi | PASS |
| sim xsim/std_regs/sv-sv/default | PASS |
| sim xsim/std_regs/sv-sv/full | PASS |
| sim xsim/std_regs/sv-sv/nodma | PASS |
| sim xsim/std_regs/sv-sv/irq1_level | PASS |
| sim xsim/std_regs/sv-sv/irq1_sticky | PASS |
| sim xsim/std_regs/sv-sv/irq32_sticky | PASS |
| sim xsim/std_regs/sv-sv/irq32_level | PASS |
| sim xsim/std_regs/sv-sv/irq32_mixed | PASS |
| sim xsim/std_regs/sv-sv/fa | PASS |
| sim xsim/std_regs/sv-sv/halt_fe | PASS |
| sim xsim/std_regs/sv-sv/evt5 | PASS |
| sim xsim/std_regs/sv-sv/evt32_miss_hi | PASS |
| sim xsim/std_regs/sv-vhdl/default | PASS |
| sim xsim/std_regs/sv-vhdl/full | PASS |
| sim xsim/std_regs/sv-vhdl/nodma | PASS |
| sim xsim/std_regs/sv-vhdl/irq1_level | PASS |
| sim xsim/std_regs/sv-vhdl/irq1_sticky | PASS |
| sim xsim/std_regs/sv-vhdl/irq32_sticky | PASS |
| sim xsim/std_regs/sv-vhdl/irq32_level | PASS |
| sim xsim/std_regs/sv-vhdl/irq32_mixed | PASS |
| sim xsim/std_regs/sv-vhdl/fa | PASS |
| sim xsim/std_regs/sv-vhdl/halt_fe | PASS |
| sim xsim/std_regs/sv-vhdl/evt5 | PASS |
| sim xsim/std_regs/sv-vhdl/evt32_miss_hi | PASS |
| sim modelsim/std_regs/sv-sv/default | PASS |
| sim modelsim/std_regs/sv-sv/full | PASS |
| sim modelsim/std_regs/sv-sv/nodma | PASS |
| sim modelsim/std_regs/sv-sv/irq1_level | PASS |
| sim modelsim/std_regs/sv-sv/irq1_sticky | PASS |
| sim modelsim/std_regs/sv-sv/irq32_sticky | PASS |
| sim modelsim/std_regs/sv-sv/irq32_level | PASS |
| sim modelsim/std_regs/sv-sv/irq32_mixed | PASS |
| sim modelsim/std_regs/sv-sv/fa | PASS |
| sim modelsim/std_regs/sv-sv/halt_fe | PASS |
| sim modelsim/std_regs/sv-sv/evt5 | PASS |
| sim modelsim/std_regs/sv-sv/evt32_miss_hi | PASS |
| sim modelsim/std_regs/sv-vhdl/default | PASS |
| sim modelsim/std_regs/sv-vhdl/full | PASS |
| sim modelsim/std_regs/sv-vhdl/nodma | PASS |
| sim modelsim/std_regs/sv-vhdl/irq1_level | PASS |
| sim modelsim/std_regs/sv-vhdl/irq1_sticky | PASS |
| sim modelsim/std_regs/sv-vhdl/irq32_sticky | PASS |
| sim modelsim/std_regs/sv-vhdl/irq32_level | PASS |
| sim modelsim/std_regs/sv-vhdl/irq32_mixed | PASS |
| sim modelsim/std_regs/sv-vhdl/fa | PASS |
| sim modelsim/std_regs/sv-vhdl/halt_fe | PASS |
| sim modelsim/std_regs/sv-vhdl/evt5 | PASS |
| sim modelsim/std_regs/sv-vhdl/evt32_miss_hi | PASS |
| uvm xsim/std_regs/default/sv/std_random_test | PASS |
| uvm xsim/std_regs/default/sv/std_irq_test | PASS |
| uvm xsim/std_regs/default/sv/std_soft_test | PASS |
| uvm xsim/std_regs/default/sv/std_decode_test | PASS |
| uvm xsim/std_regs/default/sv/std_reset_test | PASS |
| uvm xsim/std_regs/default/vhdl/std_random_test | PASS |
| uvm xsim/std_regs/default/vhdl/std_irq_test | PASS |
| uvm xsim/std_regs/default/vhdl/std_soft_test | PASS |
| uvm xsim/std_regs/default/vhdl/std_decode_test | PASS |
| uvm xsim/std_regs/default/vhdl/std_reset_test | PASS |
| uvm xsim/std_regs/full/sv/std_random_test | PASS |
| uvm xsim/std_regs/full/sv/std_irq_test | PASS |
| uvm xsim/std_regs/full/sv/std_soft_test | PASS |
| uvm xsim/std_regs/full/sv/std_decode_test | PASS |
| uvm xsim/std_regs/full/sv/std_reset_test | PASS |
| uvm xsim/std_regs/full/vhdl/std_random_test | PASS |
| uvm xsim/std_regs/full/vhdl/std_irq_test | PASS |
| uvm xsim/std_regs/full/vhdl/std_soft_test | PASS |
| uvm xsim/std_regs/full/vhdl/std_decode_test | PASS |
| uvm xsim/std_regs/full/vhdl/std_reset_test | PASS |
| uvm xsim/std_regs/irq1_level/sv/std_random_test | PASS |
| uvm xsim/std_regs/irq1_level/sv/std_irq_test | PASS |
| uvm xsim/std_regs/irq1_level/sv/std_soft_test | PASS |
| uvm xsim/std_regs/irq1_level/sv/std_decode_test | PASS |
| uvm xsim/std_regs/irq1_level/sv/std_reset_test | PASS |
| uvm xsim/std_regs/irq1_level/vhdl/std_random_test | PASS |
| uvm xsim/std_regs/irq1_level/vhdl/std_irq_test | PASS |
| uvm xsim/std_regs/irq1_level/vhdl/std_soft_test | PASS |
| uvm xsim/std_regs/irq1_level/vhdl/std_decode_test | PASS |
| uvm xsim/std_regs/irq1_level/vhdl/std_reset_test | PASS |
| uvm xsim/std_regs/nodma/sv/std_random_test | PASS |
| uvm xsim/std_regs/nodma/sv/std_irq_test | PASS |
| uvm xsim/std_regs/nodma/sv/std_soft_test | PASS |
| uvm xsim/std_regs/nodma/sv/std_decode_test | PASS |
| uvm xsim/std_regs/nodma/sv/std_reset_test | PASS |
| uvm xsim/std_regs/nodma/vhdl/std_random_test | PASS |
| uvm xsim/std_regs/nodma/vhdl/std_irq_test | PASS |
| uvm xsim/std_regs/nodma/vhdl/std_soft_test | PASS |
| uvm xsim/std_regs/nodma/vhdl/std_decode_test | PASS |
| uvm xsim/std_regs/nodma/vhdl/std_reset_test | PASS |
| uvm-mutant xsim/std_regs/clear_wins  (killed by std_random_test, std_irq_test, std_soft_test, std_decode_test, std_reset_test) | PASS |
| uvm-mutant xsim/std_regs/ovf_not_pending  (killed by std_random_test, std_irq_test, std_soft_test, std_decode_test, std_reset_test) | PASS |
| uvm-mutant xsim/std_regs/soft_in_test_mode  (killed by std_random_test, std_soft_test, std_decode_test, std_reset_test) | PASS |
| uvm-mutant xsim/std_regs/params_writable_ok  (killed by std_random_test, std_irq_test, std_soft_test, std_decode_test, std_reset_test) | PASS |
| uvm-mutant xsim/std_regs/strobes_ignored  (killed by std_random_test, std_irq_test, std_soft_test, std_decode_test, std_reset_test) | PASS |
| uvm-mutant xsim/std_regs/evt_mask_ignored  (killed by std_random_test, std_irq_test, std_soft_test, std_decode_test, std_reset_test) | PASS |
| uvm-mutant xsim/std_regs/miss_clear_wins  (killed by std_random_test, std_irq_test, std_soft_test, std_decode_test, std_reset_test) | PASS |
| uvm-mutant xsim/std_regs/irq_unregistered_en  (killed by std_random_test, std_irq_test, std_soft_test, std_decode_test, std_reset_test) | PASS |
| mutant std_regs/clear_wins  (sim icarus killed (FAIL [tb] 1160000: rd_val @3f4 = 00000000, model 00000008)) | PASS |
| mutant std_regs/ovf_not_pending  (sim icarus killed (FAIL [tb] 18280000: rd_val @3f7 = 00000078, model 00000058)) | PASS |
| mutant std_regs/soft_in_test_mode  (sim icarus killed (FAIL [tb] 1490000: soft_rst_o 1)) | PASS |
| mutant std_regs/params_writable_ok  (sim icarus killed (FAIL [tb] 380000: wr_bad 0 @3f2)) | PASS |
| mutant std_regs/strobes_ignored  (sim icarus killed (FAIL [tb] 990000: dma_tx_en_o)) | PASS |
| mutant std_regs/evt_mask_ignored  (sim icarus killed (FAIL [tb] 1840000: evt_en_o ffffffff, model 00000000)) | PASS |
| mutant std_regs/miss_clear_wins  (sim icarus killed (FAIL [tb] 1910000: rd_val @3f9 = 00000000, model ffffffff)) | PASS |
| mutant std_regs/irq_unregistered_en  (sim icarus killed (FAIL [tb] 2740000: irq_o 1, model 0)) | PASS |
