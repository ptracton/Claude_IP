// claude_clk_div_fv.sv - formal harness for claude_clk_div, bound into the SV module or the
// VHDL entity. Spec .agents/IP_SPEC_clk.md ("claude_clk_div", "Verification plan / Formal":
// no clk_o pulse shorter than the bound, via VC Formal's modelling of both clock edges).
//
// Every port is an input (bind-friendly); the harness sees only the ports. Its model is
// written from the spec: a period counter k of clk_i cycles (0 at the first rising edge that
// samples rst_n = 1, then mod N) and a = (k < N / 2). clk_o is checked in both halves of
// every clk_i cycle:
//   a_first    sampled at the falling edge (the high half of clk_i): clk_o = a, or-ed for odd
//              N with a of the cycle before (the half-period extension); test mode: 1
//   a_second   sampled at the rising edge (the low half of clk_i): clk_o = a; test mode: 0
// So every high and low phase of clk_o has the spec's length to a half period (50 % duty:
// N / 2 periods high), and test_mode_i (left free) selects clk_i in either half.
//   covers     a full period with a high and a low phase, a period start after a reset-free
//              run of N cycles, a test-mode high half while a = 1
// Formal starts from the reset state and holds rst_n inactive (claude_vcf_fpv.tcl); reset in
// the middle of a period is covered by the benches. Parameters come from the bind
// (claude_clk_div_fv_cfg.svh); N >= 2 (N = 1 is a wire).

module claude_clk_div_fv #(
  parameter int unsigned N = 2
) (
  input logic clk_i,
  input logic rst_n,
  input logic test_mode_i,
  input logic clk_o
);

  localparam int unsigned KW = (N > 2) ? $clog2(N) : 1;

  logic [KW-1:0] k_q;       // cycle index in the period
  logic          a_q;       // a of this cycle
  logic          a_prev_q;  // a of the cycle before
  logic [KW-1:0] k_next;
  logic          exp_first;

  assign k_next    = (k_q == KW'(N - 1)) ? '0 : (k_q + 1'b1);
  assign exp_first = a_q | ((N % 2 == 1) && a_prev_q);

  always_ff @(posedge clk_i) begin
    a_prev_q <= a_q;
    if (!rst_n) begin
      k_q <= KW'(N - 1);
      a_q <= 1'b0;
    end else begin
      k_q <= k_next;
      a_q <= (k_next < KW'(N / 2));
    end
  end

  a_first  : assert property (@(negedge clk_i) clk_o == (test_mode_i ? 1'b1 : exp_first));
  a_second : assert property (@(posedge clk_i) clk_o == (test_mode_i ? 1'b0 : a_q));

  c_period : cover property (@(posedge clk_i) rst_n && !test_mode_i && k_q == KW'(N - 1)
                             && $past(a_q, N - 1) && !a_q);
  c_start  : cover property (@(posedge clk_i) rst_n && k_q == '0 && $past(k_q) == KW'(N - 1)
                             && $past(rst_n, N));
  c_test   : cover property (@(negedge clk_i) test_mode_i && a_q && clk_o);

endmodule : claude_clk_div_fv
