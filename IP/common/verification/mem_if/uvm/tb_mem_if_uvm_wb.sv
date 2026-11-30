// tb_mem_if_uvm_wb.sv — UVM testbench top for claude_wb_mem_if (mem_if_uvm_pkg).
//
// Generated layout shared by tb_mem_if_uvm_{apb,ahb,axi4l,wb}.sv (edit all four alike):
//   claude_uvm_bus_if (Wishbone B4 classic) ─► claude_wb_mem_if (DUT) ─ mem_* ─► claude_mem_model
// The DUT may be the SV or the VHDL adapter (the runner's file list picks it). Clock 10 ns,
// reset 8 cycles (plus ctl.rst_req), model knobs and backdoor through claude_uvm_ctl_if.
// Parameters (set per run with -generic_top / -pvalue): DATA_W (8, 16, 32), ADDR_W (32).

`timescale 1ns / 1ps

module tb_mem_if_uvm_wb #(
  parameter int unsigned DATA_W = 32,
  parameter int unsigned ADDR_W = 32
);

  import uvm_pkg::*;
  import mem_if_uvm_pkg::*;

  localparam int unsigned StrbW = DATA_W / 8;

  logic clk = 1'b0;
  logic por_n = 1'b0;
  logic rst_n;
  always #5 clk = ~clk;

  claude_uvm_ctl_if ctl (.clk(clk));
  claude_uvm_bus_if b (.clk(clk), .rst_n(rst_n));

  initial begin
    repeat (8) @(posedge clk);
    por_n <= 1'b1;
  end
  assign rst_n = por_n & ~ctl.rst_req;

  logic                t_req, t_gnt, t_we, t_rvalid, t_err;
  logic [ADDR_W-1:0]   t_addr;
  logic [StrbW-1:0]    t_be;
  logic [DATA_W-1:0]   t_wdata, t_rdata;
  logic [DATA_W-1:0]   dat_r;
  logic                rst;
  assign rst = ~rst_n;

  claude_wb_mem_if #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_dut (
    .CLK_I       (clk),
    .RST_I       (rst),
    .CYC_I       (b.CYC),
    .STB_I       (b.STB),
    .WE_I        (b.WE),
    .ADR_I       (b.ADR[ADDR_W-1:0]),
    .DAT_I       (b.DAT_W[DATA_W-1:0]),
    .SEL_I       (b.SEL[StrbW-1:0]),
    .DAT_O       (dat_r),
    .ACK_O       (b.ACK),
    .ERR_O       (b.ERR),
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
  assign b.DAT_R = dat_r;   // zero-extended

  // 1024 words from address 0; an access at or above them is an error (OOR_ERR).
  claude_mem_model #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .BASE(64'h0), .SIZE(1024 * StrbW),
                     .OOR_ERR(1'b1), .SEED(29)) u_tgt (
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
    uvm_config_db #(virtual claude_uvm_bus_if)::set(null, "*", "vif", b);
    uvm_config_db #(virtual claude_uvm_ctl_if)::set(null, "*", "ctl_vif", ctl);
    uvm_config_db #(int unsigned)::set(null, "*", "DATA_W", DATA_W);
    uvm_config_db #(string)::set(null, "*", "PROTO", "wb");
    run_test();
  end

endmodule : tb_mem_if_uvm_wb
