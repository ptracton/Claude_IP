# claude_clk_gate.sdc - constraints of claude_clk_gate (.agents/IP_SPEC_clk.md).
#
# Tcl for Design Compiler / PrimeTime. Sourced by the shared IP/common synthesis script
# (IP/common/synthesis/comp/designcompiler/synth.tcl, COMP_SDC) in place of its default
# clock / IO constraints, with CLK_PERIOD and IO_DELAY set by the caller; in a SoC, source
# it with the SoC's own values or copy the lines below with the instance path.
#
# Sets for the caller: data_in (the data inputs, for its input-to-output check), SCAN_CLK
# (the scan clock port for dft_drc) and ICG_OK (library clock-gating cells are not counted
# as latches).

if { ! [info exists CLK_PERIOD] } { set CLK_PERIOD 10.0 }
if { ! [info exists IO_DELAY] }   { set IO_DELAY [expr {0.3 * $CLK_PERIOD}] }

# Root clock and the gated clock: clk_o is clk_i through the gate (same waveform).
create_clock -name clk_i -period $CLK_PERIOD [get_ports clk_i]
set_clock_transition 0.1 [get_clocks clk_i]
set_clock_latency    0.2 [get_clocks clk_i]
create_generated_clock -name clk_o -source [get_ports clk_i] -combinational [get_ports clk_o]
set_ideal_network -no_propagate [get_ports clk_i]

# en_i / te_i come from flops on the ungated clk_i (sideband rule 2): launched at the rising
# edge, they must meet the gate's setup to the next rising edge (the library clock-gating
# cell's own setup / hold arcs; set_clock_gating_check covers a discrete gate).
set data_in [get_ports {en_i te_i}]
set_input_delay $IO_DELAY -clock clk_i $data_in
set_clock_gating_check -setup 0.1 -hold 0.1

# clk_o is a clock, not data: no output delay; its timing is the clock latency at its sinks
# (in a SoC: the gated flops; clock-tree synthesis balances it). The port is not a data
# endpoint, so the path to it is excluded (check_timing would report it unconstrained).
set_false_path -to [get_ports clk_o]

# Keep the technology cell exactly as instantiated (leaf instance u_cell).
set_dont_touch [get_cells -hier -quiet -filter "full_name =~ *u_cell"]

set SCAN_CLK clk_i
set ICG_OK   1
