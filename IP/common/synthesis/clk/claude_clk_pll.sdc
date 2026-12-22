# claude_clk_pll.sdc - constraints of claude_clk_pll, ASIC leaf (.agents/IP_SPEC_clk.md).
#
# Tcl for Design Compiler / PrimeTime. Sourced by the shared IP/common synthesis script
# (IP/common/synthesis/comp/designcompiler/synth.tcl, COMP_SDC) in place of its default
# clock / IO constraints, with the variant's parameters in params ("NOUT=2,MULT=10,TECH=4",
# "-" = defaults; missing ones take the RTL defaults); in a SoC, set the parameters (and the
# instance path) and source it, or copy the lines below. FPGA tools derive their own clocks
# from the PLL primitive.
#
# Sets for the caller: data_in (the data inputs, for its input-to-output check), SCAN_CLK
# (the reference clock port for dft_drc) and ICG_OK (no clock-gating cells here: 0).

foreach {pname pdef} {NOUT 1 CLKIN_PERIOD_PS 10000 MULT 8 DIVIN 1 DIVOUT0 8 DIVOUT1 8 \
                      DIVOUT2 8 DIVOUT3 8} {
    if { ! [info exists $pname] } {
        set $pname $pdef
        if { [info exists params] } { regexp "(?:^|,)${pname}=(\[0-9\]+)" $params -> $pname }
    }
}
if { ! [info exists IO_DELAY] } { set IO_DELAY [expr {0.3 * $CLKIN_PERIOD_PS / 1000.0}] }

# The reference clock at its own period (not the caller's CLK_PERIOD).
set tin [expr {$CLKIN_PERIOD_PS / 1000.0}]
create_clock -name clk_i -period $tin [get_ports clk_i]
set_clock_transition 0.1 [get_clocks clk_i]
set_clock_latency    0.2 [get_clocks clk_i]
set_ideal_network -no_propagate [get_ports clk_i]

# One clock per output, f(clk_o[k]) = f(clk_i) * MULT / (DIVIN * DIVOUT<k>), on the leaf's
# output pin (the leaf is the clock source; clk_o[k] carries it to the port). DC / PT take
# -multiply_by or -divide_by, not both (UID-251): an integer ratio either way is a generated
# clock of clk_i; any other ratio (e.g. MULT 10, DIVOUT 4) is a clock of its own at the exact
# period, which DC refuses on an output port (UID-391) but takes on the pin. PrimeTime
# treats both kinds as synchronous to clk_i (common time zero).
set leaf [get_cells -hier -quiet -filter "full_name =~ *u_leaf"]
set divs [list $DIVOUT0 $DIVOUT1 $DIVOUT2 $DIVOUT3]
for {set k 0} {$k < $NOUT} {incr k} {
    set d [expr {$DIVIN * [lindex $divs $k]}]
    set p [get_pins "[get_object_name $leaf]/clk_o\[$k\]"]
    if { $d % $MULT == 0 } {
        create_generated_clock -name clk_o_$k -source [get_ports clk_i] \
            -divide_by [expr {$d / $MULT}] $p
    } elseif { $MULT % $d == 0 } {
        create_generated_clock -name clk_o_$k -source [get_ports clk_i] \
            -multiply_by [expr {$MULT / $d}] $p
    } else {
        create_clock -name clk_o_$k -period [expr {$tin * $d / double($MULT)}] $p
    }
}

# rst_i / pwrdn_i are asynchronous to every clock, locked_o is asynchronous (the user
# synchronizes it): no timing paths. The delays only keep check_timing's no_input_delay /
# unconstrained-endpoint checks quiet.
set data_in [get_ports {rst_i pwrdn_i}]
set_input_delay $IO_DELAY -clock clk_i $data_in
set_false_path -from $data_in
set_output_delay $IO_DELAY -clock clk_i [get_ports locked_o]
set_false_path -to [get_ports locked_o]

# clk_o is a clock, not data (see claude_clk_gate.sdc).
set_false_path -to [get_ports clk_o*]

# Keep the leaf exactly as instantiated.
set_dont_touch $leaf

set SCAN_CLK clk_i
set ICG_OK   0
