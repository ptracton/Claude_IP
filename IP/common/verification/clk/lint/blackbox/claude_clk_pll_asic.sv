// claude_clk_pll_asic.sv - lint stub of claude_clk_pll_asic, the SoC's hard PLL macro
// (claude_clk_pll ASIC leaf; .agents/IP_SPEC_clk.md "claude_clk_pll").
//
// This IP ships no RTL for the macro: the SoC provides the module (a wrapper of its PLL).
// verify_clk.py lints and synthesizes (Verilator, Yosys, SpyGlass) the wrapper with
// TECH = SAED32, because the generic model is simulation only; this port-only stub stands in
// for the macro there (outputs 0). Never in a simulation or Design Compiler file list: DC /
// PrimeTime link the pin-only Liberty model IP/common/synthesis/clk/claude_clk_pll_asic.lib.

module claude_clk_pll_asic (
  input  logic       clk_i,      // reference clock
  input  logic       rst_i,      // active-high reset
  input  logic       pwrdn_i,    // power down
  input  logic [8:0] mult_i,     // feedback multiplier (binary)
  input  logic [7:0] divin_i,    // reference divider
  input  logic [8:0] divout0_i,  // output dividers (0 = output unused)
  input  logic [8:0] divout1_i,
  input  logic [8:0] divout2_i,
  input  logic [8:0] divout3_i,
  output logic [3:0] clk_o,      // output clocks
  output logic       locked_o    // lock indicator
);
  // Inputs read only so that lint sees them used (a stub has no function).
  //spyglass disable_block W528
  logic unused_in;
  assign unused_in = clk_i | rst_i | pwrdn_i | (|mult_i) | (|divin_i) | (|divout0_i) |
                     (|divout1_i) | (|divout2_i) | (|divout3_i);
  //spyglass enable_block W528
  assign clk_o    = 4'b0000;
  assign locked_o = 1'b0;
endmodule : claude_clk_pll_asic
