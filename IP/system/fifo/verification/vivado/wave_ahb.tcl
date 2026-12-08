# wave_ahb.tcl - Vivado xsim waveforms of the fifo_sync_ahb bench.
# Sourced by the simulation (xsim.simulate.custom_tcl); it also runs the bench.

add_wave_divider "Clock & Reset"
add_wave /tb_fifo_sync_ahb/clk
add_wave /tb_fifo_sync_ahb/rst_n

add_wave_divider "Bench"
add_wave -radix unsigned /tb_fifo_sync_ahb/cyc
add_wave -radix unsigned /tb_fifo_sync_ahb/fails

add_wave_divider "AHB-Lite Bus"
add_wave /tb_fifo_sync_ahb/HSEL
add_wave -radix hex /tb_fifo_sync_ahb/HTRANS
add_wave /tb_fifo_sync_ahb/HWRITE
add_wave -radix hex /tb_fifo_sync_ahb/HADDR
add_wave -radix hex /tb_fifo_sync_ahb/HWDATA
add_wave -radix hex /tb_fifo_sync_ahb/HWSTRB
add_wave -radix hex /tb_fifo_sync_ahb/HRDATA
add_wave /tb_fifo_sync_ahb/HREADY
add_wave /tb_fifo_sync_ahb/HRESP

add_wave_divider "Native port"
add_wave /tb_fifo_sync_ahb/fifo_wr_en
add_wave -radix hex /tb_fifo_sync_ahb/fifo_wr_data
add_wave /tb_fifo_sync_ahb/fifo_full
add_wave /tb_fifo_sync_ahb/fifo_rd_en
add_wave -radix hex /tb_fifo_sync_ahb/fifo_rd_data
add_wave /tb_fifo_sync_ahb/fifo_empty
add_wave /tb_fifo_sync_ahb/fifo_ecc_uncorr

add_wave_divider "Side-band, DMA, DFT"
add_wave /tb_fifo_sync_ahb/irq_o
add_wave /tb_fifo_sync_ahb/idle_o
add_wave /tb_fifo_sync_ahb/dbg_freeze_i
add_wave /tb_fifo_sync_ahb/dma_tx_req_o
add_wave /tb_fifo_sync_ahb/dma_tx_ack_i
add_wave /tb_fifo_sync_ahb/dma_rx_req_o
add_wave /tb_fifo_sync_ahb/dma_rx_ack_i
add_wave /tb_fifo_sync_ahb/test_mode_i

add_wave_divider "DUT: regfile"
add_wave /tb_fifo_sync_ahb/u_dut/u_regfile/wr_en
add_wave -radix hex /tb_fifo_sync_ahb/u_dut/u_regfile/wr_addr
add_wave -radix hex /tb_fifo_sync_ahb/u_dut/u_regfile/wr_data
add_wave -radix hex /tb_fifo_sync_ahb/u_dut/u_regfile/wr_strb
add_wave /tb_fifo_sync_ahb/u_dut/u_regfile/wr_err
add_wave /tb_fifo_sync_ahb/u_dut/u_regfile/rd_en
add_wave -radix hex /tb_fifo_sync_ahb/u_dut/u_regfile/rd_addr
add_wave -radix hex /tb_fifo_sync_ahb/u_dut/u_regfile/rd_data
add_wave /tb_fifo_sync_ahb/u_dut/u_regfile/rd_peek
add_wave /tb_fifo_sync_ahb/u_dut/u_regfile/rd_err
add_wave /tb_fifo_sync_ahb/u_dut/u_regfile/bus_push
add_wave /tb_fifo_sync_ahb/u_dut/u_regfile/bus_pop
add_wave /tb_fifo_sync_ahb/u_dut/u_regfile/clr_req
add_wave -radix hex /tb_fifo_sync_ahb/u_dut/u_regfile/ecc_inj
add_wave -radix unsigned /tb_fifo_sync_ahb/u_dut/u_regfile/st_level
add_wave /tb_fifo_sync_ahb/u_dut/u_regfile/ev_overflow
add_wave /tb_fifo_sync_ahb/u_dut/u_regfile/ev_underflow
add_wave /tb_fifo_sync_ahb/u_dut/u_regfile/ev_ecc_corr
add_wave /tb_fifo_sync_ahb/u_dut/u_regfile/ev_ecc_uncorr

add_wave_divider "DUT: core"
add_wave /tb_fifo_sync_ahb/u_dut/u_core/core_wr_en
add_wave -radix hex /tb_fifo_sync_ahb/u_dut/u_core/core_wr_data
add_wave /tb_fifo_sync_ahb/u_dut/u_core/core_rd_en
add_wave -radix hex /tb_fifo_sync_ahb/u_dut/u_core/core_rd_data
add_wave /tb_fifo_sync_ahb/u_dut/u_core/core_full
add_wave /tb_fifo_sync_ahb/u_dut/u_core/core_empty
add_wave /tb_fifo_sync_ahb/u_dut/u_core/core_ecc_corr
add_wave /tb_fifo_sync_ahb/u_dut/u_core/core_ecc_uncorr
add_wave /tb_fifo_sync_ahb/u_dut/u_core/clr
add_wave -radix unsigned /tb_fifo_sync_ahb/u_dut/u_core/count

# Vivado sources this file in place of its own run step (xsim.simulate.custom_tcl):
# run to the bench's $finish (PASS / FAIL line in the Tcl console).
run -all
