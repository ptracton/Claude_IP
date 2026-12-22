# claude_clk_mux2.sdc - constraints of claude_clk_mux2 (.agents/IP_SPEC_clk.md).
#
# Tcl for Design Compiler / PrimeTime. Sourced by the shared IP/common synthesis script
# (IP/common/synthesis/comp/designcompiler/synth.tcl, COMP_SDC) in place of its default
# clock / IO constraints, with CLK_PERIOD and IO_DELAY set by the caller (the same period for
# both clocks here; in a SoC, use each clock's own period and the instance path).
#
# Sets for the caller: data_in (the data inputs, for its input-to-output check), SCAN_CLK
# (both functional clocks, the dft_drc scan clocks) and ICG_OK (the two side gates are
# library clock-gating cells: not counted as latches).

if { ! [info exists CLK_PERIOD] } { set CLK_PERIOD 10.0 }
if { ! [info exists IO_DELAY] }   { set IO_DELAY [expr {0.3 * $CLK_PERIOD}] }

# The two clocks are unrelated; the test clock reaches clk_o only in test mode.
create_clock -name clk0_i     -period $CLK_PERIOD [get_ports clk0_i]
create_clock -name clk1_i     -period $CLK_PERIOD [get_ports clk1_i]
create_clock -name test_clk_i -period $CLK_PERIOD [get_ports test_clk_i]
set_clock_transition 0.1 [get_clocks {clk0_i clk1_i test_clk_i}]
set_clock_latency    0.2 [get_clocks {clk0_i clk1_i test_clk_i}]
set_ideal_network -no_propagate [get_ports {clk0_i clk1_i test_clk_i}]
set_clock_groups -asynchronous -group clk0_i -group clk1_i -group test_clk_i

# clk_o carries either clock (never both: the side handshake), each through its gate.
create_generated_clock -name clk_o_0 -source [get_ports clk0_i] -master_clock clk0_i \
    -combinational [get_ports clk_o]
create_generated_clock -name clk_o_1 -source [get_ports clk1_i] -master_clock clk1_i \
    -combinational -add [get_ports clk_o]
set_clock_groups -physically_exclusive -group clk_o_0 -group clk_o_1

# Functional mode: the test bypass is off.
set_case_analysis 0 [get_ports test_mode_i]

# Each reset comes from its own domain's reset synchronizer. sel_i is asynchronous to both
# clocks (each side's enable chain synchronizes it): no timing path from it (the input delay
# only keeps check_timing's no_input_delay quiet).
set data_in [get_ports {rst0_n rst1_n sel_i test_mode_i}]
set_input_delay $IO_DELAY -clock clk0_i [get_ports rst0_n]
set_input_delay $IO_DELAY -clock clk1_i [get_ports rst1_n]
set_input_delay $IO_DELAY -clock clk0_i [get_ports sel_i]
set_false_path -from [get_ports sel_i]

# The side gates: enables from their own clock's flops (setup / hold to the rising edge).
set_clock_gating_check -setup 0.1 -hold 0.1

# clk_o is a clock, not data (see claude_clk_gate.sdc). sel_o is a clk1_i-domain status
# flop, read through a synchronizer by its user.
set_false_path -to [get_ports clk_o]
set_output_delay $IO_DELAY -clock clk1_i [get_ports sel_o]

# Keep the technology cells exactly as instantiated (leaf instances u_cell).
set_dont_touch [get_cells -hier -quiet -filter "full_name =~ *u_cell"]

set SCAN_CLK {clk0_i clk1_i}
set ICG_OK   1
