// claude_clk_or_cell_generic.sv - generic leaf of claude_clk_or_cell (internal primitive).
//
// Behavioral OR (simulation, formal, Yosys; also the FPGA leaf: no vendor OR clock buffer).
// Selected by claude_clk_or_cell (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

module claude_clk_or_cell_generic (
  input  logic a_i,    // first input
  input  logic b_i,    // second input
  output logic clk_o   // a_i | b_i
);

  assign clk_o = a_i | b_i;

endmodule : claude_clk_or_cell_generic
