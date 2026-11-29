# synth.tcl - Design Compiler synthesis of the claude stream components
# (claude_skid_buffer; claude_fifo_stream and claude_stream_fmt join later)
#
# Usage: dc_shell -f synth.tcl     (normally via verify_stream.py --dc; cwd = a work dir)
#
# The caller sets (environment):
#   STR_PDK        PDK tag, used in names only (saed90 | saed32 | saed14 | sky130)
#   STR_LIB        target library .db (worst-case corner)
#   STR_OUT_DIR    output directory: reports/ and netlists/ are written below it
#   STR_VARIANTS   space-separated variants <name>|<top>|<lang>|<params>, e.g.
#                  "claude_skid_buffer_dw128|claude_skid_buffer|sv|DW=128"
#                  (<params> "-" = RTL defaults; comma-separated otherwise)
#   IP_COMMON_PATH IP/common
#
# Each variant is elaborated with its parameters and renamed to <name>, so the
# netlist module is <name> (the gate-level bench instantiates it by that name).
# Per variant:
#   reports/<name>_area.rpt, _timing.rpt, _qor.rpt, _check_design.rpt, _checks.rpt
#   netlists/<name>.v, .sdf, .sdc  (the .sdc is the constraint set PrimeTime re-applies)
#   netlists/<name>.wlm  SAED only: the wire-load model DC used, for PrimeTime
#   reports/<name>_constraint.rpt  report_constraint -all_violators: the design-rule
#                 sections (max_transition / max_capacitance / max_fanout) must be empty
#   reports/<name>_dft_drc.rpt  pre-scan dft_drc (synthesis.md "DFT"): "Total violations: 0"
#                 and every flop a valid scan cell; no scan is inserted. "DFT DRC: SKIPPED"
#                 if DFT Compiler is not available.
# _checks.rpt holds the structural checks the runner judges:
#   LATCHES <n>   level-sensitive registers (must be 0)
#   IN2OUT  <n>   combinational paths from a data input to an output (must be 0:
#                 REG = 1 cuts every path, IP_SPEC_skid_buffer.md "Properties")

proc need_env { name } {
    if { ! [info exists ::env($name)] || $::env($name) eq "" } {
        puts "ERROR: $name environment variable not set"
        exit 1
    }
    return $::env($name)
}

set PDK      [need_env STR_PDK]
set LIB      [need_env STR_LIB]
set OUT_DIR  [need_env STR_OUT_DIR]
set COMMON   [need_env IP_COMMON_PATH]
set VARIANTS [need_env STR_VARIANTS]

if { ! [file exists $LIB] } {
    puts "ERROR: library not found: $LIB"
    exit 1
}
puts "Design Compiler: claude stream components"
puts "  PDK      : $PDK"
puts "  Library  : $LIB"
puts "  Variants : $VARIANTS"

set_app_var hdlin_vhdl_std    2008
set_app_var synthetic_library dw_foundation.sldb
set_app_var target_library    $LIB
set_app_var link_library      [list * $LIB dw_foundation.sldb]
set_app_var search_path [list "$COMMON/design/rtl/verilog" "$COMMON/design/rtl/vhdl"]

suppress_message "WARNI*"
suppress_message "INFOI*"

set RPT_DIR "$OUT_DIR/reports"
set NET_DIR "$OUT_DIR/netlists"
file mkdir $RPT_DIR
file mkdir $NET_DIR

# =========================================================================
# Constraints (as the master adapters, bus_matrix and sram)
# =========================================================================
# 100 MHz. The cell sits between two blocks on the same clock; each gets 30 %
# of the period on its side of every port.
set CLK_PERIOD 10.0
set IO_DELAY   [expr {0.3 * $CLK_PERIOD}]
set MAX_FANOUT 16

# SAED wire-load models: one model, top mode, chosen from the area after the
# first compile and written next to the netlist for PrimeTime (as the master
# adapters; see IP/common/synthesis/mst_if/designcompiler/synth.tcl).
set SAED [string match "saed*" $PDK]
set WLM_NAMES {8000 16000 35000 70000 140000 280000 540000 1000000 2000000 4000000 8000000}

proc synth_variant { name top lang params } {
    global CLK_PERIOD IO_DELAY MAX_FANOUT RPT_DIR NET_DIR SAED WLM_NAMES PDK
    puts "\n=========================================="
    puts "Synthesizing: $name ($top, $lang, $params)"
    puts "=========================================="

    if { $lang eq "sv" } {
        set ok [analyze -format sverilog [list "${top}.sv"]]
    } else {
        set ok [analyze -format vhdl [list "${top}.vhd"]]
    }
    if { ! $ok } { puts "ERROR: analyze $name failed"; exit 1 }
    if { $params eq "-" } {
        set ok [elaborate $top]
    } else {
        set ok [elaborate $top -parameters $params]
    }
    if { ! $ok } { puts "ERROR: elaborate $name failed"; exit 1 }
    # The elaborated design is named after the top (plus the parameters);
    # rename it so the netlist module is the variant name.
    set des [get_object_name [index_collection [get_designs ${top}*] 0]]
    current_design $des
    if { $des ne $name } {
        rename_design $des $name
        current_design $name
    }
    if { ! [link] } { puts "ERROR: link $name failed"; exit 1 }

    create_clock -name clk -period $CLK_PERIOD [get_ports clk]
    set_clock_transition 0.1 [get_clocks clk]
    set_clock_latency    0.2 [get_clocks clk]
    set data_in [remove_from_collection [all_inputs] [get_ports clk]]
    set_input_delay  $IO_DELAY -clock clk $data_in
    set_output_delay $IO_DELAY -clock clk [all_outputs]
    # Clock and synchronous reset: ideal port nets only (-no_propagate, as the
    # master adapters: the load enables derived from the reset stay real nets).
    set_ideal_network -no_propagate [get_ports clk]
    set_ideal_network -no_propagate [get_ports rst_n]
    set_max_fanout $MAX_FANOUT [current_design]
    set_cost_priority -delay
    if { $SAED } {
        set_app_var auto_wire_load_selection false
        set_wire_load_mode top
        set_wire_load_model -name [lindex $WLM_NAMES 0]
    }

    # Constraints as specified, for PrimeTime to re-apply to this netlist.
    write_sdc "${NET_DIR}/${name}.sdc"

    # SAED32, synthesis only (after write_sdc): pin-capacitance ranges make
    # PrimeTime see ~1.5x the load DC sized for (reference_saed32_drv_mismatch).
    if { $PDK eq "saed32" } {
        set_max_capacitance 5.0 [current_design]
    }
    # SKY130, synthesis only: DC closed the library's 1.5 ns max_transition
    # without margin and left a load-enable net (fan-out 17) at 1.53 ns in the
    # VHDL variants (2026-11-29). A 5 % margin (1.42 ns) in DC; PrimeTime signs
    # off against the library limit (cf. the sram's SKY130 max_capacitance derate).
    if { $PDK eq "sky130" } {
        set_max_transition 1.42 [current_design]
    }

    compile_ultra -no_autoungroup
    if { $SAED } {
        redirect -variable area_txt { report_area }
        regexp {Total cell area:\s+([0-9.]+)} $area_txt -> area
        set wlm [lindex $WLM_NAMES end]
        foreach w $WLM_NAMES {
            if { $area <= $w } { set wlm $w; break }
        }
        puts "Wire-load model: $wlm (cell area $area)"
        set_wire_load_model -name $wlm
        set fh [open "${NET_DIR}/${name}.wlm" w]
        puts $fh $wlm
        close $fh
    }
    compile_ultra -no_autoungroup -incremental

    redirect -file ${RPT_DIR}/${name}_area.rpt         { report_area -hier }
    redirect -file ${RPT_DIR}/${name}_timing.rpt       { report_timing -max_paths 10 }
    redirect -file ${RPT_DIR}/${name}_qor.rpt          { report_qor }
    redirect -file ${RPT_DIR}/${name}_check_design.rpt { check_design -summary }
    redirect -file ${RPT_DIR}/${name}_constraint.rpt   { report_constraint -all_violators }

    # Structural checks (see the header).
    set latches [sizeof_collection [all_registers -level_sensitive]]
    set in2out  [sizeof_collection [get_timing_paths -from $data_in -to [all_outputs] \
                                                     -max_paths 100]]
    set fh [open ${RPT_DIR}/${name}_checks.rpt w]
    puts $fh "LATCHES $latches"
    puts $fh "IN2OUT  $in2out"
    close $fh
    puts "Checks: latches $latches, input-to-output paths $in2out"

    # Scan readiness (synthesis.md "DFT"): pre-scan dft_drc, no scan inserted.
    # The cell has no test_mode_i / scan_en_i (IP_SPEC_skid_buffer.md "DFT"), so
    # the only test signal is the clock as the scan clock; the reset is
    # synchronous (data in front of the scan mux).
    set dft_rpt ${RPT_DIR}/${name}_dft_drc.rpt
    if { [catch {
        set_scan_configuration -style multiplexed_flip_flop
        set_dft_signal -view existing_dft -type ScanClock -port clk -timing {45 55}
        create_test_protocol
        redirect -file $dft_rpt { dft_drc -verbose }
    } dft_err] } {
        set fh [open $dft_rpt w]
        puts $fh "DFT DRC: SKIPPED ($dft_err)"
        close $fh
        puts "DFT DRC: SKIPPED ($dft_err)"
    }

    write -format verilog -hier -o "${NET_DIR}/${name}.v"
    write_sdf "${NET_DIR}/${name}.sdf"
    puts "Wrote ${NET_DIR}/${name}.v"

    remove_design -all
}

foreach v $VARIANTS {
    lassign [split $v "|"] name top lang params
    synth_variant $name $top $lang $params
}

puts "\n=========================================="
puts "Synthesis complete ($PDK)"
puts "=========================================="
exit 0
