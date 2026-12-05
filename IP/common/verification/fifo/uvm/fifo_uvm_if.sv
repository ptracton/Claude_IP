// fifo_uvm_if.sv - signal bundle of the claude_fifo_sync UVM bench (tb_fifo_uvm.sv,
// fifo_uvm_pkg.sv). Widths are the bench maxima (data 64, count / thresholds 17 bits);
// the top connects the low bits to the DUT. Compiled before the package.

`timescale 1ns / 1ps

interface fifo_uvm_if (input logic clk);
  logic        rst_req;       // test-requested reset (synchronous, active high)
  logic        rst_n;         // DUT reset as applied (monitor)
  logic        clr;
  logic        wr_en;
  logic [63:0] wr_data;
  logic        full;
  logic        rd_en;
  logic [63:0] rd_data;
  logic        empty;
  logic [16:0] count;
  logic [16:0] af_thresh;
  logic [16:0] ae_thresh;
  logic        almost_full;
  logic        almost_empty;
  logic        overflow;
  logic        underflow;
  logic [1:0]  ecc_inj;
  logic        ecc_corr;
  logic        ecc_uncorr;
endinterface : fifo_uvm_if
