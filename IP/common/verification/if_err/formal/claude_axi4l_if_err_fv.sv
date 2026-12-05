// claude_axi4l_if_err_fv.sv - Formal harness of claude_axi4l_if_err, bound into the synthesis
// wrapper claude_axi4l_if_err_syn (SV module or VHDL entity; ports clk / rst_n). Spec
// .agents/IP_SPEC_if_err.md, "Verification plan / Formal".
//
// Every port is an input. The solver is a legal AXI4-Lite master with at most one write and
// one read outstanding (claude_axi4l_fv assumptions) and the regfile (rd_data / wr_err /
// rd_err free). Properties: claude_axi4l_fv slave rules (VALID held / payload stable until the
// handshake, responses only after their requests, bounded), the shared regfile-side
// properties and the old / new miter (if_err_fv_common.svh), and
//   a_bresp_code / a_rresp_code   BRESP / RRESP only OKAY (00) or SLVERR (10)
// Writes and reads may complete in the same cycle; the shared properties track them apart.

module claude_axi4l_if_err_fv #(
  parameter int unsigned DATA_W = 32,
  parameter int unsigned ADDR_W = 4
) (
  input logic                  clk,
  input logic                  rst_n,
  input logic                  AWVALID,
  input logic                  AWREADY,
  input logic [11:0]           AWADDR,
  input logic                  WVALID,
  input logic                  WREADY,
  input logic [DATA_W-1:0]     WDATA,
  input logic [DATA_W/8-1:0]   WSTRB,
  input logic                  BVALID,
  input logic                  BREADY,
  input logic [1:0]            BRESP,
  input logic                  ARVALID,
  input logic                  ARREADY,
  input logic [11:0]           ARADDR,
  input logic                  RVALID,
  input logic                  RREADY,
  input logic [DATA_W-1:0]     RDATA,
  input logic [1:0]            RRESP,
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

  claude_axi4l_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .MASTER_IS_ENV(1'b1)) u_bus (
    .ACLK(clk), .ARESETn(rst_n),
    .AWVALID(AWVALID), .AWREADY(AWREADY), .AWADDR(AWADDR),
    .WVALID(WVALID), .WREADY(WREADY), .WDATA(WDATA), .WSTRB(WSTRB),
    .BVALID(BVALID), .BREADY(BREADY), .BRESP(BRESP),
    .ARVALID(ARVALID), .ARREADY(ARREADY), .ARADDR(ARADDR),
    .RVALID(RVALID), .RREADY(RREADY), .RDATA(RDATA), .RRESP(RRESP),
    .obs_wr_vld(obs_wr_vld), .obs_wr_addr(obs_wr_addr), .obs_wr_data(obs_wr_data),
    .obs_wr_strb(obs_wr_strb), .obs_wr_busy(obs_wr_busy), .obs_rd_req(obs_rd_req),
    .obs_rd_vld(obs_rd_vld), .obs_rd_addr(obs_rd_addr), .obs_rd_data(obs_rd_data));

  // ---- Old bridge on the same inputs (miter) -----------------------------------------------
  logic                o_AWREADY, o_WREADY, o_BVALID, o_ARREADY, o_RVALID, o_wr_en, o_rd_en;
  logic [1:0]          o_BRESP, o_RRESP;
  logic [DATA_W-1:0]   o_RDATA, o_wr_data;
  logic [ADDR_W-1:0]   o_wr_addr, o_rd_addr;
  logic [DATA_W/8-1:0] o_wr_strb;

  claude_axi4l_if #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_old (
    .ACLK(clk), .ARESETn(rst_n),
    .AWVALID(AWVALID), .AWREADY(o_AWREADY), .AWADDR(AWADDR),
    .WVALID(WVALID), .WREADY(o_WREADY), .WDATA(WDATA), .WSTRB(WSTRB),
    .BVALID(o_BVALID), .BREADY(BREADY), .BRESP(o_BRESP),
    .ARVALID(ARVALID), .ARREADY(o_ARREADY), .ARADDR(ARADDR),
    .RVALID(o_RVALID), .RREADY(RREADY), .RDATA(o_RDATA), .RRESP(o_RRESP),
    .wr_en(o_wr_en), .wr_addr(o_wr_addr), .wr_data(o_wr_data), .wr_strb(o_wr_strb),
    .rd_en(o_rd_en), .rd_addr(o_rd_addr), .rd_data(rd_data));

  localparam int unsigned OUTS_W = 2 * DATA_W + DATA_W / 8 + 2 * ADDR_W + 11;
  wire [OUTS_W-1:0] new_outs = {AWREADY, WREADY, BVALID, BRESP, ARREADY, RVALID, RDATA, RRESP,
                                wr_en, wr_addr, wr_data, wr_strb, rd_en, rd_addr};
  wire [OUTS_W-1:0] old_outs = {o_AWREADY, o_WREADY, o_BVALID, o_BRESP, o_ARREADY, o_RVALID,
                                o_RDATA, o_RRESP, o_wr_en, o_wr_addr, o_wr_data, o_wr_strb,
                                o_rd_en, o_rd_addr};

  // ---- Completed transfers and enable windows -------------------------------------------
  logic rd_pend_q;  // read address accepted, response not yet taken
  always_ff @(posedge clk) begin : p_rd_pend
    if (!rst_n)            rd_pend_q <= 1'b0;
    else if (obs_rd_vld)   rd_pend_q <= 1'b0;
    else if (obs_rd_req)   rd_pend_q <= 1'b1;
  end

  wire                c_wr        = obs_wr_vld;
  wire                c_wr_err    = BRESP[1];
  wire [ADDR_W-1:0]   c_wr_addr   = obs_wr_addr;
  wire [DATA_W-1:0]   c_wdata     = obs_wr_data;
  wire [DATA_W/8-1:0] c_wstrb     = obs_wr_strb;
  wire                c_rd        = obs_rd_vld;
  wire                c_rd_err    = RRESP[1];
  wire [ADDR_W-1:0]   c_rd_addr   = obs_rd_addr;
  wire [DATA_W-1:0]   c_rdata     = RDATA;
  wire                c_rdata_chk = 1'b1;
  wire                w_active    = obs_wr_busy;                // AW / W taken, B not yet
  wire                r_active    = rd_pend_q;

  `include "if_err_fv_common.svh"

  a_bresp_code : assert property (BVALID |-> (BRESP[0] == 1'b0));
  a_rresp_code : assert property (RVALID |-> (RRESP[0] == 1'b0));

endmodule : claude_axi4l_if_err_fv
