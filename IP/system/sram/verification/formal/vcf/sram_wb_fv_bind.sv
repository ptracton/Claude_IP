// sram_wb_fv_bind.sv — bind-only module of the sram_wb top-level formal job.
//
// Binds the bus-port checker (sram_bus_fv.sv) and the register-port checker
// (sram_wb_reg_fv.sv, R_* pins) into sram_wb, plus the core,
// array and power checkers shared by every job (sram_fv_block_binds.svh).
// The configuration comes from the generated sram_fv_cfg.svh.

`include "sram_fv_cfg.svh"

module sram_wb_fv_bind;

bind sram_wb sram_wb_bus_fv #(
  .ADDR_W  (`SRAM_FV_ADDR_W),
  .WIDTH   (`SRAM_FV_WIDTH),
  .MAX_WAIT(`SRAM_FV_BUS_WAIT)
) u_bus_fv (
  .CLK_I     (CLK_I),
  .RST_I     (RST_I),
  .CYC_I     (CYC_I),
  .STB_I     (STB_I),
  .WE_I      (WE_I),
  .ADR_I     (ADR_I),
  .DAT_I     (DAT_I),
  .SEL_I     (SEL_I),
  .DAT_O     (DAT_O),
  .ACK_O     (ACK_O),
  .ERR_O     (ERR_O)
);

// Register port (side-band retrofit 2026-12-16): protocol checker + register map
bind sram_wb sram_wb_reg_fv #(
  .DATA_W(32),
  .NPD   (`SRAM_FV_NPD),
  .IDX_W ($clog2(`SRAM_FV_DEPTH))
) u_reg_fv (
  .CLK_I    (CLK_I),
  .RST_I    (RST_I),
  .CYC_I    (R_CYC_I),
  .STB_I    (R_STB_I),
  .WE_I     (R_WE_I),
  .ADR_I    (R_ADR_I),
  .DAT_I    (R_DAT_I),
  .SEL_I    (R_SEL_I),
  .DAT_O    (R_DAT_O),
  .ACK_O    (R_ACK_O),
  .ERR_O    (R_ERR_O)
);

`include "sram_fv_block_binds.svh"

endmodule : sram_wb_fv_bind
