# synth.tcl - Design Compiler synthesis of the shared IP/common components run by
# verify_comp.py (claude_ecc through claude_ecc_pipe, claude_fifo_sync, ...)
#
# Usage: dc_shell -f synth.tcl     (normally via verify_ecc.py / verify_fifo.py --dc;
#                                   cwd = a work dir)
#
# The caller sets (environment):
#   COMP_PDK       PDK tag, used in names only (saed90 | saed32 | saed14 | sky130)
#   COMP_LIB       target library .db (worst-case corner)
#   COMP_MACROS    optional: SRAM macro .db files for variants that instantiate
#                  sram_macro_dp (claude_fifo_sync MEM_STYLE = 2), linked after the
#                  standard cells as in IP/system/sram/synthesis/designcompiler/synth.tcl
#   COMP_OUT_DIR   output directory: reports/ and netlists/ are written below it
#   COMP_VARIANTS  space-separated variants <name>|<top>|<lang>|<params>|<files>, e.g.
#                  "claude_ecc_pipe_k64|claude_ecc_pipe|sv|K=64|/a/claude_ecc_pkg.sv,/a/..."
#                  <params> "-" = RTL defaults, comma-separated otherwise; <files> the
#                  comma-separated source files in analysis order (absolute paths)
#   IP_COMMON_PATH IP/common
#   COMP_SDC       optional: space-separated <name>|<tcl file>. A variant listed here sources
#                  its own constraint file (e.g. IP/common/synthesis/clk/claude_clk_gate.sdc)
#                  in place of the default clock / IO constraints below; the file sets
#                  data_in (its data inputs) and may set SCAN_CLK (the dft_drc scan clock
#                  port or ports, a Tcl list; default clk) and ICG_OK (1: library integrated clock-gating cells
#                  are not counted as latches). Variants not listed are unchanged.
#   COMP_LINK_EXTRA optional: extra .db files linked after the standard cells (cells that
#                  are not in the target library, e.g. SAED14's clock-gating cells in
#                  saed14rvt_cg_*); not used for mapping.
#
# Each variant is elaborated with its parameters and renamed to <name>, so the
# netlist module is <name> (the gate-level bench instantiates it by that name).
# Per variant:
#   reports/<name>_area.rpt, _timing.rpt, _qor.rpt, _check_design.rpt, _checks.rpt
#   netlists/<name>.v, .sdf, .sdc  (the .sdc is the constraint set PrimeTime re-applies)
#   netlists/<name>.wlm  SAED only: the wire-load model DC used, for PrimeTime
#   reports/<name>_macro_nets.rpt  nets on SRAM macro pins (judged apart, see below)
#   reports/<name>_constraint.rpt  report_constraint -all_violators: the design-rule
#                 sections (max_transition / max_capacitance / max_fanout) must be empty
#   reports/<name>_dft_drc.rpt  pre-scan dft_drc (synthesis.md "DFT"): "Total violations: 0"
#                 and every flop a valid scan cell; no scan is inserted. "DFT DRC: SKIPPED"
#                 if DFT Compiler is not available.
# _checks.rpt holds the structural checks the runner judges:
#   LATCHES <n>   level-sensitive registers (must be 0)
#   IN2OUT  <n>   combinational paths from a data input to an output (must be 0: every
#                 output of these variants comes from a flop or a macro output register;
#                 variants with an allow-list, COMP_IN2OUT_OK, count only the input /
#                 output port pairs not on it, listed in reports/<name>_in2out.rpt)
#   IN2OUT_OK <n> port pairs on the allow-list (intended, e.g. the bus bridges' documented
#                 combinational paths); not a failure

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
set LINK_EXTRA [expr {[info exists ::env(COMP_LINK_EXTRA)] ? $::env(COMP_LINK_EXTRA) : ""}]
foreach m [concat $MACROS $LINK_EXTRA] {
    if { ! [file exists $m] } {
        puts "ERROR: macro library not found: $m"
        exit 1
    }
}

if { ! [file exists $LIB] } {
    puts "ERROR: library not found: $LIB"
    exit 1
}
puts "Design Compiler: IP/common components"
puts "  PDK      : $PDK"
puts "  Library  : $LIB"
puts "  Macros   : [llength $MACROS] .db"
puts "  Variants : [llength $VARIANTS]"

set_app_var hdlin_vhdl_std    2008
set_app_var synthetic_library dw_foundation.sldb
set_app_var target_library    $LIB
set_app_var link_library      [concat [list * $LIB] $MACROS $LINK_EXTRA [list dw_foundation.sldb]]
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
# 100 MHz. The component sits between two blocks on the same clock; each gets
# 30 % of the period on its side of every port (as the stream components).
set CLK_PERIOD 10.0
set IO_DELAY   [expr {0.3 * $CLK_PERIOD}]
set MAX_FANOUT 16

# SAED wire-load models: one model, top mode, chosen from the area after the
# first compile and written next to the netlist for PrimeTime (as the master
# adapters; see IP/common/synthesis/mst_if/designcompiler/synth.tcl).
set SAED [string match "saed*" $PDK]
set WLM_NAMES {8000 16000 35000 70000 140000 280000 540000 1000000 2000000 4000000 8000000}

# Allow-list of intended input-to-output paths of a variant (COMP_IN2OUT_OK, set by
# verify_comp.py from the component's "dc_in2out_ok"): space-separated
# <name>|<in glob>><out glob>;... ; returns the list of "<in glob>><out glob>" pairs.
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

# Extra timing-driven incremental compiles of a variant (COMP_TIMING_PASSES, set by
# verify_comp.py from the component's "dc_timing_passes"): space-separated <name>|<n>.
proc timing_passes { name } {
    if { ! [info exists ::env(COMP_TIMING_PASSES)] } { return 0 }
    foreach v $::env(COMP_TIMING_PASSES) {
        lassign [split $v "|"] n k
        if { $n eq $name } { return $k }
    }
    return 0
}

# Own constraint file of a variant (COMP_SDC, set by verify_comp.py from the component's
# "dc_sdc"): space-separated <name>|<file>; "" = the default constraints.
proc variant_sdc { name } {
    if { ! [info exists ::env(COMP_SDC)] } { return "" }
    foreach v $::env(COMP_SDC) {
        lassign [split $v "|"] n f
        if { $n eq $name } { return $f }
    }
    return ""
}

proc synth_variant { name top lang params files } {
    global CLK_PERIOD IO_DELAY MAX_FANOUT RPT_DIR NET_DIR SAED WLM_NAMES PDK
    puts "\n=========================================="
    puts "Synthesizing: $name ($top, $lang, $params)"
    puts "  Files: $files"
    puts "=========================================="

    # Analysis in the given order (packages first); each file in its own language,
    # so a VHDL variant may still use SV-only macro wrappers and the other way round.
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
    # The elaborated design is named after the top (plus the parameters);
    # rename it so the netlist module is the variant name.
    set des [get_object_name [index_collection [get_designs ${top}*] 0]]
    current_design $des
    if { $des ne $name } {
        rename_design $des $name
        current_design $name
    }
    if { ! [link] } { puts "ERROR: link $name failed"; exit 1 }

    set SCAN_CLK clk
    set ICG_OK   0
    set sdc_file [variant_sdc $name]
    if { $sdc_file ne "" } {
        # The cell's own constraints (clock cells: generated clocks, dont_touch); it sets
        # data_in and may set SCAN_CLK / ICG_OK (see the header).
        puts "Constraints: $sdc_file"
        source $sdc_file
    } else {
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
    }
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
    # Compiled against 4.9 and reported against 5.0 (below, before the reports): DC
    # otherwise stops at the limit and leaves nets at 5.00 / 5.00 ("increase significant
    # digits") or just over it on a hierarchy boundary (FIFO st_rdata 5.08, 2026-12-05).
    if { $PDK eq "saed32" } {
        set_max_capacitance 4.9 [current_design]
    }
    # SKY130, synthesis only: a 5 % margin on the library's 1.5 ns max_transition
    # (1.42 ns, as the stream components: DC otherwise closes it without margin);
    # PrimeTime signs off against the library limit.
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
    # Opt-in (COMP_TIMING_PASSES): further incremental compiles, only while setup is
    # violated (claude_std_regs, SAED90 rd_addr -> rd_val, 2026-12-08). A netlist that
    # meets timing is not touched.
    set tpasses [timing_passes $name]
    for {set pass 1} {$pass <= $tpasses} {incr pass} {
        redirect -variable t_txt { report_timing -max_paths 1 }
        if { ! [regexp {slack \(VIOLATED} $t_txt] } { break }
        puts "Setup violated after compile: timing pass $pass"
        if { $pass == 1 } {
            # Work on the whole near-critical cone of the input-to-output paths (the
            # violators here are the bridges' combinational read path), not only the worst.
            group_path -name in2out -from $data_in -to [all_outputs] -weight 5 -critical_range 0.5
            set_critical_range 0.5 [current_design]
        }
        compile_ultra -no_autoungroup -incremental
    }
    # The larger wire-load model chosen above can leave a few nets just over a
    # design-rule limit (claude_ecc_pipe_k64, SAED32: max_capacitance 5.09 / 5.0):
    # up to two design-rule-only incremental passes, only while violators remain.
    # A clean netlist is not touched.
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
    # Nets on SRAM macro pins (instances u_prim* of sram_macro_dp's leaves), one per line:
    # their design-rule limits come from the vendor macro pins (SKY130 OpenRAM 0.04 ns
    # address / chip-select transition, SAED32 read-data 0.025 fF), which the sram leaves to
    # physical design; verify_comp.py's DC judge counts them apart.
    set mcells [get_cells -hier -quiet -filter "is_hierarchical == false && full_name =~ *u_prim*"]
    set fh [open ${RPT_DIR}/${name}_macro_nets.rpt w]
    if { [sizeof_collection $mcells] > 0 } {
        foreach_in_collection n [get_nets -quiet -of_objects [get_pins -of_objects $mcells]] {
            puts $fh [get_object_name $n]
        }
    }
    close $fh

    # Structural checks (see the header).
    set lat_cells [all_registers -level_sensitive]
    if { $ICG_OK } {
        # Library integrated clock-gating cells (the clock cells' leaves) are not latches
        # of the design: remove them from the count.
        set icg [get_cells -hier -quiet -filter "is_integrated_clock_gating_cell == true"]
        if { [sizeof_collection $icg] > 0 } {
            set lat_cells [remove_from_collection $lat_cells $icg]
        }
        puts "Integrated clock-gating cells: [sizeof_collection $icg]"
    }
    set latches [sizeof_collection $lat_cells]
    set allow [in2out_allowed $name]
    set in2out_ok 0
    if { [llength $allow] == 0 } {
        set in2out  [sizeof_collection [get_timing_paths -from $data_in -to [all_outputs] \
                                                         -max_paths 100]]
    } else {
        # Per input port: the output ports it reaches through logic only; a pair that
        # matches the variant's allow-list (COMP_IN2OUT_OK) is intended, any other counts.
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
    }
    set fh [open ${RPT_DIR}/${name}_checks.rpt w]
    puts $fh "LATCHES $latches"
    puts $fh "IN2OUT  $in2out"
    puts $fh "IN2OUT_OK $in2out_ok"
    close $fh
    puts "Checks: latches $latches, input-to-output paths $in2out (+ $in2out_ok intended)"

    # Scan readiness (synthesis.md "DFT"): pre-scan dft_drc, no scan inserted.
    # The clock is the scan clock; resets are synchronous (data in front of the
    # scan mux). test_mode_i / scan_en_i, where a component has them, are unused
    # (waiver class DFT0) and need no DFT signal definition.
    set dft_rpt ${RPT_DIR}/${name}_dft_drc.rpt
    if { [catch {
        set_scan_configuration -style multiplexed_flip_flop
        set_dft_signal -view existing_dft -type ScanClock -port $SCAN_CLK -timing {45 55}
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
