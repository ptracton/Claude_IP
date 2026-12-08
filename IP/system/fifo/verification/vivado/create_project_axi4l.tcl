# create_project_axi4l.tcl - Vivado project of the fifo_sync_axi4l bench (AXI4-Lite).
#
# Usage:
#   vivado -mode tcl -source create_project_axi4l.tcl
#   or: source create_project_axi4l.tcl   (Vivado Tcl console)
# Then open verification/work/vivado_gui/axi4l/tb_fifo_sync_axi4l.xpr and run
# Flow > Run Simulation > Run Behavioral Simulation.
#
# Part xc7z010clg400-1 (as the synthesis flow). Default parameter set, SV top; another set:
# xsim.elaborate.xelab.more_options "-generic_top BUS_SIDE=1 ...". xelab runs with --O0
# (as sim_fifo.py: default optimisation hangs or miscompiles task-heavy benches).
# Regression results come from tools/sim_fifo.py, not from here.

# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------
set script_dir [file normalize [file dirname [info script]]]
if {[info exists ::env(CLAUDE_FIFO_PATH)]} {
    set fifo_dir $::env(CLAUDE_FIFO_PATH)
} else {
    set fifo_dir [file normalize "${script_dir}/../.."]
}
if {[info exists ::env(IP_COMMON_PATH)]} {
    set common_dir $::env(IP_COMMON_PATH)
} else {
    set common_dir [file normalize "${fifo_dir}/../../common"]
}
set rtl_dir   "${fifo_dir}/design/rtl/verilog"
set tb_dir    "${fifo_dir}/verification/testbench"
set tests_dir "${fifo_dir}/verification/tests"
set work_dir  "${fifo_dir}/verification/work/vivado_gui/axi4l"
set wave_tcl  "${script_dir}/wave_axi4l.tcl"

# ---------------------------------------------------------------------------
# Project
# ---------------------------------------------------------------------------
create_project tb_fifo_sync_axi4l "${work_dir}" -part xc7z010clg400-1 -force
set_property simulator_language Mixed [current_project]
set_property target_language Verilog  [current_project]

# ---------------------------------------------------------------------------
# Design sources
# ---------------------------------------------------------------------------
add_files -norecurse [list \
    "${common_dir}/design/rtl/verilog/claude_std_regs_pkg.sv" \
    "${common_dir}/design/rtl/verilog/claude_std_regs.sv" \
    "${common_dir}/design/rtl/verilog/claude_ecc_pkg.sv" \
    "${common_dir}/design/rtl/verilog/claude_ecc_enc.sv" \
    "${common_dir}/design/rtl/verilog/claude_ecc_dec.sv" \
    "${common_dir}/design/rtl/verilog/claude_fifo_sync.sv" \
    "${common_dir}/design/rtl/verilog/claude_axi4l_if_err.sv" \
    "${rtl_dir}/fifo_reg_pkg.sv" \
    "${rtl_dir}/fifo_regfile.sv" \
    "${rtl_dir}/fifo_core.sv" \
    "${rtl_dir}/fifo_sync_axi4l.sv" \
]
set_property file_type SystemVerilog [get_files -of_objects [get_filesets sources_1]]

# ---------------------------------------------------------------------------
# Bench (simulation only; includes fifo_tb_common.svh and verification/tests/*.sv)
# ---------------------------------------------------------------------------
add_files -fileset sim_1 -norecurse "${tb_dir}/tb_fifo_sync_axi4l.sv"
set_property file_type SystemVerilog [get_files tb_fifo_sync_axi4l.sv]

set_property top          tb_fifo_sync_axi4l         [get_filesets sim_1]
set_property top_lib      xil_defaultlib  [get_filesets sim_1]
set_property include_dirs [list "${tb_dir}" "${tests_dir}"] [get_filesets sim_1]
set_property -name {xsim.elaborate.xelab.more_options} -value {--O0 -timescale 1ns/1ps} \
             -objects [get_filesets sim_1]
set_property -name {xsim.simulate.runtime}    -value {110ms}       -objects [get_filesets sim_1]
set_property -name {xsim.simulate.custom_tcl} -value "${wave_tcl}" -objects [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts ""
puts "Project created: ${work_dir}/tb_fifo_sync_axi4l.xpr"
puts "To simulate:     open it, then Flow > Run Simulation > Run Behavioral Simulation"
