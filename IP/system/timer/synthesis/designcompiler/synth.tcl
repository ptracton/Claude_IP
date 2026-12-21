#!/bin/sh
# synth.tcl — Design Compiler synthesis script for timer IP
# Usage: dc_shell -f synth.tcl
#
# Supports SAED90 (90nm), SAED32 (32nm), SAED14 (14nm), and SKY130 (130nm,
# SkyWater open-source PDK) targets.
# Select via PDK_TARGET environment variable (default: saed90).
#
#   PDK_TARGET=saed90   requires SAED90_PDK  pointing to the SAED90 installation
#   PDK_TARGET=saed32   requires SAED32_EDK  pointing to /opt/ECE_Lib/SAED32_EDK
#   PDK_TARGET=saed14   requires SAED14_EDK  pointing to /opt/ECE_Lib/SAED14nm_EDK_03_2025
#   PDK_TARGET=sky130   requires SKY130_PDK  pointing to the sky130A variant root
#                        (e.g. .../volare/sky130/versions/<hash>/sky130A)

# =========================================================================
# PDK selection
# =========================================================================

if { [info exists env(PDK_TARGET)] } {
    set PDK_TARGET $env(PDK_TARGET)
} else {
    set PDK_TARGET "saed90"
}

if { $PDK_TARGET eq "saed90" } {
    if { ! [info exists env(SAED90_PDK)] } {
        puts "ERROR: SAED90_PDK environment variable not set"
        exit 1
    }
    set PDK_PATH $env(SAED90_PDK)
    set STDLIB "$PDK_PATH/Digital_Standard_cell_Library/synopsys/models/saed90nm_max.db"
} elseif { $PDK_TARGET eq "saed32" } {
    if { ! [info exists env(SAED32_EDK)] } {
        puts "ERROR: SAED32_EDK environment variable not set"
        exit 1
    }
    set PDK_PATH $env(SAED32_EDK)
    # RVT worst-case corner (SS, 0.95 V, 125 °C)
    set STDLIB "$PDK_PATH/lib/stdcell_rvt/db_nldm/saed32rvt_ss0p95v125c.db"
} elseif { $PDK_TARGET eq "saed14" } {
    if { ! [info exists env(SAED14_EDK)] } {
        puts "ERROR: SAED14_EDK environment variable not set"
        exit 1
    }
    set PDK_PATH $env(SAED14_EDK)
    # RVT base worst-case corner (SS, 0.72 V, 125 °C)
    set STDLIB "$PDK_PATH/SAED14nm_EDK_STD_RVT/liberty/nldm/base/saed14rvt_base_ss0p72v125c.db"
} elseif { $PDK_TARGET eq "sky130" } {
    if { ! [info exists env(SKY130_PDK)] } {
        puts "ERROR: SKY130_PDK environment variable not set"
        exit 1
    }
    if { ! [info exists env(SKY130_STDLIB_DB)] } {
        puts "ERROR: SKY130_STDLIB_DB environment variable not set"
        puts "       (run via run_vendor_synth.py, which compiles sky130's ASCII"
        puts "       .lib to .db with lc_shell before invoking dc_shell)"
        exit 1
    }
    set PDK_PATH $env(SKY130_PDK)
    # High-density std cell library, worst-case corner (SS, 1.60 V, 100 °C),
    # pre-compiled from the open PDK's ASCII .lib to .db via lc_shell — dc_shell
    # on this host cannot read ASCII .lib directly as a target_library (DB-1).
    # Which corner is used is SKY130_SYNTH_CORNER in
    # IP/common/synthesis/designcompiler/build_sky130_libs.py. The TT and FF
    # corners are compiled alongside it and checked by PrimeTime.
    set STDLIB $env(SKY130_STDLIB_DB)
} else {
    puts "ERROR: Unknown PDK_TARGET '$PDK_TARGET' — must be saed90, saed32, saed14, or sky130"
    exit 1
}

if { ! [file exists $STDLIB] } {
    puts "ERROR: Library not found: $STDLIB"
    exit 1
}

puts "Setting up Design Compiler synthesis..."
puts "  PDK target : $PDK_TARGET"
puts "  PDK path   : $PDK_PATH"
puts "  Stdlib     : $STDLIB"

# =========================================================================
# Design Compiler configuration
# =========================================================================

set_app_var verilog_mode      2012
set_app_var hdlin_vhdl_std    2008

# DesignWare Foundation: gives compile_ultra fast arithmetic architectures
# (e.g. parallel-prefix adders/subtractors) instead of ripple-only
# implementations. Without it the 32-bit timer decrementer is a 32-stage
# ripple chain.
set_app_var synthetic_library dw_foundation.sldb
set_app_var target_library $STDLIB
set_app_var link_library   [list * $STDLIB dw_foundation.sldb]

set_app_var search_path [list \
    "./../../design/rtl/verilog" \
    "./../../../../common/design/rtl/verilog" \
    "./../../design/rtl/vhdl" \
    "./../../../../common/design/rtl/vhdl" \
]

# Shared DFT steps (claude_dft_case / claude_dft_drc; synthesis.md "DFT", added 2026-12-17)
source [file join [file dirname [file normalize [info script]]] ../../../../common/synthesis/designcompiler/claude_dft.tcl]

suppress_message "WARNI*"
suppress_message "INFOI*"

# Reports and netlists land in PDK-tagged subdirectories so both runs coexist
set RPT_DIR  "reports/$PDK_TARGET"
set NET_DIR  "netlists/$PDK_TARGET"
file mkdir $RPT_DIR
file mkdir $NET_DIR

# =========================================================================
# Analyze shared RTL (SV + VHDL)
# =========================================================================

puts "Reading RTL sources..."

analyze -format sverilog {claude_apb_if_err.sv claude_ahb_if_err.sv claude_axi4l_if_err.sv claude_wb_if_err.sv}
analyze -format sverilog {claude_std_regs_pkg.sv claude_std_regs.sv}
analyze -format sverilog {timer_reg_pkg.sv timer_regfile.sv timer_core.sv}

analyze -format vhdl {claude_apb_if_err.vhd claude_ahb_if_err.vhd claude_axi4l_if_err.vhd claude_wb_if_err.vhd}
analyze -format vhdl {claude_std_regs_pkg.vhd claude_std_regs.vhd}
analyze -format vhdl {timer_reg_pkg.vhd timer_regfile.vhd timer_core.vhd}

# =========================================================================
# Timing constraints (shared by every variant; same as bus_matrix / sram / IP/common;
# 30 % instead of synthesis.md's new-IP 40 %: reason in synthesis/known_issues.md)
# =========================================================================

# The bus master on one side of every port is budgeted 30 % of the 10 ns period.
# Without input / output delays DC left input-driven nets unconstrained and
# unbuffered (SAED90 wire-load INTERCONNECT of 10-230 ns in the SDF: AXI4-Lite
# WVALID decode fan-out 37, APB address decode fan-out 19, WB ADR_I[2]) and
# PrimeTime did not time those paths, so SAED90 gate level failed while STA
# reported MET (found 2026-12-19, synthesis/known_issues.md).
set IO_DELAY [expr {0.3 * 10.0}]

# Maximum fan-out per net (design-rule fixing buffers the wider nets).
set MAX_FANOUT 16

# =========================================================================
# Helper: compile one design and write reports + netlist
# =========================================================================

proc synth_variant { variant clk_port reset_port rpt_dir net_dir suffix } {
    global IO_DELAY MAX_FANOUT
    puts "\n=========================================="
    puts "Synthesizing: $variant$suffix"
    puts "=========================================="

    elaborate $variant
    link

    create_clock -period 10 $clk_port
    set_clock_transition 0.1 $clk_port
    set_clock_latency    0.2 $clk_port

    # Port budgets (IO_DELAY above); the reset keeps its input delay like any input.
    set data_in [remove_from_collection [all_inputs] [get_ports $clk_port]]
    set_input_delay  $IO_DELAY -clock [get_clocks $clk_port] $data_in
    set_output_delay $IO_DELAY -clock [get_clocks $clk_port] [all_outputs]
    set_max_fanout   $MAX_FANOUT [current_design]

    # Mark the clock and synchronous reset ports as ideal networks.
    # Both fan out to every DFF (CLK and reset-mux inputs respectively),
    # making them the highest-fanout nets in the design.  DC's wire-load
    # model assigns a very large RC to such nets, producing a huge
    # INTERCONNECT entry in the SDF that breaks functional gate-level sim.
    # This was already applied to reset; it must also cover the clock port
    # — confirmed via SAED90's SDF showing a 6595.71 ns PCLK->CLK
    # interconnect delay (vs 0.000 ns for SAED32, 0.004 ns for SAED14),
    # which silently stalls every flop's effective clock edge far outside
    # any realistic simulation time window (SAED90 post-syn sim was
    # otherwise passing test_reset by coincidence — its async reset path
    # doesn't depend on CLK — while every write-then-read-back test failed
    # or hung, since those genuinely need a clock edge to be captured).
    # set_ideal_network zeroes the wire-load for these ports only, leaving
    # all other data/control port delays unaffected.
    # -no_propagate (2026-12-19, as bus_matrix / IP/common since 2026-11-28): only the port
    # nets. By default the ideal attribute also propagates through combinational logic, so
    # nets derived from the reset become ideal and DC leaves them unbuffered (found on the
    # master adapters, IP/common/synthesis/mst_if).
    set_ideal_network -no_propagate [get_ports $clk_port]
    set_ideal_network -no_propagate [get_ports $reset_port]

    # Functional-mode constraints: test_mode_i / scan_en_i held at 0 (synthesis.md "DFT"),
    # so the SDC below gives PrimeTime functional STA.
    claude_dft_case

    # Written before compile so it reflects the constraints as specified
    # (create_clock/set_clock_transition/set_clock_latency), for PrimeTime
    # STA to re-apply against this same netlist (see synthesis/primetime/).
    write_sdc "${net_dir}/${variant}${suffix}.sdc"
    puts "Wrote SDC: ${net_dir}/${variant}${suffix}.sdc"

    # compile_ultra: timing-driven mapping with DesignWare architecture
    # selection. -no_autoungroup keeps the u_<proto>_if / u_regfile / u_core
    # hierarchy that PrimeTime reports and gate-level simulation rely on.
    compile_ultra -no_autoungroup

    puts "\n--- Report Area ---"
    redirect -file ${rpt_dir}/${variant}${suffix}_area.rpt   { report_area -hier }
    report_area -hier

    puts "\n--- Report Timing ---"
    redirect -file ${rpt_dir}/${variant}${suffix}_timing.rpt { report_timing -max_paths 10 }
    report_timing -max_paths 10

    # Pre-scan scan-readiness check (no scan inserted); judged by the runner
    claude_dft_drc [list $clk_port] ${rpt_dir}/${variant}${suffix}_dft_drc.rpt

    write -format verilog -hier -o "${net_dir}/${variant}${suffix}.v"
    puts "Wrote netlist: ${net_dir}/${variant}${suffix}.v"

    write_sdf "${net_dir}/${variant}${suffix}.sdf"
    puts "Wrote SDF: ${net_dir}/${variant}${suffix}.sdf"

    remove_design -hier $variant
}

# =========================================================================
# SystemVerilog variants (clock port is always 'clk')
# =========================================================================

array set sv_clocks {
    timer_apb   PCLK
    timer_ahb   HCLK
    timer_axi4l ACLK
    timer_wb    CLK_I
}

array set sv_resets {
    timer_apb   PRESETn
    timer_ahb   HRESETn
    timer_axi4l ARESETn
    timer_wb    RST_I
}

foreach variant {timer_apb timer_ahb timer_axi4l timer_wb} {
    analyze -format sverilog "${variant}.sv"
    synth_variant $variant $sv_clocks($variant) $sv_resets($variant) $RPT_DIR $NET_DIR ""
}

# =========================================================================
# VHDL variants (clock port is protocol-specific)
# =========================================================================

array set vhdl_clocks {
    timer_apb   PCLK
    timer_ahb   HCLK
    timer_axi4l ACLK
    timer_wb    CLK_I
}

array set vhdl_resets {
    timer_apb   PRESETn
    timer_ahb   HRESETn
    timer_axi4l ARESETn
    timer_wb    RST_I
}

foreach variant {timer_apb timer_ahb timer_axi4l timer_wb} {
    analyze -format vhdl "${variant}.vhd"
    synth_variant $variant $vhdl_clocks($variant) $vhdl_resets($variant) $RPT_DIR $NET_DIR "_vhdl"
}

puts "\n=========================================="
puts "Synthesis complete ($PDK_TARGET)"
puts "=========================================="

exit 0
