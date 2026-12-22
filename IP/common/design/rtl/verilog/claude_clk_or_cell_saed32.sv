// claude_clk_or_cell_saed32.sv - saed32 leaf of claude_clk_or_cell (internal primitive).
//
// saed32nm RVT OR2X1_RVT.
// One library cell; the cell's SDC sets dont_touch on it (u_cell).
// Selected by claude_clk_or_cell (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

module claude_clk_or_cell_saed32 (
  input  logic a_i,    // first input
  input  logic b_i,    // second input
  output logic clk_o   // a_i | b_i
);

  OR2X1_RVT u_cell (
    .A1   (a_i),
    .A2   (b_i),
    .Y    (clk_o)
  );

endmodule : claude_clk_or_cell_saed32
