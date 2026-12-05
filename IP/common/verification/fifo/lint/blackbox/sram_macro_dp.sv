// sram_macro_dp.sv (fifo/lint/blackbox) - lint-only black box of the sram IP's sram_macro_dp, so that
// verify_fifo.py --lint checks claude_fifo_sync with MEM_STYLE = 2 without linting the
// signed-off sram files (their own flow does that). Same parameters and ports; outputs 0,
// inputs sunk. Never simulated or synthesized (see fifo/lint/waivers.md).

module sram_macro_dp #(
  parameter int unsigned TECH       = 0,     // technology (ignored)
  parameter int unsigned W          = 32,    // word width
  parameter int unsigned D          = 1024,  // words (power of two)
  parameter int unsigned NLANES     = 4,     // write lanes
  parameter bit          COMMON_CLK = 1      // one clock (ignored)
) (
  input  logic                 a_clk,        // port A clock
  input  logic                 a_cs_i,       // port A chip select
  input  logic                 a_we_i,       // port A write
  input  logic [$clog2(D)-1:0] a_addr_i,     // port A address
  input  logic [W-1:0]         a_wdata_i,    // port A write data
  input  logic [NLANES-1:0]    a_lane_we_i,  // port A lanes
  output logic [W-1:0]         a_rdata_o,    // port A read data (0)
  input  logic                 b_clk,        // port B clock
  input  logic                 b_cs_i,       // port B chip select
  input  logic                 b_we_i,       // port B write
  input  logic [$clog2(D)-1:0] b_addr_i,     // port B address
  input  logic [W-1:0]         b_wdata_i,    // port B write data
  input  logic [NLANES-1:0]    b_lane_we_i,  // port B lanes
  output logic [W-1:0]         b_rdata_o,    // port B read data (0)
  input  logic                 ls_i,         // light sleep
  input  logic                 ds_i,         // deep sleep
  input  logic                 sd_i          // shutdown
);

  assign a_rdata_o = '0;
  assign b_rdata_o = '0;

  //spyglass disable_block W528
  logic unused_ports;
  assign unused_ports = ^{a_clk, a_cs_i, a_we_i, a_addr_i, a_wdata_i, a_lane_we_i, b_clk,
                          b_cs_i, b_we_i, b_addr_i, b_wdata_i, b_lane_we_i, ls_i, ds_i, sd_i,
                          TECH[0], COMMON_CLK};
  //spyglass enable_block W528

endmodule : sram_macro_dp
