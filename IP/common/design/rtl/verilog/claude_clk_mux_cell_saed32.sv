// claude_clk_mux_cell_saed32.sv - saed32 leaf of claude_clk_mux_cell (internal primitive).
//
// saed32nm RVT MUX21X1_RVT: Y = S0 ? A2 : A1.
// One library cell; the cell's SDC sets dont_touch on it (u_cell).
// Selected by claude_clk_mux_cell (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

module claude_clk_mux_cell_saed32 (
  input  logic clk0_i,  // clock selected while s_i = 0
  input  logic clk1_i,  // clock selected while s_i = 1
  input  logic s_i,     // select (static)
  output logic clk_o    // selected clock
);

  MUX21X1_RVT u_cell (
    .A1   (clk0_i),
    .A2   (clk1_i),
    .S0   (s_i),
    .Y    (clk_o)
  );

endmodule : claude_clk_mux_cell_saed32
