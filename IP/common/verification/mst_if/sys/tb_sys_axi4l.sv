// tb_sys_axi4l.sv — Master-adapter system test, AXI4-Lite: two claude_axi4l_mst_if masters through
// bus_matrix_axi4l (signed-off default configuration: 2 masters, 4 slaves) to four
// claude_axi4l_mem_if slave adapters, each with a claude_mem_model. Tests and checks:
// sys_tests.sv. Every unit is instantiated with its default parameters (DATA_W = ADDR_W = 32),
// so the master / slave adapters and the bus_matrix may each be SV or VHDL (the runner's
// file list picks the language; verify_mst_if.py --sys).
// The bus_matrix has no AxPROT: the adapters' AWPROT / ARPROT are left open.

`timescale 1ns / 1ps

module tb_sys_axi4l;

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

  logic [1:0]   M_AWVALID, M_AWREADY, M_WVALID, M_WREADY, M_BVALID, M_BREADY;
  logic [1:0]   M_ARVALID, M_ARREADY, M_RVALID, M_RREADY;
  logic [3:0]   M_BRESP, M_RRESP;
  logic [63:0]  M_AWADDR, M_ARADDR, M_WDATA, M_RDATA;
  logic [7:0]   M_WSTRB;
  logic [3:0]   S_AWVALID, S_AWREADY, S_WVALID, S_WREADY, S_BVALID, S_BREADY;
  logic [3:0]   S_ARVALID, S_ARREADY, S_RVALID, S_RREADY;
  logic [7:0]   S_BRESP, S_RRESP;
  logic [127:0] S_AWADDR, S_ARADDR, S_WDATA, S_RDATA;
  logic [15:0]  S_WSTRB;

  for (genvar i = 0; i < 2; i++) begin : g_m
    claude_axi4l_mst_if u_mst (
      .ACLK(clk), .ARESETn(rst_n),
      .AWVALID(M_AWVALID[i]), .AWREADY(M_AWREADY[i]), .AWADDR(M_AWADDR[32*i +: 32]), .AWPROT(),
      .WVALID(M_WVALID[i]), .WREADY(M_WREADY[i]), .WDATA(M_WDATA[32*i +: 32]),
      .WSTRB(M_WSTRB[4*i +: 4]), .BVALID(M_BVALID[i]), .BREADY(M_BREADY[i]),
      .BRESP(M_BRESP[2*i +: 2]), .ARVALID(M_ARVALID[i]), .ARREADY(M_ARREADY[i]),
      .ARADDR(M_ARADDR[32*i +: 32]), .ARPROT(), .RVALID(M_RVALID[i]), .RREADY(M_RREADY[i]),
      .RDATA(M_RDATA[32*i +: 32]), .RRESP(M_RRESP[2*i +: 2]),
      .mem_req_i(mem_req[i]), .mem_gnt_o(mem_gnt[i]), .mem_we_i(mem_we[i]),
      .mem_addr_i(mem_addr[i]), .mem_be_i(mem_be[i]), .mem_wdata_i(mem_wdata[i]),
      .mem_prot_i(mem_prot[i]), .mem_rvalid_o(mem_rvalid[i]), .mem_rdata_o(mem_rdata[i]),
      .mem_err_o(mem_err[i]));
  end

  bus_matrix_axi4l u_bm (
    .clk(clk), .rst_n(rst_n),
    .M_AWVALID(M_AWVALID), .M_AWREADY(M_AWREADY), .M_AWADDR(M_AWADDR), .M_WVALID(M_WVALID),
    .M_WREADY(M_WREADY), .M_WDATA(M_WDATA), .M_WSTRB(M_WSTRB), .M_BVALID(M_BVALID),
    .M_BREADY(M_BREADY), .M_BRESP(M_BRESP), .M_ARVALID(M_ARVALID), .M_ARREADY(M_ARREADY),
    .M_ARADDR(M_ARADDR), .M_RVALID(M_RVALID), .M_RREADY(M_RREADY), .M_RDATA(M_RDATA),
    .M_RRESP(M_RRESP),
    .S_AWVALID(S_AWVALID), .S_AWREADY(S_AWREADY), .S_AWADDR(S_AWADDR), .S_WVALID(S_WVALID),
    .S_WREADY(S_WREADY), .S_WDATA(S_WDATA), .S_WSTRB(S_WSTRB), .S_BVALID(S_BVALID),
    .S_BREADY(S_BREADY), .S_BRESP(S_BRESP), .S_ARVALID(S_ARVALID), .S_ARREADY(S_ARREADY),
    .S_ARADDR(S_ARADDR), .S_RVALID(S_RVALID), .S_RREADY(S_RREADY), .S_RDATA(S_RDATA),
    .S_RRESP(S_RRESP),
    .idle_o(), .test_mode_i(1'b0), .scan_en_i(1'b0));  // side-band / DFT (2026-12-17)

  for (genvar j = 0; j < 4; j++) begin : g_s
    claude_axi4l_mem_if u_slv (
      .ACLK(clk), .ARESETn(rst_n),
      .AWVALID(S_AWVALID[j]), .AWREADY(S_AWREADY[j]), .AWADDR(S_AWADDR[32*j +: 32]),
      .WVALID(S_WVALID[j]), .WREADY(S_WREADY[j]), .WDATA(S_WDATA[32*j +: 32]),
      .WSTRB(S_WSTRB[4*j +: 4]), .BVALID(S_BVALID[j]), .BREADY(S_BREADY[j]),
      .BRESP(S_BRESP[2*j +: 2]), .ARVALID(S_ARVALID[j]), .ARREADY(S_ARREADY[j]),
      .ARADDR(S_ARADDR[32*j +: 32]), .RVALID(S_RVALID[j]), .RREADY(S_RREADY[j]),
      .RDATA(S_RDATA[32*j +: 32]), .RRESP(S_RRESP[2*j +: 2]),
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
    run_system("tb_sys_axi4l", 1500);
  end

  initial begin : p_timeout
    #(20_000_000);
    $display("FAIL tb_sys_axi4l: timeout");
    $finish;
  end

endmodule : tb_sys_axi4l
