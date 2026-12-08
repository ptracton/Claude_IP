# tb_fifo_sync_ahb_wave.do - ModelSim waveforms of the fifo_sync_ahb bench
# (loaded by tb_fifo_sync_ahb.do).
onerror {resume}
quietly WaveActivateNextPane {} 0
add wave -noupdate -divider {Clock & Reset}
add wave -noupdate -radix binary /tb_fifo_sync_ahb/clk
add wave -noupdate -radix binary /tb_fifo_sync_ahb/rst_n
add wave -noupdate -divider {Bench}
add wave -noupdate -radix unsigned /tb_fifo_sync_ahb/cyc
add wave -noupdate -radix unsigned /tb_fifo_sync_ahb/fails
add wave -noupdate -divider {AHB-Lite Bus}
add wave -noupdate -radix binary /tb_fifo_sync_ahb/HSEL
add wave -noupdate -radix hexadecimal /tb_fifo_sync_ahb/HTRANS
add wave -noupdate -radix binary /tb_fifo_sync_ahb/HWRITE
add wave -noupdate -radix hexadecimal /tb_fifo_sync_ahb/HADDR
add wave -noupdate -radix hexadecimal /tb_fifo_sync_ahb/HWDATA
add wave -noupdate -radix hexadecimal /tb_fifo_sync_ahb/HWSTRB
add wave -noupdate -radix hexadecimal /tb_fifo_sync_ahb/HRDATA
add wave -noupdate -radix binary /tb_fifo_sync_ahb/HREADY
add wave -noupdate -radix binary /tb_fifo_sync_ahb/HRESP
add wave -noupdate -divider {Native port}
add wave -noupdate -radix binary /tb_fifo_sync_ahb/fifo_wr_en
add wave -noupdate -radix hexadecimal /tb_fifo_sync_ahb/fifo_wr_data
add wave -noupdate -radix binary /tb_fifo_sync_ahb/fifo_full
add wave -noupdate -radix binary /tb_fifo_sync_ahb/fifo_rd_en
add wave -noupdate -radix hexadecimal /tb_fifo_sync_ahb/fifo_rd_data
add wave -noupdate -radix binary /tb_fifo_sync_ahb/fifo_empty
add wave -noupdate -radix binary /tb_fifo_sync_ahb/fifo_ecc_uncorr
add wave -noupdate -divider {Side-band, DMA, DFT}
add wave -noupdate -radix binary /tb_fifo_sync_ahb/irq_o
add wave -noupdate -radix binary /tb_fifo_sync_ahb/idle_o
add wave -noupdate -radix binary /tb_fifo_sync_ahb/dbg_freeze_i
add wave -noupdate -radix binary /tb_fifo_sync_ahb/dma_tx_req_o
add wave -noupdate -radix binary /tb_fifo_sync_ahb/dma_tx_ack_i
add wave -noupdate -radix binary /tb_fifo_sync_ahb/dma_rx_req_o
add wave -noupdate -radix binary /tb_fifo_sync_ahb/dma_rx_ack_i
add wave -noupdate -radix binary /tb_fifo_sync_ahb/test_mode_i
add wave -noupdate -divider {DUT: regfile}
add wave -noupdate -radix binary /tb_fifo_sync_ahb/u_dut/u_regfile/wr_en
add wave -noupdate -radix hexadecimal /tb_fifo_sync_ahb/u_dut/u_regfile/wr_addr
add wave -noupdate -radix hexadecimal /tb_fifo_sync_ahb/u_dut/u_regfile/wr_data
add wave -noupdate -radix hexadecimal /tb_fifo_sync_ahb/u_dut/u_regfile/wr_strb
add wave -noupdate -radix binary /tb_fifo_sync_ahb/u_dut/u_regfile/wr_err
add wave -noupdate -radix binary /tb_fifo_sync_ahb/u_dut/u_regfile/rd_en
add wave -noupdate -radix hexadecimal /tb_fifo_sync_ahb/u_dut/u_regfile/rd_addr
add wave -noupdate -radix hexadecimal /tb_fifo_sync_ahb/u_dut/u_regfile/rd_data
add wave -noupdate -radix binary /tb_fifo_sync_ahb/u_dut/u_regfile/rd_peek
add wave -noupdate -radix binary /tb_fifo_sync_ahb/u_dut/u_regfile/rd_err
add wave -noupdate -radix binary /tb_fifo_sync_ahb/u_dut/u_regfile/bus_push
add wave -noupdate -radix binary /tb_fifo_sync_ahb/u_dut/u_regfile/bus_pop
add wave -noupdate -radix binary /tb_fifo_sync_ahb/u_dut/u_regfile/clr_req
add wave -noupdate -radix hexadecimal /tb_fifo_sync_ahb/u_dut/u_regfile/ecc_inj
add wave -noupdate -radix unsigned /tb_fifo_sync_ahb/u_dut/u_regfile/st_level
add wave -noupdate -radix binary /tb_fifo_sync_ahb/u_dut/u_regfile/ev_overflow
add wave -noupdate -radix binary /tb_fifo_sync_ahb/u_dut/u_regfile/ev_underflow
add wave -noupdate -radix binary /tb_fifo_sync_ahb/u_dut/u_regfile/ev_ecc_corr
add wave -noupdate -radix binary /tb_fifo_sync_ahb/u_dut/u_regfile/ev_ecc_uncorr
add wave -noupdate -divider {DUT: core}
add wave -noupdate -radix binary /tb_fifo_sync_ahb/u_dut/u_core/core_wr_en
add wave -noupdate -radix hexadecimal /tb_fifo_sync_ahb/u_dut/u_core/core_wr_data
add wave -noupdate -radix binary /tb_fifo_sync_ahb/u_dut/u_core/core_rd_en
add wave -noupdate -radix hexadecimal /tb_fifo_sync_ahb/u_dut/u_core/core_rd_data
add wave -noupdate -radix binary /tb_fifo_sync_ahb/u_dut/u_core/core_full
add wave -noupdate -radix binary /tb_fifo_sync_ahb/u_dut/u_core/core_empty
add wave -noupdate -radix binary /tb_fifo_sync_ahb/u_dut/u_core/core_ecc_corr
add wave -noupdate -radix binary /tb_fifo_sync_ahb/u_dut/u_core/core_ecc_uncorr
add wave -noupdate -radix binary /tb_fifo_sync_ahb/u_dut/u_core/clr
add wave -noupdate -radix unsigned /tb_fifo_sync_ahb/u_dut/u_core/count
TreeUpdate [SetDefaultTree]
WaveRestoreCursors {{Cursor 1} {0 ps} 0}
quietly wave cursor active 0
configure wave -namecolwidth 260
configure wave -valuecolwidth 100
configure wave -justifyvalue left
configure wave -signalnamewidth 1
configure wave -timelineunits ns
update
