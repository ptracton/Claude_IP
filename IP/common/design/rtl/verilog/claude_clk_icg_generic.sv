// claude_clk_icg_generic.sv - generic leaf of claude_clk_icg (internal primitive).
//
// Behavioral clock gate for simulation, formal and Yosys: a latch, transparent while
// clk_i = 0, holds en_i | te_i; clk_o = clk_i & latch. Synthesizes to a latch and an AND
// gate: the one latch allowed in the library (lint waiver, IP/common/verification/clk/
// lint/waivers.md). ASIC and FPGA builds use the technology leaves.
// Selected by claude_clk_icg (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

module claude_clk_icg_generic (
  input  logic clk_i,  // clock to gate
  input  logic en_i,   // functional enable
  input  logic te_i,   // test enable: forces the clock on
  output logic clk_o   // gated clock
);

  logic en_l;  // enable latched while clk_i = 0

  // Latch: transparent while clk_i is low, closed while it is high.
  always_latch begin : p_latch
    if (!clk_i) en_l = en_i | te_i;
  end

  assign clk_o = clk_i & en_l;

endmodule : claude_clk_icg_generic
