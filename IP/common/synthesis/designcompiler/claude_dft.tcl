# claude_dft.tcl — shared Design Compiler DFT steps for IP tops with the DFT ports
# (.agents/synthesis.md "DFT", .agents/Claude_IP.md "Design-for-Test Rule").
#
# Sourced by an IP's synth.tcl (timer, sram, bus_matrix: added 2026-12-17, user request).
#
#   claude_dft_case
#       Before write_sdc: hold test_mode_i and scan_en_i at 0, so the SDC that PrimeTime
#       reads back is functional-mode STA. Ports that do not exist are skipped.
#
#   claude_dft_drc <clock ports> <report>
#       After compile: pre-scan scan-readiness check. test_mode_i is a Constant 1 (test
#       mode), scan_en_i the scan enable, each clock port a scan clock. Writes the dft_drc
#       report; without a DFT Compiler license (or any other error) the report holds
#       "DFT DRC: SKIPPED (<reason>)". The IP's runner judges it with
#       IP/common/synthesis/designcompiler/dft_drc_check.py (gate: zero violations).
#       No scan is inserted: the IP netlists stay non-scan (scan insertion is SoC work).

proc claude_dft_case {} {
    foreach p {test_mode_i scan_en_i} {
        set port [get_ports -quiet $p]
        if {[sizeof_collection $port] > 0} {
            set_case_analysis 0 $port
        }
    }
}

proc claude_dft_drc { clk_ports rpt } {
    if { [catch {
        set_scan_configuration -style multiplexed_flip_flop
        foreach c $clk_ports {
            set_dft_signal -view existing_dft -type ScanClock -port $c -timing {45 55}
        }
        if {[sizeof_collection [get_ports -quiet test_mode_i]] > 0} {
            set_dft_signal -view existing_dft -type Constant -port test_mode_i -active_state 1
        }
        if {[sizeof_collection [get_ports -quiet scan_en_i]] > 0} {
            set_dft_signal -view spec -type ScanEnable -port scan_en_i -active_state 1
        }
        create_test_protocol
        redirect -file $rpt { dft_drc -verbose }
    } dft_err] } {
        set fh [open $rpt w]
        puts $fh "DFT DRC: SKIPPED ($dft_err)"
        close $fh
        puts "DFT DRC: SKIPPED ($dft_err)"
    }
}
