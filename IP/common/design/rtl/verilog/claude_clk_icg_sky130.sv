// claude_clk_icg_sky130.sv - sky130 leaf of claude_clk_icg (internal primitive).
//
// sky130_fd_sc_hd__sdlclkp_1: pre-control clock gate, SCE latched with GATE.
// One library cell; the cell's SDC sets dont_touch on it (u_cell).
// SV only: the VHDL claude_clk_icg uses this leaf (a VHDL identifier cannot
// hold the "__" of the sky130_fd_sc_hd cell names).
// Selected by claude_clk_icg (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

module claude_clk_icg_sky130 (
  input  logic clk_i,  // clock to gate
  input  logic en_i,   // functional enable
  input  logic te_i,   // test enable: forces the clock on
  output logic clk_o   // gated clock
);

  sky130_fd_sc_hd__sdlclkp_1 u_cell (
    .CLK  (clk_i),
    .GATE (en_i),
    .SCE  (te_i),
    .GCLK (clk_o)
  );

endmodule : claude_clk_icg_sky130
