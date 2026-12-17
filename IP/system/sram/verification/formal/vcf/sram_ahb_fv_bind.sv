// sram_ahb_fv_bind.sv — bind-only module of the sram_ahb top-level formal job.
//
// Binds the bus-port checker (sram_bus_fv.sv) and the register-port checker
// (sram_ahb_reg_fv.sv, R_* pins) into sram_ahb, plus the core,
// array and power checkers shared by every job (sram_fv_block_binds.svh).
// The configuration comes from the generated sram_fv_cfg.svh.

`include "sram_fv_cfg.svh"

module sram_ahb_fv_bind;

bind sram_ahb sram_ahb_bus_fv #(
  .ADDR_W  (`SRAM_FV_ADDR_W),
  .WIDTH   (`SRAM_FV_WIDTH),
  .MAX_WAIT(`SRAM_FV_BUS_WAIT)
) u_bus_fv (
  .HCLK      (HCLK),
  .HRESETn   (HRESETn),
  .HSEL      (HSEL),
  .HADDR     (HADDR),
  .HTRANS    (HTRANS),
  .HWRITE    (HWRITE),
  .HSIZE     (HSIZE),
  .HWDATA    (HWDATA),
  .HWSTRB    (HWSTRB),
  .HREADY    (HREADY),
  .HRDATA    (HRDATA),
  .HREADYOUT (HREADYOUT),
  .HRESP     (HRESP)
);

// Register port (side-band retrofit 2026-12-16): protocol checker + register map
bind sram_ahb sram_ahb_reg_fv #(
  .DATA_W(32),
  .NPD   (`SRAM_FV_NPD),
  .IDX_W ($clog2(`SRAM_FV_DEPTH))
) u_reg_fv (
  .HCLK     (HCLK),
  .HRESETn  (HRESETn),
  .HSEL     (R_HSEL),
  .HADDR    (R_HADDR),
  .HTRANS   (R_HTRANS),
  .HWRITE   (R_HWRITE),
  .HWDATA   (R_HWDATA),
  .HWSTRB   (R_HWSTRB),
  .HRDATA   (R_HRDATA),
  .HREADY   (R_HREADY),
  .HRESP    (R_HRESP)
);

`include "sram_fv_block_binds.svh"

endmodule : sram_ahb_fv_bind
