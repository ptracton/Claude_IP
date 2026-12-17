// tb_sys_apb.sv — Master-adapter system test, APB4: two claude_apb_mst_if masters through
// bus_matrix_apb (signed-off default configuration: 2 masters, 4 slaves) to four
// claude_apb_mem_if slave adapters, each with a claude_mem_model. Tests and checks:
// sys_tests.sv. Every unit is instantiated with its default parameters (DATA_W = ADDR_W = 32),
// so the master / slave adapters and the bus_matrix may each be SV or VHDL (the runner's
// file list picks the language; verify_mst_if.py --sys).
// The bus_matrix has no PPROT: the adapters' PPROT is left open.

`timescale 1ns / 1ps

module tb_sys_apb;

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

  logic [1:0]   M_PSEL, M_PENABLE, M_PWRITE, M_PREADY, M_PSLVERR;
  logic [63:0]  M_PADDR, M_PWDATA, M_PRDATA;
  logic [7:0]   M_PSTRB;
  logic [3:0]   S_PSEL, S_PENABLE, S_PWRITE, S_PREADY, S_PSLVERR;
  logic [127:0] S_PADDR, S_PWDATA, S_PRDATA;
  logic [15:0]  S_PSTRB;

  for (genvar i = 0; i < 2; i++) begin : g_m
    claude_apb_mst_if u_mst (
      .PCLK(clk), .PRESETn(rst_n), .PSEL(M_PSEL[i]), .PENABLE(M_PENABLE[i]),
      .PADDR(M_PADDR[32*i +: 32]), .PWRITE(M_PWRITE[i]), .PWDATA(M_PWDATA[32*i +: 32]),
      .PSTRB(M_PSTRB[4*i +: 4]), .PPROT(), .PRDATA(M_PRDATA[32*i +: 32]),
      .PREADY(M_PREADY[i]), .PSLVERR(M_PSLVERR[i]),
      .mem_req_i(mem_req[i]), .mem_gnt_o(mem_gnt[i]), .mem_we_i(mem_we[i]),
      .mem_addr_i(mem_addr[i]), .mem_be_i(mem_be[i]), .mem_wdata_i(mem_wdata[i]),
      .mem_prot_i(mem_prot[i]), .mem_rvalid_o(mem_rvalid[i]), .mem_rdata_o(mem_rdata[i]),
      .mem_err_o(mem_err[i]));
  end

  bus_matrix_apb u_bm (
    .clk(clk), .rst_n(rst_n),
    .M_PSEL(M_PSEL), .M_PENABLE(M_PENABLE), .M_PADDR(M_PADDR), .M_PWRITE(M_PWRITE),
    .M_PWDATA(M_PWDATA), .M_PSTRB(M_PSTRB), .M_PRDATA(M_PRDATA), .M_PREADY(M_PREADY),
    .M_PSLVERR(M_PSLVERR),
    .S_PSEL(S_PSEL), .S_PENABLE(S_PENABLE), .S_PADDR(S_PADDR), .S_PWRITE(S_PWRITE),
    .S_PWDATA(S_PWDATA), .S_PSTRB(S_PSTRB), .S_PRDATA(S_PRDATA), .S_PREADY(S_PREADY),
    .S_PSLVERR(S_PSLVERR),
    .idle_o(), .test_mode_i(1'b0), .scan_en_i(1'b0));  // side-band / DFT (2026-12-17)

  for (genvar j = 0; j < 4; j++) begin : g_s
    claude_apb_mem_if u_slv (
      .PCLK(clk), .PRESETn(rst_n), .PSEL(S_PSEL[j]), .PENABLE(S_PENABLE[j]),
      .PADDR(S_PADDR[32*j +: 32]), .PWRITE(S_PWRITE[j]), .PWDATA(S_PWDATA[32*j +: 32]),
      .PSTRB(S_PSTRB[4*j +: 4]), .PRDATA(S_PRDATA[32*j +: 32]), .PREADY(S_PREADY[j]),
      .PSLVERR(S_PSLVERR[j]),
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
    run_system("tb_sys_apb", 1500);
  end

  initial begin : p_timeout
    #(20_000_000);
    $display("FAIL tb_sys_apb: timeout");
    $finish;
  end

endmodule : tb_sys_apb
