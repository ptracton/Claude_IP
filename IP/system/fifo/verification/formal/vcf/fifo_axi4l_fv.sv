// fifo_axi4l_fv.sv - VC Formal top-level checker of fifo_sync_axi4l (AXI4-Lite, SV and VHDL).
//
// The common AXI4-Lite protocol checker (claude_axi4l_fv: master rules assumed, slave rules
// asserted, transaction observer) and the protocol-neutral register map (fifo_regmap_fv).
// Bound into fifo_sync_axi4l by fifo_axi4l_fv_bind; ports only. The bridge is
// claude_axi4l_if_err: error responses are legal (register access errors with
// STD_CTRL.ERR_EN = 1) and checked by the protocol checker's slave rules.

module fifo_axi4l_fv #(
  parameter int unsigned DATA_W    = 32,
  parameter int unsigned DEPTH     = 16,
  parameter int unsigned BUS_SIDE  = 0,
  parameter int unsigned FWFT      = 0,
  parameter int unsigned MEM_STYLE = 0,
  parameter int unsigned ECC_EN    = 0,
  parameter int unsigned HAS_DMA   = 0
) (
  input  logic ACLK,
  input  logic ARESETn,
  input  logic AWVALID,
  input  logic AWREADY,
  input  logic [11:0] AWADDR,
  input  logic WVALID,
  input  logic WREADY,
  input  logic [DATA_W-1:0] WDATA,
  input  logic [DATA_W/8-1:0] WSTRB,
  input  logic BVALID,
  input  logic BREADY,
  input  logic [1:0] BRESP,
  input  logic ARVALID,
  input  logic ARREADY,
  input  logic [11:0] ARADDR,
  input  logic RVALID,
  input  logic RREADY,
  input  logic [DATA_W-1:0] RDATA,
  input  logic [1:0] RRESP
);

  localparam int unsigned AddrW = 10;   // regfile word address (fifo_sync_axi4l)

  wire clk_w   = ACLK;
  wire rst_n_w = ARESETn;

  logic                obs_wr_vld, obs_wr_busy, obs_rd_req, obs_rd_vld;
  logic [AddrW-1:0]    obs_wr_addr, obs_rd_addr;
  logic [DATA_W-1:0]   obs_wr_data, obs_rd_data;
  logic [DATA_W/8-1:0] obs_wr_strb;

  claude_axi4l_fv #(.DATA_W(DATA_W), .ADDR_W(AddrW), .AXADDR_W(12), .MASTER_IS_ENV(1'b1)) u_bus (
    .ACLK(ACLK), .ARESETn(ARESETn), .AWVALID(AWVALID), .AWREADY(AWREADY), .AWADDR(AWADDR), .WVALID(WVALID), .WREADY(WREADY), .WDATA(WDATA), .WSTRB(WSTRB), .BVALID(BVALID), .BREADY(BREADY), .BRESP(BRESP), .ARVALID(ARVALID), .ARREADY(ARREADY), .ARADDR(ARADDR), .RVALID(RVALID), .RREADY(RREADY), .RDATA(RDATA), .RRESP(RRESP),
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

endmodule : fifo_axi4l_fv
