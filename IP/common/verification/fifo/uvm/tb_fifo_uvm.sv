// tb_fifo_uvm.sv - UVM testbench top for claude_fifo_sync (fifo_uvm_pkg).
//
// Clock (10 ns), reset (8 cycles at start, plus vif.rst_req from the tests), the DUT with
// the parameters of this top (set per run with -generic_top / -pvalue; SV or VHDL DUT from
// the runner's file list), and the parameters in uvm_config_db for the scoreboard.

`timescale 1ns / 1ps

module tb_fifo_uvm #(
  parameter int unsigned W         = 16,
  parameter int unsigned DEPTH     = 16,
  parameter int unsigned FWFT      = 0,
  parameter int unsigned MEM_STYLE = 0,
  parameter int unsigned TECH      = 0,
  parameter int unsigned ECC_EN    = 0
);

  import uvm_pkg::*;
  import fifo_uvm_pkg::*;

  localparam int unsigned CW = $clog2(DEPTH + 1);

  logic clk = 1'b0;
  logic por_n = 1'b0;
  always #5 clk = ~clk;

  fifo_uvm_if vif (.clk(clk));

  initial begin
    repeat (8) @(posedge clk);
    por_n <= 1'b1;
  end
  assign vif.rst_n = por_n & ~vif.rst_req;

  logic [W-1:0]  rd_data;
  logic [CW-1:0] count;

  claude_fifo_sync #(
    .W         (W),
    .DEPTH     (DEPTH),
    .FWFT      (FWFT),
    .MEM_STYLE (MEM_STYLE),
    .TECH      (TECH),
    .ECC_EN    (ECC_EN)
  ) u_dut (
    .clk          (clk),
    .rst_n        (vif.rst_n),
    .clr          (vif.clr),
    .wr_en        (vif.wr_en),
    .wr_data      (vif.wr_data[W-1:0]),
    .full         (vif.full),
    .rd_en        (vif.rd_en),
    .rd_data      (rd_data),
    .empty        (vif.empty),
    .count        (count),
    .af_thresh    (vif.af_thresh[CW-1:0]),
    .ae_thresh    (vif.ae_thresh[CW-1:0]),
    .almost_full  (vif.almost_full),
    .almost_empty (vif.almost_empty),
    .overflow     (vif.overflow),
    .underflow    (vif.underflow),
    .ecc_inj      (vif.ecc_inj),
    .ecc_corr     (vif.ecc_corr),
    .ecc_uncorr   (vif.ecc_uncorr),
    .test_mode_i  (1'b0),
    .scan_en_i    (1'b0)
  );

  assign vif.rd_data = rd_data;   // zero-extended
  assign vif.count   = count;

  initial begin
    vif.rst_req   = 1'b0;
    vif.clr       = 1'b0;
    vif.wr_en     = 1'b0;
    vif.rd_en     = 1'b0;
    vif.wr_data   = '0;
    vif.ecc_inj   = 2'b00;
    vif.af_thresh = DEPTH - 1;
    vif.ae_thresh = 1;
    uvm_config_db #(virtual fifo_uvm_if)::set(null, "*", "vif", vif);
    uvm_config_db #(int unsigned)::set(null, "*", "W", W);
    uvm_config_db #(int unsigned)::set(null, "*", "DEPTH", DEPTH);
    uvm_config_db #(int unsigned)::set(null, "*", "FWFT", FWFT);
    uvm_config_db #(int unsigned)::set(null, "*", "MEM_STYLE", MEM_STYLE);
    uvm_config_db #(int unsigned)::set(null, "*", "ECC_EN", ECC_EN);
    run_test();
  end

endmodule : tb_fifo_uvm
