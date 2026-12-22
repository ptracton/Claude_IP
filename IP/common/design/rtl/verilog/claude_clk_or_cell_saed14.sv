// claude_clk_or_cell_saed14.sv - saed14 leaf of claude_clk_or_cell (internal primitive).
//
// saed14nm RVT SAEDRVT14_OR2_1.
// One library cell; the cell's SDC sets dont_touch on it (u_cell).
// Selected by claude_clk_or_cell (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

module claude_clk_or_cell_saed14 (
  input  logic a_i,    // first input
  input  logic b_i,    // second input
  output logic clk_o   // a_i | b_i
);

  SAEDRVT14_OR2_1 u_cell (
    .A1   (a_i),
    .A2   (b_i),
    .X    (clk_o)
  );

endmodule : claude_clk_or_cell_saed14
