// claude_wb_if_err_fv.sv - Formal harness of claude_wb_if_err, bound into the synthesis
// wrapper claude_wb_if_err_syn (SV module or VHDL entity; ports clk / rst_n, the bridge's
// RST_I = !rst_n). Spec .agents/IP_SPEC_if_err.md, "Verification plan / Formal".
//
// Every port is an input. The solver is a legal Wishbone B4 classic master (claude_wb_fv
// assumptions: request held until ACK_O / ERR_O) and the regfile (rd_data / wr_err / rd_err
// free). Properties: claude_wb_fv slave rules (s_ack_err_excl, s_ack_needs_stb,
// s_ack_bounded), the shared regfile-side properties and the old / new miter
// (if_err_fv_common.svh; the old bridge's ERR_O is tied to 0). A transfer completes
// with ACK_O or ERR_O (claude_wb_fv's observer counts ACK_O only, so the completions are
// decoded here).

module claude_wb_if_err_fv #(
  parameter int unsigned DATA_W = 32,
  parameter int unsigned ADDR_W = 4
) (
  input logic                  clk,
  input logic                  rst_n,
  input logic                  CYC_I,
  input logic                  STB_I,
  input logic                  WE_I,
  input logic [11:0]           ADR_I,
  input logic [DATA_W-1:0]     DAT_I,
  input logic [DATA_W/8-1:0]   SEL_I,
  input logic [DATA_W-1:0]     DAT_O,
  input logic                  ACK_O,
  input logic                  ERR_O,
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

  claude_wb_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .MASTER_IS_ENV(1'b1)) u_bus (
    .CLK_I(clk), .RST_I(~rst_n), .CYC_I(CYC_I), .STB_I(STB_I), .WE_I(WE_I), .ADR_I(ADR_I),
    .DAT_I(DAT_I), .SEL_I(SEL_I), .DAT_O(DAT_O), .ACK_O(ACK_O), .ERR_O(ERR_O),
    .obs_wr_vld(obs_wr_vld), .obs_wr_addr(obs_wr_addr), .obs_wr_data(obs_wr_data),
    .obs_wr_strb(obs_wr_strb), .obs_wr_busy(obs_wr_busy), .obs_rd_req(obs_rd_req),
    .obs_rd_vld(obs_rd_vld), .obs_rd_addr(obs_rd_addr), .obs_rd_data(obs_rd_data));

  // ---- Old bridge on the same inputs (miter) -----------------------------------------------
  logic [DATA_W-1:0]   o_DAT_O, o_wr_data;
  logic                o_ACK_O, o_ERR_O, o_wr_en, o_rd_en;
  logic [ADDR_W-1:0]   o_wr_addr, o_rd_addr;
  logic [DATA_W/8-1:0] o_wr_strb;

  claude_wb_if #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_old (
    .CLK_I(clk), .RST_I(~rst_n), .CYC_I(CYC_I), .STB_I(STB_I), .WE_I(WE_I), .ADR_I(ADR_I),
    .DAT_I(DAT_I), .SEL_I(SEL_I), .DAT_O(o_DAT_O), .ACK_O(o_ACK_O), .ERR_O(o_ERR_O),
    .wr_en(o_wr_en), .wr_addr(o_wr_addr), .wr_data(o_wr_data), .wr_strb(o_wr_strb),
    .rd_en(o_rd_en), .rd_addr(o_rd_addr), .rd_data(rd_data));

  localparam int unsigned OUTS_W = 2 * DATA_W + DATA_W / 8 + 2 * ADDR_W + 4;
  wire [OUTS_W-1:0] new_outs = {DAT_O, ACK_O, ERR_O, wr_en, wr_addr, wr_data, wr_strb,
                                rd_en, rd_addr};
  wire [OUTS_W-1:0] old_outs = {o_DAT_O, o_ACK_O, o_ERR_O, o_wr_en, o_wr_addr, o_wr_data,
                                o_wr_strb, o_rd_en, o_rd_addr};

  // ---- Completed transfers and enable windows -------------------------------------------
  wire                req         = CYC_I & STB_I;
  wire                term        = req & (ACK_O | ERR_O);
  wire                c_wr        = term & WE_I;
  wire                c_wr_err    = ERR_O;
  wire [ADDR_W-1:0]   c_wr_addr   = ADR_I[ADDR_W+1:2];
  wire [DATA_W-1:0]   c_wdata     = DAT_I;
  wire [DATA_W/8-1:0] c_wstrb     = SEL_I;
  wire                c_rd        = term & ~WE_I;
  wire                c_rd_err    = ERR_O;
  wire [ADDR_W-1:0]   c_rd_addr   = ADR_I[ADDR_W+1:2];
  wire [DATA_W-1:0]   c_rdata     = DAT_O;
  wire                c_rdata_chk = 1'b1;
  wire                w_active    = req & WE_I;
  wire                r_active    = req & ~WE_I;

  `include "if_err_fv_common.svh"

endmodule : claude_wb_if_err_fv
