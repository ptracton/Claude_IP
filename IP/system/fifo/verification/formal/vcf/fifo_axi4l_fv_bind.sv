// fifo_axi4l_fv_bind.sv - binds the VC Formal checkers into fifo_sync_axi4l.
//
// Bind-only module (never instantiated): VC Formal applies it to the SV module or the VHDL
// entity alike ("elaborate ... -sva_bind_enable fifo_axi4l_fv_bind"). The configuration
// comes from fifo_fv_cfg.svh, written per job by formal_fifo.py --tool vcf.

`include "fifo_fv_cfg.svh"

module fifo_axi4l_fv_bind;

  bind fifo_sync_axi4l fifo_axi4l_fv #(.DATA_W(`FIFO_FV_DATA_W), .DEPTH(`FIFO_FV_DEPTH), .BUS_SIDE(`FIFO_FV_BUS_SIDE), .FWFT(`FIFO_FV_FWFT), .MEM_STYLE(`FIFO_FV_MEM_STYLE), .ECC_EN(`FIFO_FV_ECC_EN), .HAS_DMA(`FIFO_FV_HAS_DMA)) u_fv (
    .ACLK(ACLK), .ARESETn(ARESETn), .AWVALID(AWVALID), .AWREADY(AWREADY), .AWADDR(AWADDR), .WVALID(WVALID), .WREADY(WREADY), .WDATA(WDATA), .WSTRB(WSTRB), .BVALID(BVALID), .BREADY(BREADY), .BRESP(BRESP), .ARVALID(ARVALID), .ARREADY(ARREADY), .ARADDR(ARADDR), .RVALID(RVALID), .RREADY(RREADY), .RDATA(RDATA), .RRESP(RRESP)
  );

`include "fifo_block_binds.svh"

endmodule : fifo_axi4l_fv_bind
