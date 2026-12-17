// tb_sys_ahb.sv — Master-adapter system test, AHB-Lite: two claude_ahb_mst_if masters through
// bus_matrix_ahb (signed-off default configuration: 2 masters, 4 slaves) to four
// claude_ahb_mem_if slave adapters, each with a claude_mem_model. Tests and checks:
// sys_tests.sv. Every unit is instantiated with its default parameters (DATA_W = ADDR_W = 32),
// so the master / slave adapters and the bus_matrix may each be SV or VHDL (the runner's
// file list picks the language; verify_mst_if.py --sys).
// The bus_matrix has no HPROT / HNONSEC / HBURST / HMASTLOCK; M_HSEL is tied high.

`timescale 1ns / 1ps

module tb_sys_ahb;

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

  logic [1:0]   M_HWRITE, M_HREADY, M_HRESP;
  logic [3:0]   M_HTRANS;
  logic [5:0]   M_HSIZE;
  logic [63:0]  M_HADDR, M_HWDATA, M_HRDATA;
  logic [7:0]   M_HWSTRB;
  logic [3:0]   S_HSEL, S_HWRITE, S_HREADY, S_HRESP;
  logic [7:0]   S_HTRANS;
  logic [11:0]  S_HSIZE;
  logic [127:0] S_HADDR, S_HWDATA, S_HRDATA;
  logic [15:0]  S_HWSTRB;

  for (genvar i = 0; i < 2; i++) begin : g_m
    claude_ahb_mst_if u_mst (
      .HCLK(clk), .HRESETn(rst_n), .HADDR(M_HADDR[32*i +: 32]), .HTRANS(M_HTRANS[2*i +: 2]),
      .HWRITE(M_HWRITE[i]), .HSIZE(M_HSIZE[3*i +: 3]), .HBURST(), .HPROT(), .HMASTLOCK(),
      .HNONSEC(), .HWDATA(M_HWDATA[32*i +: 32]), .HWSTRB(M_HWSTRB[4*i +: 4]),
      .HRDATA(M_HRDATA[32*i +: 32]), .HREADY(M_HREADY[i]), .HRESP(M_HRESP[i]),
      .mem_req_i(mem_req[i]), .mem_gnt_o(mem_gnt[i]), .mem_we_i(mem_we[i]),
      .mem_addr_i(mem_addr[i]), .mem_be_i(mem_be[i]), .mem_wdata_i(mem_wdata[i]),
      .mem_prot_i(mem_prot[i]), .mem_rvalid_o(mem_rvalid[i]), .mem_rdata_o(mem_rdata[i]),
      .mem_err_o(mem_err[i]));
  end

  bus_matrix_ahb u_bm (
    .clk(clk), .rst_n(rst_n),
    .M_HSEL(2'b11), .M_HADDR(M_HADDR), .M_HTRANS(M_HTRANS), .M_HWRITE(M_HWRITE),
    .M_HSIZE(M_HSIZE), .M_HWDATA(M_HWDATA), .M_HWSTRB(M_HWSTRB), .M_HREADY(M_HREADY),
    .M_HRDATA(M_HRDATA), .M_HRESP(M_HRESP),
    .S_HSEL(S_HSEL), .S_HADDR(S_HADDR), .S_HTRANS(S_HTRANS), .S_HWRITE(S_HWRITE),
    .S_HSIZE(S_HSIZE), .S_HWDATA(S_HWDATA), .S_HWSTRB(S_HWSTRB), .S_HREADY(S_HREADY),
    .S_HRDATA(S_HRDATA), .S_HRESP(S_HRESP),
    .idle_o(), .test_mode_i(1'b0), .scan_en_i(1'b0));  // side-band / DFT (2026-12-17)

  // Each bus_matrix slave port is point to point: the slave's bus HREADY is its own HREADYOUT.
  for (genvar j = 0; j < 4; j++) begin : g_s
    claude_ahb_mem_if u_slv (
      .HCLK(clk), .HRESETn(rst_n), .HSEL(S_HSEL[j]), .HADDR(S_HADDR[32*j +: 32]),
      .HTRANS(S_HTRANS[2*j +: 2]), .HWRITE(S_HWRITE[j]), .HSIZE(S_HSIZE[3*j +: 3]),
      .HWDATA(S_HWDATA[32*j +: 32]), .HWSTRB(S_HWSTRB[4*j +: 4]), .HREADY(S_HREADY[j]),
      .HRDATA(S_HRDATA[32*j +: 32]), .HREADYOUT(S_HREADY[j]), .HRESP(S_HRESP[j]),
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
    run_system("tb_sys_ahb", 1500);
  end

  initial begin : p_timeout
    #(20_000_000);
    $display("FAIL tb_sys_ahb: timeout");
    $finish;
  end

endmodule : tb_sys_ahb
