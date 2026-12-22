// claude_clk_or_cell_sky130.sv - sky130 leaf of claude_clk_or_cell (internal primitive).
//
// sky130_fd_sc_hd__or2_1.
// One library cell; the cell's SDC sets dont_touch on it (u_cell).
// SV only: the VHDL claude_clk_or_cell uses this leaf (a VHDL identifier cannot
// hold the "__" of the sky130_fd_sc_hd cell names).
// Selected by claude_clk_or_cell (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

module claude_clk_or_cell_sky130 (
  input  logic a_i,    // first input
  input  logic b_i,    // second input
  output logic clk_o   // a_i | b_i
);

  sky130_fd_sc_hd__or2_1 u_cell (
    .A    (a_i),
    .B    (b_i),
    .X    (clk_o)
  );

endmodule : claude_clk_or_cell_sky130
