// claude_clk_icg_xilinx.sv - xilinx leaf of claude_clk_icg (internal primitive).
//
// Xilinx 7-series BUFGCE: global clock buffer with a glitch-free clock enable
// (CE = en_i | te_i, sampled at the rising edge of I). UltraScale: same name. Built by
// Vivado only (UNISIM); FPGA builds use claude_clk_gate CLK_GATE_EN = 0 by default.
// Selected by claude_clk_icg (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

module claude_clk_icg_xilinx (
  input  logic clk_i,  // clock to gate
  input  logic en_i,   // functional enable
  input  logic te_i,   // test enable: forces the clock on
  output logic clk_o   // gated clock
);

  BUFGCE u_cell (
    .I  (clk_i),
    .CE (en_i | te_i),
    .O  (clk_o)
  );

endmodule : claude_clk_icg_xilinx
