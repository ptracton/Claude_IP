// claude_clk_pll_xilinx.sv - lint stub of the Xilinx leaf of claude_clk_pll
// (.agents/IP_SPEC_clk.md "claude_clk_pll").
//
// verify_clk.py's parameter checks elaborate the wrapper with TECH = 1 to exercise its
// Xilinx range checks (Verilator); the real leaf needs the vendor library, so this port-only
// stub stands in (outputs 0). Never in a simulation, synthesis or FPGA file list.

module claude_clk_pll_xilinx #(
  parameter int unsigned NOUT            = 1,      // output clocks, 1..4
  parameter int unsigned CLKIN_PERIOD_PS = 10000,  // reference period (ps)
  parameter int unsigned MULT            = 8,      // feedback multiplier
  parameter int unsigned DIVIN           = 1,      // reference divider
  parameter int unsigned DIVOUT0         = 8,      // clk_o[0] divider
  parameter int unsigned DIVOUT1         = 8,      // clk_o[1] divider
  parameter int unsigned DIVOUT2         = 8,      // clk_o[2] divider
  parameter int unsigned DIVOUT3         = 8       // clk_o[3] divider
) (
  input  logic            clk_i,     // reference clock
  input  logic            rst_i,     // active-high reset
  input  logic            pwrdn_i,   // power down
  output logic [NOUT-1:0] clk_o,     // output clocks
  output logic            locked_o   // lock indicator
);
  // Inputs read only so that lint sees them used (a stub has no function).
  //spyglass disable_block W528
  logic unused_in;
  assign unused_in = clk_i | rst_i | pwrdn_i;
  //spyglass enable_block W528
  assign clk_o    = '0;
  assign locked_o = 1'b0;
endmodule : claude_clk_pll_xilinx
