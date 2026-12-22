// claude_clk_en_frac_fv.sv - formal harness for claude_clk_en_frac, bound into the SV module
// or the VHDL entity. Spec .agents/IP_SPEC_clk.md ("claude_clk_en_frac", "Verification
// plan / Formal": pulse counts, spacing bounds).
//
// Every port is an input (bind-friendly); the harness sees only the ports. Its model is the
// spec's accumulator (acc += num; acc >= den: acc -= den and pulse; num = 0: hold, no pulse;
// num >= den: pulse, acc = 0).
//   a_model     tick_o equals the model at every edge
//   a_disabled  no pulse after an edge with en_i = 0 or in reset
//   a_gap       in a steady run (en_i = 1, num / den unchanged, 0 < num < den, the
//               accumulator below num after the previous pulse) every gap between pulses is
//               floor(den / num) or ceil(den / num) cycles, and no run of ceil(den / num)
//               cycles passes without a pulse
//   a_num0      num_i = 0 never pulses
//   a_every     num_i >= den_i pulses at every enabled edge
//   covers      a pulse after the longest gap (1 / max), a drain (den lowered below the
//               accumulator: pulses on consecutive edges at num < den), each edge case
// Parameters come from the bind (claude_clk_en_frac_fv_cfg.svh).

module claude_clk_en_frac_fv #(
  parameter int unsigned W = 4
) (
  input logic         clk,
  input logic         rst_n,
  input logic         en_i,
  input logic [W-1:0] num_i,
  input logic [W-1:0] den_i,
  input logic         tick_o
);

  logic [W:0]   acc_q;     // model accumulator (W + 1 bits: never wraps)
  logic [W:0]   acc_d;
  logic         fire;      // the model pulses at this edge
  logic         exp_q;     // expected tick_o
  logic [W:0]   n, d;      // num_i, den_i, one bit wider
  logic [W:0]   lo, hi;    // floor / ceil of den / num (steady run)
  logic [W:0]   gap_q;     // edges since the last pulse edge, saturating
  logic         run_q;     // steady run since the last pulse edge
  logic [W-1:0] num_q;     // num_i / den_i at the last edge
  logic [W-1:0] den_q;
  logic         steady;    // this edge continues a steady run

  assign n = {1'b0, num_i};
  assign d = {1'b0, den_i};

  // Next model accumulator and pulse.
  always_comb begin
    acc_d = acc_q;
    fire  = 1'b0;
    if (en_i) begin
      if (n == '0) begin
        fire = 1'b0;
      end else if (n >= d) begin
        acc_d = '0;
        fire  = 1'b1;
      end else if (acc_q + n >= d) begin
        acc_d = acc_q + n - d;
        fire  = 1'b1;
      end else begin
        acc_d = acc_q + n;
      end
    end
  end

  assign lo     = (n != '0) ? d / n : '0;
  assign hi     = (n != '0) ? (d + n - 1'b1) / n : '0;
  assign steady = run_q && en_i && num_i == num_q && den_i == den_q;

  // Model and gap registers.
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      acc_q <= '0;
      exp_q <= 1'b0;
      gap_q <= '0;
      run_q <= 1'b0;
      num_q <= '0;
      den_q <= '0;
    end else begin
      acc_q <= acc_d;
      exp_q <= fire;
      num_q <= num_i;
      den_q <= den_i;
      if (fire) begin
        gap_q <= '0;
        // A steady run starts at a pulse with 0 < num < den and the accumulator below num
        // (after a drain it can sit between num and den: the next gap is then shorter).
        run_q <= en_i && n != '0 && n < d && acc_d < n;
      end else begin
        if (gap_q != {(W+1){1'b1}}) gap_q <= gap_q + 1'b1;
        if (!steady) run_q <= 1'b0;
      end
    end
  end

  a_model    : assert property (@(posedge clk) tick_o == exp_q);
  a_disabled : assert property (@(posedge clk) (!en_i || !rst_n) |=> !tick_o);
  // gap_q + 1 = edges from the last pulse edge to this one.
  a_gap      : assert property (@(posedge clk) disable iff (!rst_n)
                                steady && fire |-> gap_q + 1'b1 >= lo && gap_q + 1'b1 <= hi);
  a_gap_hi   : assert property (@(posedge clk) disable iff (!rst_n)
                                steady |-> gap_q + 1'b1 <= hi);
  a_num0     : assert property (@(posedge clk) (rst_n && num_i == '0) |=> !tick_o);
  a_every    : assert property (@(posedge clk) (rst_n && en_i && num_i >= den_i
                                                && num_i != '0) |=> tick_o);

  c_longest  : cover property (@(posedge clk) steady && fire && num_i == 1
                               && den_i == {W{1'b1}});
  c_drain    : cover property (@(posedge clk) rst_n && en_i && n < d && acc_q >= d && fire);
  c_num0     : cover property (@(posedge clk) rst_n && en_i && num_i == '0 && acc_q != '0);
  c_den0     : cover property (@(posedge clk) rst_n && fire && den_i == '0);
  c_gap      : cover property (@(posedge clk) steady && fire && lo != hi
                               && gap_q + 1'b1 == hi);

endmodule : claude_clk_en_frac_fv
