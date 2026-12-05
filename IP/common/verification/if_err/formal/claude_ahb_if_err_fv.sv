// claude_ahb_if_err_fv.sv - Formal harness of claude_ahb_if_err, bound into the synthesis
// wrapper claude_ahb_if_err_syn (SV module or VHDL entity; ports clk / rst_n). Spec
// .agents/IP_SPEC_if_err.md, "Verification plan / Formal".
//
// Every port is an input. The solver is a legal AHB-Lite master (claude_ahb_fv assumptions:
// single transfers, address / data held while HREADY is low) and the regfile (rd_data /
// wr_err / rd_err free). Properties: claude_ahb_fv slave rules (s_error_two_cycle,
// s_idle_okay, s_ready_bounded), the shared regfile-side properties and the old / new miter
// (if_err_fv_common.svh), and
//   a_err_w_first   an error write: first ERROR cycle (HRESP = 1, HREADY = 0) in its wr_en
//                   cycle (zero added latency, D-E2)
//   a_err_r_first   an error read: first ERROR cycle in its rd_data cycle
//   a_rd_en_timing  rd_en exactly in the cycle after a read address phase is accepted
// The read data of an error read is not checked at completion (the second ERROR cycle);
// AHB-Lite leaves HRDATA undefined there.

module claude_ahb_if_err_fv #(
  parameter int unsigned DATA_W = 32,
  parameter int unsigned ADDR_W = 4
) (
  input logic                  clk,
  input logic                  rst_n,
  input logic                  HSEL,
  input logic [11:0]           HADDR,
  input logic [1:0]            HTRANS,
  input logic                  HWRITE,
  input logic [DATA_W-1:0]     HWDATA,
  input logic [DATA_W/8-1:0]   HWSTRB,
  input logic [DATA_W-1:0]     HRDATA,
  input logic                  HREADY,
  input logic                  HRESP,
  input logic                  wr_en,
  input logic [ADDR_W-1:0]     wr_addr,
  input logic [DATA_W-1:0]     wr_data,
  input logic [DATA_W/8-1:0]   wr_strb,
  input logic                  rd_en,
  input logic [ADDR_W-1:0]     rd_addr,
  input logic [DATA_W-1:0]     rd_data,
  input logic                  wr_err,
  input logic                  rd_err
);

  default clocking cb @(posedge clk); endclocking
  default disable iff (!rst_n);

  // ---- Bus protocol ----------------------------------------------------------------------
  logic                obs_wr_vld, obs_wr_busy, obs_rd_req, obs_rd_vld;
  logic [ADDR_W-1:0]   obs_wr_addr, obs_rd_addr;
  logic [DATA_W-1:0]   obs_wr_data, obs_rd_data;
  logic [DATA_W/8-1:0] obs_wr_strb;

  claude_ahb_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .MASTER_IS_ENV(1'b1)) u_bus (
    .HCLK(clk), .HRESETn(rst_n), .HSEL(HSEL), .HADDR(HADDR), .HTRANS(HTRANS),
    .HWRITE(HWRITE), .HWDATA(HWDATA), .HWSTRB(HWSTRB), .HRDATA(HRDATA), .HREADY(HREADY),
    .HRESP(HRESP),
    .obs_wr_vld(obs_wr_vld), .obs_wr_addr(obs_wr_addr), .obs_wr_data(obs_wr_data),
    .obs_wr_strb(obs_wr_strb), .obs_wr_busy(obs_wr_busy), .obs_rd_req(obs_rd_req),
    .obs_rd_vld(obs_rd_vld), .obs_rd_addr(obs_rd_addr), .obs_rd_data(obs_rd_data));

  // ---- Old bridge on the same inputs (miter) -----------------------------------------------
  logic [DATA_W-1:0]   o_HRDATA, o_wr_data;
  logic                o_HREADY, o_HRESP, o_wr_en, o_rd_en;
  logic [ADDR_W-1:0]   o_wr_addr, o_rd_addr;
  logic [DATA_W/8-1:0] o_wr_strb;

  claude_ahb_if #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_old (
    .HCLK(clk), .HRESETn(rst_n), .HSEL(HSEL), .HADDR(HADDR), .HTRANS(HTRANS),
    .HWRITE(HWRITE), .HWDATA(HWDATA), .HWSTRB(HWSTRB), .HRDATA(o_HRDATA),
    .HREADY(o_HREADY), .HRESP(o_HRESP), .wr_en(o_wr_en), .wr_addr(o_wr_addr),
    .wr_data(o_wr_data), .wr_strb(o_wr_strb), .rd_en(o_rd_en), .rd_addr(o_rd_addr),
    .rd_data(rd_data));

  localparam int unsigned OUTS_W = 2 * DATA_W + DATA_W / 8 + 2 * ADDR_W + 4;
  wire [OUTS_W-1:0] new_outs = {HRDATA, HREADY, HRESP, wr_en, wr_addr, wr_data, wr_strb,
                                rd_en, rd_addr};
  wire [OUTS_W-1:0] old_outs = {o_HRDATA, o_HREADY, o_HRESP, o_wr_en, o_wr_addr, o_wr_data,
                                o_wr_strb, o_rd_en, o_rd_addr};

  // ---- Completed transfers and enable windows -------------------------------------------
  logic rd_acc_q;   // a read address phase was accepted at the last edge
  always_ff @(posedge clk) begin : p_rd_acc
    if (!rst_n) rd_acc_q <= 1'b0;
    else        rd_acc_q <= obs_rd_req;
  end

  wire                c_wr        = obs_wr_vld;
  wire                c_wr_err    = HRESP;
  wire [ADDR_W-1:0]   c_wr_addr   = obs_wr_addr;
  wire [DATA_W-1:0]   c_wdata     = obs_wr_data;
  wire [DATA_W/8-1:0] c_wstrb     = obs_wr_strb;
  wire                c_rd        = obs_rd_vld;
  wire                c_rd_err    = HRESP;
  wire [ADDR_W-1:0]   c_rd_addr   = obs_rd_addr;
  wire [DATA_W-1:0]   c_rdata     = HRDATA;
  wire                c_rdata_chk = ~HRESP;
  wire                w_active    = obs_wr_busy | obs_wr_vld;   // write data phase
  wire                r_active    = rd_acc_q;                   // first read data-phase cycle

  `include "if_err_fv_common.svh"

  a_err_w_first  : assert property ((wr_en && wr_err) |-> (HRESP && !HREADY));
  a_err_r_first  : assert property ((rd_valid_q && rd_err) |-> (HRESP && !HREADY));
  a_rd_en_timing : assert property (rd_acc_q |-> rd_en);

endmodule : claude_ahb_if_err_fv
