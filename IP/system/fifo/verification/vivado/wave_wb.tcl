# wave_wb.tcl - Vivado xsim waveforms of the fifo_sync_wb bench.
# Sourced by the simulation (xsim.simulate.custom_tcl); it also runs the bench.

add_wave_divider "Clock & Reset"
add_wave /tb_fifo_sync_wb/clk
add_wave /tb_fifo_sync_wb/rst_n

add_wave_divider "Bench"
add_wave -radix unsigned /tb_fifo_sync_wb/cyc
add_wave -radix unsigned /tb_fifo_sync_wb/fails

add_wave_divider "Wishbone B4 Bus"
add_wave /tb_fifo_sync_wb/CYC
add_wave /tb_fifo_sync_wb/STB
add_wave /tb_fifo_sync_wb/WE
add_wave -radix hex /tb_fifo_sync_wb/ADR
add_wave -radix hex /tb_fifo_sync_wb/DAT_W
add_wave -radix hex /tb_fifo_sync_wb/SEL
add_wave -radix hex /tb_fifo_sync_wb/DAT_O
add_wave /tb_fifo_sync_wb/ACK_O
add_wave /tb_fifo_sync_wb/ERR_O

add_wave_divider "Native port"
add_wave /tb_fifo_sync_wb/fifo_wr_en
add_wave -radix hex /tb_fifo_sync_wb/fifo_wr_data
add_wave /tb_fifo_sync_wb/fifo_full
add_wave /tb_fifo_sync_wb/fifo_rd_en
add_wave -radix hex /tb_fifo_sync_wb/fifo_rd_data
add_wave /tb_fifo_sync_wb/fifo_empty
add_wave /tb_fifo_sync_wb/fifo_ecc_uncorr

add_wave_divider "Side-band, DMA, DFT"
add_wave /tb_fifo_sync_wb/irq_o
add_wave /tb_fifo_sync_wb/idle_o
add_wave /tb_fifo_sync_wb/dbg_freeze_i
add_wave /tb_fifo_sync_wb/dma_tx_req_o
add_wave /tb_fifo_sync_wb/dma_tx_ack_i
add_wave /tb_fifo_sync_wb/dma_rx_req_o
add_wave /tb_fifo_sync_wb/dma_rx_ack_i
add_wave /tb_fifo_sync_wb/test_mode_i

add_wave_divider "DUT: regfile"
add_wave /tb_fifo_sync_wb/u_dut/u_regfile/wr_en
add_wave -radix hex /tb_fifo_sync_wb/u_dut/u_regfile/wr_addr
add_wave -radix hex /tb_fifo_sync_wb/u_dut/u_regfile/wr_data
add_wave -radix hex /tb_fifo_sync_wb/u_dut/u_regfile/wr_strb
add_wave /tb_fifo_sync_wb/u_dut/u_regfile/wr_err
add_wave /tb_fifo_sync_wb/u_dut/u_regfile/rd_en
add_wave -radix hex /tb_fifo_sync_wb/u_dut/u_regfile/rd_addr
add_wave -radix hex /tb_fifo_sync_wb/u_dut/u_regfile/rd_data
add_wave /tb_fifo_sync_wb/u_dut/u_regfile/rd_peek
add_wave /tb_fifo_sync_wb/u_dut/u_regfile/rd_err
add_wave /tb_fifo_sync_wb/u_dut/u_regfile/bus_push
add_wave /tb_fifo_sync_wb/u_dut/u_regfile/bus_pop
add_wave /tb_fifo_sync_wb/u_dut/u_regfile/clr_req
add_wave -radix hex /tb_fifo_sync_wb/u_dut/u_regfile/ecc_inj
add_wave -radix unsigned /tb_fifo_sync_wb/u_dut/u_regfile/st_level
add_wave /tb_fifo_sync_wb/u_dut/u_regfile/ev_overflow
add_wave /tb_fifo_sync_wb/u_dut/u_regfile/ev_underflow
add_wave /tb_fifo_sync_wb/u_dut/u_regfile/ev_ecc_corr
add_wave /tb_fifo_sync_wb/u_dut/u_regfile/ev_ecc_uncorr

add_wave_divider "DUT: core"
add_wave /tb_fifo_sync_wb/u_dut/u_core/core_wr_en
add_wave -radix hex /tb_fifo_sync_wb/u_dut/u_core/core_wr_data
add_wave /tb_fifo_sync_wb/u_dut/u_core/core_rd_en
add_wave -radix hex /tb_fifo_sync_wb/u_dut/u_core/core_rd_data
add_wave /tb_fifo_sync_wb/u_dut/u_core/core_full
add_wave /tb_fifo_sync_wb/u_dut/u_core/core_empty
add_wave /tb_fifo_sync_wb/u_dut/u_core/core_ecc_corr
add_wave /tb_fifo_sync_wb/u_dut/u_core/core_ecc_uncorr
add_wave /tb_fifo_sync_wb/u_dut/u_core/clr
add_wave -radix unsigned /tb_fifo_sync_wb/u_dut/u_core/count

# Vivado sources this file in place of its own run step (xsim.simulate.custom_tcl):
# run to the bench's $finish (PASS / FAIL line in the Tcl console).
run -all
