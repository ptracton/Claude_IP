// tb_std_regs_uvm.sv - UVM testbench top for claude_std_regs (std_regs_uvm_pkg).
//
// Clock (10 ns), reset (8 cycles at start, plus vif.rst_req from the tests), the DUT (the
// verification wrapper claude_std_regs_syn; SV or VHDL from the runner's file list) with the
// parameters of this top (set per run with -generic_top / -pvalue), and the parameters in
// uvm_config_db for the scoreboard.

`timescale 1ns / 1ps

module tb_std_regs_uvm #(
  parameter int unsigned IRQ_N          = 7,
  parameter int unsigned STICKY_LO      = 120,   // 0x0078
  parameter int unsigned STICKY_HI      = 0,
  parameter int unsigned HAS_DMA        = 1,
  parameter int unsigned HAS_FREEZE_ACT = 0,
  parameter int unsigned HAS_HALT       = 0,
  parameter int unsigned HAS_FRAME_ERR  = 0,
  parameter int unsigned EVT_N          = 0,
  parameter int unsigned MISS_LO        = 0,
  parameter int unsigned MISS_HI        = 0
);

  import uvm_pkg::*;
  import std_regs_uvm_pkg::*;

  logic clk = 1'b0;
  logic por_n = 1'b0;
  always #5 clk = ~clk;

  std_regs_uvm_if vif (.clk(clk));

  initial begin
    repeat (8) @(posedge clk);
    por_n <= 1'b1;
  end
  assign vif.rst_n = por_n & ~vif.rst_req;

  claude_std_regs_syn #(
    .IRQ_N          (IRQ_N),
    .STICKY_LO      (STICKY_LO),
    .STICKY_HI      (STICKY_HI),
    .HAS_DMA        (HAS_DMA),
    .HAS_FREEZE_ACT (HAS_FREEZE_ACT),
    .HAS_HALT       (HAS_HALT),
    .HAS_FRAME_ERR  (HAS_FRAME_ERR),
    .EVT_N          (EVT_N),
    .MISS_LO        (MISS_LO),
    .MISS_HI        (MISS_HI)
  ) u_dut (
    .clk              (clk),
    .rst_n            (vif.rst_n),
    .test_mode_i      (vif.test_mode_i),
    .wr_en            (vif.wr_en),
    .wr_addr          (vif.wr_addr),
    .wr_data          (vif.wr_data),
    .wr_strb          (vif.wr_strb),
    .rd_addr          (vif.rd_addr),
    .rd_val           (vif.rd_val),
    .wr_bad           (vif.wr_bad),
    .rd_bad           (vif.rd_bad),
    .reg_err_i        (vif.reg_err_i),
    .dbg_freeze_i     (vif.dbg_freeze_i),
    .freeze_o         (vif.freeze_o),
    .err_en_o         (vif.err_en_o),
    .freeze_action_o  (vif.freeze_action_o),
    .soft_rst_o       (vif.soft_rst_o),
    .soft_busy_i      (vif.soft_busy_i),
    .halt_req_o       (vif.halt_req_o),
    .abort_o          (vif.abort_o),
    .halted_i         (vif.halted_i),
    .frame_err_i      (vif.frame_err_i),
    .irq_level_i      (vif.irq_level_i[IRQ_N-1:0]),
    .irq_event_i      (vif.irq_event_i[IRQ_N-1:0]),
    .irq_o            (vif.irq_o),
    .evt_en_o         (vif.evt_en_o),
    .evt_miss_i       (vif.evt_miss_i),
    .dma_tx_en_o      (vif.dma_tx_en_o),
    .dma_rx_en_o      (vif.dma_rx_en_o),
    .dma_burst_o      (vif.dma_burst_o),
    .dma_tx_wm_o      (vif.dma_tx_wm_o),
    .dma_rx_wm_o      (vif.dma_rx_wm_o),
    .dma_tx_ack_err_i (vif.dma_tx_ack_err_i),
    .dma_rx_ack_err_i (vif.dma_rx_ack_err_i),
    .dma_level_i      (vif.dma_level_i)
  );

  initial begin
    vif.rst_req          = 1'b0;
    vif.test_mode_i      = 1'b0;
    vif.wr_en            = 1'b0;
    vif.wr_addr          = '0;
    vif.wr_data          = '0;
    vif.wr_strb          = '0;
    vif.rd_addr          = '0;
    vif.reg_err_i        = 1'b0;
    vif.dbg_freeze_i     = 1'b0;
    vif.soft_busy_i      = 1'b0;
    vif.halted_i         = 1'b0;
    vif.frame_err_i      = 1'b0;
    vif.irq_level_i      = '0;
    vif.irq_event_i      = '0;
    vif.evt_miss_i       = '0;
    vif.dma_tx_ack_err_i = 1'b0;
    vif.dma_rx_ack_err_i = 1'b0;
    vif.dma_level_i      = '0;
    uvm_config_db #(virtual std_regs_uvm_if)::set(null, "*", "vif", vif);
    uvm_config_db #(int unsigned)::set(null, "*", "IRQ_N", IRQ_N);
    uvm_config_db #(int unsigned)::set(null, "*", "STICKY", {STICKY_HI[15:0], STICKY_LO[15:0]});
    uvm_config_db #(int unsigned)::set(null, "*", "HAS_DMA", HAS_DMA);
    uvm_config_db #(int unsigned)::set(null, "*", "HAS_FREEZE_ACT", HAS_FREEZE_ACT);
    uvm_config_db #(int unsigned)::set(null, "*", "HAS_HALT", HAS_HALT);
    uvm_config_db #(int unsigned)::set(null, "*", "HAS_FRAME_ERR", HAS_FRAME_ERR);
    uvm_config_db #(int unsigned)::set(null, "*", "EVT_N", EVT_N);
    uvm_config_db #(int unsigned)::set(null, "*", "MISS", {MISS_HI[15:0], MISS_LO[15:0]});
    run_test();
  end

endmodule : tb_std_regs_uvm
