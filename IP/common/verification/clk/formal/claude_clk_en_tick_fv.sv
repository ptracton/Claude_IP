// claude_clk_en_tick_fv.sv - formal harness for claude_clk_en_tick, bound into the SV module
// or the VHDL entity. Spec .agents/IP_SPEC_clk.md ("claude_clk_en_tick", "Verification
// plan / Formal").
//
// Every port is an input (bind-friendly); the harness sees only the ports. Its model: the
// microsecond accumulator at the rate 1e6 / CLK_HZ (reduced here with the harness's own
// gcd) and a count of microsecond ticks.
//   a_model     tick_us_o and tick_ms_o equal the model at every edge
//   a_disabled  no tick after an edge with en_i = 0 or in reset
//   a_ms_us     tick_ms_o only together with tick_us_o
//   a_ms_count  exactly 1000 tick_us_o from one tick_ms_o to the next (the second counted)
//   a_us_gap    with en_i held at 1 since the last tick_us_o, the next comes after
//               floor(CLK_HZ / 1e6) or ceil(CLK_HZ / 1e6) edges, never later
//   covers      a microsecond tick after a full gap, a tick right after a held enable
// Parameters come from the bind (claude_clk_en_tick_fv_cfg.svh).

module claude_clk_en_tick_fv #(
  parameter int unsigned CLK_HZ = 1000000
) (
  input logic clk,
  input logic rst_n,
  input logic en_i,
  input logic tick_us_o,
  input logic tick_ms_o
);

  function automatic longint unsigned gcd(input longint unsigned a, input longint unsigned b);
    longint unsigned x, y, t;
    x = a;
    y = b;
    for (int i = 0; i < 64; i++) begin
      if (y != 0) begin
        t = x % y;
        x = y;
        y = t;
      end
    end
    gcd = x;
  endfunction

  localparam longint unsigned G   = gcd(CLK_HZ, 1000000);
  localparam longint unsigned NUM = 1000000 / G;
  localparam longint unsigned DEN = CLK_HZ / G;
  localparam longint unsigned LO  = DEN / NUM;
  localparam longint unsigned HI  = (DEN + NUM - 1) / NUM;

  logic [32:0] acc_q;    // model accumulator, < DEN
  logic [9:0]  ms_q;     // model microsecond ticks in this millisecond
  logic        us_e_q;   // expected tick_us_o
  logic        ms_e_q;   // expected tick_ms_o
  logic        fire;     // the model's microsecond tick at this edge
  logic [10:0] cnt_q;    // tick_us_o seen since the last tick_ms_o (port side)
  logic        ms_seen;  // a tick_ms_o seen since reset
  logic [31:0] gap_q;    // edges since the last tick_us_o edge, saturating
  logic        run_q;    // en_i held at 1 since the last microsecond tick (after reset: one)

  assign fire = rst_n && en_i && (acc_q + 33'(NUM) >= 33'(DEN));

  // Model registers.
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      acc_q  <= '0;
      ms_q   <= '0;
      us_e_q <= 1'b0;
      ms_e_q <= 1'b0;
    end else begin
      us_e_q <= fire;
      ms_e_q <= fire && ms_q == 10'd999;
      if (en_i) acc_q <= fire ? acc_q + 33'(NUM) - 33'(DEN) : acc_q + 33'(NUM);
      if (fire) ms_q <= (ms_q == 10'd999) ? 10'd0 : ms_q + 10'd1;
    end
  end

  // Port-side counters.
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      cnt_q   <= '0;
      ms_seen <= 1'b0;
      gap_q   <= '0;
      run_q   <= 1'b0;
    end else begin
      if (tick_ms_o) begin
        cnt_q   <= '0;
        ms_seen <= 1'b1;
      end else if (tick_us_o && cnt_q != 11'h7FF) begin
        cnt_q <= cnt_q + 1'b1;
      end
      if (fire) begin
        gap_q <= '0;
        run_q <= 1'b1;
      end else begin
        if (gap_q != 32'hFFFF_FFFF) gap_q <= gap_q + 1'b1;
        if (!en_i) run_q <= 1'b0;
      end
    end
  end

  a_model    : assert property (@(posedge clk) tick_us_o == us_e_q && tick_ms_o == ms_e_q);
  a_disabled : assert property (@(posedge clk) (!en_i || !rst_n) |=> !tick_us_o && !tick_ms_o);
  a_ms_us    : assert property (@(posedge clk) tick_ms_o |-> tick_us_o);
  // cnt_q counts the earlier ones; this tick_ms_o's own tick_us_o is the 1000th.
  a_ms_count : assert property (@(posedge clk) disable iff (!rst_n)
                                tick_ms_o && ms_seen |-> cnt_q == 11'd999);
  a_us_gap   : assert property (@(posedge clk) disable iff (!rst_n)
                                run_q && en_i |-> 64'(gap_q) + 1 <= HI
                                && (!fire || 64'(gap_q) + 1 >= LO));

  c_full_gap : cover property (@(posedge clk) run_q && en_i && fire && 64'(gap_q) + 1 == HI);
  c_held     : cover property (@(posedge clk) rst_n && $past(rst_n) && !$past(en_i) && fire);

endmodule : claude_clk_en_tick_fv
