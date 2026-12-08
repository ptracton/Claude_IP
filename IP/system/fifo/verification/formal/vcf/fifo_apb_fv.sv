// fifo_apb_fv.sv - VC Formal top-level checker of fifo_sync_apb (APB4, SV and VHDL).
//
// The common APB4 protocol checker (claude_apb_fv: master rules assumed, slave rules
// asserted, transaction observer) and the protocol-neutral register map (fifo_regmap_fv).
// Bound into fifo_sync_apb by fifo_apb_fv_bind; ports only. The bridge is
// claude_apb_if_err: error responses are legal (register access errors with
// STD_CTRL.ERR_EN = 1) and checked by the protocol checker's slave rules.

module fifo_apb_fv #(
  parameter int unsigned DATA_W    = 32,
  parameter int unsigned DEPTH     = 16,
  parameter int unsigned BUS_SIDE  = 0,
  parameter int unsigned FWFT      = 0,
  parameter int unsigned MEM_STYLE = 0,
  parameter int unsigned ECC_EN    = 0,
  parameter int unsigned HAS_DMA   = 0
) (
  input  logic PCLK,
  input  logic PRESETn,
  input  logic PSEL,
  input  logic PENABLE,
  input  logic [11:0] PADDR,
  input  logic PWRITE,
  input  logic [DATA_W-1:0] PWDATA,
  input  logic [DATA_W/8-1:0] PSTRB,
  input  logic [DATA_W-1:0] PRDATA,
  input  logic PREADY,
  input  logic PSLVERR
);

  localparam int unsigned AddrW = 10;   // regfile word address (fifo_sync_apb)

  wire clk_w   = PCLK;
  wire rst_n_w = PRESETn;

  logic                obs_wr_vld, obs_wr_busy, obs_rd_req, obs_rd_vld;
  logic [AddrW-1:0]    obs_wr_addr, obs_rd_addr;
  logic [DATA_W-1:0]   obs_wr_data, obs_rd_data;
  logic [DATA_W/8-1:0] obs_wr_strb;

  claude_apb_fv #(.DATA_W(DATA_W), .ADDR_W(AddrW), .PADDR_W(12), .MASTER_IS_ENV(1'b1)) u_bus (
    .PCLK(PCLK), .PRESETn(PRESETn), .PSEL(PSEL), .PENABLE(PENABLE), .PADDR(PADDR), .PWRITE(PWRITE), .PWDATA(PWDATA), .PSTRB(PSTRB), .PRDATA(PRDATA), .PREADY(PREADY), .PSLVERR(PSLVERR),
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

endmodule : fifo_apb_fv
