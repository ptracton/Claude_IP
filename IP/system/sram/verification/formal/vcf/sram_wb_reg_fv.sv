// sram_wb_reg_fv.sv - VC Formal checker of the register port of sram_wb[_dp] (Wishbone,
// SV and VHDL). Side-band retrofit 2026-12-16, after timer_wb_fv.
//
// The common Wishbone protocol checker (claude_wb_fv: master rules assumed, slave rules
// asserted, transaction observer) and the protocol-neutral register map (sram_regmap_fv),
// bound to the R_* pins by sram_wb_fv_bind. The bridge is claude_wb_if_err: error
// responses are legal (register access errors with STD_CTRL.ERR_EN = 1) and checked by
// the protocol checker's slave rules. The pin names here are the protocol's own; the bind
// connects the R_ pins.

module sram_wb_reg_fv #(
  parameter int unsigned DATA_W = 32,
  parameter int unsigned NPD    = 1,   // power domains
  parameter int unsigned IDX_W  = 10   // log2 DEPTH
) (
  input  logic CLK_I,
  input  logic RST_I,
  input  logic CYC_I,
  input  logic STB_I,
  input  logic WE_I,
  input  logic [11:0] ADR_I,
  input  logic [DATA_W-1:0] DAT_I,
  input  logic [DATA_W/8-1:0] SEL_I,
  input  logic [DATA_W-1:0] DAT_O,
  input  logic ACK_O,
  input  logic ERR_O
);

  localparam int unsigned AddrW = 10;   // regfile word address (sram_regfile)

  wire clk_w   = CLK_I;
  wire rst_n_w = !RST_I;

  logic                obs_wr_vld, obs_wr_busy, obs_rd_req, obs_rd_vld;
  logic [AddrW-1:0]    obs_wr_addr, obs_rd_addr;
  logic [DATA_W-1:0]   obs_wr_data, obs_rd_data;
  logic [DATA_W/8-1:0] obs_wr_strb;

  claude_wb_fv #(.DATA_W(DATA_W), .ADDR_W(AddrW), .ADR_W(12), .MASTER_IS_ENV(1'b1)) u_bus (
    .CLK_I(CLK_I), .RST_I(RST_I), .CYC_I(CYC_I), .STB_I(STB_I), .WE_I(WE_I), .ADR_I(ADR_I), .DAT_I(DAT_I), .SEL_I(SEL_I), .DAT_O(DAT_O), .ACK_O(ACK_O), .ERR_O(ERR_O),
    .obs_wr_vld(obs_wr_vld), .obs_wr_addr(obs_wr_addr), .obs_wr_data(obs_wr_data),
    .obs_wr_strb(obs_wr_strb), .obs_wr_busy(obs_wr_busy), .obs_rd_req(obs_rd_req),
    .obs_rd_vld(obs_rd_vld), .obs_rd_addr(obs_rd_addr), .obs_rd_data(obs_rd_data)
  );

  sram_regmap_fv #(.DATA_W(DATA_W), .ADDR_W(AddrW), .NPD(NPD), .IDX_W(IDX_W)) u_regmap (
    .clk(clk_w), .rst_n(rst_n_w),
    .obs_wr_vld(obs_wr_vld), .obs_wr_addr(obs_wr_addr), .obs_wr_data(obs_wr_data),
    .obs_wr_strb(obs_wr_strb), .obs_wr_busy(obs_wr_busy), .obs_rd_req(obs_rd_req),
    .obs_rd_vld(obs_rd_vld), .obs_rd_addr(obs_rd_addr), .obs_rd_data(obs_rd_data)
  );

endmodule : sram_wb_reg_fv
