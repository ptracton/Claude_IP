// timer_ahb_fv_bind.sv - binds the VC Formal checkers into timer_ahb.
//
// Bind-only module (never instantiated): VC Formal applies it to the SV module or the VHDL
// entity alike ("elaborate ... -sva_bind_enable timer_ahb_fv_bind").

module timer_ahb_fv_bind;

  bind timer_ahb timer_ahb_fv #(.DATA_W(32)) u_fv (
    .HCLK(HCLK), .HRESETn(HRESETn), .HSEL(HSEL), .HADDR(HADDR), .HTRANS(HTRANS), .HWRITE(HWRITE), .HWDATA(HWDATA), .HWSTRB(HWSTRB), .HRDATA(HRDATA), .HREADY(HREADY), .HRESP(HRESP)
  );

`include "timer_block_binds.svh"

endmodule : timer_ahb_fv_bind
