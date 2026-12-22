// claude_clk_en_div_fv.sv - formal harness for claude_clk_en_div, bound into the SV module or
// the VHDL entity. Spec .agents/IP_SPEC_clk.md ("claude_clk_en_div", "Verification plan /
// Formal": pulse counts, spacing bounds, reload rule).
//
// Every port is an input (bind-friendly); the harness sees only the ports. Its model is
// written from the spec as an up-counter (the RTL counts down): after a pulse the next comes
// after max(N, 1) enabled cycles, N = div_i at the edge of the pulse; the first comes in the
// first enabled cycle after reset.
//   a_model      tick_o equals the model at every edge
//   a_disabled   no pulse after an edge with en_i = 0 or in reset
//   a_gap_max    a pulse is never later than max(N, 1) enabled cycles after the last
//   a_gap_min    a pulse never comes before max(N, 1) enabled cycles (N of the last pulse)
//   covers       a pulse after the largest interval (2^W - 1), a div_i change mid-count
//                followed by a pulse, a pulse every cycle, a held count (en_i = 0)
// Parameters come from the bind (claude_clk_en_div_fv_cfg.svh).

module claude_clk_en_div_fv #(
  parameter int unsigned W = 4
) (
  input logic         clk,
  input logic         rst_n,
  input logic         en_i,
  input logic [W-1:0] div_i,
  input logic         tick_o
);

  logic         first_q;    // no pulse since reset
  logic [W:0]   len_q;      // interval length max(N, 1), N at the last pulse
  logic [W:0]   el_q;       // enabled cycles of the running interval
  logic         exp_q;      // expected tick_o
  logic         chg_q;      // div_i changed during the running interval
  logic         fire;       // the model pulses at this edge
  logic [W:0]   len_new;    // max(div_i, 1)

  assign len_new = (div_i == '0) ? {{W{1'b0}}, 1'b1} : {1'b0, div_i};
  assign fire    = rst_n && en_i && (first_q || (el_q + 1'b1 == len_q));

  // Model registers.
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      first_q <= 1'b1;
      len_q   <= {{W{1'b0}}, 1'b1};
      el_q    <= '0;
      exp_q   <= 1'b0;
      chg_q   <= 1'b0;
    end else begin
      exp_q <= fire;
      if (fire) begin
        first_q <= 1'b0;
        len_q   <= len_new;
        el_q    <= '0;
        chg_q   <= 1'b0;
      end else if (en_i) begin
        el_q <= el_q + 1'b1;
      end
      if (!fire && len_new != len_q) chg_q <= 1'b1;
    end
  end

  a_model    : assert property (@(posedge clk) tick_o == exp_q);
  a_disabled : assert property (@(posedge clk) (!en_i || !rst_n) |=> !tick_o);
  // The interval never runs past its length, and nothing pulses inside it.
  a_gap_max  : assert property (@(posedge clk) disable iff (!rst_n)
                                !first_q |-> el_q < len_q);
  a_gap_min  : assert property (@(posedge clk) disable iff (!rst_n)
                                (!first_q && en_i && el_q + 1'b1 < len_q) |=> !tick_o);

  c_max      : cover property (@(posedge clk) fire && !first_q && len_q == {1'b0, {W{1'b1}}});
  c_change   : cover property (@(posedge clk) rst_n && fire && chg_q && len_q > 2);
  c_every    : cover property (@(posedge clk) rst_n && tick_o && $past(tick_o)
                               && $past(tick_o, 2));
  c_hold     : cover property (@(posedge clk) rst_n && !en_i && el_q > 0);

endmodule : claude_clk_en_div_fv
