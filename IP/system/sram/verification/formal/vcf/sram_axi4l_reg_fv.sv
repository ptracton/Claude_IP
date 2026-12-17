// sram_axi4l_reg_fv.sv - VC Formal checker of the register port of sram_axi4l[_dp] (AXI4-Lite,
// SV and VHDL). Side-band retrofit 2026-12-16, after timer_axi4l_fv.
//
// The common AXI4-Lite protocol checker (claude_axi4l_fv: master rules assumed, slave rules
// asserted, transaction observer) and the protocol-neutral register map (sram_regmap_fv),
// bound to the R_* pins by sram_axi4l_fv_bind. The bridge is claude_axi4l_if_err: error
// responses are legal (register access errors with STD_CTRL.ERR_EN = 1) and checked by
// the protocol checker's slave rules. The pin names here are the protocol's own; the bind
// connects the R_ pins.

module sram_axi4l_reg_fv #(
  parameter int unsigned DATA_W = 32,
  parameter int unsigned NPD    = 1,   // power domains
  parameter int unsigned IDX_W  = 10   // log2 DEPTH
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

  localparam int unsigned AddrW = 10;   // regfile word address (sram_regfile)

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

  sram_regmap_fv #(.DATA_W(DATA_W), .ADDR_W(AddrW), .NPD(NPD), .IDX_W(IDX_W)) u_regmap (
    .clk(clk_w), .rst_n(rst_n_w),
    .obs_wr_vld(obs_wr_vld), .obs_wr_addr(obs_wr_addr), .obs_wr_data(obs_wr_data),
    .obs_wr_strb(obs_wr_strb), .obs_wr_busy(obs_wr_busy), .obs_rd_req(obs_rd_req),
    .obs_rd_vld(obs_rd_vld), .obs_rd_addr(obs_rd_addr), .obs_rd_data(obs_rd_data)
  );

endmodule : sram_axi4l_reg_fv
