# tb_fifo_sync_axi4l.do - ModelSim GUI script of the fifo_sync_axi4l bench (AXI4-Lite).
#
# Usage (ModelSim Transcript, or File > Run Script):
#   do <path>/verification/modelsim/tb_fifo_sync_axi4l.do
# Source IP/system/fifo/setup.sh first (CLAUDE_FIFO_PATH, IP_COMMON_PATH), or keep this file
# in verification/modelsim/ so that the relative paths resolve.
#
# Runs the default parameter set (DATA_W 32, DEPTH 16, BUS_SIDE 0, FWFT 0, MEM_STYLE 0,
# ECC_EN 0, HAS_DMA 0) with the SV top. Another set: add -G<NAME>=<value> to vsim below
# (e.g. -GBUS_SIDE=1 -GFWFT=1 -GECC_EN=1); MEM_STYLE 2 also needs the generic macro model
# (sim_fifo.py file list). Regression results come from tools/sim_fifo.py, not from here.
#
# Waveforms: tb_fifo_sync_axi4l_wave.do

# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------
if {[info exists env(CLAUDE_FIFO_PATH)]} {
    set FIFO $env(CLAUDE_FIFO_PATH)
} else {
    set FIFO [file normalize [file dirname [info script]]/../..]
}
if {[info exists env(IP_COMMON_PATH)]} {
    set COMMON $env(IP_COMMON_PATH)
} else {
    set COMMON [file normalize ${FIFO}/../../common]
}
set RTL   ${FIFO}/design/rtl/verilog
set TB    ${FIFO}/verification/testbench
set TESTS ${FIFO}/verification/tests
set WORK  ${FIFO}/verification/work/modelsim_gui/axi4l_sv

# ---------------------------------------------------------------------------
# Work library
# ---------------------------------------------------------------------------
file mkdir ${WORK}
vlib ${WORK}/work
vmap work ${WORK}/work

# ---------------------------------------------------------------------------
# Compile RTL and bench (the bench includes fifo_tb_common.svh and the tests)
# ---------------------------------------------------------------------------
vlog -sv -work work -timescale 1ns/1ps \
    +incdir+${TB}+${TESTS} \
    ${COMMON}/design/rtl/verilog/claude_std_regs_pkg.sv \
    ${COMMON}/design/rtl/verilog/claude_std_regs.sv \
    ${COMMON}/design/rtl/verilog/claude_ecc_pkg.sv \
    ${COMMON}/design/rtl/verilog/claude_ecc_enc.sv \
    ${COMMON}/design/rtl/verilog/claude_ecc_dec.sv \
    ${COMMON}/design/rtl/verilog/claude_fifo_sync.sv \
    ${COMMON}/design/rtl/verilog/claude_axi4l_if_err.sv \
    ${RTL}/fifo_reg_pkg.sv \
    ${RTL}/fifo_regfile.sv \
    ${RTL}/fifo_core.sv \
    ${RTL}/fifo_sync_axi4l.sv \
    ${TB}/tb_fifo_sync_axi4l.sv

# ---------------------------------------------------------------------------
# Simulate
# ---------------------------------------------------------------------------
vsim -t 1ps -voptargs=+acc work.tb_fifo_sync_axi4l

do ${FIFO}/verification/modelsim/tb_fifo_sync_axi4l_wave.do

run -all

wave zoom full
