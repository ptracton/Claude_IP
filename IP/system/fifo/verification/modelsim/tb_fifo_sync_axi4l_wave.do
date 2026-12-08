# tb_fifo_sync_axi4l_wave.do - ModelSim waveforms of the fifo_sync_axi4l bench
# (loaded by tb_fifo_sync_axi4l.do).
onerror {resume}
quietly WaveActivateNextPane {} 0
add wave -noupdate -divider {Clock & Reset}
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/clk
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/rst_n
add wave -noupdate -divider {Bench}
add wave -noupdate -radix unsigned /tb_fifo_sync_axi4l/cyc
add wave -noupdate -radix unsigned /tb_fifo_sync_axi4l/fails
add wave -noupdate -divider {AXI4-Lite Bus}
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/AWVALID
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/AWREADY
add wave -noupdate -radix hexadecimal /tb_fifo_sync_axi4l/AWADDR
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/WVALID
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/WREADY
add wave -noupdate -radix hexadecimal /tb_fifo_sync_axi4l/WDATA
add wave -noupdate -radix hexadecimal /tb_fifo_sync_axi4l/WSTRB
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/BVALID
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/BREADY
add wave -noupdate -radix hexadecimal /tb_fifo_sync_axi4l/BRESP
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/ARVALID
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/ARREADY
add wave -noupdate -radix hexadecimal /tb_fifo_sync_axi4l/ARADDR
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/RVALID
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/RREADY
add wave -noupdate -radix hexadecimal /tb_fifo_sync_axi4l/RDATA
add wave -noupdate -radix hexadecimal /tb_fifo_sync_axi4l/RRESP
add wave -noupdate -divider {Native port}
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/fifo_wr_en
add wave -noupdate -radix hexadecimal /tb_fifo_sync_axi4l/fifo_wr_data
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/fifo_full
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/fifo_rd_en
add wave -noupdate -radix hexadecimal /tb_fifo_sync_axi4l/fifo_rd_data
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/fifo_empty
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/fifo_ecc_uncorr
add wave -noupdate -divider {Side-band, DMA, DFT}
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/irq_o
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/idle_o
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/dbg_freeze_i
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/dma_tx_req_o
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/dma_tx_ack_i
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/dma_rx_req_o
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/dma_rx_ack_i
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/test_mode_i
add wave -noupdate -divider {DUT: regfile}
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/u_dut/u_regfile/wr_en
add wave -noupdate -radix hexadecimal /tb_fifo_sync_axi4l/u_dut/u_regfile/wr_addr
add wave -noupdate -radix hexadecimal /tb_fifo_sync_axi4l/u_dut/u_regfile/wr_data
add wave -noupdate -radix hexadecimal /tb_fifo_sync_axi4l/u_dut/u_regfile/wr_strb
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/u_dut/u_regfile/wr_err
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/u_dut/u_regfile/rd_en
add wave -noupdate -radix hexadecimal /tb_fifo_sync_axi4l/u_dut/u_regfile/rd_addr
add wave -noupdate -radix hexadecimal /tb_fifo_sync_axi4l/u_dut/u_regfile/rd_data
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/u_dut/u_regfile/rd_peek
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/u_dut/u_regfile/rd_err
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/u_dut/u_regfile/bus_push
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/u_dut/u_regfile/bus_pop
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/u_dut/u_regfile/clr_req
add wave -noupdate -radix hexadecimal /tb_fifo_sync_axi4l/u_dut/u_regfile/ecc_inj
add wave -noupdate -radix unsigned /tb_fifo_sync_axi4l/u_dut/u_regfile/st_level
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/u_dut/u_regfile/ev_overflow
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/u_dut/u_regfile/ev_underflow
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/u_dut/u_regfile/ev_ecc_corr
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/u_dut/u_regfile/ev_ecc_uncorr
add wave -noupdate -divider {DUT: core}
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/u_dut/u_core/core_wr_en
add wave -noupdate -radix hexadecimal /tb_fifo_sync_axi4l/u_dut/u_core/core_wr_data
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/u_dut/u_core/core_rd_en
add wave -noupdate -radix hexadecimal /tb_fifo_sync_axi4l/u_dut/u_core/core_rd_data
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/u_dut/u_core/core_full
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/u_dut/u_core/core_empty
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/u_dut/u_core/core_ecc_corr
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/u_dut/u_core/core_ecc_uncorr
add wave -noupdate -radix binary /tb_fifo_sync_axi4l/u_dut/u_core/clr
add wave -noupdate -radix unsigned /tb_fifo_sync_axi4l/u_dut/u_core/count
TreeUpdate [SetDefaultTree]
WaveRestoreCursors {{Cursor 1} {0 ps} 0}
quietly wave cursor active 0
configure wave -namecolwidth 260
configure wave -valuecolwidth 100
configure wave -justifyvalue left
configure wave -signalnamewidth 1
configure wave -timelineunits ns
update
