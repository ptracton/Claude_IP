// claude_clk_pll_altera.sv - Altera leaf of claude_clk_pll (Cyclone V altera_pll).
//
// altera_pll in "normal" mode with NOUT outputs; the reference and output frequencies are
// passed as "MMMM.ffffff MHz" strings computed from the parameters (f = 1e12 * MULT /
// (CLKIN_PERIOD_PS * DIVIN * DIVOUT<k>) Hz, rounded to 1 Hz); Quartus derives its own
// counters. rst = rst_i | pwrdn_i (altera_pll has no power-down). The wrapper checks the
// ranges. Built by Quartus only (altera_lnsim). Selected by claude_clk_pll (TECH); not for
// direct use. Spec: .agents/IP_SPEC_clk.md ("claude_clk_pll").
module claude_clk_pll_altera #(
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
  input  logic            pwrdn_i,   // power down (OR-ed into the reset)
  output logic [NOUT-1:0] clk_o,     // output clocks
  output logic            locked_o   // lock indicator
);
  // Frequency in Hz of the reference times mul / div (64-bit, rounded).
  function automatic logic [63:0] hz(input int unsigned mul, input int unsigned div);
    logic [63:0] num, den;
    num = 64'd1000000000000 * 64'(mul);
    den = 64'(CLKIN_PERIOD_PS) * 64'((div == 0) ? 1 : div);
    return (num + den / 2) / den;
  endfunction

  // "MMMM.ffffff MHz" (15 characters) of a frequency in Hz below 10 GHz.
  function automatic logic [8*15-1:0] mhz(input logic [63:0] f);
    logic [63:0] ip, fp;
    ip = f / 64'd1000000;
    fp = f % 64'd1000000;
    return {8'(8'h30 + (ip / 1000) % 10), 8'(8'h30 + (ip / 100) % 10),
            8'(8'h30 + (ip / 10) % 10), 8'(8'h30 + ip % 10), ".",
            8'(8'h30 + (fp / 100000) % 10), 8'(8'h30 + (fp / 10000) % 10),
            8'(8'h30 + (fp / 1000) % 10), 8'(8'h30 + (fp / 100) % 10),
            8'(8'h30 + (fp / 10) % 10), 8'(8'h30 + fp % 10), " MHz"};
  endfunction

  localparam logic [8*15-1:0] FREF = mhz(hz(1, 1));
  localparam logic [8*15-1:0] F0   = mhz(hz(MULT, DIVIN * DIVOUT0));
  localparam logic [8*15-1:0] F1   = mhz((NOUT > 1) ? hz(MULT, DIVIN * DIVOUT1) : 64'd0);
  localparam logic [8*15-1:0] F2   = mhz((NOUT > 2) ? hz(MULT, DIVIN * DIVOUT2) : 64'd0);
  localparam logic [8*15-1:0] F3   = mhz((NOUT > 3) ? hz(MULT, DIVIN * DIVOUT3) : 64'd0);

  altera_pll #(
    .fractional_vco_multiplier ("false"),
    .reference_clock_frequency (FREF),
    .operation_mode            ("normal"),
    .number_of_clocks          (NOUT),
    .output_clock_frequency0   (F0),
    .phase_shift0              ("0 ps"),
    .duty_cycle0               (50),
    .output_clock_frequency1   (F1),
    .phase_shift1              ("0 ps"),
    .duty_cycle1               (50),
    .output_clock_frequency2   (F2),
    .phase_shift2              ("0 ps"),
    .duty_cycle2               (50),
    .output_clock_frequency3   (F3),
    .phase_shift3              ("0 ps"),
    .duty_cycle3               (50),
    .pll_type                  ("General"),
    .pll_subtype               ("General")
  ) u_cell (
    .refclk   (clk_i),
    .rst      (rst_i | pwrdn_i),
    .outclk   (clk_o),
    .locked   (locked_o),
    .fboutclk (),
    .fbclk    (1'b0)
  );
endmodule : claude_clk_pll_altera
