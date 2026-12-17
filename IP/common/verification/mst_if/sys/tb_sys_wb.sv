// tb_sys_wb.sv — Master-adapter system test, Wishbone B4: two claude_wb_mst_if masters through
// bus_matrix_wb (signed-off default configuration: 2 masters, 4 slaves) to four
// claude_wb_mem_if slave adapters, each with a claude_mem_model. Tests and checks:
// sys_tests.sv. Every unit is instantiated with its default parameters (DATA_W = ADDR_W = 32),
// so the master / slave adapters and the bus_matrix may each be SV or VHDL (the runner's
// file list picks the language; verify_mst_if.py --sys).
// The bus_matrix has no RTY: RTY_I is tied low.

`timescale 1ns / 1ps

module tb_sys_wb;

  localparam int unsigned CLK_PERIOD = 10;

  logic clk = 1'b0;
  logic rst_n;
  always #(CLK_PERIOD / 2) clk = ~clk;

  // mem_* between each BFM and its master adapter
  logic        mem_req [2], mem_gnt [2], mem_we [2], mem_rvalid [2], mem_err [2];
  logic [31:0] mem_addr [2], mem_wdata [2], mem_rdata [2];
  logic [3:0]  mem_be [2];
  logic [2:0]  mem_prot [2];

  // mem_* between each slave adapter and its memory model
  logic        t_req [4], t_gnt [4], t_we [4], t_rvalid [4], t_err [4];
  logic [31:0] t_addr [4], t_wdata [4], t_rdata [4];
  logic [3:0]  t_be [4];

`include "sys_tests.sv"

  logic         rst;
  assign rst = ~rst_n;                        // Wishbone adapters: active-high reset

  logic [1:0]   M_CYC, M_STB, M_WE, M_ACK, M_ERR;
  logic [63:0]  M_ADR, M_DAT_W, M_DAT_R;
  logic [7:0]   M_SEL;
  logic [3:0]   S_CYC, S_STB, S_WE, S_ACK, S_ERR;
  logic [127:0] S_ADR, S_DAT_W, S_DAT_R;
  logic [15:0]  S_SEL;

  for (genvar i = 0; i < 2; i++) begin : g_m
    claude_wb_mst_if u_mst (
      .CLK_I(clk), .RST_I(rst), .CYC_O(M_CYC[i]), .STB_O(M_STB[i]), .WE_O(M_WE[i]),
      .ADR_O(M_ADR[32*i +: 32]), .DAT_O(M_DAT_W[32*i +: 32]), .SEL_O(M_SEL[4*i +: 4]),
      .DAT_I(M_DAT_R[32*i +: 32]), .ACK_I(M_ACK[i]), .ERR_I(M_ERR[i]), .RTY_I(1'b0),
      .mem_req_i(mem_req[i]), .mem_gnt_o(mem_gnt[i]), .mem_we_i(mem_we[i]),
      .mem_addr_i(mem_addr[i]), .mem_be_i(mem_be[i]), .mem_wdata_i(mem_wdata[i]),
      .mem_prot_i(mem_prot[i]), .mem_rvalid_o(mem_rvalid[i]), .mem_rdata_o(mem_rdata[i]),
      .mem_err_o(mem_err[i]));
  end

  bus_matrix_wb u_bm (
    .clk(clk), .rst_n(rst_n),
    .M_CYC(M_CYC), .M_STB(M_STB), .M_WE(M_WE), .M_ADR(M_ADR), .M_DAT_I(M_DAT_W),
    .M_SEL(M_SEL), .M_DAT_O(M_DAT_R), .M_ACK(M_ACK), .M_ERR(M_ERR),
    .S_CYC(S_CYC), .S_STB(S_STB), .S_WE(S_WE), .S_ADR(S_ADR), .S_DAT_O(S_DAT_W),
    .S_SEL(S_SEL), .S_DAT_I(S_DAT_R), .S_ACK(S_ACK), .S_ERR(S_ERR),
    .idle_o(), .test_mode_i(1'b0), .scan_en_i(1'b0));  // side-band / DFT (2026-12-17)

  for (genvar j = 0; j < 4; j++) begin : g_s
    claude_wb_mem_if u_slv (
      .CLK_I(clk), .RST_I(rst), .CYC_I(S_CYC[j]), .STB_I(S_STB[j]), .WE_I(S_WE[j]),
      .ADR_I(S_ADR[32*j +: 32]), .DAT_I(S_DAT_W[32*j +: 32]), .SEL_I(S_SEL[4*j +: 4]),
      .DAT_O(S_DAT_R[32*j +: 32]), .ACK_O(S_ACK[j]), .ERR_O(S_ERR[j]),
      .mem_req_o(t_req[j]), .mem_gnt_i(t_gnt[j]), .mem_we_o(t_we[j]), .mem_addr_o(t_addr[j]),
      .mem_be_o(t_be[j]), .mem_wdata_o(t_wdata[j]), .mem_rvalid_i(t_rvalid[j]),
      .mem_rdata_i(t_rdata[j]), .mem_err_i(t_err[j]));
    claude_mem_model #(.DATA_W(32), .ADDR_W(32), .BASE({32'h0, S_BASE(j)}), .SIZE(S_SIZE(j)),
                       .OOR_ERR(1'b1), .SEED(17 + j)) u_mem (
      .clk(clk), .rst_n(rst_n), .mem_req(t_req[j]), .mem_gnt(t_gnt[j]), .mem_we(t_we[j]),
      .mem_addr(t_addr[j]), .mem_be(t_be[j]), .mem_wdata(t_wdata[j]), .mem_rvalid(t_rvalid[j]),
      .mem_rdata(t_rdata[j]), .mem_err(t_err[j]));
  end

  initial begin : p_main
    run_system("tb_sys_wb", 1500);
  end

  initial begin : p_timeout
    #(20_000_000);
    $display("FAIL tb_sys_wb: timeout");
    $finish;
  end

endmodule : tb_sys_wb
