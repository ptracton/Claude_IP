// fifo_wb_fv.sv - VC Formal top-level checker of fifo_sync_wb (Wishbone B4, SV and VHDL).
//
// The common Wishbone B4 protocol checker (claude_wb_fv: master rules assumed, slave rules
// asserted, transaction observer) and the protocol-neutral register map (fifo_regmap_fv).
// Bound into fifo_sync_wb by fifo_wb_fv_bind; ports only. The bridge is
// claude_wb_if_err: error responses are legal (register access errors with
// STD_CTRL.ERR_EN = 1) and checked by the protocol checker's slave rules.

module fifo_wb_fv #(
  parameter int unsigned DATA_W    = 32,
  parameter int unsigned DEPTH     = 16,
  parameter int unsigned BUS_SIDE  = 0,
  parameter int unsigned FWFT      = 0,
  parameter int unsigned MEM_STYLE = 0,
  parameter int unsigned ECC_EN    = 0,
  parameter int unsigned HAS_DMA   = 0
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

  localparam int unsigned AddrW = 10;   // regfile word address (fifo_sync_wb)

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

  fifo_regmap_fv #(
    .DATA_W(DATA_W), .ADDR_W(AddrW), .DEPTH(DEPTH), .BUS_SIDE(BUS_SIDE), .FWFT(FWFT),
    .MEM_STYLE(MEM_STYLE), .ECC_EN(ECC_EN), .HAS_DMA(HAS_DMA)
  ) u_regmap (
    .clk(clk_w), .rst_n(rst_n_w),
    .obs_wr_vld(obs_wr_vld), .obs_wr_addr(obs_wr_addr), .obs_wr_data(obs_wr_data),
    .obs_wr_strb(obs_wr_strb), .obs_wr_busy(obs_wr_busy), .obs_rd_req(obs_rd_req),
    .obs_rd_vld(obs_rd_vld), .obs_rd_addr(obs_rd_addr), .obs_rd_data(obs_rd_data)
  );

endmodule : fifo_wb_fv
