// sram_ahb_reg_fv.sv - VC Formal checker of the register port of sram_ahb[_dp] (AHB,
// SV and VHDL). Side-band retrofit 2026-12-16, after timer_ahb_fv.
//
// The common AHB protocol checker (claude_ahb_fv: master rules assumed, slave rules
// asserted, transaction observer) and the protocol-neutral register map (sram_regmap_fv),
// bound to the R_* pins by sram_ahb_fv_bind. The bridge is claude_ahb_if_err: error
// responses are legal (register access errors with STD_CTRL.ERR_EN = 1) and checked by
// the protocol checker's slave rules. The pin names here are the protocol's own; the bind
// connects the R_ pins.

module sram_ahb_reg_fv #(
  parameter int unsigned DATA_W = 32,
  parameter int unsigned NPD    = 1,   // power domains
  parameter int unsigned IDX_W  = 10   // log2 DEPTH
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

  localparam int unsigned AddrW = 10;   // regfile word address (sram_regfile)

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

  sram_regmap_fv #(.DATA_W(DATA_W), .ADDR_W(AddrW), .NPD(NPD), .IDX_W(IDX_W)) u_regmap (
    .clk(clk_w), .rst_n(rst_n_w),
    .obs_wr_vld(obs_wr_vld), .obs_wr_addr(obs_wr_addr), .obs_wr_data(obs_wr_data),
    .obs_wr_strb(obs_wr_strb), .obs_wr_busy(obs_wr_busy), .obs_rd_req(obs_rd_req),
    .obs_rd_vld(obs_rd_vld), .obs_rd_addr(obs_rd_addr), .obs_rd_data(obs_rd_data)
  );

endmodule : sram_ahb_reg_fv
