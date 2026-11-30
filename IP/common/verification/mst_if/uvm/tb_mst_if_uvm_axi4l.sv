// tb_mst_if_uvm_axi4l.sv — UVM testbench top for claude_axi4l_mst_if (mst_if_uvm_pkg).
//
// Generated layout shared by tb_mst_if_uvm_{apb,ahb,axi4l,wb}.sv (edit all four alike):
//   claude_uvm_mem_if ─► claude_axi4l_mst_if (DUT) ─ AXI4-Lite ─► claude_axi4l_mem_if ─► claude_mem_model
// The DUT may be the SV or the VHDL adapter (the runner's file list picks it); the slave
// adapter and the model are the signed-off SV ones. Clock 10 ns, reset 8 cycles (plus
// ctl.rst_req), model knobs copied from claude_uvm_ctl_if every clock.
// Parameters (set per run with -generic_top / -pvalue): DATA_W (32, 64), ADDR_W.

`timescale 1ns / 1ps

module tb_mst_if_uvm_axi4l #(
  parameter int unsigned DATA_W = 32,
  parameter int unsigned ADDR_W = 32
);

  import uvm_pkg::*;
  import mst_if_uvm_pkg::*;

  localparam int unsigned StrbW        = DATA_W / 8;
  localparam bit          SPARSE_WR_OK = 1'b1;

  logic clk = 1'b0;
  logic por_n = 1'b0;
  logic rst_n;
  always #5 clk = ~clk;

  claude_uvm_ctl_if ctl (.clk(clk));
  claude_uvm_mem_if m (.clk(clk), .rst_n(rst_n));

  initial begin
    repeat (8) @(posedge clk);
    por_n <= 1'b1;
  end
  assign rst_n = por_n & ~ctl.rst_req;

  logic [DATA_W-1:0] mem_rdata;
  assign m.rdata = mem_rdata;   // zero-extended to the interface width

  logic                AWVALID, AWREADY, WVALID, WREADY, BVALID, BREADY;
  logic                ARVALID, ARREADY, RVALID, RREADY;
  logic [ADDR_W-1:0]   AWADDR, ARADDR;
  logic [2:0]          AWPROT, ARPROT;
  logic [DATA_W-1:0]   WDATA, RDATA;
  logic [StrbW-1:0]    WSTRB;
  logic [1:0]          BRESP, RRESP;

  logic                t_req, t_gnt, t_we, t_rvalid, t_err;
  logic [ADDR_W-1:0]   t_addr;
  logic [StrbW-1:0]    t_be;
  logic [DATA_W-1:0]   t_wdata, t_rdata;

  claude_axi4l_mst_if #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_dut (
    .ACLK        (clk),
    .ARESETn     (rst_n),
    .AWVALID     (AWVALID),
    .AWREADY     (AWREADY),
    .AWADDR      (AWADDR),
    .AWPROT      (AWPROT),
    .WVALID      (WVALID),
    .WREADY      (WREADY),
    .WDATA       (WDATA),
    .WSTRB       (WSTRB),
    .BVALID      (BVALID),
    .BREADY      (BREADY),
    .BRESP       (BRESP),
    .ARVALID     (ARVALID),
    .ARREADY     (ARREADY),
    .ARADDR      (ARADDR),
    .ARPROT      (ARPROT),
    .RVALID      (RVALID),
    .RREADY      (RREADY),
    .RDATA       (RDATA),
    .RRESP       (RRESP),
    .mem_req_i   (m.req),
    .mem_gnt_o   (m.gnt),
    .mem_we_i    (m.we),
    .mem_addr_i  (m.addr[ADDR_W-1:0]),
    .mem_be_i    (m.be[StrbW-1:0]),
    .mem_wdata_i (m.wdata[DATA_W-1:0]),
    .mem_prot_i  (m.prot),
    .mem_rvalid_o(m.rvalid),
    .mem_rdata_o (mem_rdata),
    .mem_err_o   (m.err)
  );

  claude_axi4l_mem_if #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_slv (
    .ACLK        (clk),
    .ARESETn     (rst_n),
    .AWVALID     (AWVALID),
    .AWREADY     (AWREADY),
    .AWADDR      (AWADDR),
    .WVALID      (WVALID),
    .WREADY      (WREADY),
    .WDATA       (WDATA),
    .WSTRB       (WSTRB),
    .BVALID      (BVALID),
    .BREADY      (BREADY),
    .BRESP       (BRESP),
    .ARVALID     (ARVALID),
    .ARREADY     (ARREADY),
    .ARADDR      (ARADDR),
    .RVALID      (RVALID),
    .RREADY      (RREADY),
    .RDATA       (RDATA),
    .RRESP       (RRESP),
    .mem_req_o   (t_req),
    .mem_gnt_i   (t_gnt),
    .mem_we_o    (t_we),
    .mem_addr_o  (t_addr),
    .mem_be_o    (t_be),
    .mem_wdata_o (t_wdata),
    .mem_rvalid_i(t_rvalid),
    .mem_rdata_i (t_rdata),
    .mem_err_i   (t_err)
  );

  // 1024 words from address 0, wrapping above; error range from the tests.
  claude_mem_model #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .BASE(64'h0), .SIZE(1024 * StrbW),
                     .OOR_ERR(1'b0), .SEED(23)) u_tgt (
    .clk       (clk),
    .rst_n     (rst_n),
    .mem_req   (t_req),
    .mem_gnt   (t_gnt),
    .mem_we    (t_we),
    .mem_addr  (t_addr),
    .mem_be    (t_be),
    .mem_wdata (t_wdata),
    .mem_rvalid(t_rvalid),
    .mem_rdata (t_rdata),
    .mem_err   (t_err)
  );

  always @(posedge clk) begin : p_ctl
    u_tgt.min_gnt_delay = ctl.gnt_min;
    u_tgt.max_gnt_delay = ctl.gnt_max;
    u_tgt.min_rsp_delay = ctl.rsp_min;
    u_tgt.max_rsp_delay = ctl.rsp_max;
    u_tgt.err_lo        = ctl.err_lo[ADDR_W-1:0];
    u_tgt.err_hi        = ctl.err_hi[ADDR_W-1:0];
    ctl.tgt_proto_err   = u_tgt.proto_errors;
    ctl.peek_data      <= u_tgt.peek(ctl.peek_addr[ADDR_W-1:0]);   // backdoor
  end

  initial begin
    uvm_config_db #(virtual claude_uvm_mem_if)::set(null, "*", "mem_vif", m);
    uvm_config_db #(virtual claude_uvm_ctl_if)::set(null, "*", "ctl_vif", ctl);
    uvm_config_db #(int unsigned)::set(null, "*", "DATA_W", DATA_W);
    uvm_config_db #(int unsigned)::set(null, "*", "ADDR_W", ADDR_W);
    uvm_config_db #(int unsigned)::set(null, "*", "SPARSE_WR_OK", SPARSE_WR_OK);
    uvm_config_db #(string)::set(null, "*", "PROTO", "axi4l");
    run_test();
  end

endmodule : tb_mst_if_uvm_axi4l
