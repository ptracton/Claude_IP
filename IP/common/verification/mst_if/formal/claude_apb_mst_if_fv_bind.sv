// claude_apb_mst_if_fv_bind.sv — Binds the formal harness into claude_apb_mst_if.
//
// Bind-only module: VC Formal applies binds found inside a module to a VHDL
// top as well (-sva_bind_enable claude_apb_mst_if_fv_bind), so one file
// serves both the SV module and the VHDL entity. The configuration comes from
// claude_mst_if_fv_cfg.svh, written per job by verify_mst_if.py.

`include "claude_mst_if_fv_cfg.svh"

module claude_apb_mst_if_fv_bind;

bind claude_apb_mst_if claude_apb_mst_if_fv #(
  .DATA_W(`CLAUDE_MST_FV_DATA_W),
  .ADDR_W(`CLAUDE_MST_FV_ADDR_W)
) u_fv (
  .PCLK        (PCLK),
  .PRESETn     (PRESETn),
  .PSEL        (PSEL),
  .PENABLE     (PENABLE),
  .PADDR       (PADDR),
  .PWRITE      (PWRITE),
  .PWDATA      (PWDATA),
  .PSTRB       (PSTRB),
  .PPROT       (PPROT),
  .PRDATA      (PRDATA),
  .PREADY      (PREADY),
  .PSLVERR     (PSLVERR),
  .mem_req_i   (mem_req_i),
  .mem_gnt_o   (mem_gnt_o),
  .mem_we_i    (mem_we_i),
  .mem_addr_i  (mem_addr_i),
  .mem_be_i    (mem_be_i),
  .mem_wdata_i (mem_wdata_i),
  .mem_prot_i  (mem_prot_i),
  .mem_rvalid_o(mem_rvalid_o),
  .mem_rdata_o (mem_rdata_o),
  .mem_err_o   (mem_err_o)
);

endmodule : claude_apb_mst_if_fv_bind
