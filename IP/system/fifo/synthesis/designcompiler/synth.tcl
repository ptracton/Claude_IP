# synth.tcl - Design Compiler synthesis of the FIFO register IP (fifo_sync_<proto>, Step 10)
#
# Usage: dc_shell -f synth.tcl     (normally via synthesis/run_vendor_synth.py --dc;
#                                   cwd = a work dir)
#
# Spec: .agents/IP_SPEC_fifo.md (decision D-F12: the netlist matrix); step rules:
# .agents/synthesis.md. Derived from the shared IP/common/synthesis/comp/designcompiler/
# synth.tcl (same environment, same report names, so the shared judges of
# verify_mst_if.py / verify_comp.py read them), with the rules of a new IP added:
#   - per-protocol clock / reset ports (PCLK / PRESETn, HCLK / HRESETn, ACLK / ARESETn,
#     CLK_I / RST_I), taken from the top's name fifo_sync_<proto>
#   - IP boundary budgets: 40 % of the period on every input and output port
#   - DFT: test_mode_i / scan_en_i held at 0 by set_case_analysis in the SDC (functional
#     STA); dft_drc with test_mode_i Constant 1, scan_en_i ScanEnable and the clock as
#     ScanClock; no scan inserted
#   - clock gating level 1: latch-based gates, minimum width 4, control point before,
#     test control scan_enable; the gates' test-enable pins are driven by
#     scan_en_i | test_mode_i (one OR at the top); report _clock_gating.rpt
#
# The caller sets (environment):
#   COMP_PDK       PDK tag (saed90 | saed32 | saed14 | sky130)
#   COMP_LIB       target library .db (worst-case corner)
#   COMP_MACROS    optional: SRAM macro .db files (MEM_STYLE 2), linked after the cells
#   COMP_OUT_DIR   output directory: reports/ and netlists/ are written below it
#   COMP_VARIANTS  space-separated <name>|<top>|<lang>|<params>|<files> (as the comp script)
#   COMP_IN2OUT_OK optional allow-list of intended input-to-output paths (as the comp script)
#   COMP_TIMING_PASSES optional extra incremental compiles while setup fails (as the comp
#                  script)
#   IP_COMMON_PATH IP/common
#
# Per variant:
#   reports/<name>_area.rpt, _timing.rpt, _qor.rpt, _check_design.rpt, _constraint.rpt,
#           _checks.rpt (LATCHES / IN2OUT / IN2OUT_OK / ICG), _dft_drc.rpt,
#           _clock_gating.rpt, _macro_nets.rpt, _in2out.rpt (with an allow-list)
#   netlists/<name>.v, .sdf, .sdc, .wlm (SAED)
# LATCHES counts level-sensitive registers that are not clock-gating latches (a library
# without integrated gates gets discrete latch gates; those are the gating style, not
# design latches). ICG is the number of clock gates (SNPS_CLOCK_GATE instances).

proc need_env { name } {
    if { ! [info exists ::env($name)] || $::env($name) eq "" } {
        puts "ERROR: $name environment variable not set"
        exit 1
    }
    return $::env($name)
}

set PDK      [need_env COMP_PDK]
set LIB      [need_env COMP_LIB]
set OUT_DIR  [need_env COMP_OUT_DIR]
set COMMON   [need_env IP_COMMON_PATH]
set VARIANTS [need_env COMP_VARIANTS]
set MACROS   [expr {[info exists ::env(COMP_MACROS)] ? $::env(COMP_MACROS) : ""}]
foreach m [concat [list $LIB] $MACROS] {
    if { ! [file exists $m] } {
        puts "ERROR: library not found: $m"
        exit 1
    }
}
puts "Design Compiler: fifo_sync_<proto>"
puts "  PDK      : $PDK"
puts "  Library  : $LIB"
puts "  Macros   : [llength $MACROS] .db"
puts "  Variants : [llength $VARIANTS]"

set_app_var hdlin_vhdl_std    2008
set_app_var synthetic_library dw_foundation.sldb
set_app_var target_library    $LIB
set_app_var link_library      [concat [list * $LIB] $MACROS [list dw_foundation.sldb]]

suppress_message "WARNI*"
suppress_message "INFOI*"

set RPT_DIR "$OUT_DIR/reports"
set NET_DIR "$OUT_DIR/netlists"
file mkdir $RPT_DIR
file mkdir $NET_DIR

# =========================================================================
# Constraints
# =========================================================================
# 100 MHz bus clock. IP boundary budgets (synthesis.md, new IP): 40 % of the period on
# every port, so a SoC connects two IPs with 20 % margin.
set CLK_PERIOD 10.0
set IO_DELAY   [expr {0.4 * $CLK_PERIOD}]
set MAX_FANOUT 16

array set CLK_PORT { apb PCLK    ahb HCLK    axi4l ACLK    wb CLK_I }
array set RST_PORT { apb PRESETn ahb HRESETn axi4l ARESETn wb RST_I }

# SAED wire-load models: one model, top mode, chosen from the logic area (without
# macros) after the first compile and written next to the netlist for PrimeTime.
set SAED [string match "saed*" $PDK]
set WLM_NAMES {8000 16000 35000 70000 140000 280000 540000 1000000 2000000 4000000 8000000}

# Two-input OR of the clock gates' test enable, per library.
array set OR2_CELL {
    saed90 OR2X1
    saed32 OR2X1_RVT
    saed14 SAEDRVT14_OR2_1
    sky130 sky130_fd_sc_hd__or2_1
}

proc in2out_allowed { name } {
    if { ! [info exists ::env(COMP_IN2OUT_OK)] } { return {} }
    foreach v $::env(COMP_IN2OUT_OK) {
        set i [string first "|" $v]
        if { [string range $v 0 [expr {$i - 1}]] eq $name } {
            return [split [string range $v [expr {$i + 1}] end] ";"]
        }
    }
    return {}
}

proc timing_passes { name } {
    if { ! [info exists ::env(COMP_TIMING_PASSES)] } { return 0 }
    foreach v $::env(COMP_TIMING_PASSES) {
        lassign [split $v "|"] n k
        if { $n eq $name } { return $k }
    }
    return 0
}

# Clock-gating cells of the current design (integrated gates, or DC's discrete latch
# gates), leaf cells only.
proc icg_cells {} {
    return [get_cells -hier -quiet -filter "is_hierarchical == false && clock_gating_logic == true"]
}

# Drive every clock gate's test-enable pin from scan_en_i | test_mode_i (synthesis.md,
# IP_SPEC_sideband.md "Idle / clock gating": gates forced on in shift and in test mode).
# compile -gate_clock leaves the TE port of each gate (SNPS_CLOCK_GATE_* wrappers inside the
# submodules) unconnected without scan insertion: one OR cell at the top drives them all,
# connect_pin creates the ports down the hierarchy. Returns the number of TE pins.
proc hookup_clock_gate_te { lib_cell } {
    set gates [get_cells -hier -quiet -filter "ref_name =~ SNPS_CLOCK_GATE*"]
    if { [sizeof_collection $gates] == 0 } { return 0 }
    set te [get_pins -quiet -of_objects $gates -filter "full_name =~ */TE"]
    if { [sizeof_collection $te] == 0 } { return 0 }
    set lc [get_lib_cells -quiet */$lib_cell]
    if { [sizeof_collection $lc] == 0 } {
        puts "ERROR: OR cell $lib_cell not in the target library"
        exit 1
    }
    create_cell u_cg_te_or $lc
    set in_pins [get_pins -of_objects [get_cells u_cg_te_or] -filter "pin_direction == in"]
    set out_pin [get_pins -of_objects [get_cells u_cg_te_or] -filter "pin_direction == out"]
    # An unused port (scan_en_i: nothing in the RTL reads it) has no net after compile.
    set k 0
    foreach port {scan_en_i test_mode_i} {
        set n [get_nets -quiet -of_objects [get_ports $port]]
        if { [sizeof_collection $n] == 0 } {
            create_net ${port}_net
            connect_net ${port}_net [get_ports $port]
            set n [get_nets ${port}_net]
        }
        connect_net [index_collection $n 0] [index_collection $in_pins $k]
        incr k
    }
    # compile ties each TE pin to a constant (scan disabled); free them first.
    foreach_in_collection p $te {
        set n [get_nets -quiet -of_objects $p]
        if { [sizeof_collection $n] > 0 } {
            disconnect_net [index_collection $n 0] $p
        }
    }
    if { ! [connect_pin -from $out_pin -to $te -port_name cg_te] } {
        puts "ERROR: clock-gate test-enable hookup failed"
        exit 1
    }
    return [sizeof_collection $te]
}

proc synth_variant { name top lang params files } {
    global CLK_PERIOD IO_DELAY MAX_FANOUT RPT_DIR NET_DIR SAED WLM_NAMES PDK
    global CLK_PORT RST_PORT OR2_CELL
    regexp {fifo_sync_(\w+)} $top -> proto
    set clk $CLK_PORT($proto)
    set rst $RST_PORT($proto)
    puts "\n=========================================="
    puts "Synthesizing: $name ($top, $lang, $params; clock $clk)"
    puts "=========================================="

    set ok 1
    foreach f $files {
        if { [string match "*.vhd" $f] } {
            set ok [expr {$ok && [analyze -format vhdl [list $f]]}]
        } else {
            set ok [expr {$ok && [analyze -format sverilog [list $f]]}]
        }
    }
    if { ! $ok } { puts "ERROR: analyze $name failed"; exit 1 }
    if { $params eq "-" } {
        set ok [elaborate $top]
    } else {
        set ok [elaborate $top -parameters $params]
    }
    if { ! $ok } { puts "ERROR: elaborate $name failed"; exit 1 }
    set des [get_object_name [index_collection [get_designs ${top}*] 0]]
    current_design $des
    if { $des ne $name } {
        rename_design $des $name
        current_design $name
    }
    if { ! [link] } { puts "ERROR: link $name failed"; exit 1 }

    create_clock -name clk -period $CLK_PERIOD [get_ports $clk]
    set_clock_transition 0.1 [get_clocks clk]
    set_clock_latency    0.2 [get_clocks clk]
    set data_in [remove_from_collection [all_inputs] [get_ports $clk]]
    set_input_delay  $IO_DELAY -clock clk $data_in
    set_output_delay $IO_DELAY -clock clk [all_outputs]
    # Functional mode (DFT rule): STA and synthesis see the test ports at 0.
    set_case_analysis 0 [get_ports {test_mode_i scan_en_i}]
    set_ideal_network -no_propagate [get_ports $clk]
    set_ideal_network -no_propagate [get_ports $rst]
    set_max_fanout $MAX_FANOUT [current_design]
    # The bus interface passes its write data straight through (assign wr_data = PWDATA):
    # without buffers on feedthroughs DC cannot split the port net, whose loads sit in the
    # regfile and the core, and max_fanout stays violated (SKY130, PWDATA, 2026-12-09).
    set_fix_multiple_port_nets -feedthroughs [get_designs *]
    set_cost_priority -delay
    if { $SAED } {
        set_app_var auto_wire_load_selection false
        set_wire_load_mode top
        set_wire_load_model -name [lindex $WLM_NAMES 0]
    }

    write_sdc "${NET_DIR}/${name}.sdc"

    if { $PDK eq "saed32" } {
        set_max_capacitance 4.9 [current_design]
    }
    if { $PDK eq "sky130" } {
        set_max_transition 1.42 [current_design]
    }

    # DFT signals before compile: the clock gates' test pins are hooked to the ScanEnable
    # port by compile -gate_clock (moved behind scan_en_i | test_mode_i afterwards).
    set dft_ok [expr {! [catch {
        set_scan_configuration -style multiplexed_flip_flop
        set_dft_signal -view existing_dft -type ScanClock -port $clk -timing {45 55}
        set_dft_signal -view existing_dft -type Constant -port test_mode_i -active_state 1
        set_dft_signal -view spec -type ScanEnable -port scan_en_i -active_state 1
    } dft_err]}]
    if { ! $dft_ok } { puts "DFT signals not defined: $dft_err" }

    # Clock gating level 1 (synthesis.md, new IP).
    set_clock_gating_style -sequential_cell latch -minimum_bitwidth 4 \
        -control_point before -control_signal scan_enable

    compile_ultra -no_autoungroup -gate_clock
    if { $SAED } {
        redirect -variable area_txt { report_area }
        regexp {Total cell area:\s+([0-9.]+)} $area_txt -> total_area
        set macro_area 0.0
        regexp {Macro/Black Box area:\s+([0-9.]+)} $area_txt -> macro_area
        set logic_area [expr {$total_area - $macro_area}]
        set wlm [lindex $WLM_NAMES end]
        foreach w $WLM_NAMES {
            if { $logic_area <= $w } { set wlm $w; break }
        }
        puts "Wire-load model: $wlm (logic area $logic_area, macro area $macro_area)"
        set_wire_load_model -name $wlm
        set fh [open "${NET_DIR}/${name}.wlm" w]
        puts $fh $wlm
        close $fh
    }
    compile_ultra -no_autoungroup -incremental -gate_clock
    set tpasses [timing_passes $name]
    for {set pass 1} {$pass <= $tpasses} {incr pass} {
        redirect -variable t_txt { report_timing -max_paths 1 }
        if { ! [regexp {slack \(VIOLATED} $t_txt] } { break }
        puts "Setup violated after compile: timing pass $pass"
        if { $pass == 1 } {
            group_path -name in2out -from $data_in -to [all_outputs] -weight 5 -critical_range 0.5
            set_critical_range 0.5 [current_design]
        }
        compile_ultra -no_autoungroup -incremental -gate_clock
    }

    # Test enable of the clock gates: scan_en_i | test_mode_i.
    set te_pins [hookup_clock_gate_te $OR2_CELL($PDK)]
    puts "Clock-gate test enable: $te_pins pins behind scan_en_i | test_mode_i"
    # Submodule input ports nothing inside reads (unused address bits, the core's unused
    # DFT inputs): left unconnected by compile, they are dft_drc TEST-332 topology
    # violations (assumed X). Removed from the subdesigns; the top's ports are unchanged.
    remove_unconnected_ports -blast_buses [get_cells -hier -quiet -filter "is_hierarchical == true"]

    for {set pass 1} {$pass <= 2} {incr pass} {
        redirect -variable drv_txt { report_constraint -all_violators -max_capacitance -max_transition -max_fanout }
        if { ! [regexp {VIOLATED} $drv_txt] } { break }
        puts "Design-rule violators after compile: design-rule pass $pass"
        compile_ultra -no_autoungroup -incremental -only_design_rule
    }

    if { $PDK eq "saed32" } {
        set_max_capacitance 5.0 [current_design]
    }
    redirect -file ${RPT_DIR}/${name}_area.rpt         { report_area -hier }
    redirect -file ${RPT_DIR}/${name}_timing.rpt       { report_timing -max_paths 10 }
    redirect -file ${RPT_DIR}/${name}_qor.rpt          { report_qor }
    redirect -file ${RPT_DIR}/${name}_check_design.rpt { check_design -summary }
    redirect -file ${RPT_DIR}/${name}_constraint.rpt   { report_constraint -all_violators }
    # Summary (gated / ungated register counts) first, then the register lists.
    redirect -file ${RPT_DIR}/${name}_clock_gating.rpt { report_clock_gating }
    redirect -append -file ${RPT_DIR}/${name}_clock_gating.rpt { report_clock_gating -gated -ungated }
    set mcells [get_cells -hier -quiet -filter "is_hierarchical == false && full_name =~ *u_prim*"]
    set fh [open ${RPT_DIR}/${name}_macro_nets.rpt w]
    if { [sizeof_collection $mcells] > 0 } {
        foreach_in_collection n [get_nets -quiet -of_objects [get_pins -of_objects $mcells]] {
            puts $fh [get_object_name $n]
        }
    }
    close $fh

    # Structural checks.
    set icg [icg_cells]
    set latches [sizeof_collection [remove_from_collection [all_registers -level_sensitive] $icg]]
    set allow [in2out_allowed $name]
    set in2out_ok 0
    set in2out 0
    set fh2 [open ${RPT_DIR}/${name}_in2out.rpt w]
    foreach_in_collection ip $data_in {
        set iname [get_object_name $ip]
        set outs [remove_from_collection -intersect \
                      [all_fanout -from $ip -endpoints_only -flat] [all_outputs]]
        foreach_in_collection op $outs {
            set oname [get_object_name $op]
            set ok 0
            foreach pr $allow {
                set fg [lindex [split $pr ">"] 0]
                set tg [lindex [split $pr ">"] 1]
                if { [string match $fg $iname] && [string match $tg $oname] } {
                    set ok 1
                    break
                }
            }
            if { $ok } {
                incr in2out_ok
                puts $fh2 "allowed  $iname -> $oname"
            } else {
                incr in2out
                puts $fh2 "UNEXPECTED $iname -> $oname"
            }
        }
    }
    close $fh2
    set fh [open ${RPT_DIR}/${name}_checks.rpt w]
    puts $fh "LATCHES $latches"
    puts $fh "IN2OUT  $in2out"
    puts $fh "IN2OUT_OK $in2out_ok"
    puts $fh "ICG [sizeof_collection [get_cells -hier -quiet -filter "ref_name =~ SNPS_CLOCK_GATE*"]]"
    close $fh
    puts "Checks: latches $latches, input-to-output paths $in2out (+ $in2out_ok intended), clock-gate cells [sizeof_collection $icg]"

    # Scan readiness: pre-scan dft_drc, no scan inserted.
    set dft_rpt ${RPT_DIR}/${name}_dft_drc.rpt
    if { ! $dft_ok || [catch {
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
    lassign [split $v "|"] name top lang params files
    synth_variant $name $top $lang $params [split $files ","]
}

puts "\n=========================================="
puts "Synthesis complete ($PDK)"
puts "=========================================="
exit 0
