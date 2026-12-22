// claude_clk_mux2_fv.sv - formal harness for claude_clk_mux2, bound into the SV module or the
// VHDL entity. Spec .agents/IP_SPEC_clk.md ("claude_clk_mux2", "Verification plan / Formal":
// mutual exclusion of the two side enables, with VC Formal's multi-clock modelling).
//
// Inputs: the ports and the side state the RTL keeps at module scope in both languages (en0,
// en1: the side enables; busy0_q, busy1_q: a side on, coming on, or in its trailing cycle).
// clk0_i and clk1_i are unrelated clocks (claude_vcf_fpv.tcl: clk1_i a random clock).
//   a_excl0 / a_excl1   busy0_q and busy1_q are never 1 together (at either clock's edge):
//                       the side that comes on waits for the other one to be off
//   a_en0 / a_en1       a side's enable implies its busy flag
//   a_trail0 / a_trail1 a busy flag clears only after its enable was 0 for a cycle: the last
//                       gated high phase has ended before the other side may start
//   a_sel_o             sel_o = en1
//   a_test0 / a_test1   test_mode_i = 1: clk_o = test_clk_i (sampled at either clock's edge)
//   covers              a switch to clk1_i and back to clk0_i, a request held off by the
//                       other side, test mode with a side on
// Formal starts from the reset state and holds the resets inactive; reset in the middle of a
// run is covered by the benches. Parameters come from the bind (claude_clk_mux2_fv_cfg.svh).

module claude_clk_mux2_fv #(
  parameter int unsigned SYNC_STAGES = 2,
  parameter int unsigned RST_SEL     = 0
) (
  input logic clk0_i,
  input logic clk1_i,
  input logic rst0_n,
  input logic rst1_n,
  input logic sel_i,
  input logic test_clk_i,
  input logic test_mode_i,
  input logic clk_o,
  input logic sel_o,
  input logic en0,
  input logic en1,
  input logic busy0_q,
  input logic busy1_q
);

  a_excl0  : assert property (@(posedge clk0_i) !(busy0_q && busy1_q));
  a_excl1  : assert property (@(posedge clk1_i) !(busy0_q && busy1_q));
  a_en0    : assert property (@(posedge clk0_i) en0 |-> busy0_q);
  a_en1    : assert property (@(posedge clk1_i) en1 |-> busy1_q);
  a_trail0 : assert property (@(posedge clk0_i) $fell(busy0_q) |-> !$past(en0));
  a_trail1 : assert property (@(posedge clk1_i) $fell(busy1_q) |-> !$past(en1));
  a_sel_o  : assert property (@(posedge clk1_i) sel_o == en1);
  a_test0  : assert property (@(posedge clk0_i) test_mode_i |-> clk_o == test_clk_i);
  a_test1  : assert property (@(posedge clk1_i) test_mode_i |-> clk_o == test_clk_i);

  logic was1_q;   // side 1 has been on since reset
  always_ff @(posedge clk0_i) begin
    if (!rst0_n) was1_q <= 1'b0;
    else if (busy1_q) was1_q <= 1'b1;
  end

  c_to1    : cover property (@(posedge clk1_i) $rose(en1));
  c_back0  : cover property (@(posedge clk0_i) was1_q && $rose(en0));
  c_held   : cover property (@(posedge clk1_i) sel_i && busy0_q && !en0);
  c_test   : cover property (@(posedge clk0_i) test_mode_i && (en0 || en1));

endmodule : claude_clk_mux2_fv
