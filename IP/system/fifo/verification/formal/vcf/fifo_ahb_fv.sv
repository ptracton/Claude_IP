// fifo_ahb_fv.sv - VC Formal top-level checker of fifo_sync_ahb (AHB-Lite, SV and VHDL).
//
// The common AHB-Lite protocol checker (claude_ahb_fv: master rules assumed, slave rules
// asserted, transaction observer) and the protocol-neutral register map (fifo_regmap_fv).
// Bound into fifo_sync_ahb by fifo_ahb_fv_bind; ports only. The bridge is
// claude_ahb_if_err: error responses are legal (register access errors with
// STD_CTRL.ERR_EN = 1) and checked by the protocol checker's slave rules.

module fifo_ahb_fv #(
  parameter int unsigned DATA_W    = 32,
  parameter int unsigned DEPTH     = 16,
  parameter int unsigned BUS_SIDE  = 0,
  parameter int unsigned FWFT      = 0,
  parameter int unsigned MEM_STYLE = 0,
  parameter int unsigned ECC_EN    = 0,
  parameter int unsigned HAS_DMA   = 0
) (
  input  logic HCLK,
  input  logic HRESETn,
  input  logic HSEL,
  input  logic [11:0] HADDR,
  input  logic [1:0] HTRANS,
  input  logic HWRITE,
  input  logic [DATA_W-1:0] HWDATA,
  input  logic [DATA_W/8-1:0] HWSTRB,
  input  logic [DATA_W-1:0] HRDATA,
  input  logic HREADY,
  input  logic HRESP
);

  localparam int unsigned AddrW = 10;   // regfile word address (fifo_sync_ahb)

  wire clk_w   = HCLK;
  wire rst_n_w = HRESETn;

  logic                obs_wr_vld, obs_wr_busy, obs_rd_req, obs_rd_vld;
  logic [AddrW-1:0]    obs_wr_addr, obs_rd_addr;
  logic [DATA_W-1:0]   obs_wr_data, obs_rd_data;
  logic [DATA_W/8-1:0] obs_wr_strb;

  claude_ahb_fv #(.DATA_W(DATA_W), .ADDR_W(AddrW), .HADDR_W(12), .SINGLE_ONLY(1'b1), .MASTER_IS_ENV(1'b1)) u_bus (
    .HCLK(HCLK), .HRESETn(HRESETn), .HSEL(HSEL), .HADDR(HADDR), .HTRANS(HTRANS), .HWRITE(HWRITE), .HWDATA(HWDATA), .HWSTRB(HWSTRB), .HRDATA(HRDATA), .HREADY(HREADY), .HRESP(HRESP),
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

endmodule : fifo_ahb_fv
