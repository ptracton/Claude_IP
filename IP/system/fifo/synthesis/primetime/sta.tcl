# sta.tcl - PrimeTime STA of the FIFO register IP's Design Compiler netlists
# (fifo_sync_<proto>, Step 10)
#
# Usage: pt_shell -f sta.tcl     (normally via synthesis/run_primetime_sta.py; cwd = a work dir)
#
# The shared IP/common/synthesis/comp/primetime/sta.tcl (same environment, same reports, read
# by verify_mst_if.judge_sta) plus the clock-gating checks of the netlists' clock gates
# (synthesis.md, clock gating level 1: no clock-gating check violation in STA). PrimeTime
# infers a setup / hold check on every gate's enable; they are timed in the
# clock_gating_default path group, so _qor.rpt (setup / hold slack) and _constraint.rpt
# include them, and _clock_gating.rpt lists the worst of each.
#
# The caller sets (environment):
#   PT_TARGET    target tag, used in messages only (saed90, ..., ss_100C_1v60, ...)
#   PT_LIB       library .db of this target / corner
#   PT_NET_DIR   Design Compiler netlists/ directory (<name>.v + <name>.sdc [+ <name>.wlm])
#   PT_RPT_DIR   report directory
#   PT_VARIANTS  netlist names (the netlist module is the variant name)
#   PT_MACROS    optional: SRAM macro .db files (MEM_STYLE 2 netlists)
#
# Per variant: <name>_setup.rpt, _hold.rpt, _qor.rpt, _constraint.rpt
# (report_constraint -all_violators), _check_timing.rpt and _clock_gating.rpt.

foreach v {PT_TARGET PT_LIB PT_NET_DIR PT_RPT_DIR PT_VARIANTS} {
    if { ! [info exists env($v)] || $env($v) eq "" } {
        puts "ERROR: $v environment variable not set"
        exit 1
    }
}
set TARGET   $env(PT_TARGET)
set LIB      $env(PT_LIB)
set NET_DIR  $env(PT_NET_DIR)
set RPT_DIR  $env(PT_RPT_DIR)
set VARIANTS $env(PT_VARIANTS)

if { ! [file exists $LIB] } {
    puts "ERROR: library not found: $LIB"
    exit 1
}
set MACROS [expr {[info exists env(PT_MACROS)] ? $env(PT_MACROS) : ""}]
puts "PrimeTime STA: fifo_sync_<proto> ($TARGET)"
puts "  Library : $LIB"
puts "  Macros  : [llength $MACROS] .db"

set_app_var link_path [concat [list * $LIB] $MACROS]
suppress_message "WARNI*"
suppress_message "INFOI*"
file mkdir $RPT_DIR

set all_ok 1
foreach name $VARIANTS {
    set netlist "${NET_DIR}/${name}.v"
    set sdc     "${NET_DIR}/${name}.sdc"
    if { ! [file exists $netlist] || ! [file exists $sdc] } {
        puts "ERROR: missing $netlist or $sdc (run --dc first)"
        set all_ok 0
        continue
    }
    # synth.tcl renamed every variant: the netlist module is the variant name.
    set top $name
    puts "\n=========================================="
    puts "STA: $name ($TARGET)"
    puts "=========================================="
    read_verilog $netlist
    current_design $top
    if { ! [link_design] } {
        puts "ERROR: link $name failed"
        set all_ok 0
        remove_design -all
        continue
    }
    read_sdc $sdc
    # SAED: the wire-load model DC compiled with (see designcompiler/synth.tcl).
    set wlm_file "${NET_DIR}/${name}.wlm"
    if { [file exists $wlm_file] } {
        set fh [open $wlm_file r]
        set wlm [string trim [read $fh]]
        close $fh
        set_wire_load_mode top
        set_wire_load_model -name $wlm
        puts "Wire-load model: $wlm"
    }
    update_timing -full
    redirect -file ${RPT_DIR}/${name}_setup.rpt        { report_timing -max_paths 10 -delay_type max }
    redirect -file ${RPT_DIR}/${name}_hold.rpt         { report_timing -max_paths 10 -delay_type min }
    redirect -file ${RPT_DIR}/${name}_qor.rpt          { report_qor }
    redirect -file ${RPT_DIR}/${name}_constraint.rpt   { report_constraint -all_violators }
    redirect -file ${RPT_DIR}/${name}_check_timing.rpt { check_timing -verbose }
    redirect -file ${RPT_DIR}/${name}_clock_gating.rpt {
        report_constraint -all_violators -clock_gating_setup -clock_gating_hold
        # No clock_gating_default group in a netlist without gates.
        catch { report_timing -max_paths 3 -delay_type max -path_type end -group clock_gating_default }
        catch { report_timing -max_paths 3 -delay_type min -path_type end -group clock_gating_default }
    }
    remove_design -all
}

puts "\n=========================================="
puts "PrimeTime STA complete ($TARGET)"
puts "=========================================="
if { $all_ok } { exit 0 } else { exit 1 }
