// claude_clk_en_frac.sv - fractional (rational) clock-enable generator (shared component).
//
// tick_o pulses num_i times every den_i enabled cycles of clk, exactly, for
// any rational rate num_i / den_i <= 1 (e.g. 115200 baud x 16 from 50 MHz:
// num = 1843200 / gcd, den = 50000000 / gcd). No clock is created: logic keeps
// clk and uses tick_o as its flop enable. Spec: .agents/IP_SPEC_clk.md
// ("claude_clk_en_frac"), decision D-C5.
//
// Behaviour (en_i = 1, 0 < num_i < den_i):
//   acc + num_i >= den_i: acc <= acc + num_i - den_i and pulse;
//   else                : acc <= acc + num_i.
//   Pulses are spread as evenly as possible: the spacing is floor(den/num) or
//   ceil(den/num) cycles (jitter one source cycle).
// Edge cases (defined, documented):
//   - num_i = 0: no pulse, accumulator held.
//   - num_i >= den_i (including den_i = 0): a pulse every enabled cycle,
//     accumulator cleared.
//   - den_i lowered at run time below the accumulator: one pulse per cycle
//     until the accumulator is under den_i again (it drops by den_i - num_i a
//     cycle; nothing overflows).
//   - en_i = 0: accumulator held, no pulse.
//   - First pulse: in the first enabled cycle where num_i x k >= den_i
//     (accumulator reset to 0); tick_o comes from a flop, one cycle later.
//   - Reset: synchronous, active low; tick_o = 0.
// No DFT ports: ordinary flops only (DFT rule 6).
//
// Parameters:
//   W : width of num_i, den_i and the accumulator, 2..48 (default 32)

module claude_clk_en_frac #(
  parameter int unsigned W = 32  // num / den / accumulator width (2..48)
) (
  input  logic         clk,    // clock
  input  logic         rst_n,  // sync active-low reset
  input  logic         en_i,   // 1 = run, 0 = hold (no pulse)
  input  logic [W-1:0] num_i,  // rate numerator (pulses per den_i cycles)
  input  logic [W-1:0] den_i,  // rate denominator (cycles)
  output logic         tick_o  // one-cycle pulse, num_i / den_i per cycle on average
);

  // -------------------------------------------------------------------------
  // Parameter checks (rtl.md 4f)
  // -------------------------------------------------------------------------
  localparam bit WOk = (W >= 2) && (W <= 48);
  generate                                  // explicit generate: Quartus needs it
    if (!WOk) begin : g_chk_w
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_w ();     // Quartus has no elaboration $error
`else
      $error("claude_clk_en_frac: W = %0d out of range [2, 48]", W);
`endif
    end
  endgenerate
`ifdef __ICARUS__
  initial begin : p_chk_icarus              // Icarus 12 ignores $error in generate
    if (!WOk) $fatal(1, "claude_clk_en_frac: W = %0d out of range [2, 48]", W);
  end
`endif

  // -------------------------------------------------------------------------
  // Accumulator and pulse
  // -------------------------------------------------------------------------
  logic [W-1:0] acc_d, acc_q;    // phase accumulator, < den_i in normal use
  logic         tick_d, tick_q;  // registered pulse
  logic [W:0]   sum;             // acc + num, one bit wider (no overflow)
  logic [W-1:0] sum_lo;          // low W bits (selects outside always_comb: Icarus)
  logic [W-1:0] diff_lo;         // sum - den, used only when sum >= den: then < acc_q, so
                                 // W-bit (modulo 2^W) arithmetic gives the exact value

  assign sum     = {1'b0, acc_q} + {1'b0, num_i};
  assign sum_lo  = sum[W-1:0];
  assign diff_lo = sum_lo - den_i;

  // Next accumulator value and pulse.
  always_comb begin : p_next
    acc_d  = acc_q;
    tick_d = 1'b0;
    if (en_i) begin
      if (num_i == '0) begin
        acc_d = acc_q;                      // rate 0: no pulse
      end else if (num_i >= den_i) begin
        acc_d  = '0;                        // rate >= 1: every cycle
        tick_d = 1'b1;
      end else if (sum >= {1'b0, den_i}) begin
        acc_d  = diff_lo;                   // < acc_q, so it fits in W bits
        tick_d = 1'b1;
      end else begin
        acc_d = sum_lo;                     // < den_i, so it fits in W bits
      end
    end
  end

  // Accumulator and pulse registers.
  always_ff @(posedge clk) begin : p_reg
    if (!rst_n) begin
      acc_q  <= '0;
      tick_q <= 1'b0;
    end else begin
      acc_q  <= acc_d;
      tick_q <= tick_d;
    end
  end

  assign tick_o = tick_q;

endmodule : claude_clk_en_frac
