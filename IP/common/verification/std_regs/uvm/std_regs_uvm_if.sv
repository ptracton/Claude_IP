// std_regs_uvm_if.sv - signal bundle of the claude_std_regs UVM bench (tb_std_regs_uvm.sv,
// std_regs_uvm_pkg.sv). Interrupt vectors are 32 bits (the maximum IRQ_N); the top connects
// the low IRQ_N bits to the DUT. Compiled before the package.

`timescale 1ns / 1ps

interface std_regs_uvm_if (input logic clk);
  logic        rst_req;          // test-requested reset (synchronous, active high)
  logic        rst_n;            // DUT reset as applied (monitor)
  logic        test_mode_i;
  logic        wr_en;
  logic [9:0]  wr_addr;
  logic [31:0] wr_data;
  logic [3:0]  wr_strb;
  logic [9:0]  rd_addr;
  logic [31:0] rd_val;
  logic        wr_bad;
  logic        rd_bad;
  logic        reg_err_i;
  logic        dbg_freeze_i;
  logic        freeze_o;
  logic        err_en_o;
  logic [1:0]  freeze_action_o;
  logic        soft_rst_o;
  logic        soft_busy_i;
  logic        halt_req_o;
  logic        abort_o;
  logic        halted_i;
  logic        frame_err_i;
  logic [31:0] irq_level_i;
  logic [31:0] irq_event_i;
  logic        irq_o;
  logic [31:0] evt_en_o;
  logic [31:0] evt_miss_i;
  logic        dma_tx_en_o;
  logic        dma_rx_en_o;
  logic [1:0]  dma_burst_o;
  logic [11:0] dma_tx_wm_o;
  logic [11:0] dma_rx_wm_o;
  logic        dma_tx_ack_err_i;
  logic        dma_rx_ack_err_i;
  logic [15:0] dma_level_i;
endinterface : std_regs_uvm_if
