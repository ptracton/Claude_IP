// timer_axi4l_fv_bind.sv - binds the VC Formal checkers into timer_axi4l.
//
// Bind-only module (never instantiated): VC Formal applies it to the SV module or the VHDL
// entity alike ("elaborate ... -sva_bind_enable timer_axi4l_fv_bind").

module timer_axi4l_fv_bind;

  bind timer_axi4l timer_axi4l_fv #(.DATA_W(32)) u_fv (
    .ACLK(ACLK), .ARESETn(ARESETn), .AWVALID(AWVALID), .AWREADY(AWREADY), .AWADDR(AWADDR), .WVALID(WVALID), .WREADY(WREADY), .WDATA(WDATA), .WSTRB(WSTRB), .BVALID(BVALID), .BREADY(BREADY), .BRESP(BRESP), .ARVALID(ARVALID), .ARREADY(ARREADY), .ARADDR(ARADDR), .RVALID(RVALID), .RREADY(RREADY), .RDATA(RDATA), .RRESP(RRESP)
  );

`include "timer_block_binds.svh"

endmodule : timer_axi4l_fv_bind
