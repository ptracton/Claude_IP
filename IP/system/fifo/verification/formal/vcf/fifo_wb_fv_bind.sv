// fifo_wb_fv_bind.sv - binds the VC Formal checkers into fifo_sync_wb.
//
// Bind-only module (never instantiated): VC Formal applies it to the SV module or the VHDL
// entity alike ("elaborate ... -sva_bind_enable fifo_wb_fv_bind"). The configuration
// comes from fifo_fv_cfg.svh, written per job by formal_fifo.py --tool vcf.

`include "fifo_fv_cfg.svh"

module fifo_wb_fv_bind;

  bind fifo_sync_wb fifo_wb_fv #(.DATA_W(`FIFO_FV_DATA_W), .DEPTH(`FIFO_FV_DEPTH), .BUS_SIDE(`FIFO_FV_BUS_SIDE), .FWFT(`FIFO_FV_FWFT), .MEM_STYLE(`FIFO_FV_MEM_STYLE), .ECC_EN(`FIFO_FV_ECC_EN), .HAS_DMA(`FIFO_FV_HAS_DMA)) u_fv (
    .CLK_I(CLK_I), .RST_I(RST_I), .CYC_I(CYC_I), .STB_I(STB_I), .WE_I(WE_I), .ADR_I(ADR_I), .DAT_I(DAT_I), .SEL_I(SEL_I), .DAT_O(DAT_O), .ACK_O(ACK_O), .ERR_O(ERR_O)
  );

`include "fifo_block_binds.svh"

endmodule : fifo_wb_fv_bind
