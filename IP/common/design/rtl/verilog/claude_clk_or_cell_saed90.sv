// claude_clk_or_cell_saed90.sv - saed90 leaf of claude_clk_or_cell (internal primitive).
//
// saed90nm OR2X1.
// One library cell; the cell's SDC sets dont_touch on it (u_cell).
// Selected by claude_clk_or_cell (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

module claude_clk_or_cell_saed90 (
  input  logic a_i,    // first input
  input  logic b_i,    // second input
  output logic clk_o   // a_i | b_i
);

  OR2X1 u_cell (
    .IN1  (a_i),
    .IN2  (b_i),
    .Q    (clk_o)
  );

endmodule : claude_clk_or_cell_saed90
