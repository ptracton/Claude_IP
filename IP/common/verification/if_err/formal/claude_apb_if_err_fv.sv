// claude_apb_if_err_fv.sv - Formal harness of claude_apb_if_err, bound into the synthesis
// wrapper claude_apb_if_err_syn (SV module or VHDL entity; ports clk / rst_n). Spec
// .agents/IP_SPEC_if_err.md, "Verification plan / Formal".
//
// Every port is an input. The solver is a legal APB4 master (claude_apb_fv assumptions) and
// the regfile (rd_data / wr_err / rd_err free). Properties: claude_apb_fv slave rules, the
// shared regfile-side properties and the old / new miter (if_err_fv_common.svh), and
//   a_pready      PREADY always 1 (zero wait states, as claude_apb_if)
//   a_pslverr     PSLVERR only in an ACCESS cycle

module claude_apb_if_err_fv #(
  parameter int unsigned DATA_W = 32,
  parameter int unsigned ADDR_W = 4
) (
  input logic                  clk,
  input logic                  rst_n,
  input logic                  PSEL,
  input logic                  PENABLE,
  input logic [11:0]           PADDR,
  input logic                  PWRITE,
  input logic [DATA_W-1:0]     PWDATA,
  input logic [DATA_W/8-1:0]   PSTRB,
  input logic [DATA_W-1:0]     PRDATA,
  input logic                  PREADY,
  input logic                  PSLVERR,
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

  // ---- Bus protocol (legal master assumed, slave rules asserted) -------------------------
  logic                obs_wr_vld, obs_wr_busy, obs_rd_req, obs_rd_vld;
  logic [ADDR_W-1:0]   obs_wr_addr, obs_rd_addr;
  logic [DATA_W-1:0]   obs_wr_data, obs_rd_data;
  logic [DATA_W/8-1:0] obs_wr_strb;

  claude_apb_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .MASTER_IS_ENV(1'b1)) u_bus (
    .PCLK(clk), .PRESETn(rst_n), .PSEL(PSEL), .PENABLE(PENABLE), .PADDR(PADDR),
    .PWRITE(PWRITE), .PWDATA(PWDATA), .PSTRB(PSTRB), .PRDATA(PRDATA), .PREADY(PREADY),
    .PSLVERR(PSLVERR),
    .obs_wr_vld(obs_wr_vld), .obs_wr_addr(obs_wr_addr), .obs_wr_data(obs_wr_data),
    .obs_wr_strb(obs_wr_strb), .obs_wr_busy(obs_wr_busy), .obs_rd_req(obs_rd_req),
    .obs_rd_vld(obs_rd_vld), .obs_rd_addr(obs_rd_addr), .obs_rd_data(obs_rd_data));

  // ---- Old bridge on the same inputs (miter) -----------------------------------------------
  logic [DATA_W-1:0]   o_PRDATA, o_wr_data;
  logic                o_PREADY, o_PSLVERR, o_wr_en, o_rd_en;
  logic [ADDR_W-1:0]   o_wr_addr, o_rd_addr;
  logic [DATA_W/8-1:0] o_wr_strb;

  claude_apb_if #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_old (
    .PCLK(clk), .PRESETn(rst_n), .PSEL(PSEL), .PENABLE(PENABLE), .PADDR(PADDR),
    .PWRITE(PWRITE), .PWDATA(PWDATA), .PSTRB(PSTRB), .PRDATA(o_PRDATA), .PREADY(o_PREADY),
    .PSLVERR(o_PSLVERR), .wr_en(o_wr_en), .wr_addr(o_wr_addr), .wr_data(o_wr_data),
    .wr_strb(o_wr_strb), .rd_en(o_rd_en), .rd_addr(o_rd_addr), .rd_data(rd_data));

  localparam int unsigned OUTS_W = 2 * DATA_W + DATA_W / 8 + 2 * ADDR_W + 4;
  wire [OUTS_W-1:0] new_outs = {PRDATA, PREADY, PSLVERR, wr_en, wr_addr, wr_data, wr_strb,
                                rd_en, rd_addr};
  wire [OUTS_W-1:0] old_outs = {o_PRDATA, o_PREADY, o_PSLVERR, o_wr_en, o_wr_addr, o_wr_data,
                                o_wr_strb, o_rd_en, o_rd_addr};

  // ---- Completed transfers and enable windows -------------------------------------------
  wire                c_wr        = obs_wr_vld;
  wire                c_wr_err    = PSLVERR;
  wire [ADDR_W-1:0]   c_wr_addr   = obs_wr_addr;
  wire [DATA_W-1:0]   c_wdata     = obs_wr_data;
  wire [DATA_W/8-1:0] c_wstrb     = obs_wr_strb;
  wire                c_rd        = obs_rd_vld;
  wire                c_rd_err    = PSLVERR;
  wire [ADDR_W-1:0]   c_rd_addr   = obs_rd_addr;
  wire [DATA_W-1:0]   c_rdata     = PRDATA;
  wire                c_rdata_chk = 1'b1;
  wire                w_active    = PSEL & PENABLE & PWRITE;    // ACCESS of a write
  wire                r_active    = PSEL & ~PENABLE & ~PWRITE;  // SETUP of a read

  `include "if_err_fv_common.svh"

  // A master is idle during reset (APB: PSEL low while PRESETn is low), so the first cycle
  // after reset is IDLE or SETUP, never ACCESS. VC Formal computes the reset state itself
  // (inputs free, assumptions not applied) and starts the trace in the first cycle after
  // reset; claude_apb_fv's m_access_after_setup then reads $past() of that unconstrained
  // state, and the solver completes a read in cycle 0 that the bridge never saw (found
  // 2026-12-05 from the FSDB trace). post_rst_q is reset by the harness itself, so it is
  // well defined in cycle 0. Local to this harness: in claude_apb_fv it would become an
  // assertion on masters (MASTER_IS_ENV = 0, signed-off mst_if proofs).
  logic post_rst_q;
  always_ff @(posedge clk) post_rst_q <= !rst_n;
  m_rst_idle : assume property (disable iff (1'b0) post_rst_q |-> !PENABLE);

  a_pready  : assert property (PREADY);
  a_pslverr : assert property (PSLVERR |-> (PSEL && PENABLE));

endmodule : claude_apb_if_err_fv
