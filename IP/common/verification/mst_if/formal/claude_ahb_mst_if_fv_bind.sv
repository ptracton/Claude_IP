// claude_ahb_mst_if_fv_bind.sv — Binds the formal harness into claude_ahb_mst_if.
//
// Bind-only module: VC Formal applies binds found inside a module to a VHDL
// top as well (-sva_bind_enable claude_ahb_mst_if_fv_bind), so one file
// serves both the SV module and the VHDL entity. The configuration comes from
// claude_mst_if_fv_cfg.svh, written per job by verify_mst_if.py.

`include "claude_mst_if_fv_cfg.svh"

module claude_ahb_mst_if_fv_bind;

bind claude_ahb_mst_if claude_ahb_mst_if_fv #(
  .DATA_W     (`CLAUDE_MST_FV_DATA_W),
  .ADDR_W     (`CLAUDE_MST_FV_ADDR_W),
  .HAS_HWSTRB (`CLAUDE_MST_FV_HAS_HWSTRB),
  .HAS_HNONSEC(`CLAUDE_MST_FV_HAS_HNONSEC)
) u_fv (
  .HCLK        (HCLK),
  .HRESETn     (HRESETn),
  .HADDR       (HADDR),
  .HTRANS      (HTRANS),
  .HWRITE      (HWRITE),
  .HSIZE       (HSIZE),
  .HBURST      (HBURST),
  .HPROT       (HPROT),
  .HMASTLOCK   (HMASTLOCK),
  .HNONSEC     (HNONSEC),
  .HWDATA      (HWDATA),
  .HWSTRB      (HWSTRB),
  .HRDATA      (HRDATA),
  .HREADY      (HREADY),
  .HRESP       (HRESP),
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

endmodule : claude_ahb_mst_if_fv_bind
