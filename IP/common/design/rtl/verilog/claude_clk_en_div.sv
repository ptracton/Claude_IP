// claude_clk_en_div.sv - integer clock-enable generator (shared component).
//
// A one-cycle pulse on tick_o every N cycles of clk, N = div_i (run-time
// programmable). No clock is created: logic that must run at clk / N keeps
// clk and uses tick_o as its flop enable. Spec: .agents/IP_SPEC_clk.md
// ("claude_clk_en_div").
//
// Behaviour:
//   - div_i = N >= 2: a pulse every N enabled cycles. div_i = 0 or 1: every
//     enabled cycle.
//   - A down-counter is reloaded from div_i at each pulse, so a new div_i takes
//     effect at the next pulse: the interval in progress keeps its old length,
//     and no pulse ever comes earlier than either the old or the new period.
//   - en_i = 0 freezes the counter and gives no pulse.
//   - First pulse: in the first enabled cycle after reset (counter reset to 0);
//     tick_o comes from a flop, so it is high in the cycle after that.
//   - Reset: synchronous, active low; tick_o = 0.
// No DFT ports: ordinary flops only (DFT rule 6).
//
// Parameters:
//   W : width of div_i, 1..32 (default 16)

module claude_clk_en_div #(
  parameter int unsigned W = 16  // width of div_i (1..32)
) (
  input  logic         clk,    // clock
  input  logic         rst_n,  // sync active-low reset
  input  logic         en_i,   // 1 = count, 0 = hold (no pulse)
  input  logic [W-1:0] div_i,  // divide ratio N (0 and 1 = every cycle)
  output logic         tick_o  // one-cycle pulse every N enabled cycles
);

  // -------------------------------------------------------------------------
  // Parameter checks (rtl.md 4f)
  // -------------------------------------------------------------------------
  localparam bit WOk = (W >= 1) && (W <= 32);
  generate                                  // explicit generate: Quartus needs it
    if (!WOk) begin : g_chk_w
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_w ();     // Quartus has no elaboration $error
`else
      $error("claude_clk_en_div: W = %0d out of range [1, 32]", W);
`endif
    end
  endgenerate
`ifdef __ICARUS__
  initial begin : p_chk_icarus              // Icarus 12 ignores $error in generate
    if (!WOk) $fatal(1, "claude_clk_en_div: W = %0d out of range [1, 32]", W);
  end
`endif

  // -------------------------------------------------------------------------
  // Counter and pulse
  // -------------------------------------------------------------------------
  logic [W-1:0] cnt_d, cnt_q;    // cycles left before the next pulse
  logic         tick_d, tick_q;  // registered pulse
  logic [W-1:0] reload;          // counter value after a pulse: N - 1, or 0

  // div_i = 0 and div_i = 1 both reload 0 (no param-width cast: rtl.md 4g).
  assign reload = (div_i == '0) ? '0 : (div_i - 1'b1);

  // Next counter value and pulse.
  always_comb begin : p_next
    cnt_d  = cnt_q;
    tick_d = 1'b0;
    if (en_i) begin
      if (cnt_q == '0) begin
        cnt_d  = reload;
        tick_d = 1'b1;
      end else begin
        cnt_d = cnt_q - 1'b1;
      end
    end
  end

  // Counter and pulse registers.
  always_ff @(posedge clk) begin : p_reg
    if (!rst_n) begin
      cnt_q  <= '0;
      tick_q <= 1'b0;
    end else begin
      cnt_q  <= cnt_d;
      tick_q <= tick_d;
    end
  end

  assign tick_o = tick_q;

endmodule : claude_clk_en_div
