// claude_axi4l_if_err_fv_bind.sv - binds the formal harness into claude_axi4l_if_err_syn.
//
// Bind-only module: VC Formal applies binds found inside a module to a VHDL top as well
// (-sva_bind_enable claude_axi4l_if_err_fv_bind), so one file serves the SV module and the VHDL
// entity. The configuration comes from claude_if_err_fv_cfg.svh, written per job by
// verify_if_err.py (verify_comp.py formal flow).

`include "claude_if_err_fv_cfg.svh"

module claude_axi4l_if_err_fv_bind;

bind claude_axi4l_if_err_syn claude_axi4l_if_err_fv #(
  .DATA_W (`CLAUDE_IFERR_FV_DATA_W),
  .ADDR_W (`CLAUDE_IFERR_FV_ADDR_W)
) u_fv (
  .clk     (clk),
  .rst_n   (rst_n),
  .AWVALID (AWVALID),
  .AWREADY (AWREADY),
  .AWADDR  (AWADDR),
  .WVALID  (WVALID),
  .WREADY  (WREADY),
  .WDATA   (WDATA),
  .WSTRB   (WSTRB),
  .BVALID  (BVALID),
  .BREADY  (BREADY),
  .BRESP   (BRESP),
  .ARVALID (ARVALID),
  .ARREADY (ARREADY),
  .ARADDR  (ARADDR),
  .RVALID  (RVALID),
  .RREADY  (RREADY),
  .RDATA   (RDATA),
  .RRESP   (RRESP),
  .wr_en   (wr_en),
  .wr_addr (wr_addr),
  .wr_data (wr_data),
  .wr_strb (wr_strb),
  .rd_en   (rd_en),
  .rd_addr (rd_addr),
  .rd_data (rd_data),
  .wr_err  (wr_err),
  .rd_err  (rd_err)
);

endmodule : claude_axi4l_if_err_fv_bind
