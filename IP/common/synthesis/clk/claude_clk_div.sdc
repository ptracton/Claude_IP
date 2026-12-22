# claude_clk_div.sdc - constraints of claude_clk_div (.agents/IP_SPEC_clk.md).
#
# Tcl for Design Compiler / PrimeTime. Sourced by the shared IP/common synthesis script
# (IP/common/synthesis/comp/designcompiler/synth.tcl, COMP_SDC) in place of its default
# clock / IO constraints, with CLK_PERIOD and IO_DELAY set by the caller and the variant's
# parameters in params ("N=3,TECH=4", "-" = defaults); in a SoC, set N (and the instance
# path) and source it, or copy the lines below.
#
# Sets for the caller: data_in (the data inputs, for its input-to-output check), SCAN_CLK
# (the scan clock port for dft_drc) and ICG_OK (no clock-gating cells here: 0).

if { ! [info exists CLK_PERIOD] } { set CLK_PERIOD 10.0 }
if { ! [info exists IO_DELAY] }   { set IO_DELAY [expr {0.3 * $CLK_PERIOD}] }
if { ! [info exists N] } {
    set N 2
    if { [info exists params] } { regexp {(?:^|,)N=([0-9]+)} $params -> N }
}

create_clock -name clk_i -period $CLK_PERIOD [get_ports clk_i]
set_clock_transition 0.1 [get_clocks clk_i]
set_clock_latency    0.2 [get_clocks clk_i]
set_ideal_network -no_propagate [get_ports clk_i]

# The divided clock: rises with edge 1 of clk_i, falls with edge N + 1 (a rising edge for
# even N, a falling edge for odd N: the half-period copy), rises again with edge 2N + 1.
# N = 1: clk_o is clk_i.
if { $N > 1 } {
    create_generated_clock -name clk_o -source [get_ports clk_i] \
        -edges [list 1 [expr {$N + 1}] [expr {2 * $N + 1}]] [get_ports clk_o]
} else {
    create_generated_clock -name clk_o -source [get_ports clk_i] -combinational \
        [get_ports clk_o]
}

# Functional mode: the test bypass (clk_o = clk_i through the mux cell) is off.
set_case_analysis 0 [get_ports test_mode_i]

# rst_n comes from the clk_i domain's reset synchronizer.
set data_in [get_ports {rst_n test_mode_i}]
set_input_delay $IO_DELAY -clock clk_i [get_ports rst_n]

# clk_o is a clock, not data: no output delay; its timing is the clock latency at its sinks
# (in a SoC: the flops of the divided domain; clock-tree synthesis balances it). The port is
# not a data endpoint, so the path to it is excluded.
set_false_path -to [get_ports clk_o]

# Keep the technology cells exactly as instantiated (leaf instances u_cell).
set_dont_touch [get_cells -hier -quiet -filter "full_name =~ *u_cell"]

set SCAN_CLK clk_i
set ICG_OK   0
