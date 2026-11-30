// tb_skid_buffer_uvm.sv — UVM testbench top for claude_skid_buffer (skid_buffer_uvm_pkg).
//
// Clock (10 ns), reset (8 cycles, plus ctl.rst_req from the tests), the DUT with the
// parameters of this top (set per run with -generic_top / -G / -pvalue), and the virtual
// interfaces in uvm_config_db. The DUT may be the SV or the VHDL claude_skid_buffer (the
// runner's file list picks it). Absent optional DUT ports are 1 bit wide (spec D-S1).

`timescale 1ns / 1ps

module tb_skid_buffer_uvm #(
  parameter int unsigned DW       = 16,
  parameter int unsigned UW       = 2,
  parameter int unsigned IW       = 0,
  parameter int unsigned HAS_KEEP = 0,
  parameter int unsigned REG      = 1
);

  import uvm_pkg::*;
  import skid_buffer_uvm_pkg::*;

  localparam int unsigned UwP = (UW > 0) ? UW : 1;
  localparam int unsigned IwP = (IW > 0) ? IW : 1;
  localparam int unsigned KwP = (HAS_KEEP != 0) ? DW / 8 : 1;

  logic clk = 1'b0;
  logic por_n = 1'b0;
  logic rst_n;
  always #5 clk = ~clk;

  claude_uvm_ctl_if    ctl (.clk(clk));
  claude_uvm_stream_if s_if (.clk(clk), .rst_n(rst_n));
  claude_uvm_stream_if m_if (.clk(clk), .rst_n(rst_n));

  // Reset: low for 8 rising edges, then whenever a test requests it (at a rising edge).
  initial begin
    repeat (8) @(posedge clk);
    por_n <= 1'b1;
  end
  assign rst_n = por_n & ~ctl.rst_req;

  logic [UwP-1:0] m_tuser;
  logic [IwP-1:0] m_tid;
  logic [KwP-1:0] m_tkeep;
  logic [DW-1:0]  m_tdata;

  claude_skid_buffer #(
    .DW      (DW),
    .UW      (UW),
    .IW      (IW),
    .HAS_KEEP(HAS_KEEP),
    .REG     (REG)
  ) u_dut (
    .clk          (clk),
    .rst_n        (rst_n),
    .s_data_tvalid(s_if.tvalid),
    .s_data_tready(s_if.tready),
    .s_data_tdata (s_if.tdata[DW-1:0]),
    .s_data_tlast (s_if.tlast),
    .s_data_tuser (s_if.tuser[UwP-1:0]),
    .s_data_tid   (s_if.tid[IwP-1:0]),
    .s_data_tkeep (s_if.tkeep[KwP-1:0]),
    .m_data_tvalid(m_if.tvalid),
    .m_data_tready(m_if.tready),
    .m_data_tdata (m_tdata),
    .m_data_tlast (m_if.tlast),
    .m_data_tuser (m_tuser),
    .m_data_tid   (m_tid),
    .m_data_tkeep (m_tkeep)
  );

  // Outputs zero-extended to the interface widths (unsigned assignment; a replication of
  // MAX - width would be zero-width at the maximum).
  assign m_if.tdata = m_tdata;
  assign m_if.tuser = m_tuser;
  assign m_if.tid   = m_tid;
  assign m_if.tkeep = m_tkeep;

  initial begin
    uvm_config_db #(virtual claude_uvm_stream_if)::set(null, "*", "in_vif", s_if);
    uvm_config_db #(virtual claude_uvm_stream_if)::set(null, "*", "out_vif", m_if);
    uvm_config_db #(virtual claude_uvm_ctl_if)::set(null, "*", "ctl_vif", ctl);
    uvm_config_db #(int unsigned)::set(null, "*", "DW", DW);
    uvm_config_db #(int unsigned)::set(null, "*", "UW", UW);
    uvm_config_db #(int unsigned)::set(null, "*", "IW", IW);
    uvm_config_db #(int unsigned)::set(null, "*", "HAS_KEEP", HAS_KEEP);
    uvm_config_db #(int unsigned)::set(null, "*", "REG", REG);
    run_test();
  end

endmodule : tb_skid_buffer_uvm
