// claude_clk_en_tick.sv - shared microsecond / millisecond tick generator (shared component).
//
// tick_us_o pulses once per microsecond on average and tick_ms_o once per
// millisecond, from a clk of CLK_HZ Hz. Exact for any integer CLK_HZ: the
// microsecond tick is the rational enable of claude_clk_en_frac with the
// constant rate 1e6 / CLK_HZ reduced (NUM = 1e6 / g, DEN = CLK_HZ / g,
// g = gcd(CLK_HZ, 1e6)); a whole-MHz CLK_HZ gives NUM = 1, an exact divider.
// No clock is created: logic keeps clk and uses the ticks as flop enables.
// Spec: .agents/IP_SPEC_clk.md ("claude_clk_en_tick").
//
// Behaviour:
//   - tick_us_o: spacing floor(CLK_HZ / 1e6) or ceil(CLK_HZ / 1e6) cycles
//     (jitter one cycle when CLK_HZ is not a whole MHz); exactly 1000 pulses
//     in every CLK_HZ / 1000 enabled cycles when CLK_HZ is a multiple of 1 kHz.
//   - tick_ms_o: every 1000th tick_us_o, in the same cycle as it.
//   - en_i = 0: both counters held, no pulse.
//   - Reset: synchronous, active low; both ticks 0. The first tick_us_o comes
//     DEN / NUM cycles (rounded up) after reset, the first tick_ms_o with the
//     1000th tick_us_o.
//   - Both outputs come from flops. The accumulator is written inline (not a
//     claude_clk_en_frac instance) so that tick_ms_o can be registered in the
//     same cycle as tick_us_o; with constant NUM / DEN it is also smaller.
// No DFT ports: ordinary flops only (DFT rule 6).
//
// Parameters:
//   CLK_HZ : clk frequency in Hz, 1000000..2000000000 (default 100000000)

module claude_clk_en_tick #(
  parameter int unsigned CLK_HZ = 100000000  // clk frequency, Hz (1e6..2e9)
) (
  input  logic clk,        // clock
  input  logic rst_n,      // sync active-low reset
  input  logic en_i,       // 1 = run, 0 = hold (no pulse)
  output logic tick_us_o,  // one-cycle pulse per microsecond (average, exact)
  output logic tick_ms_o   // one-cycle pulse per millisecond (with a tick_us_o)
);

  // -------------------------------------------------------------------------
  // Parameter checks (rtl.md 4f)
  // -------------------------------------------------------------------------
  localparam bit ClkHzOk = (CLK_HZ >= 32'd1000000) && (CLK_HZ <= 32'd2000000000);
  generate                                  // explicit generate: Quartus needs it
    if (!ClkHzOk) begin : g_chk_clk_hz
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_clk_hz ();  // Quartus has no elaboration $error
`else
      $error("claude_clk_en_tick: CLK_HZ = %0d out of range [1000000, 2000000000]", CLK_HZ);
`endif
    end
  endgenerate
`ifdef __ICARUS__
  initial begin : p_chk_icarus              // Icarus 12 ignores $error in generate
    if (!ClkHzOk)
      $fatal(1, "claude_clk_en_tick: CLK_HZ = %0d out of range [1000000, 2000000000]",
             CLK_HZ);
  end
`endif

  // -------------------------------------------------------------------------
  // Constant rate: NUM / DEN = 1e6 / CLK_HZ, reduced
  // -------------------------------------------------------------------------
  // Greatest common divisor (Euclid). Bounded for loop (rtl.md 4g: no while,
  // no return): 32-bit operands need at most 47 steps.
  function automatic int unsigned gcd_f(input int unsigned a, input int unsigned b);
    int unsigned x, y, t;
    x = a;
    y = b;
    for (int i = 0; i < 64; i++) begin
      if (y != 0) begin
        t = x % y;
        x = y;
        y = t;
      end
    end
    gcd_f = x;
  endfunction

  // Bits needed to hold v (at least 1).
  function automatic int unsigned bits_f(input int unsigned v);
    int unsigned r, x;
    r = 0;
    x = v;
    for (int i = 0; i < 32; i++) begin
      if (x != 0) begin
        r = r + 1;
        x = x / 2;
      end
    end
    bits_f = (r == 0) ? 1 : r;
  endfunction

  localparam int unsigned G   = gcd_f(CLK_HZ, 1000000);  // gcd(CLK_HZ, 1e6)
  localparam int unsigned NUM = 1000000 / G;             // pulses ...
  localparam int unsigned DEN = CLK_HZ / G;              // ... per DEN cycles (NUM <= DEN)
  localparam int unsigned AW  = bits_f(DEN);             // accumulator width (acc < DEN)

  localparam logic [AW:0] NUM_V = NUM[AW:0];             // NUM <= DEN < 2^AW
  localparam logic [AW:0] DEN_V = DEN[AW:0];

  // -------------------------------------------------------------------------
  // Microsecond accumulator and millisecond counter
  // -------------------------------------------------------------------------
  logic [AW-1:0] acc_d, acc_q;      // phase accumulator, always < DEN
  logic [AW:0]   sum;               // acc + NUM, < 2 x DEN
  logic [AW-1:0] sum_lo;            // low AW bits (selects outside always_comb: Icarus)
  logic [AW-1:0] diff_lo;           // sum - DEN, used only when sum >= DEN: then < NUM, so
                                    // AW-bit (modulo 2^AW) arithmetic gives the exact value
  logic [9:0]    ms_d, ms_q;        // microsecond ticks in this millisecond, 0..999
  logic          us_d, us_q;        // registered microsecond pulse
  logic          msp_d, msp_q;      // registered millisecond pulse

  assign sum  = {1'b0, acc_q} + NUM_V;
  assign sum_lo  = sum[AW-1:0];
  assign diff_lo = sum_lo - DEN_V[AW-1:0];

  // Next accumulator, millisecond count and pulses.
  always_comb begin : p_next
    acc_d = acc_q;
    ms_d  = ms_q;
    us_d  = 1'b0;
    msp_d = 1'b0;
    if (en_i) begin
      if (sum >= DEN_V) begin
        acc_d = diff_lo;                    // < NUM <= DEN, fits in AW bits
        us_d  = 1'b1;
        if (ms_q == 10'd999) begin
          ms_d  = '0;
          msp_d = 1'b1;
        end else begin
          ms_d = ms_q + 1'b1;
        end
      end else begin
        acc_d = sum_lo;                     // < DEN, fits in AW bits
      end
    end
  end

  // Accumulator, counter and pulse registers.
  always_ff @(posedge clk) begin : p_reg
    if (!rst_n) begin
      acc_q <= '0;
      ms_q  <= '0;
      us_q  <= 1'b0;
      msp_q <= 1'b0;
    end else begin
      acc_q <= acc_d;
      ms_q  <= ms_d;
      us_q  <= us_d;
      msp_q <= msp_d;
    end
  end

  assign tick_us_o = us_q;
  assign tick_ms_o = msp_q;

endmodule : claude_clk_en_tick
