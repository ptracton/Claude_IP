// claude_clk_pll_xilinx.sv - Xilinx leaf of claude_clk_pll (7-series MMCME2_ADV).
//
// CLKFBOUT_MULT_F = MULT, DIVCLK_DIVIDE = DIVIN, CLKOUT0_DIVIDE_F / CLKOUT1..3_DIVIDE =
// DIVOUT<k> (outputs beyond NOUT: divider 1, not connected), CLKIN1_PERIOD from
// CLKIN_PERIOD_PS; BANDWIDTH "OPTIMIZED", COMPENSATION "ZHOLD" with the feedback CLKFBOUT ->
// BUFG -> CLKFBIN; every used output through a BUFG. The wrapper checks the ranges.
// Built by Vivado only (unisim). Selected by claude_clk_pll (TECH); not for direct use.
// Spec: .agents/IP_SPEC_clk.md ("claude_clk_pll").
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
  localparam int unsigned D1 = (NOUT > 1) ? DIVOUT1 : 1;
  localparam int unsigned D2 = (NOUT > 2) ? DIVOUT2 : 1;
  localparam int unsigned D3 = (NOUT > 3) ? DIVOUT3 : 1;

  logic       fb_out;  // CLKFBOUT
  logic       fb_in;   // CLKFBOUT through its BUFG
  logic [3:0] co;      // CLKOUT0..3 before their BUFGs

  MMCME2_ADV #(
    .BANDWIDTH        ("OPTIMIZED"),
    .COMPENSATION     ("ZHOLD"),
    .CLKIN1_PERIOD    (real'(CLKIN_PERIOD_PS) / 1000.0),
    .CLKFBOUT_MULT_F  (real'(MULT)),
    .DIVCLK_DIVIDE    (DIVIN),
    .CLKOUT0_DIVIDE_F (real'(DIVOUT0)),
    .CLKOUT1_DIVIDE   (D1),
    .CLKOUT2_DIVIDE   (D2),
    .CLKOUT3_DIVIDE   (D3)
  ) u_cell (
    .CLKIN1       (clk_i),
    .CLKIN2       (1'b0),
    .CLKINSEL     (1'b1),
    .CLKFBIN      (fb_in),
    .CLKFBOUT     (fb_out),
    .CLKFBOUTB    (),
    .CLKOUT0      (co[0]),
    .CLKOUT0B     (),
    .CLKOUT1      (co[1]),
    .CLKOUT1B     (),
    .CLKOUT2      (co[2]),
    .CLKOUT2B     (),
    .CLKOUT3      (co[3]),
    .CLKOUT3B     (),
    .CLKOUT4      (),
    .CLKOUT5      (),
    .CLKOUT6      (),
    .LOCKED       (locked_o),
    .PWRDWN       (pwrdn_i),
    .RST          (rst_i),
    .DADDR        (7'd0),
    .DCLK         (1'b0),
    .DEN          (1'b0),
    .DI           (16'd0),
    .DWE          (1'b0),
    .DO           (),
    .DRDY         (),
    .PSCLK        (1'b0),
    .PSEN         (1'b0),
    .PSINCDEC     (1'b0),
    .PSDONE       (),
    .CLKINSTOPPED (),
    .CLKFBSTOPPED ()
  );

  BUFG u_fb (.I(fb_out), .O(fb_in));

  for (genvar k = 0; k < NOUT; k++) begin : g_buf
    BUFG u_buf (.I(co[k]), .O(clk_o[k]));
  end
endmodule : claude_clk_pll_xilinx
