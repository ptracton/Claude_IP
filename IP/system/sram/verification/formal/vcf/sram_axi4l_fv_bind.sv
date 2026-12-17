// sram_axi4l_fv_bind.sv — bind-only module of the sram_axi4l top-level formal job.
//
// Binds the bus-port checker (sram_bus_fv.sv) and the register-port checker
// (sram_axi4l_reg_fv.sv, R_* pins) into sram_axi4l, plus the core,
// array and power checkers shared by every job (sram_fv_block_binds.svh).
// The configuration comes from the generated sram_fv_cfg.svh.

`include "sram_fv_cfg.svh"

module sram_axi4l_fv_bind;

bind sram_axi4l sram_axi4l_bus_fv #(
  .ADDR_W  (`SRAM_FV_ADDR_W),
  .WIDTH   (`SRAM_FV_WIDTH),
  .MAX_WAIT(`SRAM_FV_BUS_WAIT)
) u_bus_fv (
  .ACLK      (ACLK),
  .ARESETn   (ARESETn),
  .AWVALID   (AWVALID),
  .AWREADY   (AWREADY),
  .AWADDR    (AWADDR),
  .WVALID    (WVALID),
  .WREADY    (WREADY),
  .WDATA     (WDATA),
  .WSTRB     (WSTRB),
  .BVALID    (BVALID),
  .BREADY    (BREADY),
  .BRESP     (BRESP),
  .ARVALID   (ARVALID),
  .ARREADY   (ARREADY),
  .ARADDR    (ARADDR),
  .RVALID    (RVALID),
  .RREADY    (RREADY),
  .RDATA     (RDATA),
  .RRESP     (RRESP)
);

// Register port (side-band retrofit 2026-12-16): protocol checker + register map
bind sram_axi4l sram_axi4l_reg_fv #(
  .DATA_W(32),
  .NPD   (`SRAM_FV_NPD),
  .IDX_W ($clog2(`SRAM_FV_DEPTH))
) u_reg_fv (
  .ACLK     (ACLK),
  .ARESETn  (ARESETn),
  .AWVALID  (R_AWVALID),
  .AWREADY  (R_AWREADY),
  .AWADDR   (R_AWADDR),
  .WVALID   (R_WVALID),
  .WREADY   (R_WREADY),
  .WDATA    (R_WDATA),
  .WSTRB    (R_WSTRB),
  .BVALID   (R_BVALID),
  .BREADY   (R_BREADY),
  .BRESP    (R_BRESP),
  .ARVALID  (R_ARVALID),
  .ARREADY  (R_ARREADY),
  .ARADDR   (R_ARADDR),
  .RVALID   (R_RVALID),
  .RREADY   (R_RREADY),
  .RDATA    (R_RDATA),
  .RRESP    (R_RRESP)
);

`include "sram_fv_block_binds.svh"

endmodule : sram_axi4l_fv_bind
