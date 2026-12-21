FAIL

# IP/common Regression Report

**Generated:** 2026-12-21 10:35 on csun.edu (collect only: no runner was started), 0 min

**Overall Result:** FAIL — 3178/3179 entries pass

Required flows on this host, stale-result guard and entry format: `verification/tools/regression_common.py`. SKIPPED entries (tool not on this host) are listed, not counted.

## Components

| Component | Entries | Pass | Result | Flows (pass/run) | Source (time) |
|---|---|---|---|---|---|
| skid_buffer | 205 | 205 | PASS | lint 15/15, synth 10/10, param-check 6/6, dc 16/16, sta 24/24, gls 16/16, sim 40/40 (+2 skipped), coverage 12/12, uvm 50/50 (+1 skipped), uvm-mutant 3/3 (+1 skipped), formal 10/10, mutant 3/3 | `verification/stream/results.log` (2026-12-21 09:20) |
| mst_if | 643 | 643 | PASS | lint 12/12, param-check 14/14, synth 8/8, dc 32/32, sta 48/48, gls 32/32, sys 40/40 (+2 skipped), uvm 120/120 (+1 skipped), uvm-mutant 5/5 (+1 skipped), sim 228/228 (+2 skipped), coverage 84/84, formal 20/20 | `verification/mst_if/results.log` (2026-12-20 05:46) |
| mem_if | 157 | 157 | PASS | lint 4/4 (+8 skipped), synth 0/0 (+4 skipped), sim 20/20 (+4 skipped), uvm 120/120 (+1 skipped), uvm-mutant 5/5 (+1 skipped), formal 8/8 | `verification/mem_if/results.log` (2026-12-12 10:07) |
| ecc | 471 | 471 | PASS | lint 96/96, synth 56/56 (+4 skipped), param-check 4/4, dc 16/16, sta 24/24, gls 16/16, sim 134/134 (+4 skipped), coverage 70/70, uvm 40/40 (+1 skipped), uvm-mutant 3/3 (+1 skipped), formal 6/6, mutant 6/6 | `verification/ecc/results.log` (2026-12-20 06:48) |
| fifo_sync | 616 | 616 | PASS | lint 78/78, synth 52/52, param-check 12/12, dc 34/34, sta 54/54, gls 34/34, sim 208/208 (+2 skipped), coverage 54/54, uvm 70/70 (+1 skipped), uvm-mutant 4/4 (+1 skipped), formal 12/12, mutant 4/4 | `verification/fifo/results.log` (2026-12-20 12:52) |
| if_err | 778 | 777 | FAIL | lint 96/96, synth 64/64, param-check 12/12, dc 32/32, sta 48/48, gls 32/32, sim 256/256 (+2 skipped), coverage 72/72, uvm 128/128 (+1 skipped), uvm-mutant 11/11 (+1 skipped), formal 15/16, mutant 11/11 | `verification/if_err/results.log` (2026-12-21 08:47) |
| std_regs | 309 | 309 | PASS | lint 36/36, synth 24/24, param-check 7/7, dc 16/16, sta 24/24, gls 16/16, sim 96/96 (+2 skipped), coverage 26/26, uvm 40/40 (+1 skipped), uvm-mutant 8/8 (+1 skipped), formal 8/8, mutant 8/8 | `verification/std_regs/results.log` (2026-12-21 09:07) |

## All Entries

### skid_buffer

Run: `verify_stream.py --sim all --coverage --lint --formal --mutants --dc --sta --gls --uvm --jobs 3  (2026-12-21 09:20)`

| Entry | Result |
|---|---|
| lint verilator claude_skid_buffer/default | PASS |
| lint ghdl claude_skid_buffer/default | PASS |
| synth yosys claude_skid_buffer/default (sv) | PASS |
| synth yosys+ghdl claude_skid_buffer/default (vhdl) | PASS |
| lint spyglass claude_skid_buffer_default  (0 finding(s)) | PASS |
| lint verilator claude_skid_buffer/dw1_uw0 | PASS |
| lint ghdl claude_skid_buffer/dw1_uw0 | PASS |
| synth yosys claude_skid_buffer/dw1_uw0 (sv) | PASS |
| synth yosys+ghdl claude_skid_buffer/dw1_uw0 (vhdl) | PASS |
| lint spyglass claude_skid_buffer_dw1_uw0  (0 finding(s)) | PASS |
| lint verilator claude_skid_buffer/keep | PASS |
| lint ghdl claude_skid_buffer/keep | PASS |
| synth yosys claude_skid_buffer/keep (sv) | PASS |
| synth yosys+ghdl claude_skid_buffer/keep (vhdl) | PASS |
| lint spyglass claude_skid_buffer_keep  (0 finding(s)) | PASS |
| lint verilator claude_skid_buffer/dw128 | PASS |
| lint ghdl claude_skid_buffer/dw128 | PASS |
| synth yosys claude_skid_buffer/dw128 (sv) | PASS |
| synth yosys+ghdl claude_skid_buffer/dw128 (vhdl) | PASS |
| lint spyglass claude_skid_buffer_dw128  (0 finding(s)) | PASS |
| lint verilator claude_skid_buffer/reg0 | PASS |
| lint ghdl claude_skid_buffer/reg0 | PASS |
| synth yosys claude_skid_buffer/reg0 (sv) | PASS |
| synth yosys+ghdl claude_skid_buffer/reg0 (vhdl) | PASS |
| lint spyglass claude_skid_buffer_reg0  (0 finding(s)) | PASS |
| param-check claude_skid_buffer DW=4097 | PASS |
| param-check claude_skid_buffer UW=65 | PASS |
| param-check claude_skid_buffer IW=17 | PASS |
| param-check claude_skid_buffer HAS_KEEP=2 | PASS |
| param-check claude_skid_buffer DW=12,HAS_KEEP=1 | PASS |
| param-check claude_skid_buffer REG=2 | PASS |
| dc saed90 claude_skid_buffer  cells 116, FFs 41, area 1746.431979, WNS +0.260 ns, dft_drc 0 violations, 41/41 scan-ready | PASS |
| dc saed90 claude_skid_buffer_dw128  cells 757, FFs 265, area 11400.191875, WNS +0.020 ns, dft_drc 0 violations, 265/265 scan-ready | PASS |
| dc saed90 claude_skid_buffer_vhdl  cells 121, FFs 41, area 1784.217580, WNS +0.040 ns, dft_drc 0 violations, 41/41 scan-ready | PASS |
| dc saed90 claude_skid_buffer_dw128_vhdl  cells 718, FFs 265, area 11176.243069, WNS +0.070 ns, dft_drc 0 violations, 265/265 scan-ready | PASS |
| dc saed32 claude_skid_buffer  cells 152, FFs 41, area 456.950920, WNS +6.310 ns, dft_drc 0 violations, 41/41 scan-ready | PASS |
| dc saed32 claude_skid_buffer_dw128  cells 818, FFs 265, area 2778.302268, WNS +6.200 ns, dft_drc 0 violations, 265/265 scan-ready | PASS |
| dc saed32 claude_skid_buffer_vhdl  cells 150, FFs 41, area 450.597319, WNS +6.310 ns, dft_drc 0 violations, 41/41 scan-ready | PASS |
| dc saed32 claude_skid_buffer_dw128_vhdl  cells 883, FFs 265, area 2801.429364, WNS +6.190 ns, dft_drc 0 violations, 265/265 scan-ready | PASS |
| dc saed14 claude_skid_buffer  cells 126, FFs 41, area 70.329600, WNS +4.610 ns, dft_drc 0 violations, 41/41 scan-ready | PASS |
| dc saed14 claude_skid_buffer_dw128  cells 719, FFs 265, area 435.208802, WNS +0.640 ns, dft_drc 0 violations, 265/265 scan-ready | PASS |
| dc saed14 claude_skid_buffer_vhdl  cells 104, FFs 41, area 69.841202, WNS +3.840 ns, dft_drc 0 violations, 41/41 scan-ready | PASS |
| dc saed14 claude_skid_buffer_dw128_vhdl  cells 592, FFs 265, area 434.720410, WNS +3.000 ns, dft_drc 0 violations, 265/265 scan-ready | PASS |
| dc sky130 claude_skid_buffer  cells 123, FFs 41, area 1362.556762, WNS +4.280 ns, dft_drc 0 violations, 41/41 scan-ready | PASS |
| dc sky130 claude_skid_buffer_dw128  cells 720, FFs 265, area 8505.657365, WNS +2.100 ns, dft_drc 0 violations, 265/265 scan-ready | PASS |
| dc sky130 claude_skid_buffer_vhdl  cells 124, FFs 41, area 1368.812762, WNS +3.530 ns, dft_drc 0 violations, 41/41 scan-ready | PASS |
| dc sky130 claude_skid_buffer_dw128_vhdl  cells 718, FFs 265, area 8501.903765, WNS +1.890 ns, dft_drc 0 violations, 265/265 scan-ready | PASS |
| sta saed90 claude_skid_buffer  setup +0.260 ns, hold +1.130 ns, violators 0 | PASS |
| sta saed90 claude_skid_buffer_dw128  setup +0.020 ns, hold +0.900 ns, violators 0 | PASS |
| sta saed90 claude_skid_buffer_vhdl  setup +0.040 ns, hold +1.120 ns, violators 0 | PASS |
| sta saed90 claude_skid_buffer_dw128_vhdl  setup +0.070 ns, hold +0.970 ns, violators 0 | PASS |
| sta saed32 claude_skid_buffer  setup +6.310 ns, hold +0.270 ns, violators 0 | PASS |
| sta saed32 claude_skid_buffer_dw128  setup +6.200 ns, hold +0.210 ns, violators 0 | PASS |
| sta saed32 claude_skid_buffer_vhdl  setup +6.310 ns, hold +0.240 ns, violators 0 | PASS |
| sta saed32 claude_skid_buffer_dw128_vhdl  setup +6.190 ns, hold +0.220 ns, violators 0 | PASS |
| sta saed14 claude_skid_buffer  setup +4.610 ns, hold +0.160 ns, violators 0 | PASS |
| sta saed14 claude_skid_buffer_dw128  setup +0.640 ns, hold +0.160 ns, violators 0 | PASS |
| sta saed14 claude_skid_buffer_vhdl  setup +3.840 ns, hold +0.200 ns, violators 0 | PASS |
| sta saed14 claude_skid_buffer_dw128_vhdl  setup +3.000 ns, hold +0.190 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_skid_buffer  setup +4.280 ns, hold +0.950 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_skid_buffer_dw128  setup +2.100 ns, hold +0.940 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_skid_buffer_vhdl  setup +3.530 ns, hold +0.950 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_skid_buffer_dw128_vhdl  setup +1.890 ns, hold +0.950 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_skid_buffer  setup +5.610 ns, hold +0.480 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_skid_buffer_dw128  setup +4.470 ns, hold +0.480 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_skid_buffer_vhdl  setup +5.230 ns, hold +0.480 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_skid_buffer_dw128_vhdl  setup +4.310 ns, hold +0.480 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_skid_buffer  setup +6.130 ns, hold +0.300 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_skid_buffer_dw128  setup +5.430 ns, hold +0.300 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_skid_buffer_vhdl  setup +5.860 ns, hold +0.300 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_skid_buffer_dw128_vhdl  setup +5.270 ns, hold +0.300 ns, violators 0 | PASS |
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
| uvm xsim  (xvlog not in PATH) | SKIPPED |
| uvm-mutant xsim  (xvlog not in PATH) | SKIPPED |
| uvm vcs/skid_buffer/default/sv/skid_random_test | PASS |
| uvm vcs/skid_buffer/default/sv/skid_full_rate_test | PASS |
| uvm vcs/skid_buffer/default/sv/skid_backpressure_test | PASS |
| uvm vcs/skid_buffer/default/sv/skid_ready_toggle_test | PASS |
| uvm vcs/skid_buffer/default/sv/skid_reset_test | PASS |
| uvm vcs/skid_buffer/default/vhdl/skid_random_test | PASS |
| uvm vcs/skid_buffer/default/vhdl/skid_full_rate_test | PASS |
| uvm vcs/skid_buffer/default/vhdl/skid_backpressure_test | PASS |
| uvm vcs/skid_buffer/default/vhdl/skid_ready_toggle_test | PASS |
| uvm vcs/skid_buffer/default/vhdl/skid_reset_test | PASS |
| uvm vcs/skid_buffer/dw1_uw0/sv/skid_random_test | PASS |
| uvm vcs/skid_buffer/dw1_uw0/sv/skid_full_rate_test | PASS |
| uvm vcs/skid_buffer/dw1_uw0/sv/skid_backpressure_test | PASS |
| uvm vcs/skid_buffer/dw1_uw0/sv/skid_ready_toggle_test | PASS |
| uvm vcs/skid_buffer/dw1_uw0/sv/skid_reset_test | PASS |
| uvm vcs/skid_buffer/dw1_uw0/vhdl/skid_random_test | PASS |
| uvm vcs/skid_buffer/dw1_uw0/vhdl/skid_full_rate_test | PASS |
| uvm vcs/skid_buffer/dw1_uw0/vhdl/skid_backpressure_test | PASS |
| uvm vcs/skid_buffer/dw1_uw0/vhdl/skid_ready_toggle_test | PASS |
| uvm vcs/skid_buffer/dw1_uw0/vhdl/skid_reset_test | PASS |
| uvm vcs/skid_buffer/keep/sv/skid_random_test | PASS |
| uvm vcs/skid_buffer/keep/sv/skid_full_rate_test | PASS |
| uvm vcs/skid_buffer/keep/sv/skid_backpressure_test | PASS |
| uvm vcs/skid_buffer/keep/sv/skid_ready_toggle_test | PASS |
| uvm vcs/skid_buffer/keep/sv/skid_reset_test | PASS |
| uvm vcs/skid_buffer/keep/vhdl/skid_random_test | PASS |
| uvm vcs/skid_buffer/keep/vhdl/skid_full_rate_test | PASS |
| uvm vcs/skid_buffer/keep/vhdl/skid_backpressure_test | PASS |
| uvm vcs/skid_buffer/keep/vhdl/skid_ready_toggle_test | PASS |
| uvm vcs/skid_buffer/keep/vhdl/skid_reset_test | PASS |
| uvm vcs/skid_buffer/dw128/sv/skid_random_test | PASS |
| uvm vcs/skid_buffer/dw128/sv/skid_full_rate_test | PASS |
| uvm vcs/skid_buffer/dw128/sv/skid_backpressure_test | PASS |
| uvm vcs/skid_buffer/dw128/sv/skid_ready_toggle_test | PASS |
| uvm vcs/skid_buffer/dw128/sv/skid_reset_test | PASS |
| uvm vcs/skid_buffer/dw128/vhdl/skid_random_test | PASS |
| uvm vcs/skid_buffer/dw128/vhdl/skid_full_rate_test | PASS |
| uvm vcs/skid_buffer/dw128/vhdl/skid_backpressure_test | PASS |
| uvm vcs/skid_buffer/dw128/vhdl/skid_ready_toggle_test | PASS |
| uvm vcs/skid_buffer/dw128/vhdl/skid_reset_test | PASS |
| uvm vcs/skid_buffer/reg0/sv/skid_random_test | PASS |
| uvm vcs/skid_buffer/reg0/sv/skid_full_rate_test | PASS |
| uvm vcs/skid_buffer/reg0/sv/skid_backpressure_test | PASS |
| uvm vcs/skid_buffer/reg0/sv/skid_ready_toggle_test | PASS |
| uvm vcs/skid_buffer/reg0/sv/skid_reset_test | PASS |
| uvm vcs/skid_buffer/reg0/vhdl/skid_random_test | PASS |
| uvm vcs/skid_buffer/reg0/vhdl/skid_full_rate_test | PASS |
| uvm vcs/skid_buffer/reg0/vhdl/skid_backpressure_test | PASS |
| uvm vcs/skid_buffer/reg0/vhdl/skid_ready_toggle_test | PASS |
| uvm vcs/skid_buffer/reg0/vhdl/skid_reset_test | PASS |
| uvm-mutant vcs/skid_buffer/ready_decode  (killed by skid_random_test, skid_backpressure_test, skid_ready_toggle_test, skid_reset_test) | PASS |
| uvm-mutant vcs/skid_buffer/skid_not_first  (killed by skid_random_test, skid_backpressure_test, skid_ready_toggle_test, skid_reset_test) | PASS |
| uvm-mutant vcs/skid_buffer/tlast_wrong_entry  (killed by skid_random_test, skid_full_rate_test, skid_backpressure_test, skid_ready_toggle_test, skid_reset_test) | PASS |
| formal claude_skid_buffer_default_sv  asserts 7/8 proven, covers 12/12 covered, 1 waived, 0 failing | PASS |
| formal claude_skid_buffer_default_vhdl  asserts 7/8 proven, covers 12/12 covered, 1 waived, 0 failing | PASS |
| formal claude_skid_buffer_reg0_sv  asserts 3/4 proven, covers 8/8 covered, 1 waived, 0 failing | PASS |
| formal claude_skid_buffer_reg0_vhdl  asserts 3/4 proven, covers 8/8 covered, 1 waived, 0 failing | PASS |
| formal claude_skid_buffer_dw1_uw0_sv  asserts 7/8 proven, covers 12/12 covered, 1 waived, 0 failing | PASS |
| formal claude_skid_buffer_dw1_uw0_vhdl  asserts 7/8 proven, covers 12/12 covered, 1 waived, 0 failing | PASS |
| formal claude_skid_buffer_dw32_iw4_has_keep1_sv  asserts 9/10 proven, covers 14/14 covered, 1 waived, 0 failing | PASS |
| formal claude_skid_buffer_dw32_iw4_has_keep1_vhdl  asserts 9/10 proven, covers 14/14 covered, 1 waived, 0 failing | PASS |
| formal claude_skid_buffer_has_ready0_sv  asserts 7/9 proven, covers 9/12 covered, 5 waived, 0 failing | PASS |
| formal claude_skid_buffer_has_ready0_vhdl  asserts 7/9 proven, covers 9/12 covered, 5 waived, 0 failing | PASS |
| mutant skid_buffer/ready_decode  (formal killed (a_data, a_held_max, a_ready_exact); sim killed (FAIL [monitor] t=45000: in reset m_data_tvalid = 0, s_data_tready = 1)) | PASS |
| mutant skid_buffer/skid_not_first  (formal killed (a_data); sim killed (FAIL [tasks_stream] t=2285000: beat 201 got 0x8373, expected 0x26a14)) | PASS |
| mutant skid_buffer/tlast_wrong_entry  (formal killed (a_data, p_hold); sim killed (FAIL [tasks_stream] t=175000: beat 6 got 0x473dc, expected 0x573dc)) | PASS |

### mst_if

Run: `verify_mst_if.py --sim all --coverage --lint --formal --dc --sta --gls --sys --uvm --jobs 3  (2026-12-20 05:46)`

| Entry | Result |
|---|---|
| lint verilator claude_apb_mst_if | PASS |
| lint ghdl claude_apb_mst_if | PASS |
| param-check claude_apb_mst_if DATA_W=12 | PASS |
| param-check claude_apb_mst_if DATA_W=64 | PASS |
| param-check claude_apb_mst_if ADDR_W=33 | PASS |
| synth yosys claude_apb_mst_if (sv) | PASS |
| synth yosys+ghdl claude_apb_mst_if (vhdl) | PASS |
| lint spyglass claude_apb_mst_if  (0 finding(s)) | PASS |
| lint verilator claude_ahb_mst_if | PASS |
| lint ghdl claude_ahb_mst_if | PASS |
| param-check claude_ahb_mst_if DATA_W=24 | PASS |
| param-check claude_ahb_mst_if DATA_W=2048 | PASS |
| param-check claude_ahb_mst_if ADDR_W=65 | PASS |
| param-check claude_ahb_mst_if HAS_HWSTRB=2 | PASS |
| synth yosys claude_ahb_mst_if (sv) | PASS |
| synth yosys+ghdl claude_ahb_mst_if (vhdl) | PASS |
| lint spyglass claude_ahb_mst_if  (0 finding(s)) | PASS |
| lint verilator claude_axi4l_mst_if | PASS |
| lint ghdl claude_axi4l_mst_if | PASS |
| param-check claude_axi4l_mst_if DATA_W=16 | PASS |
| param-check claude_axi4l_mst_if DATA_W=128 | PASS |
| param-check claude_axi4l_mst_if ADDR_W=65 | PASS |
| synth yosys claude_axi4l_mst_if (sv) | PASS |
| synth yosys+ghdl claude_axi4l_mst_if (vhdl) | PASS |
| lint spyglass claude_axi4l_mst_if  (0 finding(s)) | PASS |
| lint verilator claude_wb_mst_if | PASS |
| lint ghdl claude_wb_mst_if | PASS |
| param-check claude_wb_mst_if DATA_W=24 | PASS |
| param-check claude_wb_mst_if DATA_W=128 | PASS |
| param-check claude_wb_mst_if ADDR_W=65 | PASS |
| param-check claude_wb_mst_if MAX_RETRY=256 | PASS |
| synth yosys claude_wb_mst_if (sv) | PASS |
| synth yosys+ghdl claude_wb_mst_if (vhdl) | PASS |
| lint spyglass claude_wb_mst_if  (0 finding(s)) | PASS |
| dc saed90 claude_apb_mst_if  cells 275, FFs 111, area 4382.207937, WNS +0.020 ns, dft_drc 0 violations, 111/111 scan-ready | PASS |
| dc saed90 claude_ahb_mst_if  cells 305, FFs 111, area 4596.019140, WNS +0.050 ns, dft_drc 0 violations, 111/111 scan-ready | PASS |
| dc saed90 claude_axi4l_mst_if  cells 386, FFs 148, area 5988.556720, WNS +0.000 ns, dft_drc 0 violations, 148/148 scan-ready | PASS |
| dc saed90 claude_wb_mst_if  cells 298, FFs 110, area 4500.172743, WNS +0.010 ns, dft_drc 0 violations, 110/110 scan-ready | PASS |
| dc saed90 claude_apb_mst_if_vhdl  cells 281, FFs 111, area 4407.091140, WNS +0.010 ns, dft_drc 0 violations, 111/111 scan-ready | PASS |
| dc saed90 claude_ahb_mst_if_vhdl  cells 300, FFs 111, area 4533.350342, WNS +0.040 ns, dft_drc 0 violations, 111/111 scan-ready | PASS |
| dc saed90 claude_axi4l_mst_if_vhdl  cells 392, FFs 148, area 6031.871919, WNS +0.050 ns, dft_drc 0 violations, 148/148 scan-ready | PASS |
| dc saed90 claude_wb_mst_if_vhdl  cells 300, FFs 110, area 4508.467143, WNS +0.020 ns, dft_drc 0 violations, 110/110 scan-ready | PASS |
| dc saed32 claude_apb_mst_if  cells 369, FFs 111, area 1138.565137, WNS +6.500 ns, dft_drc 0 violations, 111/111 scan-ready | PASS |
| dc saed32 claude_ahb_mst_if  cells 388, FFs 111, area 1172.620434, WNS +6.400 ns, dft_drc 0 violations, 111/111 scan-ready | PASS |
| dc saed32 claude_axi4l_mst_if  cells 506, FFs 148, area 1544.178966, WNS +6.270 ns, dft_drc 0 violations, 148/148 scan-ready | PASS |
| dc saed32 claude_wb_mst_if  cells 389, FFs 110, area 1161.946385, WNS +6.130 ns, dft_drc 0 violations, 110/110 scan-ready | PASS |
| dc saed32 claude_apb_mst_if_vhdl  cells 374, FFs 111, area 1142.631441, WNS +6.450 ns, dft_drc 0 violations, 111/111 scan-ready | PASS |
| dc saed32 claude_ahb_mst_if_vhdl  cells 380, FFs 111, area 1160.929809, WNS +6.430 ns, dft_drc 0 violations, 111/111 scan-ready | PASS |
| dc saed32 claude_axi4l_mst_if_vhdl  cells 505, FFs 148, area 1538.841941, WNS +6.340 ns, dft_drc 0 violations, 148/148 scan-ready | PASS |
| dc saed32 claude_wb_mst_if_vhdl  cells 384, FFs 110, area 1155.846929, WNS +6.270 ns, dft_drc 0 violations, 110/110 scan-ready | PASS |
| dc saed14 claude_apb_mst_if  cells 253, FFs 111, area 168.453604, WNS +3.920 ns, dft_drc 0 violations, 111/111 scan-ready | PASS |
| dc saed14 claude_ahb_mst_if  cells 273, FFs 111, area 170.540403, WNS +2.980 ns, dft_drc 0 violations, 111/111 scan-ready | PASS |
| dc saed14 claude_axi4l_mst_if  cells 350, FFs 148, area 225.596405, WNS +3.010 ns, dft_drc 0 violations, 148/148 scan-ready | PASS |
| dc saed14 claude_wb_mst_if  cells 266, FFs 110, area 170.629203, WNS +3.250 ns, dft_drc 0 violations, 110/110 scan-ready | PASS |
| dc saed14 claude_apb_mst_if_vhdl  cells 254, FFs 111, area 167.432404, WNS +4.150 ns, dft_drc 0 violations, 111/111 scan-ready | PASS |
| dc saed14 claude_ahb_mst_if_vhdl  cells 270, FFs 111, area 171.250803, WNS +1.270 ns, dft_drc 0 violations, 111/111 scan-ready | PASS |
| dc saed14 claude_axi4l_mst_if_vhdl  cells 352, FFs 148, area 225.729605, WNS +4.340 ns, dft_drc 0 violations, 148/148 scan-ready | PASS |
| dc saed14 claude_wb_mst_if_vhdl  cells 265, FFs 110, area 170.185204, WNS +3.430 ns, dft_drc 0 violations, 110/110 scan-ready | PASS |
| dc sky130 claude_apb_mst_if  cells 251, FFs 111, area 3301.916722, WNS +2.860 ns, dft_drc 0 violations, 111/111 scan-ready | PASS |
| dc sky130 claude_ahb_mst_if  cells 264, FFs 111, area 3364.476721, WNS +2.830 ns, dft_drc 0 violations, 111/111 scan-ready | PASS |
| dc sky130 claude_axi4l_mst_if  cells 356, FFs 148, area 4479.295893, WNS +3.470 ns, dft_drc 0 violations, 148/148 scan-ready | PASS |
| dc sky130 claude_wb_mst_if  cells 271, FFs 110, area 3356.969520, WNS +3.510 ns, dft_drc 0 violations, 110/110 scan-ready | PASS |
| dc sky130 claude_apb_mst_if_vhdl  cells 253, FFs 111, area 3303.167922, WNS +2.770 ns, dft_drc 0 violations, 111/111 scan-ready | PASS |
| dc sky130 claude_ahb_mst_if_vhdl  cells 278, FFs 111, area 3418.278320, WNS +4.160 ns, dft_drc 0 violations, 111/111 scan-ready | PASS |
| dc sky130 claude_axi4l_mst_if_vhdl  cells 357, FFs 148, area 4480.547093, WNS +2.780 ns, dft_drc 0 violations, 148/148 scan-ready | PASS |
| dc sky130 claude_wb_mst_if_vhdl  cells 265, FFs 110, area 3333.196720, WNS +2.900 ns, dft_drc 0 violations, 110/110 scan-ready | PASS |
| sta saed90 claude_apb_mst_if  setup +0.020 ns, hold +1.040 ns, violators 0 | PASS |
| sta saed90 claude_ahb_mst_if  setup +0.050 ns, hold +0.960 ns, violators 0 | PASS |
| sta saed90 claude_axi4l_mst_if  setup +0.000 ns, hold +1.040 ns, violators 0 | PASS |
| sta saed90 claude_wb_mst_if  setup +0.010 ns, hold +0.990 ns, violators 0 | PASS |
| sta saed90 claude_apb_mst_if_vhdl  setup +0.010 ns, hold +0.790 ns, violators 0 | PASS |
| sta saed90 claude_ahb_mst_if_vhdl  setup +0.040 ns, hold +0.960 ns, violators 0 | PASS |
| sta saed90 claude_axi4l_mst_if_vhdl  setup +0.050 ns, hold +0.950 ns, violators 0 | PASS |
| sta saed90 claude_wb_mst_if_vhdl  setup +0.020 ns, hold +0.950 ns, violators 0 | PASS |
| sta saed32 claude_apb_mst_if  setup +6.500 ns, hold +0.250 ns, violators 0 | PASS |
| sta saed32 claude_ahb_mst_if  setup +6.400 ns, hold +0.250 ns, violators 0 | PASS |
| sta saed32 claude_axi4l_mst_if  setup +6.270 ns, hold +0.220 ns, violators 0 | PASS |
| sta saed32 claude_wb_mst_if  setup +6.130 ns, hold +0.230 ns, violators 0 | PASS |
| sta saed32 claude_apb_mst_if_vhdl  setup +6.450 ns, hold +0.260 ns, violators 0 | PASS |
| sta saed32 claude_ahb_mst_if_vhdl  setup +6.430 ns, hold +0.230 ns, violators 0 | PASS |
| sta saed32 claude_axi4l_mst_if_vhdl  setup +6.340 ns, hold +0.210 ns, violators 0 | PASS |
| sta saed32 claude_wb_mst_if_vhdl  setup +6.270 ns, hold +0.230 ns, violators 0 | PASS |
| sta saed14 claude_apb_mst_if  setup +3.920 ns, hold +0.180 ns, violators 0 | PASS |
| sta saed14 claude_ahb_mst_if  setup +2.980 ns, hold +0.180 ns, violators 0 | PASS |
| sta saed14 claude_axi4l_mst_if  setup +3.010 ns, hold +0.160 ns, violators 0 | PASS |
| sta saed14 claude_wb_mst_if  setup +3.250 ns, hold +0.150 ns, violators 0 | PASS |
| sta saed14 claude_apb_mst_if_vhdl  setup +4.150 ns, hold +0.160 ns, violators 0 | PASS |
| sta saed14 claude_ahb_mst_if_vhdl  setup +1.270 ns, hold +0.180 ns, violators 0 | PASS |
| sta saed14 claude_axi4l_mst_if_vhdl  setup +4.340 ns, hold +0.160 ns, violators 0 | PASS |
| sta saed14 claude_wb_mst_if_vhdl  setup +3.430 ns, hold +0.150 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_apb_mst_if  setup +2.860 ns, hold +0.890 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_ahb_mst_if  setup +2.830 ns, hold +0.910 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_axi4l_mst_if  setup +3.470 ns, hold +0.870 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_wb_mst_if  setup +3.510 ns, hold +0.870 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_apb_mst_if_vhdl  setup +2.770 ns, hold +0.870 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_ahb_mst_if_vhdl  setup +4.160 ns, hold +0.870 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_axi4l_mst_if_vhdl  setup +2.780 ns, hold +0.900 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_wb_mst_if_vhdl  setup +2.900 ns, hold +0.870 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_apb_mst_if  setup +4.870 ns, hold +0.450 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_ahb_mst_if  setup +4.820 ns, hold +0.450 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_axi4l_mst_if  setup +5.220 ns, hold +0.450 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_wb_mst_if  setup +5.170 ns, hold +0.450 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_apb_mst_if_vhdl  setup +4.820 ns, hold +0.450 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_ahb_mst_if_vhdl  setup +5.510 ns, hold +0.450 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_axi4l_mst_if_vhdl  setup +4.850 ns, hold +0.450 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_wb_mst_if_vhdl  setup +4.880 ns, hold +0.450 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_apb_mst_if  setup +5.630 ns, hold +0.290 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_ahb_mst_if  setup +5.640 ns, hold +0.290 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_axi4l_mst_if  setup +5.880 ns, hold +0.280 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_wb_mst_if  setup +5.820 ns, hold +0.290 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_apb_mst_if_vhdl  setup +5.600 ns, hold +0.290 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_ahb_mst_if_vhdl  setup +6.030 ns, hold +0.280 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_axi4l_mst_if_vhdl  setup +5.640 ns, hold +0.280 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_wb_mst_if_vhdl  setup +5.640 ns, hold +0.300 ns, violators 0 | PASS |
| gls saed90 claude_apb_mst_if  (1245 requests, 132 errors) | PASS |
| gls saed90 claude_ahb_mst_if  (1245 requests, 136 errors) | PASS |
| gls saed90 claude_axi4l_mst_if  (1245 requests, 134 errors) | PASS |
| gls saed90 claude_wb_mst_if  (1262 requests, 139 errors) | PASS |
| gls saed90 claude_apb_mst_if_vhdl  (1245 requests, 132 errors) | PASS |
| gls saed90 claude_ahb_mst_if_vhdl  (1245 requests, 136 errors) | PASS |
| gls saed90 claude_axi4l_mst_if_vhdl  (1245 requests, 134 errors) | PASS |
| gls saed90 claude_wb_mst_if_vhdl  (1262 requests, 139 errors) | PASS |
| gls saed32 claude_apb_mst_if  (1245 requests, 132 errors) | PASS |
| gls saed32 claude_ahb_mst_if  (1245 requests, 136 errors) | PASS |
| gls saed32 claude_axi4l_mst_if  (1245 requests, 134 errors) | PASS |
| gls saed32 claude_wb_mst_if  (1262 requests, 139 errors) | PASS |
| gls saed32 claude_apb_mst_if_vhdl  (1245 requests, 132 errors) | PASS |
| gls saed32 claude_ahb_mst_if_vhdl  (1245 requests, 136 errors) | PASS |
| gls saed32 claude_axi4l_mst_if_vhdl  (1245 requests, 134 errors) | PASS |
| gls saed32 claude_wb_mst_if_vhdl  (1262 requests, 139 errors) | PASS |
| gls saed14 claude_apb_mst_if  (1245 requests, 132 errors) | PASS |
| gls saed14 claude_ahb_mst_if  (1245 requests, 136 errors) | PASS |
| gls saed14 claude_axi4l_mst_if  (1245 requests, 134 errors) | PASS |
| gls saed14 claude_wb_mst_if  (1262 requests, 139 errors) | PASS |
| gls saed14 claude_apb_mst_if_vhdl  (1245 requests, 132 errors) | PASS |
| gls saed14 claude_ahb_mst_if_vhdl  (1245 requests, 136 errors) | PASS |
| gls saed14 claude_axi4l_mst_if_vhdl  (1245 requests, 134 errors) | PASS |
| gls saed14 claude_wb_mst_if_vhdl  (1262 requests, 139 errors) | PASS |
| gls sky130 claude_apb_mst_if  (1245 requests, 132 errors) | PASS |
| gls sky130 claude_ahb_mst_if  (1245 requests, 136 errors) | PASS |
| gls sky130 claude_axi4l_mst_if  (1245 requests, 134 errors) | PASS |
| gls sky130 claude_wb_mst_if  (1262 requests, 139 errors) | PASS |
| gls sky130 claude_apb_mst_if_vhdl  (1245 requests, 132 errors) | PASS |
| gls sky130 claude_ahb_mst_if_vhdl  (1245 requests, 136 errors) | PASS |
| gls sky130 claude_axi4l_mst_if_vhdl  (1245 requests, 134 errors) | PASS |
| gls sky130 claude_wb_mst_if_vhdl  (1262 requests, 139 errors) | PASS |
| sys xsim  (xvlog not in PATH) | SKIPPED |
| sys modelsim  (vsim not in PATH) | SKIPPED |
| sys icarus/apb/adapters-sv_bus_matrix-sv | PASS |
| sys icarus/ahb/adapters-sv_bus_matrix-sv | PASS |
| sys icarus/axi4l/adapters-sv_bus_matrix-sv | PASS |
| sys icarus/wb/adapters-sv_bus_matrix-sv | PASS |
| sys verilator/apb/adapters-sv_bus_matrix-sv | PASS |
| sys verilator/ahb/adapters-sv_bus_matrix-sv | PASS |
| sys verilator/axi4l/adapters-sv_bus_matrix-sv | PASS |
| sys verilator/wb/adapters-sv_bus_matrix-sv | PASS |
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
| uvm xsim  (xvlog not in PATH) | SKIPPED |
| uvm-mutant xsim  (xvlog not in PATH) | SKIPPED |
| uvm vcs/mst_if/apb/w32/sv/mst_rw_test | PASS |
| uvm vcs/mst_if/apb/w32/sv/mst_random_test | PASS |
| uvm vcs/mst_if/apb/w32/sv/mst_error_test | PASS |
| uvm vcs/mst_if/apb/w32/sv/mst_stall_test | PASS |
| uvm vcs/mst_if/apb/w32/sv/mst_b2b_test | PASS |
| uvm vcs/mst_if/apb/w32/vhdl/mst_rw_test | PASS |
| uvm vcs/mst_if/apb/w32/vhdl/mst_random_test | PASS |
| uvm vcs/mst_if/apb/w32/vhdl/mst_error_test | PASS |
| uvm vcs/mst_if/apb/w32/vhdl/mst_stall_test | PASS |
| uvm vcs/mst_if/apb/w32/vhdl/mst_b2b_test | PASS |
| uvm vcs/mst_if/apb/w16/sv/mst_rw_test | PASS |
| uvm vcs/mst_if/apb/w16/sv/mst_random_test | PASS |
| uvm vcs/mst_if/apb/w16/sv/mst_error_test | PASS |
| uvm vcs/mst_if/apb/w16/sv/mst_stall_test | PASS |
| uvm vcs/mst_if/apb/w16/sv/mst_b2b_test | PASS |
| uvm vcs/mst_if/apb/w16/vhdl/mst_rw_test | PASS |
| uvm vcs/mst_if/apb/w16/vhdl/mst_random_test | PASS |
| uvm vcs/mst_if/apb/w16/vhdl/mst_error_test | PASS |
| uvm vcs/mst_if/apb/w16/vhdl/mst_stall_test | PASS |
| uvm vcs/mst_if/apb/w16/vhdl/mst_b2b_test | PASS |
| uvm vcs/mst_if/apb/w8/sv/mst_rw_test | PASS |
| uvm vcs/mst_if/apb/w8/sv/mst_random_test | PASS |
| uvm vcs/mst_if/apb/w8/sv/mst_error_test | PASS |
| uvm vcs/mst_if/apb/w8/sv/mst_stall_test | PASS |
| uvm vcs/mst_if/apb/w8/sv/mst_b2b_test | PASS |
| uvm vcs/mst_if/apb/w8/vhdl/mst_rw_test | PASS |
| uvm vcs/mst_if/apb/w8/vhdl/mst_random_test | PASS |
| uvm vcs/mst_if/apb/w8/vhdl/mst_error_test | PASS |
| uvm vcs/mst_if/apb/w8/vhdl/mst_stall_test | PASS |
| uvm vcs/mst_if/apb/w8/vhdl/mst_b2b_test | PASS |
| uvm vcs/mst_if/ahb/w32/sv/mst_rw_test | PASS |
| uvm vcs/mst_if/ahb/w32/sv/mst_random_test | PASS |
| uvm vcs/mst_if/ahb/w32/sv/mst_error_test | PASS |
| uvm vcs/mst_if/ahb/w32/sv/mst_stall_test | PASS |
| uvm vcs/mst_if/ahb/w32/sv/mst_b2b_test | PASS |
| uvm vcs/mst_if/ahb/w32/vhdl/mst_rw_test | PASS |
| uvm vcs/mst_if/ahb/w32/vhdl/mst_random_test | PASS |
| uvm vcs/mst_if/ahb/w32/vhdl/mst_error_test | PASS |
| uvm vcs/mst_if/ahb/w32/vhdl/mst_stall_test | PASS |
| uvm vcs/mst_if/ahb/w32/vhdl/mst_b2b_test | PASS |
| uvm vcs/mst_if/ahb/w16/sv/mst_rw_test | PASS |
| uvm vcs/mst_if/ahb/w16/sv/mst_random_test | PASS |
| uvm vcs/mst_if/ahb/w16/sv/mst_error_test | PASS |
| uvm vcs/mst_if/ahb/w16/sv/mst_stall_test | PASS |
| uvm vcs/mst_if/ahb/w16/sv/mst_b2b_test | PASS |
| uvm vcs/mst_if/ahb/w16/vhdl/mst_rw_test | PASS |
| uvm vcs/mst_if/ahb/w16/vhdl/mst_random_test | PASS |
| uvm vcs/mst_if/ahb/w16/vhdl/mst_error_test | PASS |
| uvm vcs/mst_if/ahb/w16/vhdl/mst_stall_test | PASS |
| uvm vcs/mst_if/ahb/w16/vhdl/mst_b2b_test | PASS |
| uvm vcs/mst_if/ahb/w8/sv/mst_rw_test | PASS |
| uvm vcs/mst_if/ahb/w8/sv/mst_random_test | PASS |
| uvm vcs/mst_if/ahb/w8/sv/mst_error_test | PASS |
| uvm vcs/mst_if/ahb/w8/sv/mst_stall_test | PASS |
| uvm vcs/mst_if/ahb/w8/sv/mst_b2b_test | PASS |
| uvm vcs/mst_if/ahb/w8/vhdl/mst_rw_test | PASS |
| uvm vcs/mst_if/ahb/w8/vhdl/mst_random_test | PASS |
| uvm vcs/mst_if/ahb/w8/vhdl/mst_error_test | PASS |
| uvm vcs/mst_if/ahb/w8/vhdl/mst_stall_test | PASS |
| uvm vcs/mst_if/ahb/w8/vhdl/mst_b2b_test | PASS |
| uvm vcs/mst_if/ahb/w32_nohwstrb/sv/mst_rw_test | PASS |
| uvm vcs/mst_if/ahb/w32_nohwstrb/sv/mst_random_test | PASS |
| uvm vcs/mst_if/ahb/w32_nohwstrb/sv/mst_error_test | PASS |
| uvm vcs/mst_if/ahb/w32_nohwstrb/sv/mst_stall_test | PASS |
| uvm vcs/mst_if/ahb/w32_nohwstrb/sv/mst_b2b_test | PASS |
| uvm vcs/mst_if/ahb/w32_nohwstrb/vhdl/mst_rw_test | PASS |
| uvm vcs/mst_if/ahb/w32_nohwstrb/vhdl/mst_random_test | PASS |
| uvm vcs/mst_if/ahb/w32_nohwstrb/vhdl/mst_error_test | PASS |
| uvm vcs/mst_if/ahb/w32_nohwstrb/vhdl/mst_stall_test | PASS |
| uvm vcs/mst_if/ahb/w32_nohwstrb/vhdl/mst_b2b_test | PASS |
| uvm vcs/mst_if/axi4l/w32/sv/mst_rw_test | PASS |
| uvm vcs/mst_if/axi4l/w32/sv/mst_random_test | PASS |
| uvm vcs/mst_if/axi4l/w32/sv/mst_error_test | PASS |
| uvm vcs/mst_if/axi4l/w32/sv/mst_stall_test | PASS |
| uvm vcs/mst_if/axi4l/w32/sv/mst_b2b_test | PASS |
| uvm vcs/mst_if/axi4l/w32/vhdl/mst_rw_test | PASS |
| uvm vcs/mst_if/axi4l/w32/vhdl/mst_random_test | PASS |
| uvm vcs/mst_if/axi4l/w32/vhdl/mst_error_test | PASS |
| uvm vcs/mst_if/axi4l/w32/vhdl/mst_stall_test | PASS |
| uvm vcs/mst_if/axi4l/w32/vhdl/mst_b2b_test | PASS |
| uvm vcs/mst_if/axi4l/w64/sv/mst_rw_test | PASS |
| uvm vcs/mst_if/axi4l/w64/sv/mst_random_test | PASS |
| uvm vcs/mst_if/axi4l/w64/sv/mst_error_test | PASS |
| uvm vcs/mst_if/axi4l/w64/sv/mst_stall_test | PASS |
| uvm vcs/mst_if/axi4l/w64/sv/mst_b2b_test | PASS |
| uvm vcs/mst_if/axi4l/w64/vhdl/mst_rw_test | PASS |
| uvm vcs/mst_if/axi4l/w64/vhdl/mst_random_test | PASS |
| uvm vcs/mst_if/axi4l/w64/vhdl/mst_error_test | PASS |
| uvm vcs/mst_if/axi4l/w64/vhdl/mst_stall_test | PASS |
| uvm vcs/mst_if/axi4l/w64/vhdl/mst_b2b_test | PASS |
| uvm vcs/mst_if/wb/w32/sv/mst_rw_test | PASS |
| uvm vcs/mst_if/wb/w32/sv/mst_random_test | PASS |
| uvm vcs/mst_if/wb/w32/sv/mst_error_test | PASS |
| uvm vcs/mst_if/wb/w32/sv/mst_stall_test | PASS |
| uvm vcs/mst_if/wb/w32/sv/mst_b2b_test | PASS |
| uvm vcs/mst_if/wb/w32/vhdl/mst_rw_test | PASS |
| uvm vcs/mst_if/wb/w32/vhdl/mst_random_test | PASS |
| uvm vcs/mst_if/wb/w32/vhdl/mst_error_test | PASS |
| uvm vcs/mst_if/wb/w32/vhdl/mst_stall_test | PASS |
| uvm vcs/mst_if/wb/w32/vhdl/mst_b2b_test | PASS |
| uvm vcs/mst_if/wb/w16/sv/mst_rw_test | PASS |
| uvm vcs/mst_if/wb/w16/sv/mst_random_test | PASS |
| uvm vcs/mst_if/wb/w16/sv/mst_error_test | PASS |
| uvm vcs/mst_if/wb/w16/sv/mst_stall_test | PASS |
| uvm vcs/mst_if/wb/w16/sv/mst_b2b_test | PASS |
| uvm vcs/mst_if/wb/w16/vhdl/mst_rw_test | PASS |
| uvm vcs/mst_if/wb/w16/vhdl/mst_random_test | PASS |
| uvm vcs/mst_if/wb/w16/vhdl/mst_error_test | PASS |
| uvm vcs/mst_if/wb/w16/vhdl/mst_stall_test | PASS |
| uvm vcs/mst_if/wb/w16/vhdl/mst_b2b_test | PASS |
| uvm vcs/mst_if/wb/w8/sv/mst_rw_test | PASS |
| uvm vcs/mst_if/wb/w8/sv/mst_random_test | PASS |
| uvm vcs/mst_if/wb/w8/sv/mst_error_test | PASS |
| uvm vcs/mst_if/wb/w8/sv/mst_stall_test | PASS |
| uvm vcs/mst_if/wb/w8/sv/mst_b2b_test | PASS |
| uvm vcs/mst_if/wb/w8/vhdl/mst_rw_test | PASS |
| uvm vcs/mst_if/wb/w8/vhdl/mst_random_test | PASS |
| uvm vcs/mst_if/wb/w8/vhdl/mst_error_test | PASS |
| uvm vcs/mst_if/wb/w8/vhdl/mst_stall_test | PASS |
| uvm vcs/mst_if/wb/w8/vhdl/mst_b2b_test | PASS |
| uvm-mutant vcs/mst_if/apb_pslverr_dropped  (killed by mst_random_test, mst_error_test, mst_stall_test, mst_b2b_test) | PASS |
| uvm-mutant vcs/mst_if/apb_paddr_bit5  (killed by mst_rw_test, mst_random_test, mst_error_test, mst_stall_test, mst_b2b_test) | PASS |
| uvm-mutant vcs/mst_if/ahb_rule8_removed  (killed by mst_random_test, mst_error_test, mst_stall_test, mst_b2b_test) | PASS |
| uvm-mutant vcs/mst_if/axi4l_err_from_rresp0  (killed by mst_random_test, mst_error_test, mst_stall_test, mst_b2b_test) | PASS |
| uvm-mutant vcs/mst_if/wb_err_dropped  (killed by mst_random_test, mst_error_test, mst_stall_test, mst_b2b_test) | PASS |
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
| sim xsim  (xvlog not in PATH) | SKIPPED |
| sim modelsim  (vsim not in PATH) | SKIPPED |
| sim vcs/apb/sv-sv/w32 | PASS |
| sim vcs/apb/sv-sv/w16 | PASS |
| sim vcs/apb/sv-sv/w8 | PASS |
| sim vcs/apb/sv-vhdl/w32 | PASS |
| sim vcs/apb/sv-vhdl/w16 | PASS |
| sim vcs/apb/sv-vhdl/w8 | PASS |
| sim vcs/apb/vhdl-sv/w32 | PASS |
| sim vcs/apb/vhdl-sv/w16 | PASS |
| sim vcs/apb/vhdl-sv/w8 | PASS |
| sim vcs/apb/vhdl-vhdl/w32 | PASS |
| sim vcs/apb/vhdl-vhdl/w16 | PASS |
| sim vcs/apb/vhdl-vhdl/w8 | PASS |
| sim vcs/ahb/sv-sv/w32_has_hwstrb1_has_hnonsec1 | PASS |
| sim vcs/ahb/sv-sv/w16_has_hwstrb1_has_hnonsec1 | PASS |
| sim vcs/ahb/sv-sv/w8_has_hwstrb1_has_hnonsec1 | PASS |
| sim vcs/ahb/sv-sv/w32_has_hwstrb0_has_hnonsec0 | PASS |
| sim vcs/ahb/sv-sv/w16_has_hwstrb0_has_hnonsec0 | PASS |
| sim vcs/ahb/sv-sv/w8_has_hwstrb0_has_hnonsec0 | PASS |
| sim vcs/ahb/sv-vhdl/w32_has_hwstrb1_has_hnonsec1 | PASS |
| sim vcs/ahb/sv-vhdl/w16_has_hwstrb1_has_hnonsec1 | PASS |
| sim vcs/ahb/sv-vhdl/w8_has_hwstrb1_has_hnonsec1 | PASS |
| sim vcs/ahb/sv-vhdl/w32_has_hwstrb0_has_hnonsec0 | PASS |
| sim vcs/ahb/sv-vhdl/w16_has_hwstrb0_has_hnonsec0 | PASS |
| sim vcs/ahb/sv-vhdl/w8_has_hwstrb0_has_hnonsec0 | PASS |
| sim vcs/ahb/vhdl-sv/w32_has_hwstrb1_has_hnonsec1 | PASS |
| sim vcs/ahb/vhdl-sv/w16_has_hwstrb1_has_hnonsec1 | PASS |
| sim vcs/ahb/vhdl-sv/w8_has_hwstrb1_has_hnonsec1 | PASS |
| sim vcs/ahb/vhdl-sv/w32_has_hwstrb0_has_hnonsec0 | PASS |
| sim vcs/ahb/vhdl-sv/w16_has_hwstrb0_has_hnonsec0 | PASS |
| sim vcs/ahb/vhdl-sv/w8_has_hwstrb0_has_hnonsec0 | PASS |
| sim vcs/ahb/vhdl-vhdl/w32_has_hwstrb1_has_hnonsec1 | PASS |
| sim vcs/ahb/vhdl-vhdl/w16_has_hwstrb1_has_hnonsec1 | PASS |
| sim vcs/ahb/vhdl-vhdl/w8_has_hwstrb1_has_hnonsec1 | PASS |
| sim vcs/ahb/vhdl-vhdl/w32_has_hwstrb0_has_hnonsec0 | PASS |
| sim vcs/ahb/vhdl-vhdl/w16_has_hwstrb0_has_hnonsec0 | PASS |
| sim vcs/ahb/vhdl-vhdl/w8_has_hwstrb0_has_hnonsec0 | PASS |
| sim vcs/axi4l/sv-sv/w32 | PASS |
| sim vcs/axi4l/sv-sv/w64 | PASS |
| sim vcs/axi4l/sv-vhdl/w32 | PASS |
| sim vcs/axi4l/sv-vhdl/w64 | PASS |
| sim vcs/axi4l/vhdl-sv/w32 | PASS |
| sim vcs/axi4l/vhdl-sv/w64 | PASS |
| sim vcs/axi4l/vhdl-vhdl/w32 | PASS |
| sim vcs/axi4l/vhdl-vhdl/w64 | PASS |
| sim vcs/wb/sv-sv/w32_max_retry4 | PASS |
| sim vcs/wb/sv-sv/w16_max_retry4 | PASS |
| sim vcs/wb/sv-sv/w8_max_retry4 | PASS |
| sim vcs/wb/sv-sv/w64_max_retry4 | PASS |
| sim vcs/wb/sv-sv/w32_max_retry0 | PASS |
| sim vcs/wb/sv-sv/w16_max_retry0 | PASS |
| sim vcs/wb/sv-sv/w8_max_retry0 | PASS |
| sim vcs/wb/sv-sv/w64_max_retry0 | PASS |
| sim vcs/wb/sv-vhdl/w32_max_retry4 | PASS |
| sim vcs/wb/sv-vhdl/w16_max_retry4 | PASS |
| sim vcs/wb/sv-vhdl/w8_max_retry4 | PASS |
| sim vcs/wb/sv-vhdl/w64_max_retry4 | PASS |
| sim vcs/wb/sv-vhdl/w32_max_retry0 | PASS |
| sim vcs/wb/sv-vhdl/w16_max_retry0 | PASS |
| sim vcs/wb/sv-vhdl/w8_max_retry0 | PASS |
| sim vcs/wb/sv-vhdl/w64_max_retry0 | PASS |
| sim vcs/wb/vhdl-sv/w32_max_retry4 | PASS |
| sim vcs/wb/vhdl-sv/w16_max_retry4 | PASS |
| sim vcs/wb/vhdl-sv/w8_max_retry4 | PASS |
| sim vcs/wb/vhdl-sv/w64_max_retry4 | PASS |
| sim vcs/wb/vhdl-sv/w32_max_retry0 | PASS |
| sim vcs/wb/vhdl-sv/w16_max_retry0 | PASS |
| sim vcs/wb/vhdl-sv/w8_max_retry0 | PASS |
| sim vcs/wb/vhdl-sv/w64_max_retry0 | PASS |
| sim vcs/wb/vhdl-vhdl/w32_max_retry4 | PASS |
| sim vcs/wb/vhdl-vhdl/w16_max_retry4 | PASS |
| sim vcs/wb/vhdl-vhdl/w8_max_retry4 | PASS |
| sim vcs/wb/vhdl-vhdl/w64_max_retry4 | PASS |
| sim vcs/wb/vhdl-vhdl/w32_max_retry0 | PASS |
| sim vcs/wb/vhdl-vhdl/w16_max_retry0 | PASS |
| sim vcs/wb/vhdl-vhdl/w8_max_retry0 | PASS |
| sim vcs/wb/vhdl-vhdl/w64_max_retry0 | PASS |
| sim vcs_vhdl/apb/vhdl-vhdl/w32 | PASS |
| sim vcs_vhdl/apb/vhdl-vhdl/w16 | PASS |
| sim vcs_vhdl/apb/vhdl-vhdl/w8 | PASS |
| sim vcs_vhdl/ahb/vhdl-vhdl/w32_has_hwstrb1_has_hnonsec1 | PASS |
| sim vcs_vhdl/ahb/vhdl-vhdl/w16_has_hwstrb1_has_hnonsec1 | PASS |
| sim vcs_vhdl/ahb/vhdl-vhdl/w8_has_hwstrb1_has_hnonsec1 | PASS |
| sim vcs_vhdl/ahb/vhdl-vhdl/w32_has_hwstrb0_has_hnonsec0 | PASS |
| sim vcs_vhdl/ahb/vhdl-vhdl/w16_has_hwstrb0_has_hnonsec0 | PASS |
| sim vcs_vhdl/ahb/vhdl-vhdl/w8_has_hwstrb0_has_hnonsec0 | PASS |
| sim vcs_vhdl/axi4l/vhdl-vhdl/w32 | PASS |
| sim vcs_vhdl/axi4l/vhdl-vhdl/w64 | PASS |
| sim vcs_vhdl/wb/vhdl-vhdl/w32_max_retry4 | PASS |
| sim vcs_vhdl/wb/vhdl-vhdl/w16_max_retry4 | PASS |
| sim vcs_vhdl/wb/vhdl-vhdl/w8_max_retry4 | PASS |
| sim vcs_vhdl/wb/vhdl-vhdl/w64_max_retry4 | PASS |
| sim vcs_vhdl/wb/vhdl-vhdl/w32_max_retry0 | PASS |
| sim vcs_vhdl/wb/vhdl-vhdl/w16_max_retry0 | PASS |
| sim vcs_vhdl/wb/vhdl-vhdl/w8_max_retry0 | PASS |
| sim vcs_vhdl/wb/vhdl-vhdl/w64_max_retry0 | PASS |
| sim xcelium/apb/sv-sv/w32 | PASS |
| sim xcelium/apb/sv-sv/w16 | PASS |
| sim xcelium/apb/sv-sv/w8 | PASS |
| sim xcelium/apb/sv-vhdl/w32 | PASS |
| sim xcelium/apb/sv-vhdl/w16 | PASS |
| sim xcelium/apb/sv-vhdl/w8 | PASS |
| sim xcelium/apb/vhdl-sv/w32 | PASS |
| sim xcelium/apb/vhdl-sv/w16 | PASS |
| sim xcelium/apb/vhdl-sv/w8 | PASS |
| sim xcelium/apb/vhdl-vhdl/w32 | PASS |
| sim xcelium/apb/vhdl-vhdl/w16 | PASS |
| sim xcelium/apb/vhdl-vhdl/w8 | PASS |
| sim xcelium/ahb/sv-sv/w32_has_hwstrb1_has_hnonsec1 | PASS |
| sim xcelium/ahb/sv-sv/w16_has_hwstrb1_has_hnonsec1 | PASS |
| sim xcelium/ahb/sv-sv/w8_has_hwstrb1_has_hnonsec1 | PASS |
| sim xcelium/ahb/sv-sv/w32_has_hwstrb0_has_hnonsec0 | PASS |
| sim xcelium/ahb/sv-sv/w16_has_hwstrb0_has_hnonsec0 | PASS |
| sim xcelium/ahb/sv-sv/w8_has_hwstrb0_has_hnonsec0 | PASS |
| sim xcelium/ahb/sv-vhdl/w32_has_hwstrb1_has_hnonsec1 | PASS |
| sim xcelium/ahb/sv-vhdl/w16_has_hwstrb1_has_hnonsec1 | PASS |
| sim xcelium/ahb/sv-vhdl/w8_has_hwstrb1_has_hnonsec1 | PASS |
| sim xcelium/ahb/sv-vhdl/w32_has_hwstrb0_has_hnonsec0 | PASS |
| sim xcelium/ahb/sv-vhdl/w16_has_hwstrb0_has_hnonsec0 | PASS |
| sim xcelium/ahb/sv-vhdl/w8_has_hwstrb0_has_hnonsec0 | PASS |
| sim xcelium/ahb/vhdl-sv/w32_has_hwstrb1_has_hnonsec1 | PASS |
| sim xcelium/ahb/vhdl-sv/w16_has_hwstrb1_has_hnonsec1 | PASS |
| sim xcelium/ahb/vhdl-sv/w8_has_hwstrb1_has_hnonsec1 | PASS |
| sim xcelium/ahb/vhdl-sv/w32_has_hwstrb0_has_hnonsec0 | PASS |
| sim xcelium/ahb/vhdl-sv/w16_has_hwstrb0_has_hnonsec0 | PASS |
| sim xcelium/ahb/vhdl-sv/w8_has_hwstrb0_has_hnonsec0 | PASS |
| sim xcelium/ahb/vhdl-vhdl/w32_has_hwstrb1_has_hnonsec1 | PASS |
| sim xcelium/ahb/vhdl-vhdl/w16_has_hwstrb1_has_hnonsec1 | PASS |
| sim xcelium/ahb/vhdl-vhdl/w8_has_hwstrb1_has_hnonsec1 | PASS |
| sim xcelium/ahb/vhdl-vhdl/w32_has_hwstrb0_has_hnonsec0 | PASS |
| sim xcelium/ahb/vhdl-vhdl/w16_has_hwstrb0_has_hnonsec0 | PASS |
| sim xcelium/ahb/vhdl-vhdl/w8_has_hwstrb0_has_hnonsec0 | PASS |
| sim xcelium/axi4l/sv-sv/w32 | PASS |
| sim xcelium/axi4l/sv-sv/w64 | PASS |
| sim xcelium/axi4l/sv-vhdl/w32 | PASS |
| sim xcelium/axi4l/sv-vhdl/w64 | PASS |
| sim xcelium/axi4l/vhdl-sv/w32 | PASS |
| sim xcelium/axi4l/vhdl-sv/w64 | PASS |
| sim xcelium/axi4l/vhdl-vhdl/w32 | PASS |
| sim xcelium/axi4l/vhdl-vhdl/w64 | PASS |
| sim xcelium/wb/sv-sv/w32_max_retry4 | PASS |
| sim xcelium/wb/sv-sv/w16_max_retry4 | PASS |
| sim xcelium/wb/sv-sv/w8_max_retry4 | PASS |
| sim xcelium/wb/sv-sv/w64_max_retry4 | PASS |
| sim xcelium/wb/sv-sv/w32_max_retry0 | PASS |
| sim xcelium/wb/sv-sv/w16_max_retry0 | PASS |
| sim xcelium/wb/sv-sv/w8_max_retry0 | PASS |
| sim xcelium/wb/sv-sv/w64_max_retry0 | PASS |
| sim xcelium/wb/sv-vhdl/w32_max_retry4 | PASS |
| sim xcelium/wb/sv-vhdl/w16_max_retry4 | PASS |
| sim xcelium/wb/sv-vhdl/w8_max_retry4 | PASS |
| sim xcelium/wb/sv-vhdl/w64_max_retry4 | PASS |
| sim xcelium/wb/sv-vhdl/w32_max_retry0 | PASS |
| sim xcelium/wb/sv-vhdl/w16_max_retry0 | PASS |
| sim xcelium/wb/sv-vhdl/w8_max_retry0 | PASS |
| sim xcelium/wb/sv-vhdl/w64_max_retry0 | PASS |
| sim xcelium/wb/vhdl-sv/w32_max_retry4 | PASS |
| sim xcelium/wb/vhdl-sv/w16_max_retry4 | PASS |
| sim xcelium/wb/vhdl-sv/w8_max_retry4 | PASS |
| sim xcelium/wb/vhdl-sv/w64_max_retry4 | PASS |
| sim xcelium/wb/vhdl-sv/w32_max_retry0 | PASS |
| sim xcelium/wb/vhdl-sv/w16_max_retry0 | PASS |
| sim xcelium/wb/vhdl-sv/w8_max_retry0 | PASS |
| sim xcelium/wb/vhdl-sv/w64_max_retry0 | PASS |
| sim xcelium/wb/vhdl-vhdl/w32_max_retry4 | PASS |
| sim xcelium/wb/vhdl-vhdl/w16_max_retry4 | PASS |
| sim xcelium/wb/vhdl-vhdl/w8_max_retry4 | PASS |
| sim xcelium/wb/vhdl-vhdl/w64_max_retry4 | PASS |
| sim xcelium/wb/vhdl-vhdl/w32_max_retry0 | PASS |
| sim xcelium/wb/vhdl-vhdl/w16_max_retry0 | PASS |
| sim xcelium/wb/vhdl-vhdl/w8_max_retry0 | PASS |
| sim xcelium/wb/vhdl-vhdl/w64_max_retry0 | PASS |
| coverage apb/sv-sv/w16  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage apb/sv-sv/w32  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage apb/sv-sv/w8  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage apb/sv-vhdl/w16  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage apb/sv-vhdl/w32  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage apb/sv-vhdl/w8  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage apb/vhdl-sv/w16  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 90.27, 7 waived, 0 open | PASS |
| coverage apb/vhdl-sv/w32  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 90.27, 7 waived, 0 open | PASS |
| coverage apb/vhdl-sv/w8  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 90.27, 7 waived, 0 open | PASS |
| coverage apb/vhdl-vhdl/w16  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 90.27, 7 waived, 0 open | PASS |
| coverage apb/vhdl-vhdl/w32  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 90.27, 7 waived, 0 open | PASS |
| coverage apb/vhdl-vhdl/w8  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 90.27, 7 waived, 0 open | PASS |
| coverage ahb/sv-sv/w16_has_hwstrb0_has_hnonsec0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 90.71, 23 waived, 0 open | PASS |
| coverage ahb/sv-sv/w16_has_hwstrb1_has_hnonsec1  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 93.92, 15 waived, 0 open | PASS |
| coverage ahb/sv-sv/w32_has_hwstrb0_has_hnonsec0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 97.69, 10 waived, 0 open | PASS |
| coverage ahb/sv-sv/w32_has_hwstrb1_has_hnonsec1  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 98.97, 7 waived, 0 open | PASS |
| coverage ahb/sv-sv/w8_has_hwstrb0_has_hnonsec0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 89.93, 25 waived, 0 open | PASS |
| coverage ahb/sv-sv/w8_has_hwstrb1_has_hnonsec1  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 93.13, 17 waived, 0 open | PASS |
| coverage ahb/sv-vhdl/w16_has_hwstrb0_has_hnonsec0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 90.71, 23 waived, 0 open | PASS |
| coverage ahb/sv-vhdl/w16_has_hwstrb1_has_hnonsec1  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 93.92, 15 waived, 0 open | PASS |
| coverage ahb/sv-vhdl/w32_has_hwstrb0_has_hnonsec0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 97.69, 10 waived, 0 open | PASS |
| coverage ahb/sv-vhdl/w32_has_hwstrb1_has_hnonsec1  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 98.97, 7 waived, 0 open | PASS |
| coverage ahb/sv-vhdl/w8_has_hwstrb0_has_hnonsec0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 89.93, 25 waived, 0 open | PASS |
| coverage ahb/sv-vhdl/w8_has_hwstrb1_has_hnonsec1  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 93.13, 17 waived, 0 open | PASS |
| coverage ahb/vhdl-sv/w16_has_hwstrb0_has_hnonsec0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 84.29, 46 waived, 0 open | PASS |
| coverage ahb/vhdl-sv/w16_has_hwstrb1_has_hnonsec1  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 83.05, 46 waived, 0 open | PASS |
| coverage ahb/vhdl-sv/w32_has_hwstrb0_has_hnonsec0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 89.89, 35 waived, 0 open | PASS |
| coverage ahb/vhdl-sv/w32_has_hwstrb1_has_hnonsec1  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 87.10, 38 waived, 0 open | PASS |
| coverage ahb/vhdl-sv/w8_has_hwstrb0_has_hnonsec0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 82.05, 50 waived, 0 open | PASS |
| coverage ahb/vhdl-sv/w8_has_hwstrb1_has_hnonsec1  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 80.85, 50 waived, 0 open | PASS |
| coverage ahb/vhdl-vhdl/w16_has_hwstrb0_has_hnonsec0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 84.29, 46 waived, 0 open | PASS |
| coverage ahb/vhdl-vhdl/w16_has_hwstrb1_has_hnonsec1  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 83.05, 46 waived, 0 open | PASS |
| coverage ahb/vhdl-vhdl/w32_has_hwstrb0_has_hnonsec0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 89.89, 35 waived, 0 open | PASS |
| coverage ahb/vhdl-vhdl/w32_has_hwstrb1_has_hnonsec1  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 87.10, 38 waived, 0 open | PASS |
| coverage ahb/vhdl-vhdl/w8_has_hwstrb0_has_hnonsec0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 82.05, 50 waived, 0 open | PASS |
| coverage ahb/vhdl-vhdl/w8_has_hwstrb1_has_hnonsec1  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 80.85, 50 waived, 0 open | PASS |
| coverage axi4l/sv-sv/w32  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 97.42, 4 waived, 0 open | PASS |
| coverage axi4l/sv-sv/w64  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 97.42, 4 waived, 0 open | PASS |
| coverage axi4l/sv-vhdl/w32  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 97.42, 4 waived, 0 open | PASS |
| coverage axi4l/sv-vhdl/w64  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 97.42, 4 waived, 0 open | PASS |
| coverage axi4l/vhdl-sv/w32  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 95.22, 8 waived, 0 open | PASS |
| coverage axi4l/vhdl-sv/w64  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 95.22, 8 waived, 0 open | PASS |
| coverage axi4l/vhdl-vhdl/w32  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 95.22, 8 waived, 0 open | PASS |
| coverage axi4l/vhdl-vhdl/w64  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 95.22, 8 waived, 0 open | PASS |
| coverage wb/sv-sv/w16_max_retry0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 80.61, 22 waived, 0 open | PASS |
| coverage wb/sv-sv/w16_max_retry4  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 98.06, 3 waived, 0 open | PASS |
| coverage wb/sv-sv/w32_max_retry0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 80.75, 22 waived, 0 open | PASS |
| coverage wb/sv-sv/w32_max_retry4  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 98.06, 3 waived, 0 open | PASS |
| coverage wb/sv-sv/w64_max_retry0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 80.88, 22 waived, 0 open | PASS |
| coverage wb/sv-sv/w64_max_retry4  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 98.06, 3 waived, 0 open | PASS |
| coverage wb/sv-sv/w8_max_retry0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 80.48, 22 waived, 0 open | PASS |
| coverage wb/sv-sv/w8_max_retry4  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 98.06, 3 waived, 0 open | PASS |
| coverage wb/sv-vhdl/w16_max_retry0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 80.61, 22 waived, 0 open | PASS |
| coverage wb/sv-vhdl/w16_max_retry4  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 98.06, 3 waived, 0 open | PASS |
| coverage wb/sv-vhdl/w32_max_retry0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 80.75, 22 waived, 0 open | PASS |
| coverage wb/sv-vhdl/w32_max_retry4  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 98.06, 3 waived, 0 open | PASS |
| coverage wb/sv-vhdl/w64_max_retry0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 80.88, 22 waived, 0 open | PASS |
| coverage wb/sv-vhdl/w64_max_retry4  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 98.06, 3 waived, 0 open | PASS |
| coverage wb/sv-vhdl/w8_max_retry0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 80.48, 22 waived, 0 open | PASS |
| coverage wb/sv-vhdl/w8_max_retry4  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 98.06, 3 waived, 0 open | PASS |
| coverage wb/vhdl-sv/w16_max_retry0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 77.23, 23 waived, 0 open | PASS |
| coverage wb/vhdl-sv/w16_max_retry4  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 94.60, 10 waived, 0 open | PASS |
| coverage wb/vhdl-sv/w32_max_retry0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 77.23, 23 waived, 0 open | PASS |
| coverage wb/vhdl-sv/w32_max_retry4  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 94.60, 10 waived, 0 open | PASS |
| coverage wb/vhdl-sv/w64_max_retry0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 77.23, 23 waived, 0 open | PASS |
| coverage wb/vhdl-sv/w64_max_retry4  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 94.60, 10 waived, 0 open | PASS |
| coverage wb/vhdl-sv/w8_max_retry0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 77.23, 23 waived, 0 open | PASS |
| coverage wb/vhdl-sv/w8_max_retry4  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 94.60, 10 waived, 0 open | PASS |
| coverage wb/vhdl-vhdl/w16_max_retry0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 77.23, 23 waived, 0 open | PASS |
| coverage wb/vhdl-vhdl/w16_max_retry4  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 94.60, 10 waived, 0 open | PASS |
| coverage wb/vhdl-vhdl/w32_max_retry0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 77.23, 23 waived, 0 open | PASS |
| coverage wb/vhdl-vhdl/w32_max_retry4  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 94.60, 10 waived, 0 open | PASS |
| coverage wb/vhdl-vhdl/w64_max_retry0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 77.23, 23 waived, 0 open | PASS |
| coverage wb/vhdl-vhdl/w64_max_retry4  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 94.60, 10 waived, 0 open | PASS |
| coverage wb/vhdl-vhdl/w8_max_retry0  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 77.23, 23 waived, 0 open | PASS |
| coverage wb/vhdl-vhdl/w8_max_retry4  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00); urg 94.60, 10 waived, 0 open | PASS |
| coverage apb/sv merged (6 runs)  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, fsm 100.00, branch 100.00) | PASS |
| coverage apb/vhdl merged (6 runs)  score 90.27 (target 90; line 98.04, cond 58.33, toggle 100.00, fsm 100.00, branch 95.00) | PASS |
| coverage ahb/sv merged (12 runs)  score 98.84 (target 90; line 100.00, cond 96.69, toggle 97.49, fsm 100.00, branch 100.00) | PASS |
| coverage ahb/vhdl merged (12 runs)  score 92.58 (target 90; line 96.25, cond 78.12, toggle 93.38, fsm 100.00, branch 95.12) | PASS |
| coverage axi4l/sv merged (4 runs)  score 97.42 (target 90; line 100.00, cond 87.10, toggle 100.00, fsm 100.00, branch 100.00) | PASS |
| coverage axi4l/vhdl merged (4 runs)  score 95.87 (target 90; line 98.68, cond 83.87, toggle 100.00, fsm 100.00, branch 96.77) | PASS |
| coverage wb/sv merged (16 runs)  score 97.86 (target 90; line 100.00, cond 90.32, toggle 98.95, fsm 100.00, branch 100.00) | PASS |
| coverage wb/vhdl merged (16 runs)  score 96.18 (target 90; line 98.08, cond 86.84, toggle 100.00, fsm 100.00, branch 96.00) | PASS |
| formal claude_apb_mst_if_w32_sv  asserts 21/21 proven, covers 14/15 covered, 1 waived, 0 failing | PASS |
| formal claude_apb_mst_if_w32_vhdl  asserts 21/21 proven, covers 14/15 covered, 1 waived, 0 failing | PASS |
| formal claude_apb_mst_if_w8_sv  asserts 21/21 proven, covers 14/15 covered, 1 waived, 0 failing | PASS |
| formal claude_apb_mst_if_w8_vhdl  asserts 21/21 proven, covers 14/15 covered, 1 waived, 0 failing | PASS |
| formal claude_ahb_mst_if_w32_sv  asserts 21/21 proven, covers 17/19 covered, 2 waived, 0 failing | PASS |
| formal claude_ahb_mst_if_w32_vhdl  asserts 21/21 proven, covers 17/19 covered, 2 waived, 0 failing | PASS |
| formal claude_ahb_mst_if_w32_hwstrb0_hnonsec1_sv  asserts 21/21 proven, covers 17/20 covered, 3 waived, 0 failing | PASS |
| formal claude_ahb_mst_if_w32_hwstrb0_hnonsec1_vhdl  asserts 21/21 proven, covers 17/20 covered, 3 waived, 0 failing | PASS |
| formal claude_ahb_mst_if_w8_sv  asserts 21/21 proven, covers 16/19 covered, 3 waived, 0 failing | PASS |
| formal claude_ahb_mst_if_w8_vhdl  asserts 21/21 proven, covers 16/19 covered, 3 waived, 0 failing | PASS |
| formal claude_axi4l_mst_if_w32_sv  asserts 25/25 proven, covers 17/20 covered, 3 waived, 0 failing | PASS |
| formal claude_axi4l_mst_if_w32_vhdl  asserts 25/25 proven, covers 17/20 covered, 3 waived, 0 failing | PASS |
| formal claude_axi4l_mst_if_w64_sv  asserts 25/25 proven, covers 17/20 covered, 3 waived, 0 failing | PASS |
| formal claude_axi4l_mst_if_w64_vhdl  asserts 25/25 proven, covers 17/20 covered, 3 waived, 0 failing | PASS |
| formal claude_wb_mst_if_w32_sv  asserts 18/18 proven, covers 16/17 covered, 1 waived, 0 failing | PASS |
| formal claude_wb_mst_if_w32_vhdl  asserts 18/18 proven, covers 16/17 covered, 1 waived, 0 failing | PASS |
| formal claude_wb_mst_if_w32_retry0_sv  asserts 18/18 proven, covers 15/16 covered, 1 waived, 0 failing | PASS |
| formal claude_wb_mst_if_w32_retry0_vhdl  asserts 18/18 proven, covers 15/16 covered, 1 waived, 0 failing | PASS |
| formal claude_wb_mst_if_w8_sv  asserts 18/18 proven, covers 16/17 covered, 1 waived, 0 failing | PASS |
| formal claude_wb_mst_if_w8_vhdl  asserts 18/18 proven, covers 16/17 covered, 1 waived, 0 failing | PASS |

### mem_if

Run: `verify_mem_if.py --sim all --formal --lint --uvm  (2026-12-12 10:07)`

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
| uvm xsim  (xvlog not in PATH) | SKIPPED |
| uvm-mutant xsim  (xvlog not in PATH) | SKIPPED |
| uvm vcs/mem_if/apb/w32/sv/memif_rw_test | PASS |
| uvm vcs/mem_if/apb/w32/sv/memif_random_test | PASS |
| uvm vcs/mem_if/apb/w32/sv/memif_error_test | PASS |
| uvm vcs/mem_if/apb/w32/sv/memif_stall_test | PASS |
| uvm vcs/mem_if/apb/w32/sv/memif_b2b_test | PASS |
| uvm vcs/mem_if/apb/w32/vhdl/memif_rw_test | PASS |
| uvm vcs/mem_if/apb/w32/vhdl/memif_random_test | PASS |
| uvm vcs/mem_if/apb/w32/vhdl/memif_error_test | PASS |
| uvm vcs/mem_if/apb/w32/vhdl/memif_stall_test | PASS |
| uvm vcs/mem_if/apb/w32/vhdl/memif_b2b_test | PASS |
| uvm vcs/mem_if/apb/w16/sv/memif_rw_test | PASS |
| uvm vcs/mem_if/apb/w16/sv/memif_random_test | PASS |
| uvm vcs/mem_if/apb/w16/sv/memif_error_test | PASS |
| uvm vcs/mem_if/apb/w16/sv/memif_stall_test | PASS |
| uvm vcs/mem_if/apb/w16/sv/memif_b2b_test | PASS |
| uvm vcs/mem_if/apb/w16/vhdl/memif_rw_test | PASS |
| uvm vcs/mem_if/apb/w16/vhdl/memif_random_test | PASS |
| uvm vcs/mem_if/apb/w16/vhdl/memif_error_test | PASS |
| uvm vcs/mem_if/apb/w16/vhdl/memif_stall_test | PASS |
| uvm vcs/mem_if/apb/w16/vhdl/memif_b2b_test | PASS |
| uvm vcs/mem_if/apb/w8/sv/memif_rw_test | PASS |
| uvm vcs/mem_if/apb/w8/sv/memif_random_test | PASS |
| uvm vcs/mem_if/apb/w8/sv/memif_error_test | PASS |
| uvm vcs/mem_if/apb/w8/sv/memif_stall_test | PASS |
| uvm vcs/mem_if/apb/w8/sv/memif_b2b_test | PASS |
| uvm vcs/mem_if/apb/w8/vhdl/memif_rw_test | PASS |
| uvm vcs/mem_if/apb/w8/vhdl/memif_random_test | PASS |
| uvm vcs/mem_if/apb/w8/vhdl/memif_error_test | PASS |
| uvm vcs/mem_if/apb/w8/vhdl/memif_stall_test | PASS |
| uvm vcs/mem_if/apb/w8/vhdl/memif_b2b_test | PASS |
| uvm vcs/mem_if/ahb/w32/sv/memif_rw_test | PASS |
| uvm vcs/mem_if/ahb/w32/sv/memif_random_test | PASS |
| uvm vcs/mem_if/ahb/w32/sv/memif_error_test | PASS |
| uvm vcs/mem_if/ahb/w32/sv/memif_stall_test | PASS |
| uvm vcs/mem_if/ahb/w32/sv/memif_b2b_test | PASS |
| uvm vcs/mem_if/ahb/w32/vhdl/memif_rw_test | PASS |
| uvm vcs/mem_if/ahb/w32/vhdl/memif_random_test | PASS |
| uvm vcs/mem_if/ahb/w32/vhdl/memif_error_test | PASS |
| uvm vcs/mem_if/ahb/w32/vhdl/memif_stall_test | PASS |
| uvm vcs/mem_if/ahb/w32/vhdl/memif_b2b_test | PASS |
| uvm vcs/mem_if/ahb/w16/sv/memif_rw_test | PASS |
| uvm vcs/mem_if/ahb/w16/sv/memif_random_test | PASS |
| uvm vcs/mem_if/ahb/w16/sv/memif_error_test | PASS |
| uvm vcs/mem_if/ahb/w16/sv/memif_stall_test | PASS |
| uvm vcs/mem_if/ahb/w16/sv/memif_b2b_test | PASS |
| uvm vcs/mem_if/ahb/w16/vhdl/memif_rw_test | PASS |
| uvm vcs/mem_if/ahb/w16/vhdl/memif_random_test | PASS |
| uvm vcs/mem_if/ahb/w16/vhdl/memif_error_test | PASS |
| uvm vcs/mem_if/ahb/w16/vhdl/memif_stall_test | PASS |
| uvm vcs/mem_if/ahb/w16/vhdl/memif_b2b_test | PASS |
| uvm vcs/mem_if/ahb/w8/sv/memif_rw_test | PASS |
| uvm vcs/mem_if/ahb/w8/sv/memif_random_test | PASS |
| uvm vcs/mem_if/ahb/w8/sv/memif_error_test | PASS |
| uvm vcs/mem_if/ahb/w8/sv/memif_stall_test | PASS |
| uvm vcs/mem_if/ahb/w8/sv/memif_b2b_test | PASS |
| uvm vcs/mem_if/ahb/w8/vhdl/memif_rw_test | PASS |
| uvm vcs/mem_if/ahb/w8/vhdl/memif_random_test | PASS |
| uvm vcs/mem_if/ahb/w8/vhdl/memif_error_test | PASS |
| uvm vcs/mem_if/ahb/w8/vhdl/memif_stall_test | PASS |
| uvm vcs/mem_if/ahb/w8/vhdl/memif_b2b_test | PASS |
| uvm vcs/mem_if/ahb/w64/sv/memif_rw_test | PASS |
| uvm vcs/mem_if/ahb/w64/sv/memif_random_test | PASS |
| uvm vcs/mem_if/ahb/w64/sv/memif_error_test | PASS |
| uvm vcs/mem_if/ahb/w64/sv/memif_stall_test | PASS |
| uvm vcs/mem_if/ahb/w64/sv/memif_b2b_test | PASS |
| uvm vcs/mem_if/ahb/w64/vhdl/memif_rw_test | PASS |
| uvm vcs/mem_if/ahb/w64/vhdl/memif_random_test | PASS |
| uvm vcs/mem_if/ahb/w64/vhdl/memif_error_test | PASS |
| uvm vcs/mem_if/ahb/w64/vhdl/memif_stall_test | PASS |
| uvm vcs/mem_if/ahb/w64/vhdl/memif_b2b_test | PASS |
| uvm vcs/mem_if/axi4l/w32/sv/memif_rw_test | PASS |
| uvm vcs/mem_if/axi4l/w32/sv/memif_random_test | PASS |
| uvm vcs/mem_if/axi4l/w32/sv/memif_error_test | PASS |
| uvm vcs/mem_if/axi4l/w32/sv/memif_stall_test | PASS |
| uvm vcs/mem_if/axi4l/w32/sv/memif_b2b_test | PASS |
| uvm vcs/mem_if/axi4l/w32/vhdl/memif_rw_test | PASS |
| uvm vcs/mem_if/axi4l/w32/vhdl/memif_random_test | PASS |
| uvm vcs/mem_if/axi4l/w32/vhdl/memif_error_test | PASS |
| uvm vcs/mem_if/axi4l/w32/vhdl/memif_stall_test | PASS |
| uvm vcs/mem_if/axi4l/w32/vhdl/memif_b2b_test | PASS |
| uvm vcs/mem_if/axi4l/w64/sv/memif_rw_test | PASS |
| uvm vcs/mem_if/axi4l/w64/sv/memif_random_test | PASS |
| uvm vcs/mem_if/axi4l/w64/sv/memif_error_test | PASS |
| uvm vcs/mem_if/axi4l/w64/sv/memif_stall_test | PASS |
| uvm vcs/mem_if/axi4l/w64/sv/memif_b2b_test | PASS |
| uvm vcs/mem_if/axi4l/w64/vhdl/memif_rw_test | PASS |
| uvm vcs/mem_if/axi4l/w64/vhdl/memif_random_test | PASS |
| uvm vcs/mem_if/axi4l/w64/vhdl/memif_error_test | PASS |
| uvm vcs/mem_if/axi4l/w64/vhdl/memif_stall_test | PASS |
| uvm vcs/mem_if/axi4l/w64/vhdl/memif_b2b_test | PASS |
| uvm vcs/mem_if/wb/w32/sv/memif_rw_test | PASS |
| uvm vcs/mem_if/wb/w32/sv/memif_random_test | PASS |
| uvm vcs/mem_if/wb/w32/sv/memif_error_test | PASS |
| uvm vcs/mem_if/wb/w32/sv/memif_stall_test | PASS |
| uvm vcs/mem_if/wb/w32/sv/memif_b2b_test | PASS |
| uvm vcs/mem_if/wb/w32/vhdl/memif_rw_test | PASS |
| uvm vcs/mem_if/wb/w32/vhdl/memif_random_test | PASS |
| uvm vcs/mem_if/wb/w32/vhdl/memif_error_test | PASS |
| uvm vcs/mem_if/wb/w32/vhdl/memif_stall_test | PASS |
| uvm vcs/mem_if/wb/w32/vhdl/memif_b2b_test | PASS |
| uvm vcs/mem_if/wb/w16/sv/memif_rw_test | PASS |
| uvm vcs/mem_if/wb/w16/sv/memif_random_test | PASS |
| uvm vcs/mem_if/wb/w16/sv/memif_error_test | PASS |
| uvm vcs/mem_if/wb/w16/sv/memif_stall_test | PASS |
| uvm vcs/mem_if/wb/w16/sv/memif_b2b_test | PASS |
| uvm vcs/mem_if/wb/w16/vhdl/memif_rw_test | PASS |
| uvm vcs/mem_if/wb/w16/vhdl/memif_random_test | PASS |
| uvm vcs/mem_if/wb/w16/vhdl/memif_error_test | PASS |
| uvm vcs/mem_if/wb/w16/vhdl/memif_stall_test | PASS |
| uvm vcs/mem_if/wb/w16/vhdl/memif_b2b_test | PASS |
| uvm vcs/mem_if/wb/w8/sv/memif_rw_test | PASS |
| uvm vcs/mem_if/wb/w8/sv/memif_random_test | PASS |
| uvm vcs/mem_if/wb/w8/sv/memif_error_test | PASS |
| uvm vcs/mem_if/wb/w8/sv/memif_stall_test | PASS |
| uvm vcs/mem_if/wb/w8/sv/memif_b2b_test | PASS |
| uvm vcs/mem_if/wb/w8/vhdl/memif_rw_test | PASS |
| uvm vcs/mem_if/wb/w8/vhdl/memif_random_test | PASS |
| uvm vcs/mem_if/wb/w8/vhdl/memif_error_test | PASS |
| uvm vcs/mem_if/wb/w8/vhdl/memif_stall_test | PASS |
| uvm vcs/mem_if/wb/w8/vhdl/memif_b2b_test | PASS |
| uvm-mutant vcs/mem_if/memif_apb_pslverr_dropped  (killed by memif_random_test, memif_error_test, memif_stall_test, memif_b2b_test) | PASS |
| uvm-mutant vcs/mem_if/memif_ahb_hwstrb_ignored  (killed by memif_random_test, memif_error_test, memif_stall_test, memif_b2b_test) | PASS |
| uvm-mutant vcs/mem_if/memif_ahb_addr_bit6  (killed by memif_rw_test, memif_random_test, memif_error_test, memif_stall_test, memif_b2b_test) | PASS |
| uvm-mutant vcs/mem_if/memif_axi4l_wstrb_ignored  (killed by memif_rw_test, memif_random_test, memif_error_test, memif_stall_test, memif_b2b_test) | PASS |
| uvm-mutant vcs/mem_if/memif_wb_err_dropped  (killed by memif_random_test, memif_error_test, memif_stall_test, memif_b2b_test) | PASS |
| formal claude_apb_mem_if_sv  asserts 13/13 proven, covers 14/14 covered, 0 waived, 0 failing | PASS |
| formal claude_apb_mem_if_vhdl  asserts 13/13 proven, covers 14/14 covered, 0 waived, 0 failing | PASS |
| formal claude_ahb_mem_if_sv  asserts 14/14 proven, covers 19/19 covered, 0 waived, 0 failing | PASS |
| formal claude_ahb_mem_if_vhdl  asserts 14/14 proven, covers 19/19 covered, 0 waived, 0 failing | PASS |
| formal claude_axi4l_mem_if_sv  asserts 29/29 proven, covers 18/18 covered, 0 waived, 0 failing | PASS |
| formal claude_axi4l_mem_if_vhdl  asserts 29/29 proven, covers 18/18 covered, 0 waived, 0 failing | PASS |
| formal claude_wb_mem_if_sv  asserts 14/14 proven, covers 14/14 covered, 0 waived, 0 failing | PASS |
| formal claude_wb_mem_if_vhdl  asserts 14/14 proven, covers 14/14 covered, 0 waived, 0 failing | PASS |

### ecc

Run: `verify_ecc.py --sim all --coverage --lint --formal --mutants --dc --sta --gls --uvm --jobs 3  (2026-12-20 06:48)`

| Entry | Result |
|---|---|
| lint verilator claude_ecc_enc/default | PASS |
| lint ghdl claude_ecc_enc/default | PASS |
| synth yosys claude_ecc_enc/default (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/default (vhdl) | PASS |
| lint spyglass claude_ecc_enc_default  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k1 | PASS |
| lint ghdl claude_ecc_enc/k1 | PASS |
| synth yosys claude_ecc_enc/k1 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k1 (vhdl) | PASS |
| lint spyglass claude_ecc_enc_k1  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k2 | PASS |
| lint ghdl claude_ecc_enc/k2 | PASS |
| synth yosys claude_ecc_enc/k2 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k2 (vhdl) | PASS |
| lint spyglass claude_ecc_enc_k2  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k4 | PASS |
| lint ghdl claude_ecc_enc/k4 | PASS |
| synth yosys claude_ecc_enc/k4 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k4 (vhdl) | PASS |
| lint spyglass claude_ecc_enc_k4  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k8 | PASS |
| lint ghdl claude_ecc_enc/k8 | PASS |
| synth yosys claude_ecc_enc/k8 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k8 (vhdl) | PASS |
| lint spyglass claude_ecc_enc_k8  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k11 | PASS |
| lint ghdl claude_ecc_enc/k11 | PASS |
| synth yosys claude_ecc_enc/k11 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k11 (vhdl) | PASS |
| lint spyglass claude_ecc_enc_k11  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k26 | PASS |
| lint ghdl claude_ecc_enc/k26 | PASS |
| synth yosys claude_ecc_enc/k26 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k26 (vhdl) | PASS |
| lint spyglass claude_ecc_enc_k26  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k57 | PASS |
| lint ghdl claude_ecc_enc/k57 | PASS |
| synth yosys claude_ecc_enc/k57 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k57 (vhdl) | PASS |
| lint spyglass claude_ecc_enc_k57  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k64 | PASS |
| lint ghdl claude_ecc_enc/k64 | PASS |
| synth yosys claude_ecc_enc/k64 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k64 (vhdl) | PASS |
| lint spyglass claude_ecc_enc_k64  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k120 | PASS |
| lint ghdl claude_ecc_enc/k120 | PASS |
| synth yosys claude_ecc_enc/k120 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k120 (vhdl) | PASS |
| lint spyglass claude_ecc_enc_k120  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k128 | PASS |
| lint ghdl claude_ecc_enc/k128 | PASS |
| synth yosys claude_ecc_enc/k128 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k128 (vhdl) | PASS |
| lint spyglass claude_ecc_enc_k128  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k247 | PASS |
| lint ghdl claude_ecc_enc/k247 | PASS |
| synth yosys claude_ecc_enc/k247 (sv) | PASS |
| synth yosys+ghdl claude_ecc_enc/k247 (vhdl) | PASS |
| lint spyglass claude_ecc_enc_k247  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k1024 | PASS |
| lint ghdl claude_ecc_enc/k1024 | PASS |
| synth yosys claude_ecc_enc/k1024  (heavy set) | SKIPPED |
| lint spyglass claude_ecc_enc_k1024  (0 finding(s)) | PASS |
| lint verilator claude_ecc_enc/k4096 | PASS |
| lint ghdl claude_ecc_enc/k4096 | PASS |
| synth yosys claude_ecc_enc/k4096  (heavy set) | SKIPPED |
| lint spyglass claude_ecc_enc_k4096  (0 finding(s)) | PASS |
| param-check claude_ecc_enc K=0 | PASS |
| param-check claude_ecc_enc K=4097 | PASS |
| lint verilator claude_ecc_dec/default | PASS |
| lint ghdl claude_ecc_dec/default | PASS |
| synth yosys claude_ecc_dec/default (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/default (vhdl) | PASS |
| lint spyglass claude_ecc_dec_default  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k1 | PASS |
| lint ghdl claude_ecc_dec/k1 | PASS |
| synth yosys claude_ecc_dec/k1 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k1 (vhdl) | PASS |
| lint spyglass claude_ecc_dec_k1  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k2 | PASS |
| lint ghdl claude_ecc_dec/k2 | PASS |
| synth yosys claude_ecc_dec/k2 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k2 (vhdl) | PASS |
| lint spyglass claude_ecc_dec_k2  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k4 | PASS |
| lint ghdl claude_ecc_dec/k4 | PASS |
| synth yosys claude_ecc_dec/k4 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k4 (vhdl) | PASS |
| lint spyglass claude_ecc_dec_k4  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k8 | PASS |
| lint ghdl claude_ecc_dec/k8 | PASS |
| synth yosys claude_ecc_dec/k8 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k8 (vhdl) | PASS |
| lint spyglass claude_ecc_dec_k8  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k11 | PASS |
| lint ghdl claude_ecc_dec/k11 | PASS |
| synth yosys claude_ecc_dec/k11 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k11 (vhdl) | PASS |
| lint spyglass claude_ecc_dec_k11  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k26 | PASS |
| lint ghdl claude_ecc_dec/k26 | PASS |
| synth yosys claude_ecc_dec/k26 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k26 (vhdl) | PASS |
| lint spyglass claude_ecc_dec_k26  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k57 | PASS |
| lint ghdl claude_ecc_dec/k57 | PASS |
| synth yosys claude_ecc_dec/k57 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k57 (vhdl) | PASS |
| lint spyglass claude_ecc_dec_k57  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k64 | PASS |
| lint ghdl claude_ecc_dec/k64 | PASS |
| synth yosys claude_ecc_dec/k64 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k64 (vhdl) | PASS |
| lint spyglass claude_ecc_dec_k64  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k120 | PASS |
| lint ghdl claude_ecc_dec/k120 | PASS |
| synth yosys claude_ecc_dec/k120 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k120 (vhdl) | PASS |
| lint spyglass claude_ecc_dec_k120  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k128 | PASS |
| lint ghdl claude_ecc_dec/k128 | PASS |
| synth yosys claude_ecc_dec/k128 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k128 (vhdl) | PASS |
| lint spyglass claude_ecc_dec_k128  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k247 | PASS |
| lint ghdl claude_ecc_dec/k247 | PASS |
| synth yosys claude_ecc_dec/k247 (sv) | PASS |
| synth yosys+ghdl claude_ecc_dec/k247 (vhdl) | PASS |
| lint spyglass claude_ecc_dec_k247  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k1024 | PASS |
| lint ghdl claude_ecc_dec/k1024 | PASS |
| synth yosys claude_ecc_dec/k1024  (heavy set) | SKIPPED |
| lint spyglass claude_ecc_dec_k1024  (0 finding(s)) | PASS |
| lint verilator claude_ecc_dec/k4096 | PASS |
| lint ghdl claude_ecc_dec/k4096 | PASS |
| synth yosys claude_ecc_dec/k4096  (heavy set) | SKIPPED |
| lint spyglass claude_ecc_dec_k4096  (0 finding(s)) | PASS |
| param-check claude_ecc_dec K=0 | PASS |
| param-check claude_ecc_dec K=4097 | PASS |
| lint verilator claude_ecc_pipe/default | PASS |
| lint ghdl claude_ecc_pipe/default | PASS |
| synth yosys claude_ecc_pipe/default (sv) | PASS |
| synth yosys+ghdl claude_ecc_pipe/default (vhdl) | PASS |
| lint spyglass claude_ecc_pipe_default  (0 finding(s)) | PASS |
| lint verilator claude_ecc_pipe/k1 | PASS |
| lint ghdl claude_ecc_pipe/k1 | PASS |
| synth yosys claude_ecc_pipe/k1 (sv) | PASS |
| synth yosys+ghdl claude_ecc_pipe/k1 (vhdl) | PASS |
| lint spyglass claude_ecc_pipe_k1  (0 finding(s)) | PASS |
| lint verilator claude_ecc_pipe/k8 | PASS |
| lint ghdl claude_ecc_pipe/k8 | PASS |
| synth yosys claude_ecc_pipe/k8 (sv) | PASS |
| synth yosys+ghdl claude_ecc_pipe/k8 (vhdl) | PASS |
| lint spyglass claude_ecc_pipe_k8  (0 finding(s)) | PASS |
| lint verilator claude_ecc_pipe/k64 | PASS |
| lint ghdl claude_ecc_pipe/k64 | PASS |
| synth yosys claude_ecc_pipe/k64 (sv) | PASS |
| synth yosys+ghdl claude_ecc_pipe/k64 (vhdl) | PASS |
| lint spyglass claude_ecc_pipe_k64  (0 finding(s)) | PASS |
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
| mutant ecc_pipe/cover_mask_bit  (formal killed (a_clean, a_code, a_double); sim vcs killed (FAIL [tb] codeword 3e9a45e71d exp 7f9a45e71d (data 9a45e71d) at 100000)) | PASS |
| mutant ecc_pipe/parity_omitted  (formal killed (a_clean, a_code, a_double); sim vcs killed (FAIL [tb] codeword 3f9a45e71d exp 7f9a45e71d (data 9a45e71d) at 100000)) | PASS |
| mutant ecc_pipe/correct_on_double  (formal killed (a_double, a_sram); sim vcs killed (FAIL [tb] decode at 490000)) | PASS |

### fifo_sync

Run: `verify_fifo.py --sim all --coverage --lint --formal --mutants --dc --sta --gls --uvm --jobs 3  (2026-12-20 12:52)`

| Entry | Result |
|---|---|
| lint verilator claude_fifo_sync/default | PASS |
| lint ghdl claude_fifo_sync/default | PASS |
| synth yosys claude_fifo_sync/default (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/default (vhdl) | PASS |
| lint spyglass claude_fifo_sync_default  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/d1 | PASS |
| lint ghdl claude_fifo_sync/d1 | PASS |
| synth yosys claude_fifo_sync/d1 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/d1 (vhdl) | PASS |
| lint spyglass claude_fifo_sync_d1  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/d2 | PASS |
| lint ghdl claude_fifo_sync/d2 | PASS |
| synth yosys claude_fifo_sync/d2 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/d2 (vhdl) | PASS |
| lint spyglass claude_fifo_sync_d2  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/d3 | PASS |
| lint ghdl claude_fifo_sync/d3 | PASS |
| synth yosys claude_fifo_sync/d3 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/d3 (vhdl) | PASS |
| lint spyglass claude_fifo_sync_d3  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/d17 | PASS |
| lint ghdl claude_fifo_sync/d17 | PASS |
| synth yosys claude_fifo_sync/d17 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/d17 (vhdl) | PASS |
| lint spyglass claude_fifo_sync_d17  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/d1000_ram | PASS |
| lint ghdl claude_fifo_sync/d1000_ram | PASS |
| synth yosys claude_fifo_sync/d1000_ram (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/d1000_ram (vhdl) | PASS |
| lint spyglass claude_fifo_sync_d1000_ram  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/w1 | PASS |
| lint ghdl claude_fifo_sync/w1 | PASS |
| synth yosys claude_fifo_sync/w1 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/w1 (vhdl) | PASS |
| lint spyglass claude_fifo_sync_w1  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/w8 | PASS |
| lint ghdl claude_fifo_sync/w8 | PASS |
| synth yosys claude_fifo_sync/w8 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/w8 (vhdl) | PASS |
| lint spyglass claude_fifo_sync_w8  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/w32 | PASS |
| lint ghdl claude_fifo_sync/w32 | PASS |
| synth yosys claude_fifo_sync/w32 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/w32 (vhdl) | PASS |
| lint spyglass claude_fifo_sync_w32  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/w129_d17 | PASS |
| lint ghdl claude_fifo_sync/w129_d17 | PASS |
| synth yosys claude_fifo_sync/w129_d17 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/w129_d17 (vhdl) | PASS |
| lint spyglass claude_fifo_sync_w129_d17  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/w1024_d4 | PASS |
| lint ghdl claude_fifo_sync/w1024_d4 | PASS |
| synth yosys claude_fifo_sync/w1024_d4 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/w1024_d4 (vhdl) | PASS |
| lint spyglass claude_fifo_sync_w1024_d4  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/fwft | PASS |
| lint ghdl claude_fifo_sync/fwft | PASS |
| synth yosys claude_fifo_sync/fwft (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/fwft (vhdl) | PASS |
| lint spyglass claude_fifo_sync_fwft  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/fwft_d1 | PASS |
| lint ghdl claude_fifo_sync/fwft_d1 | PASS |
| synth yosys claude_fifo_sync/fwft_d1 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/fwft_d1 (vhdl) | PASS |
| lint spyglass claude_fifo_sync_fwft_d1  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/ram | PASS |
| lint ghdl claude_fifo_sync/ram | PASS |
| synth yosys claude_fifo_sync/ram (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/ram (vhdl) | PASS |
| lint spyglass claude_fifo_sync_ram  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/fwft_ram | PASS |
| lint ghdl claude_fifo_sync/fwft_ram | PASS |
| synth yosys claude_fifo_sync/fwft_ram (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/fwft_ram (vhdl) | PASS |
| lint spyglass claude_fifo_sync_fwft_ram  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/fwft_ram_d3 | PASS |
| lint ghdl claude_fifo_sync/fwft_ram_d3 | PASS |
| synth yosys claude_fifo_sync/fwft_ram_d3 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/fwft_ram_d3 (vhdl) | PASS |
| lint spyglass claude_fifo_sync_fwft_ram_d3  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/sram | PASS |
| lint ghdl claude_fifo_sync/sram | PASS |
| synth yosys claude_fifo_sync/sram (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/sram (vhdl) | PASS |
| lint spyglass claude_fifo_sync_sram  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/fwft_sram | PASS |
| lint ghdl claude_fifo_sync/fwft_sram | PASS |
| synth yosys claude_fifo_sync/fwft_sram (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/fwft_sram (vhdl) | PASS |
| lint spyglass claude_fifo_sync_fwft_sram  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/ecc | PASS |
| lint ghdl claude_fifo_sync/ecc | PASS |
| synth yosys claude_fifo_sync/ecc (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/ecc (vhdl) | PASS |
| lint spyglass claude_fifo_sync_ecc  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/ecc_fwft | PASS |
| lint ghdl claude_fifo_sync/ecc_fwft | PASS |
| synth yosys claude_fifo_sync/ecc_fwft (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/ecc_fwft (vhdl) | PASS |
| lint spyglass claude_fifo_sync_ecc_fwft  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/ecc_ram | PASS |
| lint ghdl claude_fifo_sync/ecc_ram | PASS |
| synth yosys claude_fifo_sync/ecc_ram (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/ecc_ram (vhdl) | PASS |
| lint spyglass claude_fifo_sync_ecc_ram  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/ecc_fwft_ram | PASS |
| lint ghdl claude_fifo_sync/ecc_fwft_ram | PASS |
| synth yosys claude_fifo_sync/ecc_fwft_ram (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/ecc_fwft_ram (vhdl) | PASS |
| lint spyglass claude_fifo_sync_ecc_fwft_ram  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/ecc_sram | PASS |
| lint ghdl claude_fifo_sync/ecc_sram | PASS |
| synth yosys claude_fifo_sync/ecc_sram (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/ecc_sram (vhdl) | PASS |
| lint spyglass claude_fifo_sync_ecc_sram  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/ecc_fwft_sram | PASS |
| lint ghdl claude_fifo_sync/ecc_fwft_sram | PASS |
| synth yosys claude_fifo_sync/ecc_fwft_sram (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/ecc_fwft_sram (vhdl) | PASS |
| lint spyglass claude_fifo_sync_ecc_fwft_sram  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/ecc_w1 | PASS |
| lint ghdl claude_fifo_sync/ecc_w1 | PASS |
| synth yosys claude_fifo_sync/ecc_w1 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/ecc_w1 (vhdl) | PASS |
| lint spyglass claude_fifo_sync_ecc_w1  (0 finding(s)) | PASS |
| lint verilator claude_fifo_sync/ecc_fwft_ram_d4 | PASS |
| lint ghdl claude_fifo_sync/ecc_fwft_ram_d4 | PASS |
| synth yosys claude_fifo_sync/ecc_fwft_ram_d4 (sv) | PASS |
| synth yosys+ghdl claude_fifo_sync/ecc_fwft_ram_d4 (vhdl) | PASS |
| lint spyglass claude_fifo_sync_ecc_fwft_ram_d4  (0 finding(s)) | PASS |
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
| sim vcs/fifo_sync/sv-sv/ecc_fwft_ram_d4 | PASS |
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
| sim vcs/fifo_sync/sv-vhdl/ecc_fwft_ram_d4 | PASS |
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
| sim vcs_vhdl/fifo_sync/vhdl-vhdl/ecc_fwft_ram_d4 | PASS |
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
| sim xcelium/fifo_sync/sv-sv/ecc_fwft_ram_d4 | PASS |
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
| sim xcelium/fifo_sync/sv-vhdl/ecc_fwft_ram_d4 | PASS |
| coverage fifo_sync/sv-sv/d1  score 98.18 (target 90; line 100.00, cond 92.73, toggle 100.00, branch 100.00); urg 93.05, 16 waived, 4 open | PASS |
| coverage fifo_sync/sv-sv/d1000_ram  score 99.56 (target 90; line 100.00, cond 98.25, toggle 100.00, branch 100.00); urg 99.56, 0 waived, 1 open | PASS |
| coverage fifo_sync/sv-sv/d17  score 99.58 (target 90; line 100.00, cond 98.31, toggle 100.00, branch 100.00); urg 99.58, 0 waived, 1 open | PASS |
| coverage fifo_sync/sv-sv/d2  score 99.15 (target 90; line 100.00, cond 96.61, toggle 100.00, branch 100.00); urg 99.15, 0 waived, 2 open | PASS |
| coverage fifo_sync/sv-sv/d3  score 99.58 (target 90; line 100.00, cond 98.31, toggle 100.00, branch 100.00); urg 99.58, 0 waived, 1 open | PASS |
| coverage fifo_sync/sv-sv/default  score 99.58 (target 90; line 100.00, cond 98.31, toggle 100.00, branch 100.00); urg 99.58, 0 waived, 1 open | PASS |
| coverage fifo_sync/sv-sv/ecc  score 99.69 (target 90; line 100.00, cond 98.77, toggle 100.00, branch 100.00); urg 99.69, 0 waived, 1 open | PASS |
| coverage fifo_sync/sv-sv/ecc_fwft  score 99.45 (target 90; line 100.00, cond 99.07, toggle 98.74, branch 100.00); urg 99.45, 0 waived, 9 open | PASS |
| coverage fifo_sync/sv-sv/ecc_fwft_ram  score 99.15 (target 90; line 100.00, cond 98.02, toggle 98.57, branch 100.00); urg 99.15, 0 waived, 10 open | PASS |
| coverage fifo_sync/sv-sv/ecc_fwft_ram_d4  score 99.05 (target 90; line 100.00, cond 98.02, toggle 98.19, branch 100.00); urg 99.05, 0 waived, 10 open | PASS |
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
| coverage fifo_sync/sv-vhdl/d1  score 97.03 (target 90; line 100.00, cond 88.14, toggle 100.00, branch 100.00); urg 58.40, 42 waived, 7 open | PASS |
| coverage fifo_sync/sv-vhdl/d1000_ram  score 95.35 (target 90; line 100.00, cond 88.71, toggle 92.69, branch 100.00); urg 60.47, 29 waived, 9 open | PASS |
| coverage fifo_sync/sv-vhdl/d17  score 97.08 (target 90; line 100.00, cond 88.33, toggle 100.00, branch 100.00); urg 60.44, 29 waived, 7 open | PASS |
| coverage fifo_sync/sv-vhdl/d2  score 97.08 (target 90; line 100.00, cond 88.33, toggle 100.00, branch 100.00); urg 60.27, 29 waived, 7 open | PASS |
| coverage fifo_sync/sv-vhdl/d3  score 97.08 (target 90; line 100.00, cond 88.33, toggle 100.00, branch 100.00); urg 60.30, 29 waived, 7 open | PASS |
| coverage fifo_sync/sv-vhdl/default  score 97.08 (target 90; line 100.00, cond 88.33, toggle 100.00, branch 100.00); urg 60.42, 29 waived, 7 open | PASS |
| coverage fifo_sync/sv-vhdl/ecc  score 97.67 (target 90; line 100.00, cond 90.67, toggle 100.00, branch 100.00); urg 67.75, 17 waived, 7 open | PASS |
| coverage fifo_sync/sv-vhdl/ecc_fwft  score 98.70 (target 90; line 100.00, cond 94.78, toggle 100.00, branch 100.00); urg 91.52, 16 waived, 6 open | PASS |
| coverage fifo_sync/sv-vhdl/ecc_fwft_ram  score 95.38 (target 90; line 100.00, cond 93.75, toggle 87.78, branch 100.00); urg 87.95, 16 waived, 9 open | PASS |
| coverage fifo_sync/sv-vhdl/ecc_fwft_ram_d4  score 95.31 (target 90; line 100.00, cond 93.75, toggle 87.50, branch 100.00); urg 87.88, 16 waived, 9 open | PASS |
| coverage fifo_sync/sv-vhdl/ecc_fwft_sram  score 95.31 (target 90; line 100.00, cond 93.75, toggle 87.50, branch 100.00); urg 86.54, 16 waived, 9 open | PASS |
| coverage fifo_sync/sv-vhdl/ecc_ram  score 94.73 (target 90; line 100.00, cond 90.28, toggle 88.66, branch 100.00); urg 64.34, 17 waived, 9 open | PASS |
| coverage fifo_sync/sv-vhdl/ecc_sram  score 94.24 (target 90; line 100.00, cond 90.28, toggle 86.69, branch 100.00); urg 62.06, 17 waived, 9 open | PASS |
| coverage fifo_sync/sv-vhdl/ecc_w1  score 97.67 (target 90; line 100.00, cond 90.67, toggle 100.00, branch 100.00); urg 67.75, 17 waived, 7 open | PASS |
| coverage fifo_sync/sv-vhdl/fwft  score 97.58 (target 90; line 100.00, cond 90.32, toggle 100.00, branch 100.00); urg 55.89, 41 waived, 6 open | PASS |
| coverage fifo_sync/sv-vhdl/fwft_d1  score 97.54 (target 90; line 100.00, cond 90.16, toggle 100.00, branch 100.00); urg 52.76, 54 waived, 6 open | PASS |
| coverage fifo_sync/sv-vhdl/fwft_ram  score 95.07 (target 90; line 100.00, cond 89.69, toggle 90.59, branch 100.00); urg 83.47, 28 waived, 12 open | PASS |
| coverage fifo_sync/sv-vhdl/fwft_ram_d3  score 94.44 (target 90; line 100.00, cond 88.66, toggle 89.12, branch 100.00); urg 82.77, 28 waived, 13 open | PASS |
| coverage fifo_sync/sv-vhdl/fwft_sram  score 95.12 (target 90; line 100.00, cond 89.69, toggle 90.80, branch 100.00); urg 82.18, 28 waived, 12 open | PASS |
| coverage fifo_sync/sv-vhdl/ram  score 94.82 (target 90; line 100.00, cond 88.71, toggle 90.59, branch 100.00); urg 59.79, 29 waived, 9 open | PASS |
| coverage fifo_sync/sv-vhdl/sram  score 94.82 (target 90; line 100.00, cond 88.71, toggle 90.59, branch 100.00); urg 57.84, 29 waived, 9 open | PASS |
| coverage fifo_sync/sv-vhdl/w1  score 97.08 (target 90; line 100.00, cond 88.33, toggle 100.00, branch 100.00); urg 59.53, 29 waived, 7 open | PASS |
| coverage fifo_sync/sv-vhdl/w1024_d4  score 97.08 (target 90; line 100.00, cond 88.33, toggle 100.00, branch 100.00); urg 61.25, 29 waived, 7 open | PASS |
| coverage fifo_sync/sv-vhdl/w129_d17  score 97.08 (target 90; line 100.00, cond 88.33, toggle 100.00, branch 100.00); urg 61.10, 29 waived, 7 open | PASS |
| coverage fifo_sync/sv-vhdl/w32  score 97.08 (target 90; line 100.00, cond 88.33, toggle 100.00, branch 100.00); urg 60.72, 29 waived, 7 open | PASS |
| coverage fifo_sync/sv-vhdl/w8  score 97.08 (target 90; line 100.00, cond 88.33, toggle 100.00, branch 100.00); urg 60.10, 29 waived, 7 open | PASS |
| coverage fifo_sync/sv/claude_fifo_sync merged (26 runs)  score 98.86 (target 90; line 100.00, cond 98.02, toggle 97.41, branch 100.00) | PASS |
| coverage fifo_sync/vhdl/claude_fifo_sync merged (26 runs)  score 99.16 (target 90; line 100.00, cond 98.43, toggle 98.22, branch 100.00); 8 waived (in every run) | PASS |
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
| formal claude_fifo_sync_w8_depth4_fwft1_mem_style1_ecc_en1_sv  asserts 12/13 proven, covers 4/4 covered, 1 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth4_fwft1_mem_style1_ecc_en1_vhdl  asserts 13/13 proven, covers 4/4 covered, 0 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth3_ecc_en1_sv  asserts 11/12 proven, covers 4/4 covered, 1 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth3_ecc_en1_vhdl  asserts 11/12 proven, covers 4/4 covered, 1 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth4_mem_style2_ecc_en1_sv  asserts 12/12 proven, covers 4/4 covered, 0 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth4_mem_style2_ecc_en1_vhdl  asserts 12/12 proven, covers 4/4 covered, 0 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth3_sv  asserts 12/12 proven, covers 3/3 covered, 0 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth3_vhdl  asserts 12/12 proven, covers 3/3 covered, 0 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth4_fwft1_sv  asserts 13/13 proven, covers 3/3 covered, 0 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth4_fwft1_vhdl  asserts 13/13 proven, covers 3/3 covered, 0 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth5_fwft1_mem_style1_sv  asserts 12/13 proven, covers 3/3 covered, 1 waived, 0 failing | PASS |
| formal claude_fifo_sync_w8_depth5_fwft1_mem_style1_vhdl  asserts 12/13 proven, covers 3/3 covered, 1 waived, 0 failing | PASS |
| mutant fifo_sync/wrap_off_by_one  (formal killed (a_order); sim vcs killed (FAIL [tb] 320000: rd_data ea8a, model 4619)) | PASS |
| mutant fifo_sync/full_from_pointers  (formal killed (a_full, a_not_both, a_order); sim vcs killed (FAIL [tb] 250000: full 0 at size 16)) | PASS |
| mutant fifo_sync/prefetch_not_counted  (formal killed (a_order); sim vcs killed (FAIL [tb] 140000: head 8f3a, model 4619)) | PASS |
| mutant fifo_sync/decoder_bypassed  (formal killed (a_order); sim vcs killed (FAIL [tb] 4730000: rd_data 5679, model 5678)) | PASS |

### if_err

Run: `verify_if_err.py --sim all --coverage --lint --formal --mutants --dc --sta --gls --uvm --jobs 3  (2026-12-21 08:47)`

| Entry | Result |
|---|---|
| lint verilator claude_apb_if_err/default | PASS |
| lint ghdl claude_apb_if_err/default | PASS |
| synth yosys claude_apb_if_err/default (sv) | PASS |
| synth yosys+ghdl claude_apb_if_err/default (vhdl) | PASS |
| lint spyglass claude_apb_if_err_default  (0 finding(s)) | PASS |
| lint verilator claude_apb_if_err/a10 | PASS |
| lint ghdl claude_apb_if_err/a10 | PASS |
| synth yosys claude_apb_if_err/a10 (sv) | PASS |
| synth yosys+ghdl claude_apb_if_err/a10 (vhdl) | PASS |
| lint spyglass claude_apb_if_err_a10  (0 finding(s)) | PASS |
| lint verilator claude_apb_if_err/a1 | PASS |
| lint ghdl claude_apb_if_err/a1 | PASS |
| synth yosys claude_apb_if_err/a1 (sv) | PASS |
| synth yosys+ghdl claude_apb_if_err/a1 (vhdl) | PASS |
| lint spyglass claude_apb_if_err_a1  (0 finding(s)) | PASS |
| lint verilator claude_apb_if_err/d8 | PASS |
| lint ghdl claude_apb_if_err/d8 | PASS |
| synth yosys claude_apb_if_err/d8 (sv) | PASS |
| synth yosys+ghdl claude_apb_if_err/d8 (vhdl) | PASS |
| lint spyglass claude_apb_if_err_d8  (0 finding(s)) | PASS |
| lint verilator claude_apb_if_err/d16 | PASS |
| lint ghdl claude_apb_if_err/d16 | PASS |
| synth yosys claude_apb_if_err/d16 (sv) | PASS |
| synth yosys+ghdl claude_apb_if_err/d16 (vhdl) | PASS |
| lint spyglass claude_apb_if_err_d16  (0 finding(s)) | PASS |
| lint verilator claude_apb_if_err/d64 | PASS |
| lint ghdl claude_apb_if_err/d64 | PASS |
| synth yosys claude_apb_if_err/d64 (sv) | PASS |
| synth yosys+ghdl claude_apb_if_err/d64 (vhdl) | PASS |
| lint spyglass claude_apb_if_err_d64  (0 finding(s)) | PASS |
| lint verilator claude_apb_if_err/d8_a1 | PASS |
| lint ghdl claude_apb_if_err/d8_a1 | PASS |
| synth yosys claude_apb_if_err/d8_a1 (sv) | PASS |
| synth yosys+ghdl claude_apb_if_err/d8_a1 (vhdl) | PASS |
| lint spyglass claude_apb_if_err_d8_a1  (0 finding(s)) | PASS |
| lint verilator claude_apb_if_err/d64_a10 | PASS |
| lint ghdl claude_apb_if_err/d64_a10 | PASS |
| synth yosys claude_apb_if_err/d64_a10 (sv) | PASS |
| synth yosys+ghdl claude_apb_if_err/d64_a10 (vhdl) | PASS |
| lint spyglass claude_apb_if_err_d64_a10  (0 finding(s)) | PASS |
| param-check claude_apb_if_err DATA_W=24 | PASS |
| param-check claude_apb_if_err DATA_W=128 | PASS |
| param-check claude_apb_if_err ADDR_W=11 | PASS |
| lint verilator claude_ahb_if_err/default | PASS |
| lint ghdl claude_ahb_if_err/default | PASS |
| synth yosys claude_ahb_if_err/default (sv) | PASS |
| synth yosys+ghdl claude_ahb_if_err/default (vhdl) | PASS |
| lint spyglass claude_ahb_if_err_default  (0 finding(s)) | PASS |
| lint verilator claude_ahb_if_err/a10 | PASS |
| lint ghdl claude_ahb_if_err/a10 | PASS |
| synth yosys claude_ahb_if_err/a10 (sv) | PASS |
| synth yosys+ghdl claude_ahb_if_err/a10 (vhdl) | PASS |
| lint spyglass claude_ahb_if_err_a10  (0 finding(s)) | PASS |
| lint verilator claude_ahb_if_err/a1 | PASS |
| lint ghdl claude_ahb_if_err/a1 | PASS |
| synth yosys claude_ahb_if_err/a1 (sv) | PASS |
| synth yosys+ghdl claude_ahb_if_err/a1 (vhdl) | PASS |
| lint spyglass claude_ahb_if_err_a1  (0 finding(s)) | PASS |
| lint verilator claude_ahb_if_err/d8 | PASS |
| lint ghdl claude_ahb_if_err/d8 | PASS |
| synth yosys claude_ahb_if_err/d8 (sv) | PASS |
| synth yosys+ghdl claude_ahb_if_err/d8 (vhdl) | PASS |
| lint spyglass claude_ahb_if_err_d8  (0 finding(s)) | PASS |
| lint verilator claude_ahb_if_err/d16 | PASS |
| lint ghdl claude_ahb_if_err/d16 | PASS |
| synth yosys claude_ahb_if_err/d16 (sv) | PASS |
| synth yosys+ghdl claude_ahb_if_err/d16 (vhdl) | PASS |
| lint spyglass claude_ahb_if_err_d16  (0 finding(s)) | PASS |
| lint verilator claude_ahb_if_err/d64 | PASS |
| lint ghdl claude_ahb_if_err/d64 | PASS |
| synth yosys claude_ahb_if_err/d64 (sv) | PASS |
| synth yosys+ghdl claude_ahb_if_err/d64 (vhdl) | PASS |
| lint spyglass claude_ahb_if_err_d64  (0 finding(s)) | PASS |
| lint verilator claude_ahb_if_err/d8_a1 | PASS |
| lint ghdl claude_ahb_if_err/d8_a1 | PASS |
| synth yosys claude_ahb_if_err/d8_a1 (sv) | PASS |
| synth yosys+ghdl claude_ahb_if_err/d8_a1 (vhdl) | PASS |
| lint spyglass claude_ahb_if_err_d8_a1  (0 finding(s)) | PASS |
| lint verilator claude_ahb_if_err/d64_a10 | PASS |
| lint ghdl claude_ahb_if_err/d64_a10 | PASS |
| synth yosys claude_ahb_if_err/d64_a10 (sv) | PASS |
| synth yosys+ghdl claude_ahb_if_err/d64_a10 (vhdl) | PASS |
| lint spyglass claude_ahb_if_err_d64_a10  (0 finding(s)) | PASS |
| param-check claude_ahb_if_err DATA_W=24 | PASS |
| param-check claude_ahb_if_err DATA_W=128 | PASS |
| param-check claude_ahb_if_err ADDR_W=11 | PASS |
| lint verilator claude_axi4l_if_err/default | PASS |
| lint ghdl claude_axi4l_if_err/default | PASS |
| synth yosys claude_axi4l_if_err/default (sv) | PASS |
| synth yosys+ghdl claude_axi4l_if_err/default (vhdl) | PASS |
| lint spyglass claude_axi4l_if_err_default  (0 finding(s)) | PASS |
| lint verilator claude_axi4l_if_err/a10 | PASS |
| lint ghdl claude_axi4l_if_err/a10 | PASS |
| synth yosys claude_axi4l_if_err/a10 (sv) | PASS |
| synth yosys+ghdl claude_axi4l_if_err/a10 (vhdl) | PASS |
| lint spyglass claude_axi4l_if_err_a10  (0 finding(s)) | PASS |
| lint verilator claude_axi4l_if_err/a1 | PASS |
| lint ghdl claude_axi4l_if_err/a1 | PASS |
| synth yosys claude_axi4l_if_err/a1 (sv) | PASS |
| synth yosys+ghdl claude_axi4l_if_err/a1 (vhdl) | PASS |
| lint spyglass claude_axi4l_if_err_a1  (0 finding(s)) | PASS |
| lint verilator claude_axi4l_if_err/d8 | PASS |
| lint ghdl claude_axi4l_if_err/d8 | PASS |
| synth yosys claude_axi4l_if_err/d8 (sv) | PASS |
| synth yosys+ghdl claude_axi4l_if_err/d8 (vhdl) | PASS |
| lint spyglass claude_axi4l_if_err_d8  (0 finding(s)) | PASS |
| lint verilator claude_axi4l_if_err/d16 | PASS |
| lint ghdl claude_axi4l_if_err/d16 | PASS |
| synth yosys claude_axi4l_if_err/d16 (sv) | PASS |
| synth yosys+ghdl claude_axi4l_if_err/d16 (vhdl) | PASS |
| lint spyglass claude_axi4l_if_err_d16  (0 finding(s)) | PASS |
| lint verilator claude_axi4l_if_err/d64 | PASS |
| lint ghdl claude_axi4l_if_err/d64 | PASS |
| synth yosys claude_axi4l_if_err/d64 (sv) | PASS |
| synth yosys+ghdl claude_axi4l_if_err/d64 (vhdl) | PASS |
| lint spyglass claude_axi4l_if_err_d64  (0 finding(s)) | PASS |
| lint verilator claude_axi4l_if_err/d8_a1 | PASS |
| lint ghdl claude_axi4l_if_err/d8_a1 | PASS |
| synth yosys claude_axi4l_if_err/d8_a1 (sv) | PASS |
| synth yosys+ghdl claude_axi4l_if_err/d8_a1 (vhdl) | PASS |
| lint spyglass claude_axi4l_if_err_d8_a1  (0 finding(s)) | PASS |
| lint verilator claude_axi4l_if_err/d64_a10 | PASS |
| lint ghdl claude_axi4l_if_err/d64_a10 | PASS |
| synth yosys claude_axi4l_if_err/d64_a10 (sv) | PASS |
| synth yosys+ghdl claude_axi4l_if_err/d64_a10 (vhdl) | PASS |
| lint spyglass claude_axi4l_if_err_d64_a10  (0 finding(s)) | PASS |
| param-check claude_axi4l_if_err DATA_W=24 | PASS |
| param-check claude_axi4l_if_err DATA_W=128 | PASS |
| param-check claude_axi4l_if_err ADDR_W=11 | PASS |
| lint verilator claude_wb_if_err/default | PASS |
| lint ghdl claude_wb_if_err/default | PASS |
| synth yosys claude_wb_if_err/default (sv) | PASS |
| synth yosys+ghdl claude_wb_if_err/default (vhdl) | PASS |
| lint spyglass claude_wb_if_err_default  (0 finding(s)) | PASS |
| lint verilator claude_wb_if_err/a10 | PASS |
| lint ghdl claude_wb_if_err/a10 | PASS |
| synth yosys claude_wb_if_err/a10 (sv) | PASS |
| synth yosys+ghdl claude_wb_if_err/a10 (vhdl) | PASS |
| lint spyglass claude_wb_if_err_a10  (0 finding(s)) | PASS |
| lint verilator claude_wb_if_err/a1 | PASS |
| lint ghdl claude_wb_if_err/a1 | PASS |
| synth yosys claude_wb_if_err/a1 (sv) | PASS |
| synth yosys+ghdl claude_wb_if_err/a1 (vhdl) | PASS |
| lint spyglass claude_wb_if_err_a1  (0 finding(s)) | PASS |
| lint verilator claude_wb_if_err/d8 | PASS |
| lint ghdl claude_wb_if_err/d8 | PASS |
| synth yosys claude_wb_if_err/d8 (sv) | PASS |
| synth yosys+ghdl claude_wb_if_err/d8 (vhdl) | PASS |
| lint spyglass claude_wb_if_err_d8  (0 finding(s)) | PASS |
| lint verilator claude_wb_if_err/d16 | PASS |
| lint ghdl claude_wb_if_err/d16 | PASS |
| synth yosys claude_wb_if_err/d16 (sv) | PASS |
| synth yosys+ghdl claude_wb_if_err/d16 (vhdl) | PASS |
| lint spyglass claude_wb_if_err_d16  (0 finding(s)) | PASS |
| lint verilator claude_wb_if_err/d64 | PASS |
| lint ghdl claude_wb_if_err/d64 | PASS |
| synth yosys claude_wb_if_err/d64 (sv) | PASS |
| synth yosys+ghdl claude_wb_if_err/d64 (vhdl) | PASS |
| lint spyglass claude_wb_if_err_d64  (0 finding(s)) | PASS |
| lint verilator claude_wb_if_err/d8_a1 | PASS |
| lint ghdl claude_wb_if_err/d8_a1 | PASS |
| synth yosys claude_wb_if_err/d8_a1 (sv) | PASS |
| synth yosys+ghdl claude_wb_if_err/d8_a1 (vhdl) | PASS |
| lint spyglass claude_wb_if_err_d8_a1  (0 finding(s)) | PASS |
| lint verilator claude_wb_if_err/d64_a10 | PASS |
| lint ghdl claude_wb_if_err/d64_a10 | PASS |
| synth yosys claude_wb_if_err/d64_a10 (sv) | PASS |
| synth yosys+ghdl claude_wb_if_err/d64_a10 (vhdl) | PASS |
| lint spyglass claude_wb_if_err_d64_a10  (0 finding(s)) | PASS |
| param-check claude_wb_if_err DATA_W=24 | PASS |
| param-check claude_wb_if_err DATA_W=128 | PASS |
| param-check claude_wb_if_err ADDR_W=11 | PASS |
| dc saed90 claude_apb_if_err_syn_d32a10  cells 9, FFs 0, area 44.236801, WNS +2.960 ns, dft_drc n/a (no sequential cells; D8 only) | PASS |
| dc saed90 claude_apb_if_err_syn_d32a10_vhdl  cells 9, FFs 0, area 44.236801, WNS +2.960 ns, dft_drc n/a (no sequential cells; D8 only) | PASS |
| dc saed90 claude_ahb_if_err_syn_d32a10  cells 45, FFs 15, area 621.158393, WNS +0.120 ns, dft_drc 0 violations, 15/15 scan-ready | PASS |
| dc saed90 claude_ahb_if_err_syn_d32a10_vhdl  cells 45, FFs 15, area 621.158393, WNS +0.120 ns, dft_drc 0 violations, 15/15 scan-ready | PASS |
| dc saed90 claude_axi4l_if_err_syn_d32a10  cells 242, FFs 96, area 3785.011147, WNS +0.180 ns, dft_drc 0 violations, 96/96 scan-ready | PASS |
| dc saed90 claude_axi4l_if_err_syn_d32a10_vhdl  cells 254, FFs 96, area 3850.444749, WNS +0.180 ns, dft_drc 0 violations, 96/96 scan-ready | PASS |
| dc saed90 claude_wb_if_err_syn_d32a10  cells 15, FFs 3, area 147.456000, WNS +3.160 ns, dft_drc 0 violations, 3/3 scan-ready | PASS |
| dc saed90 claude_wb_if_err_syn_d32a10_vhdl  cells 15, FFs 3, area 147.456000, WNS +3.160 ns, dft_drc 0 violations, 3/3 scan-ready | PASS |
| dc saed32 claude_apb_if_err_syn_d32a10  cells 8, FFs 0, area 11.944768, WNS +3.850 ns, dft_drc n/a (no sequential cells; D8 only) | PASS |
| dc saed32 claude_apb_if_err_syn_d32a10_vhdl  cells 8, FFs 0, area 11.944768, WNS +3.850 ns, dft_drc n/a (no sequential cells; D8 only) | PASS |
| dc saed32 claude_ahb_if_err_syn_d32a10  cells 58, FFs 15, area 161.127298, WNS +3.840 ns, dft_drc 0 violations, 15/15 scan-ready | PASS |
| dc saed32 claude_ahb_if_err_syn_d32a10_vhdl  cells 58, FFs 15, area 161.127298, WNS +3.840 ns, dft_drc 0 violations, 15/15 scan-ready | PASS |
| dc saed32 claude_axi4l_if_err_syn_d32a10  cells 318, FFs 96, area 975.912974, WNS +6.580 ns, dft_drc 0 violations, 96/96 scan-ready | PASS |
| dc saed32 claude_axi4l_if_err_syn_d32a10_vhdl  cells 319, FFs 96, area 976.421262, WNS +6.570 ns, dft_drc 0 violations, 96/96 scan-ready | PASS |
| dc saed32 claude_wb_if_err_syn_d32a10  cells 19, FFs 3, area 42.950337, WNS +3.840 ns, dft_drc 0 violations, 3/3 scan-ready | PASS |
| dc saed32 claude_wb_if_err_syn_d32a10_vhdl  cells 19, FFs 3, area 42.950337, WNS +3.840 ns, dft_drc 0 violations, 3/3 scan-ready | PASS |
| dc saed14 claude_apb_if_err_syn_d32a10  cells 8, FFs 0, area 2.131200, WNS +3.790 ns, dft_drc n/a (no sequential cells; D8 only) | PASS |
| dc saed14 claude_apb_if_err_syn_d32a10_vhdl  cells 8, FFs 0, area 2.131200, WNS +3.790 ns, dft_drc n/a (no sequential cells; D8 only) | PASS |
| dc saed14 claude_ahb_if_err_syn_d32a10  cells 54, FFs 15, area 23.354400, WNS +3.530 ns, dft_drc 0 violations, 15/15 scan-ready | PASS |
| dc saed14 claude_ahb_if_err_syn_d32a10_vhdl  cells 42, FFs 15, area 24.553200, WNS +3.680 ns, dft_drc 0 violations, 15/15 scan-ready | PASS |
| dc saed14 claude_axi4l_if_err_syn_d32a10  cells 217, FFs 96, area 146.697604, WNS +4.690 ns, dft_drc 0 violations, 96/96 scan-ready | PASS |
| dc saed14 claude_axi4l_if_err_syn_d32a10_vhdl  cells 216, FFs 96, area 142.302003, WNS +4.050 ns, dft_drc 0 violations, 96/96 scan-ready | PASS |
| dc saed14 claude_wb_if_err_syn_d32a10  cells 16, FFs 3, area 5.772000, WNS +3.770 ns, dft_drc 0 violations, 3/3 scan-ready | PASS |
| dc saed14 claude_wb_if_err_syn_d32a10_vhdl  cells 16, FFs 3, area 5.772000, WNS +3.770 ns, dft_drc 0 violations, 3/3 scan-ready | PASS |
| dc sky130 claude_apb_if_err_syn_d32a10  cells 9, FFs 0, area 35.033599, WNS +3.510 ns, dft_drc n/a (no sequential cells; D8 only) | PASS |
| dc sky130 claude_apb_if_err_syn_d32a10_vhdl  cells 9, FFs 0, area 35.033599, WNS +3.510 ns, dft_drc n/a (no sequential cells; D8 only) | PASS |
| dc sky130 claude_ahb_if_err_syn_d32a10  cells 43, FFs 15, area 472.953588, WNS +3.280 ns, dft_drc 0 violations, 15/15 scan-ready | PASS |
| dc sky130 claude_ahb_if_err_syn_d32a10_vhdl  cells 43, FFs 15, area 472.953588, WNS +3.280 ns, dft_drc 0 violations, 15/15 scan-ready | PASS |
| dc sky130 claude_axi4l_if_err_syn_d32a10  cells 220, FFs 96, area 2845.228733, WNS +4.090 ns, dft_drc 0 violations, 96/96 scan-ready | PASS |
| dc sky130 claude_axi4l_if_err_syn_d32a10_vhdl  cells 220, FFs 96, area 2845.228733, WNS +3.770 ns, dft_drc 0 violations, 96/96 scan-ready | PASS |
| dc sky130 claude_wb_if_err_syn_d32a10  cells 17, FFs 3, area 118.863997, WNS +3.470 ns, dft_drc 0 violations, 3/3 scan-ready | PASS |
| dc sky130 claude_wb_if_err_syn_d32a10_vhdl  cells 17, FFs 3, area 118.863997, WNS +3.470 ns, dft_drc 0 violations, 3/3 scan-ready | PASS |
| sta saed90 claude_apb_if_err_syn_d32a10  setup +2.960 ns, hold +6.000 ns, violators 0 | PASS |
| sta saed90 claude_apb_if_err_syn_d32a10_vhdl  setup +2.960 ns, hold +6.000 ns, violators 0 | PASS |
| sta saed90 claude_ahb_if_err_syn_d32a10  setup +0.120 ns, hold +1.090 ns, violators 0 | PASS |
| sta saed90 claude_ahb_if_err_syn_d32a10_vhdl  setup +0.120 ns, hold +1.090 ns, violators 0 | PASS |
| sta saed90 claude_axi4l_if_err_syn_d32a10  setup +0.180 ns, hold +0.970 ns, violators 0 | PASS |
| sta saed90 claude_axi4l_if_err_syn_d32a10_vhdl  setup +0.180 ns, hold +0.960 ns, violators 0 | PASS |
| sta saed90 claude_wb_if_err_syn_d32a10  setup +3.160 ns, hold +1.720 ns, violators 0 | PASS |
| sta saed90 claude_wb_if_err_syn_d32a10_vhdl  setup +3.160 ns, hold +1.720 ns, violators 0 | PASS |
| sta saed32 claude_apb_if_err_syn_d32a10  setup +3.850 ns, hold +6.000 ns, violators 0 | PASS |
| sta saed32 claude_apb_if_err_syn_d32a10_vhdl  setup +3.850 ns, hold +6.000 ns, violators 0 | PASS |
| sta saed32 claude_ahb_if_err_syn_d32a10  setup +3.840 ns, hold +0.210 ns, violators 0 | PASS |
| sta saed32 claude_ahb_if_err_syn_d32a10_vhdl  setup +3.840 ns, hold +0.210 ns, violators 0 | PASS |
| sta saed32 claude_axi4l_if_err_syn_d32a10  setup +6.580 ns, hold +0.220 ns, violators 0 | PASS |
| sta saed32 claude_axi4l_if_err_syn_d32a10_vhdl  setup +6.570 ns, hold +0.220 ns, violators 0 | PASS |
| sta saed32 claude_wb_if_err_syn_d32a10  setup +3.840 ns, hold +0.220 ns, violators 0 | PASS |
| sta saed32 claude_wb_if_err_syn_d32a10_vhdl  setup +3.840 ns, hold +0.220 ns, violators 0 | PASS |
| sta saed14 claude_apb_if_err_syn_d32a10  setup +3.790 ns, hold +6.000 ns, violators 0 | PASS |
| sta saed14 claude_apb_if_err_syn_d32a10_vhdl  setup +3.790 ns, hold +6.000 ns, violators 0 | PASS |
| sta saed14 claude_ahb_if_err_syn_d32a10  setup +3.530 ns, hold +0.180 ns, violators 0 | PASS |
| sta saed14 claude_ahb_if_err_syn_d32a10_vhdl  setup +3.680 ns, hold +0.150 ns, violators 0 | PASS |
| sta saed14 claude_axi4l_if_err_syn_d32a10  setup +4.690 ns, hold +0.140 ns, violators 0 | PASS |
| sta saed14 claude_axi4l_if_err_syn_d32a10_vhdl  setup +4.050 ns, hold +0.140 ns, violators 0 | PASS |
| sta saed14 claude_wb_if_err_syn_d32a10  setup +3.770 ns, hold +0.410 ns, violators 0 | PASS |
| sta saed14 claude_wb_if_err_syn_d32a10_vhdl  setup +3.770 ns, hold +0.410 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_apb_if_err_syn_d32a10  setup +3.510 ns, hold +6.000 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_apb_if_err_syn_d32a10_vhdl  setup +3.510 ns, hold +6.000 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_ahb_if_err_syn_d32a10  setup +3.280 ns, hold +0.850 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_ahb_if_err_syn_d32a10_vhdl  setup +3.280 ns, hold +0.850 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_axi4l_if_err_syn_d32a10  setup +4.090 ns, hold +0.900 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_axi4l_if_err_syn_d32a10_vhdl  setup +3.770 ns, hold +0.900 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_wb_if_err_syn_d32a10  setup +3.470 ns, hold +1.130 ns, violators 0 | PASS |
| sta ss_100C_1v60 claude_wb_if_err_syn_d32a10_vhdl  setup +3.470 ns, hold +1.130 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_apb_if_err_syn_d32a10  setup +3.760 ns, hold +6.000 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_apb_if_err_syn_d32a10_vhdl  setup +3.760 ns, hold +6.000 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_ahb_if_err_syn_d32a10  setup +3.600 ns, hold +0.450 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_ahb_if_err_syn_d32a10_vhdl  setup +3.600 ns, hold +0.450 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_axi4l_if_err_syn_d32a10  setup +5.520 ns, hold +0.440 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_axi4l_if_err_syn_d32a10_vhdl  setup +5.340 ns, hold +0.440 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_wb_if_err_syn_d32a10  setup +3.710 ns, hold +0.580 ns, violators 0 | PASS |
| sta tt_025C_1v80 claude_wb_if_err_syn_d32a10_vhdl  setup +3.710 ns, hold +0.580 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_apb_if_err_syn_d32a10  setup +3.840 ns, hold +6.000 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_apb_if_err_syn_d32a10_vhdl  setup +3.840 ns, hold +6.000 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_ahb_if_err_syn_d32a10  setup +3.780 ns, hold +0.290 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_ahb_if_err_syn_d32a10_vhdl  setup +3.780 ns, hold +0.290 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_axi4l_if_err_syn_d32a10  setup +6.050 ns, hold +0.280 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_axi4l_if_err_syn_d32a10_vhdl  setup +5.940 ns, hold +0.280 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_wb_if_err_syn_d32a10  setup +3.840 ns, hold +0.390 ns, violators 0 | PASS |
| sta ff_n40C_1v95 claude_wb_if_err_syn_d32a10_vhdl  setup +3.840 ns, hold +0.390 ns, violators 0 | PASS |
| gls saed90 claude_apb_if_err_syn_d32a10 | PASS |
| gls saed90 claude_apb_if_err_syn_d32a10_vhdl | PASS |
| gls saed90 claude_ahb_if_err_syn_d32a10 | PASS |
| gls saed90 claude_ahb_if_err_syn_d32a10_vhdl | PASS |
| gls saed90 claude_axi4l_if_err_syn_d32a10 | PASS |
| gls saed90 claude_axi4l_if_err_syn_d32a10_vhdl | PASS |
| gls saed90 claude_wb_if_err_syn_d32a10 | PASS |
| gls saed90 claude_wb_if_err_syn_d32a10_vhdl | PASS |
| gls saed32 claude_apb_if_err_syn_d32a10 | PASS |
| gls saed32 claude_apb_if_err_syn_d32a10_vhdl | PASS |
| gls saed32 claude_ahb_if_err_syn_d32a10 | PASS |
| gls saed32 claude_ahb_if_err_syn_d32a10_vhdl | PASS |
| gls saed32 claude_axi4l_if_err_syn_d32a10 | PASS |
| gls saed32 claude_axi4l_if_err_syn_d32a10_vhdl | PASS |
| gls saed32 claude_wb_if_err_syn_d32a10 | PASS |
| gls saed32 claude_wb_if_err_syn_d32a10_vhdl | PASS |
| gls saed14 claude_apb_if_err_syn_d32a10 | PASS |
| gls saed14 claude_apb_if_err_syn_d32a10_vhdl | PASS |
| gls saed14 claude_ahb_if_err_syn_d32a10 | PASS |
| gls saed14 claude_ahb_if_err_syn_d32a10_vhdl | PASS |
| gls saed14 claude_axi4l_if_err_syn_d32a10 | PASS |
| gls saed14 claude_axi4l_if_err_syn_d32a10_vhdl | PASS |
| gls saed14 claude_wb_if_err_syn_d32a10 | PASS |
| gls saed14 claude_wb_if_err_syn_d32a10_vhdl | PASS |
| gls sky130 claude_apb_if_err_syn_d32a10 | PASS |
| gls sky130 claude_apb_if_err_syn_d32a10_vhdl | PASS |
| gls sky130 claude_ahb_if_err_syn_d32a10 | PASS |
| gls sky130 claude_ahb_if_err_syn_d32a10_vhdl | PASS |
| gls sky130 claude_axi4l_if_err_syn_d32a10 | PASS |
| gls sky130 claude_axi4l_if_err_syn_d32a10_vhdl | PASS |
| gls sky130 claude_wb_if_err_syn_d32a10 | PASS |
| gls sky130 claude_wb_if_err_syn_d32a10_vhdl | PASS |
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
| sim vcs/ahb/sv-sv/default | PASS |
| sim vcs/ahb/sv-sv/a10 | PASS |
| sim vcs/ahb/sv-sv/a1 | PASS |
| sim vcs/ahb/sv-sv/d8 | PASS |
| sim vcs/ahb/sv-sv/d16 | PASS |
| sim vcs/ahb/sv-sv/d64 | PASS |
| sim vcs/ahb/sv-sv/d8_a1 | PASS |
| sim vcs/ahb/sv-sv/d64_a10 | PASS |
| sim vcs/ahb/sv-vhdl/default | PASS |
| sim vcs/ahb/sv-vhdl/a10 | PASS |
| sim vcs/ahb/sv-vhdl/a1 | PASS |
| sim vcs/ahb/sv-vhdl/d8 | PASS |
| sim vcs/ahb/sv-vhdl/d16 | PASS |
| sim vcs/ahb/sv-vhdl/d64 | PASS |
| sim vcs/ahb/sv-vhdl/d8_a1 | PASS |
| sim vcs/ahb/sv-vhdl/d64_a10 | PASS |
| sim vcs/axi4l/sv-sv/default | PASS |
| sim vcs/axi4l/sv-sv/a10 | PASS |
| sim vcs/axi4l/sv-sv/a1 | PASS |
| sim vcs/axi4l/sv-sv/d8 | PASS |
| sim vcs/axi4l/sv-sv/d16 | PASS |
| sim vcs/axi4l/sv-sv/d64 | PASS |
| sim vcs/axi4l/sv-sv/d8_a1 | PASS |
| sim vcs/axi4l/sv-sv/d64_a10 | PASS |
| sim vcs/axi4l/sv-vhdl/default | PASS |
| sim vcs/axi4l/sv-vhdl/a10 | PASS |
| sim vcs/axi4l/sv-vhdl/a1 | PASS |
| sim vcs/axi4l/sv-vhdl/d8 | PASS |
| sim vcs/axi4l/sv-vhdl/d16 | PASS |
| sim vcs/axi4l/sv-vhdl/d64 | PASS |
| sim vcs/axi4l/sv-vhdl/d8_a1 | PASS |
| sim vcs/axi4l/sv-vhdl/d64_a10 | PASS |
| sim vcs/wb/sv-sv/default | PASS |
| sim vcs/wb/sv-sv/a10 | PASS |
| sim vcs/wb/sv-sv/a1 | PASS |
| sim vcs/wb/sv-sv/d8 | PASS |
| sim vcs/wb/sv-sv/d16 | PASS |
| sim vcs/wb/sv-sv/d64 | PASS |
| sim vcs/wb/sv-sv/d8_a1 | PASS |
| sim vcs/wb/sv-sv/d64_a10 | PASS |
| sim vcs/wb/sv-vhdl/default | PASS |
| sim vcs/wb/sv-vhdl/a10 | PASS |
| sim vcs/wb/sv-vhdl/a1 | PASS |
| sim vcs/wb/sv-vhdl/d8 | PASS |
| sim vcs/wb/sv-vhdl/d16 | PASS |
| sim vcs/wb/sv-vhdl/d64 | PASS |
| sim vcs/wb/sv-vhdl/d8_a1 | PASS |
| sim vcs/wb/sv-vhdl/d64_a10 | PASS |
| sim vcs_vhdl/apb/vhdl-vhdl/default | PASS |
| sim vcs_vhdl/apb/vhdl-vhdl/a10 | PASS |
| sim vcs_vhdl/apb/vhdl-vhdl/a1 | PASS |
| sim vcs_vhdl/apb/vhdl-vhdl/d8 | PASS |
| sim vcs_vhdl/apb/vhdl-vhdl/d16 | PASS |
| sim vcs_vhdl/apb/vhdl-vhdl/d64 | PASS |
| sim vcs_vhdl/apb/vhdl-vhdl/d8_a1 | PASS |
| sim vcs_vhdl/apb/vhdl-vhdl/d64_a10 | PASS |
| sim vcs_vhdl/ahb/vhdl-vhdl/default | PASS |
| sim vcs_vhdl/ahb/vhdl-vhdl/a10 | PASS |
| sim vcs_vhdl/ahb/vhdl-vhdl/a1 | PASS |
| sim vcs_vhdl/ahb/vhdl-vhdl/d8 | PASS |
| sim vcs_vhdl/ahb/vhdl-vhdl/d16 | PASS |
| sim vcs_vhdl/ahb/vhdl-vhdl/d64 | PASS |
| sim vcs_vhdl/ahb/vhdl-vhdl/d8_a1 | PASS |
| sim vcs_vhdl/ahb/vhdl-vhdl/d64_a10 | PASS |
| sim vcs_vhdl/axi4l/vhdl-vhdl/default | PASS |
| sim vcs_vhdl/axi4l/vhdl-vhdl/a10 | PASS |
| sim vcs_vhdl/axi4l/vhdl-vhdl/a1 | PASS |
| sim vcs_vhdl/axi4l/vhdl-vhdl/d8 | PASS |
| sim vcs_vhdl/axi4l/vhdl-vhdl/d16 | PASS |
| sim vcs_vhdl/axi4l/vhdl-vhdl/d64 | PASS |
| sim vcs_vhdl/axi4l/vhdl-vhdl/d8_a1 | PASS |
| sim vcs_vhdl/axi4l/vhdl-vhdl/d64_a10 | PASS |
| sim vcs_vhdl/wb/vhdl-vhdl/default | PASS |
| sim vcs_vhdl/wb/vhdl-vhdl/a10 | PASS |
| sim vcs_vhdl/wb/vhdl-vhdl/a1 | PASS |
| sim vcs_vhdl/wb/vhdl-vhdl/d8 | PASS |
| sim vcs_vhdl/wb/vhdl-vhdl/d16 | PASS |
| sim vcs_vhdl/wb/vhdl-vhdl/d64 | PASS |
| sim vcs_vhdl/wb/vhdl-vhdl/d8_a1 | PASS |
| sim vcs_vhdl/wb/vhdl-vhdl/d64_a10 | PASS |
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
| sim xcelium/ahb/sv-sv/default | PASS |
| sim xcelium/ahb/sv-sv/a10 | PASS |
| sim xcelium/ahb/sv-sv/a1 | PASS |
| sim xcelium/ahb/sv-sv/d8 | PASS |
| sim xcelium/ahb/sv-sv/d16 | PASS |
| sim xcelium/ahb/sv-sv/d64 | PASS |
| sim xcelium/ahb/sv-sv/d8_a1 | PASS |
| sim xcelium/ahb/sv-sv/d64_a10 | PASS |
| sim xcelium/ahb/sv-vhdl/default | PASS |
| sim xcelium/ahb/sv-vhdl/a10 | PASS |
| sim xcelium/ahb/sv-vhdl/a1 | PASS |
| sim xcelium/ahb/sv-vhdl/d8 | PASS |
| sim xcelium/ahb/sv-vhdl/d16 | PASS |
| sim xcelium/ahb/sv-vhdl/d64 | PASS |
| sim xcelium/ahb/sv-vhdl/d8_a1 | PASS |
| sim xcelium/ahb/sv-vhdl/d64_a10 | PASS |
| sim xcelium/axi4l/sv-sv/default | PASS |
| sim xcelium/axi4l/sv-sv/a10 | PASS |
| sim xcelium/axi4l/sv-sv/a1 | PASS |
| sim xcelium/axi4l/sv-sv/d8 | PASS |
| sim xcelium/axi4l/sv-sv/d16 | PASS |
| sim xcelium/axi4l/sv-sv/d64 | PASS |
| sim xcelium/axi4l/sv-sv/d8_a1 | PASS |
| sim xcelium/axi4l/sv-sv/d64_a10 | PASS |
| sim xcelium/axi4l/sv-vhdl/default | PASS |
| sim xcelium/axi4l/sv-vhdl/a10 | PASS |
| sim xcelium/axi4l/sv-vhdl/a1 | PASS |
| sim xcelium/axi4l/sv-vhdl/d8 | PASS |
| sim xcelium/axi4l/sv-vhdl/d16 | PASS |
| sim xcelium/axi4l/sv-vhdl/d64 | PASS |
| sim xcelium/axi4l/sv-vhdl/d8_a1 | PASS |
| sim xcelium/axi4l/sv-vhdl/d64_a10 | PASS |
| sim xcelium/wb/sv-sv/default | PASS |
| sim xcelium/wb/sv-sv/a10 | PASS |
| sim xcelium/wb/sv-sv/a1 | PASS |
| sim xcelium/wb/sv-sv/d8 | PASS |
| sim xcelium/wb/sv-sv/d16 | PASS |
| sim xcelium/wb/sv-sv/d64 | PASS |
| sim xcelium/wb/sv-sv/d8_a1 | PASS |
| sim xcelium/wb/sv-sv/d64_a10 | PASS |
| sim xcelium/wb/sv-vhdl/default | PASS |
| sim xcelium/wb/sv-vhdl/a10 | PASS |
| sim xcelium/wb/sv-vhdl/a1 | PASS |
| sim xcelium/wb/sv-vhdl/d8 | PASS |
| sim xcelium/wb/sv-vhdl/d16 | PASS |
| sim xcelium/wb/sv-vhdl/d64 | PASS |
| sim xcelium/wb/sv-vhdl/d8_a1 | PASS |
| sim xcelium/wb/sv-vhdl/d64_a10 | PASS |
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
| coverage ahb/sv-sv/a1  score 98.48 (target 90; line 100.00, cond 93.94, toggle 100.00, branch 100.00); urg 98.48, 0 waived, 2 open | PASS |
| coverage ahb/sv-sv/a10  score 98.48 (target 90; line 100.00, cond 93.94, toggle 100.00, branch 100.00); urg 98.48, 0 waived, 2 open | PASS |
| coverage ahb/sv-sv/d16  score 98.48 (target 90; line 100.00, cond 93.94, toggle 100.00, branch 100.00); urg 98.48, 0 waived, 2 open | PASS |
| coverage ahb/sv-sv/d64  score 98.48 (target 90; line 100.00, cond 93.94, toggle 100.00, branch 100.00); urg 98.48, 0 waived, 2 open | PASS |
| coverage ahb/sv-sv/d64_a10  score 98.48 (target 90; line 100.00, cond 93.94, toggle 100.00, branch 100.00); urg 98.48, 0 waived, 2 open | PASS |
| coverage ahb/sv-sv/d8  score 98.48 (target 90; line 100.00, cond 93.94, toggle 100.00, branch 100.00); urg 98.48, 0 waived, 2 open | PASS |
| coverage ahb/sv-sv/d8_a1  score 98.48 (target 90; line 100.00, cond 93.94, toggle 100.00, branch 100.00); urg 98.48, 0 waived, 2 open | PASS |
| coverage ahb/sv-sv/default  score 98.48 (target 90; line 100.00, cond 93.94, toggle 100.00, branch 100.00); urg 98.48, 0 waived, 2 open | PASS |
| coverage ahb/sv-vhdl/a1  score 99.85 (target 90; line 100.00, cond 100.00, toggle 99.42, branch 100.00); urg 95.80, 6 waived, 2 open | PASS |
| coverage ahb/sv-vhdl/a10  score 99.87 (target 90; line 100.00, cond 100.00, toggle 99.50, branch 100.00); urg 95.82, 6 waived, 2 open | PASS |
| coverage ahb/sv-vhdl/d16  score 99.78 (target 90; line 100.00, cond 100.00, toggle 99.12, branch 100.00); urg 95.72, 6 waived, 2 open | PASS |
| coverage ahb/sv-vhdl/d64  score 99.92 (target 90; line 100.00, cond 100.00, toggle 99.68, branch 100.00); urg 95.87, 6 waived, 2 open | PASS |
| coverage ahb/sv-vhdl/d64_a10  score 99.93 (target 90; line 100.00, cond 100.00, toggle 99.70, branch 100.00); urg 95.87, 6 waived, 2 open | PASS |
| coverage ahb/sv-vhdl/d8  score 99.68 (target 90; line 100.00, cond 100.00, toggle 98.73, branch 100.00); urg 95.63, 6 waived, 2 open | PASS |
| coverage ahb/sv-vhdl/d8_a1  score 99.64 (target 90; line 100.00, cond 100.00, toggle 98.57, branch 100.00); urg 95.59, 6 waived, 2 open | PASS |
| coverage ahb/sv-vhdl/default  score 99.86 (target 90; line 100.00, cond 100.00, toggle 99.45, branch 100.00); urg 95.81, 6 waived, 2 open | PASS |
| coverage axi4l/sv-sv/a1  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage axi4l/sv-sv/a10  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage axi4l/sv-sv/d16  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage axi4l/sv-sv/d64  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage axi4l/sv-sv/d64_a10  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage axi4l/sv-sv/d8  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage axi4l/sv-sv/d8_a1  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage axi4l/sv-sv/default  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00); urg 100.00, 0 waived, 0 open | PASS |
| coverage axi4l/sv-vhdl/a1  score 96.35 (target 90; line 100.00, cond 88.46, toggle 96.96, branch 100.00); urg 92.21, 6 waived, 19 open | PASS |
| coverage axi4l/sv-vhdl/a10  score 96.45 (target 90; line 100.00, cond 88.46, toggle 97.32, branch 100.00); urg 92.30, 6 waived, 19 open | PASS |
| coverage axi4l/sv-vhdl/d16  score 95.96 (target 90; line 100.00, cond 88.46, toggle 95.38, branch 100.00); urg 91.81, 6 waived, 19 open | PASS |
| coverage axi4l/sv-vhdl/d64  score 96.70 (target 90; line 100.00, cond 88.46, toggle 98.33, branch 100.00); urg 92.55, 6 waived, 19 open | PASS |
| coverage axi4l/sv-vhdl/d64_a10  score 96.72 (target 90; line 100.00, cond 88.46, toggle 98.41, branch 100.00); urg 92.57, 6 waived, 19 open | PASS |
| coverage axi4l/sv-vhdl/d8  score 95.48 (target 90; line 100.00, cond 88.46, toggle 93.44, branch 100.00); urg 91.33, 6 waived, 19 open | PASS |
| coverage axi4l/sv-vhdl/d8_a1  score 95.30 (target 90; line 100.00, cond 88.46, toggle 92.73, branch 100.00); urg 91.15, 6 waived, 19 open | PASS |
| coverage axi4l/sv-vhdl/default  score 96.39 (target 90; line 100.00, cond 88.46, toggle 97.09, branch 100.00); urg 92.24, 6 waived, 19 open | PASS |
| coverage wb/sv-sv/a1  score 95.69 (target 90; line 100.00, cond 82.76, toggle 100.00, branch 100.00); urg 95.69, 0 waived, 5 open | PASS |
| coverage wb/sv-sv/a10  score 95.69 (target 90; line 100.00, cond 82.76, toggle 100.00, branch 100.00); urg 95.69, 0 waived, 5 open | PASS |
| coverage wb/sv-sv/d16  score 95.69 (target 90; line 100.00, cond 82.76, toggle 100.00, branch 100.00); urg 95.69, 0 waived, 5 open | PASS |
| coverage wb/sv-sv/d64  score 95.69 (target 90; line 100.00, cond 82.76, toggle 100.00, branch 100.00); urg 95.69, 0 waived, 5 open | PASS |
| coverage wb/sv-sv/d64_a10  score 95.69 (target 90; line 100.00, cond 82.76, toggle 100.00, branch 100.00); urg 95.69, 0 waived, 5 open | PASS |
| coverage wb/sv-sv/d8  score 95.69 (target 90; line 100.00, cond 82.76, toggle 100.00, branch 100.00); urg 95.69, 0 waived, 5 open | PASS |
| coverage wb/sv-sv/d8_a1  score 95.69 (target 90; line 100.00, cond 82.76, toggle 100.00, branch 100.00); urg 95.69, 0 waived, 5 open | PASS |
| coverage wb/sv-sv/default  score 95.69 (target 90; line 100.00, cond 82.76, toggle 100.00, branch 100.00); urg 95.69, 0 waived, 5 open | PASS |
| coverage wb/sv-vhdl/a1  score 95.97 (target 90; line 100.00, cond 83.87, toggle 100.00, branch 100.00); urg 92.57, 6 waived, 5 open | PASS |
| coverage wb/sv-vhdl/a10  score 95.97 (target 90; line 100.00, cond 83.87, toggle 100.00, branch 100.00); urg 92.57, 6 waived, 5 open | PASS |
| coverage wb/sv-vhdl/d16  score 95.97 (target 90; line 100.00, cond 83.87, toggle 100.00, branch 100.00); urg 92.57, 6 waived, 5 open | PASS |
| coverage wb/sv-vhdl/d64  score 95.97 (target 90; line 100.00, cond 83.87, toggle 100.00, branch 100.00); urg 92.57, 6 waived, 5 open | PASS |
| coverage wb/sv-vhdl/d64_a10  score 95.97 (target 90; line 100.00, cond 83.87, toggle 100.00, branch 100.00); urg 92.57, 6 waived, 5 open | PASS |
| coverage wb/sv-vhdl/d8  score 95.97 (target 90; line 100.00, cond 83.87, toggle 100.00, branch 100.00); urg 92.57, 6 waived, 5 open | PASS |
| coverage wb/sv-vhdl/d8_a1  score 95.97 (target 90; line 100.00, cond 83.87, toggle 100.00, branch 100.00); urg 92.57, 6 waived, 5 open | PASS |
| coverage wb/sv-vhdl/default  score 95.97 (target 90; line 100.00, cond 83.87, toggle 100.00, branch 100.00); urg 92.57, 6 waived, 5 open | PASS |
| coverage apb/sv/claude_apb_if_err merged (8 runs)  score 100.00 (target 90; cond 100.00, toggle 100.00); 2 waived (in every run) | PASS |
| coverage apb/vhdl/claude_apb_if_err merged (8 runs)  score 100.00 (target 90; cond 100.00, toggle 100.00, branch 100.00); 22 waived (in every run) | PASS |
| coverage ahb/sv/claude_ahb_if_err merged (8 runs)  score 98.48 (target 90; line 100.00, cond 93.94, toggle 100.00, branch 100.00) | PASS |
| coverage ahb/vhdl/claude_ahb_if_err merged (8 runs)  score 99.86 (target 90; line 100.00, cond 100.00, toggle 99.45, branch 100.00); 3 waived (in every run) | PASS |
| coverage axi4l/sv/claude_axi4l_if_err merged (8 runs)  score 100.00 (target 90; line 100.00, cond 100.00, toggle 100.00, branch 100.00) | PASS |
| coverage axi4l/vhdl/claude_axi4l_if_err merged (8 runs)  score 96.69 (target 90; line 100.00, cond 89.66, toggle 97.12, branch 100.00); 3 waived (in every run) | PASS |
| coverage wb/sv/claude_wb_if_err merged (8 runs)  score 95.69 (target 90; line 100.00, cond 82.76, toggle 100.00, branch 100.00) | PASS |
| coverage wb/vhdl/claude_wb_if_err merged (8 runs)  score 96.32 (target 90; line 100.00, cond 85.29, toggle 100.00, branch 100.00); 3 waived (in every run) | PASS |
| uvm xsim  (xvlog not in PATH) | SKIPPED |
| uvm-mutant xsim  (xvlog not in PATH) | SKIPPED |
| uvm vcs/apb/default/sv/iferr_random_test | PASS |
| uvm vcs/apb/default/sv/iferr_error_test | PASS |
| uvm vcs/apb/default/sv/iferr_b2b_test | PASS |
| uvm vcs/apb/default/sv/iferr_reset_test | PASS |
| uvm vcs/apb/default/vhdl/iferr_random_test | PASS |
| uvm vcs/apb/default/vhdl/iferr_error_test | PASS |
| uvm vcs/apb/default/vhdl/iferr_b2b_test | PASS |
| uvm vcs/apb/default/vhdl/iferr_reset_test | PASS |
| uvm vcs/apb/a1/sv/iferr_random_test | PASS |
| uvm vcs/apb/a1/sv/iferr_error_test | PASS |
| uvm vcs/apb/a1/sv/iferr_b2b_test | PASS |
| uvm vcs/apb/a1/sv/iferr_reset_test | PASS |
| uvm vcs/apb/a1/vhdl/iferr_random_test | PASS |
| uvm vcs/apb/a1/vhdl/iferr_error_test | PASS |
| uvm vcs/apb/a1/vhdl/iferr_b2b_test | PASS |
| uvm vcs/apb/a1/vhdl/iferr_reset_test | PASS |
| uvm vcs/apb/d8/sv/iferr_random_test | PASS |
| uvm vcs/apb/d8/sv/iferr_error_test | PASS |
| uvm vcs/apb/d8/sv/iferr_b2b_test | PASS |
| uvm vcs/apb/d8/sv/iferr_reset_test | PASS |
| uvm vcs/apb/d8/vhdl/iferr_random_test | PASS |
| uvm vcs/apb/d8/vhdl/iferr_error_test | PASS |
| uvm vcs/apb/d8/vhdl/iferr_b2b_test | PASS |
| uvm vcs/apb/d8/vhdl/iferr_reset_test | PASS |
| uvm vcs/apb/d64_a10/sv/iferr_random_test | PASS |
| uvm vcs/apb/d64_a10/sv/iferr_error_test | PASS |
| uvm vcs/apb/d64_a10/sv/iferr_b2b_test | PASS |
| uvm vcs/apb/d64_a10/sv/iferr_reset_test | PASS |
| uvm vcs/apb/d64_a10/vhdl/iferr_random_test | PASS |
| uvm vcs/apb/d64_a10/vhdl/iferr_error_test | PASS |
| uvm vcs/apb/d64_a10/vhdl/iferr_b2b_test | PASS |
| uvm vcs/apb/d64_a10/vhdl/iferr_reset_test | PASS |
| uvm vcs/ahb/default/sv/iferr_random_test | PASS |
| uvm vcs/ahb/default/sv/iferr_error_test | PASS |
| uvm vcs/ahb/default/sv/iferr_b2b_test | PASS |
| uvm vcs/ahb/default/sv/iferr_reset_test | PASS |
| uvm vcs/ahb/default/vhdl/iferr_random_test | PASS |
| uvm vcs/ahb/default/vhdl/iferr_error_test | PASS |
| uvm vcs/ahb/default/vhdl/iferr_b2b_test | PASS |
| uvm vcs/ahb/default/vhdl/iferr_reset_test | PASS |
| uvm vcs/ahb/a1/sv/iferr_random_test | PASS |
| uvm vcs/ahb/a1/sv/iferr_error_test | PASS |
| uvm vcs/ahb/a1/sv/iferr_b2b_test | PASS |
| uvm vcs/ahb/a1/sv/iferr_reset_test | PASS |
| uvm vcs/ahb/a1/vhdl/iferr_random_test | PASS |
| uvm vcs/ahb/a1/vhdl/iferr_error_test | PASS |
| uvm vcs/ahb/a1/vhdl/iferr_b2b_test | PASS |
| uvm vcs/ahb/a1/vhdl/iferr_reset_test | PASS |
| uvm vcs/ahb/d8/sv/iferr_random_test | PASS |
| uvm vcs/ahb/d8/sv/iferr_error_test | PASS |
| uvm vcs/ahb/d8/sv/iferr_b2b_test | PASS |
| uvm vcs/ahb/d8/sv/iferr_reset_test | PASS |
| uvm vcs/ahb/d8/vhdl/iferr_random_test | PASS |
| uvm vcs/ahb/d8/vhdl/iferr_error_test | PASS |
| uvm vcs/ahb/d8/vhdl/iferr_b2b_test | PASS |
| uvm vcs/ahb/d8/vhdl/iferr_reset_test | PASS |
| uvm vcs/ahb/d64_a10/sv/iferr_random_test | PASS |
| uvm vcs/ahb/d64_a10/sv/iferr_error_test | PASS |
| uvm vcs/ahb/d64_a10/sv/iferr_b2b_test | PASS |
| uvm vcs/ahb/d64_a10/sv/iferr_reset_test | PASS |
| uvm vcs/ahb/d64_a10/vhdl/iferr_random_test | PASS |
| uvm vcs/ahb/d64_a10/vhdl/iferr_error_test | PASS |
| uvm vcs/ahb/d64_a10/vhdl/iferr_b2b_test | PASS |
| uvm vcs/ahb/d64_a10/vhdl/iferr_reset_test | PASS |
| uvm vcs/axi4l/default/sv/iferr_random_test | PASS |
| uvm vcs/axi4l/default/sv/iferr_error_test | PASS |
| uvm vcs/axi4l/default/sv/iferr_b2b_test | PASS |
| uvm vcs/axi4l/default/sv/iferr_reset_test | PASS |
| uvm vcs/axi4l/default/vhdl/iferr_random_test | PASS |
| uvm vcs/axi4l/default/vhdl/iferr_error_test | PASS |
| uvm vcs/axi4l/default/vhdl/iferr_b2b_test | PASS |
| uvm vcs/axi4l/default/vhdl/iferr_reset_test | PASS |
| uvm vcs/axi4l/a1/sv/iferr_random_test | PASS |
| uvm vcs/axi4l/a1/sv/iferr_error_test | PASS |
| uvm vcs/axi4l/a1/sv/iferr_b2b_test | PASS |
| uvm vcs/axi4l/a1/sv/iferr_reset_test | PASS |
| uvm vcs/axi4l/a1/vhdl/iferr_random_test | PASS |
| uvm vcs/axi4l/a1/vhdl/iferr_error_test | PASS |
| uvm vcs/axi4l/a1/vhdl/iferr_b2b_test | PASS |
| uvm vcs/axi4l/a1/vhdl/iferr_reset_test | PASS |
| uvm vcs/axi4l/d8/sv/iferr_random_test | PASS |
| uvm vcs/axi4l/d8/sv/iferr_error_test | PASS |
| uvm vcs/axi4l/d8/sv/iferr_b2b_test | PASS |
| uvm vcs/axi4l/d8/sv/iferr_reset_test | PASS |
| uvm vcs/axi4l/d8/vhdl/iferr_random_test | PASS |
| uvm vcs/axi4l/d8/vhdl/iferr_error_test | PASS |
| uvm vcs/axi4l/d8/vhdl/iferr_b2b_test | PASS |
| uvm vcs/axi4l/d8/vhdl/iferr_reset_test | PASS |
| uvm vcs/axi4l/d64_a10/sv/iferr_random_test | PASS |
| uvm vcs/axi4l/d64_a10/sv/iferr_error_test | PASS |
| uvm vcs/axi4l/d64_a10/sv/iferr_b2b_test | PASS |
| uvm vcs/axi4l/d64_a10/sv/iferr_reset_test | PASS |
| uvm vcs/axi4l/d64_a10/vhdl/iferr_random_test | PASS |
| uvm vcs/axi4l/d64_a10/vhdl/iferr_error_test | PASS |
| uvm vcs/axi4l/d64_a10/vhdl/iferr_b2b_test | PASS |
| uvm vcs/axi4l/d64_a10/vhdl/iferr_reset_test | PASS |
| uvm vcs/wb/default/sv/iferr_random_test | PASS |
| uvm vcs/wb/default/sv/iferr_error_test | PASS |
| uvm vcs/wb/default/sv/iferr_b2b_test | PASS |
| uvm vcs/wb/default/sv/iferr_reset_test | PASS |
| uvm vcs/wb/default/vhdl/iferr_random_test | PASS |
| uvm vcs/wb/default/vhdl/iferr_error_test | PASS |
| uvm vcs/wb/default/vhdl/iferr_b2b_test | PASS |
| uvm vcs/wb/default/vhdl/iferr_reset_test | PASS |
| uvm vcs/wb/a1/sv/iferr_random_test | PASS |
| uvm vcs/wb/a1/sv/iferr_error_test | PASS |
| uvm vcs/wb/a1/sv/iferr_b2b_test | PASS |
| uvm vcs/wb/a1/sv/iferr_reset_test | PASS |
| uvm vcs/wb/a1/vhdl/iferr_random_test | PASS |
| uvm vcs/wb/a1/vhdl/iferr_error_test | PASS |
| uvm vcs/wb/a1/vhdl/iferr_b2b_test | PASS |
| uvm vcs/wb/a1/vhdl/iferr_reset_test | PASS |
| uvm vcs/wb/d8/sv/iferr_random_test | PASS |
| uvm vcs/wb/d8/sv/iferr_error_test | PASS |
| uvm vcs/wb/d8/sv/iferr_b2b_test | PASS |
| uvm vcs/wb/d8/sv/iferr_reset_test | PASS |
| uvm vcs/wb/d8/vhdl/iferr_random_test | PASS |
| uvm vcs/wb/d8/vhdl/iferr_error_test | PASS |
| uvm vcs/wb/d8/vhdl/iferr_b2b_test | PASS |
| uvm vcs/wb/d8/vhdl/iferr_reset_test | PASS |
| uvm vcs/wb/d64_a10/sv/iferr_random_test | PASS |
| uvm vcs/wb/d64_a10/sv/iferr_error_test | PASS |
| uvm vcs/wb/d64_a10/sv/iferr_b2b_test | PASS |
| uvm vcs/wb/d64_a10/sv/iferr_reset_test | PASS |
| uvm vcs/wb/d64_a10/vhdl/iferr_random_test | PASS |
| uvm vcs/wb/d64_a10/vhdl/iferr_error_test | PASS |
| uvm vcs/wb/d64_a10/vhdl/iferr_b2b_test | PASS |
| uvm vcs/wb/d64_a10/vhdl/iferr_reset_test | PASS |
| uvm-mutant vcs/apb/wr_err_ignored  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| uvm-mutant vcs/apb/rd_err_ignored  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| uvm-mutant vcs/ahb/wr_err_ignored  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| uvm-mutant vcs/ahb/rd_err_ignored  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| uvm-mutant vcs/ahb/error_one_cycle  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| uvm-mutant vcs/axi4l/wr_err_ignored  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| uvm-mutant vcs/axi4l/rd_err_ignored  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| uvm-mutant vcs/axi4l/rresp_from_wr_err  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| uvm-mutant vcs/wb/wr_err_ignored  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| uvm-mutant vcs/wb/rd_err_ignored  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| uvm-mutant vcs/wb/ack_with_err  (killed by iferr_random_test, iferr_error_test, iferr_b2b_test, iferr_reset_test) | PASS |
| formal claude_apb_if_err_syn_data_w8_addr_w2_sv  asserts 15/15 proven, covers 9/9 covered, 0 waived, 0 failing | PASS |
| formal claude_apb_if_err_syn_data_w8_addr_w2_vhdl  asserts 15/15 proven, covers 9/9 covered, 0 waived, 0 failing | PASS |
| formal claude_apb_if_err_syn_default_sv  asserts 15/15 proven, covers 9/9 covered, 0 waived, 0 failing | PASS |
| formal claude_apb_if_err_syn_default_vhdl  (vcf did not complete (rc=-15)) | FAIL |
| formal claude_ahb_if_err_syn_data_w8_addr_w2_sv  asserts 18/18 proven, covers 10/10 covered, 0 waived, 0 failing | PASS |
| formal claude_ahb_if_err_syn_data_w8_addr_w2_vhdl  asserts 18/18 proven, covers 10/10 covered, 0 waived, 0 failing | PASS |
| formal claude_ahb_if_err_syn_default_sv  asserts 18/18 proven, covers 10/10 covered, 0 waived, 0 failing | PASS |
| formal claude_ahb_if_err_syn_default_vhdl  asserts 18/18 proven, covers 10/10 covered, 0 waived, 0 failing | PASS |
| formal claude_axi4l_if_err_syn_data_w8_addr_w2_sv  asserts 23/23 proven, covers 11/11 covered, 0 waived, 0 failing | PASS |
| formal claude_axi4l_if_err_syn_data_w8_addr_w2_vhdl  asserts 23/23 proven, covers 11/11 covered, 0 waived, 0 failing | PASS |
| formal claude_axi4l_if_err_syn_default_sv  asserts 23/23 proven, covers 11/11 covered, 0 waived, 0 failing | PASS |
| formal claude_axi4l_if_err_syn_default_vhdl  asserts 23/23 proven, covers 11/11 covered, 0 waived, 0 failing | PASS |
| formal claude_wb_if_err_syn_data_w8_addr_w2_sv  asserts 15/15 proven, covers 9/9 covered, 0 waived, 0 failing | PASS |
| formal claude_wb_if_err_syn_data_w8_addr_w2_vhdl  asserts 15/15 proven, covers 9/9 covered, 0 waived, 0 failing | PASS |
| formal claude_wb_if_err_syn_default_sv  asserts 15/15 proven, covers 9/9 covered, 0 waived, 0 failing | PASS |
| formal claude_wb_if_err_syn_default_vhdl  asserts 15/15 proven, covers 9/9 covered, 0 waived, 0 failing | PASS |
| mutant apb/wr_err_ignored  (formal killed (a_wr_resp, c_wr_error); sim vcs killed (FAIL [err_unmapped] write word 1 (map 11, err_en 1): response OKAY, expected ERR)) | PASS |
| mutant apb/rd_err_ignored  (formal killed (a_rd_resp, c_rd_error); sim vcs killed (FAIL [err_unmapped] read word 1 (map 11, err_en 1): response OKAY, expected ERRO)) | PASS |
| mutant ahb/wr_err_ignored  (formal killed (a_err_w_first, a_wr_resp, c_wr_error); sim vcs killed (FAIL [err_unmapped] write word 1 (map 11, err_en 1): response OKAY, expected ERR)) | PASS |
| mutant ahb/rd_err_ignored  (formal killed (a_err_r_first, a_rd_resp, c_rd_error); sim vcs killed (FAIL [err_unmapped] read word 1 (map 11, err_en 1): response OKAY, expected ERRO)) | PASS |
| mutant ahb/error_one_cycle  (formal killed (s_error_two_cycle, s_idle_okay, a_err_r_first); sim vcs killed (FAIL [err_unmapped] ERROR response: HRESP = 1 with HREADY = 1 without the HREADY)) | PASS |
| mutant axi4l/wr_err_ignored  (formal killed (a_wr_resp, c_wr_error); sim vcs killed (FAIL [err_unmapped] write word 1 (map 11, err_en 1): response OKAY, expected ERR)) | PASS |
| mutant axi4l/rd_err_ignored  (formal killed (a_rd_resp, c_rd_error); sim vcs killed (FAIL [err_unmapped] read word 1 (map 11, err_en 1): response OKAY, expected ERRO)) | PASS |
| mutant axi4l/rresp_from_wr_err  (formal killed (a_equiv, a_rd_resp); sim vcs killed (FAIL [okay_rw] RRESP x0 (only OKAY / SLVERR) at 110000)) | PASS |
| mutant wb/wr_err_ignored  (formal killed (a_wr_resp, c_wr_error); sim vcs killed (FAIL [err_unmapped] write word 1 (map 11, err_en 1): response OKAY, expected ERR)) | PASS |
| mutant wb/rd_err_ignored  (formal killed (a_rd_resp, c_rd_error); sim vcs killed (FAIL [err_unmapped] read word 1 (map 11, err_en 1): response OKAY, expected ERRO)) | PASS |
| mutant wb/ack_with_err  (formal killed (s_ack_err_excl); sim vcs killed (FAIL [err_unmapped] ACK_O and ERR_O together at 2440000)) | PASS |

### std_regs

Run: `verify_std_regs.py --sim all --coverage --lint --formal --mutants --dc --sta --gls --uvm --jobs 3  (2026-12-21 09:07)`

| Entry | Result |
|---|---|
| lint verilator claude_std_regs_syn/default | PASS |
| lint ghdl claude_std_regs_syn/default | PASS |
| synth yosys claude_std_regs_syn/default (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/default (vhdl) | PASS |
| lint spyglass claude_std_regs_syn_default  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/full | PASS |
| lint ghdl claude_std_regs_syn/full | PASS |
| synth yosys claude_std_regs_syn/full (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/full (vhdl) | PASS |
| lint spyglass claude_std_regs_syn_full  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/nodma | PASS |
| lint ghdl claude_std_regs_syn/nodma | PASS |
| synth yosys claude_std_regs_syn/nodma (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/nodma (vhdl) | PASS |
| lint spyglass claude_std_regs_syn_nodma  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/irq1_level | PASS |
| lint ghdl claude_std_regs_syn/irq1_level | PASS |
| synth yosys claude_std_regs_syn/irq1_level (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/irq1_level (vhdl) | PASS |
| lint spyglass claude_std_regs_syn_irq1_level  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/irq1_sticky | PASS |
| lint ghdl claude_std_regs_syn/irq1_sticky | PASS |
| synth yosys claude_std_regs_syn/irq1_sticky (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/irq1_sticky (vhdl) | PASS |
| lint spyglass claude_std_regs_syn_irq1_sticky  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/irq32_sticky | PASS |
| lint ghdl claude_std_regs_syn/irq32_sticky | PASS |
| synth yosys claude_std_regs_syn/irq32_sticky (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/irq32_sticky (vhdl) | PASS |
| lint spyglass claude_std_regs_syn_irq32_sticky  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/irq32_level | PASS |
| lint ghdl claude_std_regs_syn/irq32_level | PASS |
| synth yosys claude_std_regs_syn/irq32_level (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/irq32_level (vhdl) | PASS |
| lint spyglass claude_std_regs_syn_irq32_level  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/irq32_mixed | PASS |
| lint ghdl claude_std_regs_syn/irq32_mixed | PASS |
| synth yosys claude_std_regs_syn/irq32_mixed (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/irq32_mixed (vhdl) | PASS |
| lint spyglass claude_std_regs_syn_irq32_mixed  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/fa | PASS |
| lint ghdl claude_std_regs_syn/fa | PASS |
| synth yosys claude_std_regs_syn/fa (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/fa (vhdl) | PASS |
| lint spyglass claude_std_regs_syn_fa  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/halt_fe | PASS |
| lint ghdl claude_std_regs_syn/halt_fe | PASS |
| synth yosys claude_std_regs_syn/halt_fe (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/halt_fe (vhdl) | PASS |
| lint spyglass claude_std_regs_syn_halt_fe  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/evt5 | PASS |
| lint ghdl claude_std_regs_syn/evt5 | PASS |
| synth yosys claude_std_regs_syn/evt5 (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/evt5 (vhdl) | PASS |
| lint spyglass claude_std_regs_syn_evt5  (0 finding(s)) | PASS |
| lint verilator claude_std_regs_syn/evt32_miss_hi | PASS |
| lint ghdl claude_std_regs_syn/evt32_miss_hi | PASS |
| synth yosys claude_std_regs_syn/evt32_miss_hi (sv) | PASS |
| synth yosys+ghdl claude_std_regs_syn/evt32_miss_hi (vhdl) | PASS |
| lint spyglass claude_std_regs_syn_evt32_miss_hi  (0 finding(s)) | PASS |
| param-check claude_std_regs_syn IRQ_N=0 | PASS |
| param-check claude_std_regs_syn IRQ_N=33 | PASS |
| param-check claude_std_regs_syn EVT_N=33 | PASS |
| param-check claude_std_regs_syn HAS_DMA=2 | PASS |
| param-check claude_std_regs_syn HAS_FREEZE_ACT=2 | PASS |
| param-check claude_std_regs_syn HAS_HALT=2 | PASS |
| param-check claude_std_regs_syn HAS_FRAME_ERR=2 | PASS |
| dc saed90 claude_std_regs_syn_fifo  cells 329, FFs 50, area 3494.707179, WNS +0.040 ns, dft_drc 0 violations, 50/50 scan-ready | PASS |
| dc saed90 claude_std_regs_syn_full  cells 898, FFs 154, area 10005.811141, WNS +0.010 ns, dft_drc 0 violations, 154/154 scan-ready | PASS |
| dc saed90 claude_std_regs_syn_fifo_vhdl  cells 357, FFs 50, area 3527.884796, WNS +0.010 ns, dft_drc 0 violations, 50/50 scan-ready | PASS |
| dc saed90 claude_std_regs_syn_full_vhdl  cells 888, FFs 154, area 9883.238351, WNS +0.020 ns, dft_drc 0 violations, 154/154 scan-ready | PASS |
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
| sta saed90 claude_std_regs_syn_fifo  setup +0.040 ns, hold +1.020 ns, violators 0 | PASS |
| sta saed90 claude_std_regs_syn_full  setup +0.010 ns, hold +0.940 ns, violators 0 | PASS |
| sta saed90 claude_std_regs_syn_fifo_vhdl  setup +0.010 ns, hold +1.120 ns, violators 0 | PASS |
| sta saed90 claude_std_regs_syn_full_vhdl  setup +0.020 ns, hold +0.920 ns, violators 0 | PASS |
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
| gls saed90 claude_std_regs_syn_fifo | PASS |
| gls saed90 claude_std_regs_syn_full | PASS |
| gls saed90 claude_std_regs_syn_fifo_vhdl | PASS |
| gls saed90 claude_std_regs_syn_full_vhdl | PASS |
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
| formal claude_std_regs_syn_default_sv  asserts 23/23 proven, covers 4/4 covered, 0 waived, 0 failing | PASS |
| formal claude_std_regs_syn_default_vhdl  asserts 23/23 proven, covers 4/4 covered, 0 waived, 0 failing | PASS |
| formal claude_std_regs_syn_irq_n32_sticky_lo21845_sticky_hi32768_has_freeze_act1_has_halt1_has_frame_err1_evt_n32_miss_lo65535_miss_hi65535_sv  asserts 48/48 proven, covers 6/6 covered, 0 waived, 0 failing | PASS |
| formal claude_std_regs_syn_irq_n32_sticky_lo21845_sticky_hi32768_has_freeze_act1_has_halt1_has_frame_err1_evt_n32_miss_lo65535_miss_hi65535_vhdl  asserts 48/48 proven, covers 6/6 covered, 0 waived, 0 failing | PASS |
| formal claude_std_regs_syn_irq_n1_sticky_lo0_sv  asserts 17/17 proven, covers 2/2 covered, 0 waived, 0 failing | PASS |
| formal claude_std_regs_syn_irq_n1_sticky_lo0_vhdl  asserts 17/17 proven, covers 2/2 covered, 0 waived, 0 failing | PASS |
| formal claude_std_regs_syn_has_dma0_evt_n5_miss_lo3_sv  asserts 23/23 proven, covers 5/5 covered, 0 waived, 0 failing | PASS |
| formal claude_std_regs_syn_has_dma0_evt_n5_miss_lo3_vhdl  asserts 23/23 proven, covers 5/5 covered, 0 waived, 0 failing | PASS |
| mutant std_regs/clear_wins  (formal killed (a_irq, a_rd_val, a_set_wins); sim vcs killed (FAIL [tb] 1190000: rd_val @3f4 = 00000000, model 00000008)) | PASS |
| mutant std_regs/ovf_not_pending  (formal killed (a_rd_val); sim vcs killed (FAIL [tb] 18310000: rd_val @3f7 = 00000078, model 00000058)) | PASS |
| mutant std_regs/soft_in_test_mode  (formal killed (a_irq, a_rd_val, a_soft); sim vcs killed (FAIL [tb] 1520000: soft_rst_o 1)) | PASS |
| mutant std_regs/params_writable_ok  (formal killed (a_wr_bad); sim vcs killed (FAIL [tb] 410000: wr_bad 0 @3f2)) | PASS |
| mutant std_regs/strobes_ignored  (formal killed (a_dma, a_err_en, a_freeze); sim vcs killed (FAIL [tb] 1020000: dma_tx_en_o)) | PASS |
| mutant std_regs/evt_mask_ignored  (formal killed (a_evt_en, a_rd_val); sim vcs killed (FAIL [tb] 1870000: evt_en_o ffffffff, model 00000000)) | PASS |
| mutant std_regs/miss_clear_wins  (formal killed (a_rd_val); sim vcs killed (FAIL [tb] 1940000: rd_val @3f9 = 00000000, model ffffffff)) | PASS |
| mutant std_regs/irq_unregistered_en  (formal killed (a_irq); sim vcs killed (FAIL [tb] 2770000: irq_o 1, model 0)) | PASS |
