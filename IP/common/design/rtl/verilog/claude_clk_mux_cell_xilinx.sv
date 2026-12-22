// claude_clk_mux_cell_xilinx.sv - xilinx leaf of claude_clk_mux_cell (internal primitive).
//
// Xilinx 7-series BUFGMUX_CTRL: global clock mux (S = 0 -> I0, 1 -> I1). It switches
// glitch-free while both clocks run, but this primitive is still for static selects (the
// generic leaf is not glitch-free). Built by Vivado only (UNISIM).
// Selected by claude_clk_mux_cell (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

module claude_clk_mux_cell_xilinx (
  input  logic clk0_i,  // clock selected while s_i = 0
  input  logic clk1_i,  // clock selected while s_i = 1
  input  logic s_i,     // select (static)
  output logic clk_o    // selected clock
);

  BUFGMUX_CTRL u_cell (
    .I0 (clk0_i),
    .I1 (clk1_i),
    .S  (s_i),
    .O  (clk_o)
  );

endmodule : claude_clk_mux_cell_xilinx
