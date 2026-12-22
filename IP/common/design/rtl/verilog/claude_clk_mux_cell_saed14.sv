// claude_clk_mux_cell_saed14.sv - saed14 leaf of claude_clk_mux_cell (internal primitive).
//
// saed14nm RVT SAEDRVT14_MUX2_1: X = S ? D1 : D0.
// One library cell; the cell's SDC sets dont_touch on it (u_cell).
// Selected by claude_clk_mux_cell (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

module claude_clk_mux_cell_saed14 (
  input  logic clk0_i,  // clock selected while s_i = 0
  input  logic clk1_i,  // clock selected while s_i = 1
  input  logic s_i,     // select (static)
  output logic clk_o    // selected clock
);

  SAEDRVT14_MUX2_1 u_cell (
    .D0   (clk0_i),
    .D1   (clk1_i),
    .S    (s_i),
    .X    (clk_o)
  );

endmodule : claude_clk_mux_cell_saed14
