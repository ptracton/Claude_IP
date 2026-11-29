# synth.tcl — Design Compiler synthesis of the master adapters claude_<proto>_mst_if
#
# Usage: dc_shell -f synth.tcl     (normally via verify_mst_if.py --dc; cwd = a work dir)
#
# The caller sets (environment):
#   MST_PDK        PDK tag, used in names only (saed90 | saed32 | saed14 | sky130)
#   MST_LIB        target library .db (worst-case corner)
#   MST_OUT_DIR    output directory: reports/ and netlists/ are written below it
#   MST_PROTOS     protocols (default "apb ahb axi4l wb")
#   MST_LANGS      languages (default "sv vhdl")
#   IP_COMMON_PATH IP/common
#
# Every adapter is synthesized at its RTL default parameters, SV and VHDL.
# Per variant <name> (claude_<proto>_mst_if, VHDL with suffix _vhdl):
#   reports/<name>_area.rpt, _timing.rpt, _qor.rpt, _check_design.rpt, _checks.rpt
#   netlists/<name>.v, .sdf, .sdc  (the .sdc is the constraint set PrimeTime re-applies)
#   netlists/<name>.wlm  SAED only: the wire-load model DC used, for PrimeTime
#   reports/<name>_constraint.rpt  report_constraint -all_violators: the design-rule
#                 sections (max_transition / max_capacitance / max_fanout) must be empty
#                 (max_leakage_power is compile_ultra's unreachable 0 target, not a rule)
#   reports/<name>_dft_drc.rpt  pre-scan dft_drc (synthesis.md "DFT"): "Total violations: 0"
#                 and every flop a valid scan cell; no scan is inserted. "DFT DRC: SKIPPED"
#                 if DFT Compiler is not available.
# _checks.rpt holds the structural checks the runner judges:
#   LATCHES <n>   level-sensitive registers (must be 0)
#   IN2OUT  <n>   combinational paths from a data input to an output (must be 0:
#                 every bus-side and mem_* output is registered, spec "Timing")

proc need_env { name } {
    if { ! [info exists ::env($name)] || $::env($name) eq "" } {
        puts "ERROR: $name environment variable not set"
        exit 1
    }
    return $::env($name)
}

set PDK     [need_env MST_PDK]
set LIB     [need_env MST_LIB]
set OUT_DIR [need_env MST_OUT_DIR]
set COMMON  [need_env IP_COMMON_PATH]
set PROTOS  [expr {[info exists env(MST_PROTOS)] ? $env(MST_PROTOS) : "apb ahb axi4l wb"}]
set LANGS   [expr {[info exists env(MST_LANGS)]  ? $env(MST_LANGS)  : "sv vhdl"}]

if { ! [file exists $LIB] } {
    puts "ERROR: library not found: $LIB"
    exit 1
}
puts "Design Compiler: master adapters"
puts "  PDK      : $PDK"
puts "  Library  : $LIB"
puts "  Protocols: $PROTOS"
puts "  Languages: $LANGS"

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
# Constraints (as bus_matrix and sram)
# =========================================================================
# 100 MHz bus clock. The adapter sits between an initiator and a bus slave on
# the same clock; each external block gets 30 % of the period on its side of
# every port.
set CLK_PERIOD 10.0
set IO_DELAY   [expr {0.3 * $CLK_PERIOD}]
set MAX_FANOUT 16

# SAED90/32/14 wire-load models (same names in all three libraries). DC's
# automatic area-based selection is not reproduced by PrimeTime reading the
# netlist, so DC and PT disagreed on net loads (SAED32: max_capacitance
# violations in PT only). As the sram: one model, top mode, chosen from the
# area after the first compile, written next to the netlist for PT.
# SKY130's library has a single model and keeps it.
set SAED [string match "saed*" $PDK]
set WLM_NAMES {8000 16000 35000 70000 140000 280000 540000 1000000 2000000 4000000 8000000}

array set CLK_PORT { apb PCLK    ahb HCLK    axi4l ACLK    wb CLK_I }
array set RST_PORT { apb PRESETn ahb HRESETn axi4l ARESETn wb RST_I }

proc synth_variant { proto lang } {
    global CLK_PERIOD IO_DELAY MAX_FANOUT CLK_PORT RST_PORT RPT_DIR NET_DIR SAED WLM_NAMES PDK
    set top  "claude_${proto}_mst_if"
    set name "${top}[expr {$lang eq "vhdl" ? "_vhdl" : ""}]"
    puts "\n=========================================="
    puts "Synthesizing: $name"
    puts "=========================================="

    if { $lang eq "sv" } {
        set ok [analyze -format sverilog [list "${top}.sv"]]
    } else {
        set ok [analyze -format vhdl [list "${top}.vhd"]]
    }
    if { ! $ok } { puts "ERROR: analyze $name failed"; exit 1 }
    if { ! [elaborate $top] } { puts "ERROR: elaborate $name failed"; exit 1 }
    current_design $top
    if { ! [link] } { puts "ERROR: link $name failed"; exit 1 }

    set clk $CLK_PORT($proto)
    set rst $RST_PORT($proto)
    create_clock -name clk -period $CLK_PERIOD [get_ports $clk]
    set_clock_transition 0.1 [get_clocks clk]
    set_clock_latency    0.2 [get_clocks clk]
    set data_in [remove_from_collection [all_inputs] [get_ports $clk]]
    set_input_delay  $IO_DELAY -clock clk $data_in
    set_output_delay $IO_DELAY -clock clk [all_outputs]
    # Clock and synchronous reset fan out to every flop: ideal networks, so the
    # wire-load model does not put a huge interconnect delay on them (timer).
    # -no_propagate: only the port nets. By default the ideal attribute also
    # propagates through combinational logic, so the payload registers' load
    # enable (derived from the synchronous reset) was ideal too, DC left its
    # fan-out of ~36 unbuffered, and PrimeTime reported max_capacitance on it.
    set_ideal_network -no_propagate [get_ports $clk]
    set_ideal_network -no_propagate [get_ports $rst]
    set_max_fanout $MAX_FANOUT [current_design]
    set_cost_priority -delay
    if { $SAED } {
        set_app_var auto_wire_load_selection false
        set_wire_load_mode top
        set_wire_load_model -name [lindex $WLM_NAMES 0]
    }

    # Constraints as specified, for PrimeTime to re-apply to this netlist.
    write_sdc "${NET_DIR}/${name}.sdc"

    # SAED32, synthesis only (set after write_sdc, so PrimeTime signs off
    # against the library's own pin limits): its input pins have a capacitance
    # range (e.g. AO22X1 A1 0.349 / 0.522 fF). DC sizes against the nominal
    # value, PrimeTime checks max_capacitance against the top of the range, so
    # nets DC thought legal came out ~1.5x over the 8 / 16 fF pin limits in PT.
    # A design-wide 5 fF in DC (8 fF / 1.5, rounded down) keeps every net within
    # the smallest pin limit at the worst-case pin capacitance.
    if { $PDK eq "saed32" } {
        set_max_capacitance 5.0 [current_design]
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

    # Scan readiness (synthesis.md "DFT", Claude_IP.md "Design-for-Test Rule"):
    # pre-scan dft_drc, no scan inserted (the netlist stays non-scan for
    # gate-level simulation and STA). The adapters have no test_mode_i /
    # scan_en_i (IP_SPEC_mem_bus.md "DFT": no clock, reset or memory logic of
    # their own), so the only test signal is the clock as the scan clock. The
    # reset is synchronous, i.e. data in front of the scan mux, not a DFT reset.
    # No DFT Compiler license: the report says SKIPPED and the runner reports it.
    set dft_rpt ${RPT_DIR}/${name}_dft_drc.rpt
    if { [catch {
        set_scan_configuration -style multiplexed_flip_flop
        set_dft_signal -view existing_dft -type ScanClock -port $clk -timing {45 55}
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

foreach lang $LANGS {
    foreach proto $PROTOS {
        synth_variant $proto $lang
    }
}

puts "\n=========================================="
puts "Synthesis complete ($PDK)"
puts "=========================================="
exit 0
