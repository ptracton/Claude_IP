// claude_clk_mux_cell_saed90.sv - saed90 leaf of claude_clk_mux_cell (internal primitive).
//
// saed90nm MUX21X1: Q = S ? IN2 : IN1.
// One library cell; the cell's SDC sets dont_touch on it (u_cell).
// Selected by claude_clk_mux_cell (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

module claude_clk_mux_cell_saed90 (
  input  logic clk0_i,  // clock selected while s_i = 0
  input  logic clk1_i,  // clock selected while s_i = 1
  input  logic s_i,     // select (static)
  output logic clk_o    // selected clock
);

  MUX21X1 u_cell (
    .IN1  (clk0_i),
    .IN2  (clk1_i),
    .S    (s_i),
    .Q    (clk_o)
  );

endmodule : claude_clk_mux_cell_saed90
