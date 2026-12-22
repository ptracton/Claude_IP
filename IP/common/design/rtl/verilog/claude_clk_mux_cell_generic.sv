// claude_clk_mux_cell_generic.sv - generic leaf of claude_clk_mux_cell (internal primitive).
//
// Behavioral 2:1 mux (simulation, formal, Yosys). Not glitch-free: static selects only.
// Selected by claude_clk_mux_cell (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

module claude_clk_mux_cell_generic (
  input  logic clk0_i,  // clock selected while s_i = 0
  input  logic clk1_i,  // clock selected while s_i = 1
  input  logic s_i,     // select (static)
  output logic clk_o    // selected clock
);

  assign clk_o = s_i ? clk1_i : clk0_i;

endmodule : claude_clk_mux_cell_generic
