// timer_apb_fv_bind.sv - binds the VC Formal checkers into timer_apb.
//
// Bind-only module (never instantiated): VC Formal applies it to the SV module or the VHDL
// entity alike ("elaborate ... -sva_bind_enable timer_apb_fv_bind").

module timer_apb_fv_bind;

  bind timer_apb timer_apb_fv #(.DATA_W(32)) u_fv (
    .PCLK(PCLK), .PRESETn(PRESETn), .PSEL(PSEL), .PENABLE(PENABLE), .PADDR(PADDR), .PWRITE(PWRITE), .PWDATA(PWDATA), .PSTRB(PSTRB), .PRDATA(PRDATA), .PREADY(PREADY), .PSLVERR(PSLVERR)
  );

`include "timer_block_binds.svh"

endmodule : timer_apb_fv_bind
