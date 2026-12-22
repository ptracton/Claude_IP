// claude_clk_mux_cell_sky130.sv - sky130 leaf of claude_clk_mux_cell (internal primitive).
//
// sky130_fd_sc_hd__mux2_1: X = S ? A1 : A0 (sky130_fd_sc_hd has no dedicated clock
// mux; spec v1.1).
// One library cell; the cell's SDC sets dont_touch on it (u_cell).
// SV only: the VHDL claude_clk_mux_cell uses this leaf (a VHDL identifier cannot
// hold the "__" of the sky130_fd_sc_hd cell names).
// Selected by claude_clk_mux_cell (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

module claude_clk_mux_cell_sky130 (
  input  logic clk0_i,  // clock selected while s_i = 0
  input  logic clk1_i,  // clock selected while s_i = 1
  input  logic s_i,     // select (static)
  output logic clk_o    // selected clock
);

  sky130_fd_sc_hd__mux2_1 u_cell (
    .A0   (clk0_i),
    .A1   (clk1_i),
    .S    (s_i),
    .X    (clk_o)
  );

endmodule : claude_clk_mux_cell_sky130
