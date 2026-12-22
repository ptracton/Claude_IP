// claude_clk_div.sv - integer clock divider (shared clock cell).
//
// clk_o = clk_i / N with a 50 % duty cycle for every N >= 2: high for N / 2 source periods
// (N odd: a half period more than (N - 1) / 2), low for the rest. Spec:
// .agents/IP_SPEC_clk.md ("claude_clk_div"); DFT rule 1: .agents/IP_PLAN.md §3.9.
//
// Behaviour:
//   - A counter of clk_i cycles (period N) and a flop a_q, high in the first Ha cycles of
//     every period (Ha = N / 2 for even N, (N - 1) / 2 for odd N). Even N: clk_o = a_q.
//     Odd N: b_q is a_q taken at the falling edge of clk_i, clk_o = a_q | b_q
//     (claude_clk_or_cell): high from a rising edge for Ha + 1/2 periods = N / 2 periods.
//     clk_o comes only from flops and library cells, never from a counter decode.
//   - rst_n (synchronous, clk_i domain): clk_o low in reset (odd N: from the falling edge
//     after the reset edge, b_q has no reset of its own and follows a_q). The first rising
//     edge of clk_i that samples rst_n = 1 starts a period: clk_o rises with it.
//   - test_mode_i = 1: clk_o = clk_i (bypass through claude_clk_mux_cell, DFT rule 1); a
//     static select, not glitch-free. The counter keeps running on clk_i.
//   - N = 1: clk_o = clk_i, no flops; rst_n and test_mode_i are ignored.
// TECH selects the leaves of claude_clk_mux_cell / claude_clk_or_cell. Constraints:
// IP/common/synthesis/clk/claude_clk_div.sdc (generated clock -edges {1 N+1 2N+1}).
//
// Parameters:
//   TECH : technology, 0..6 (claude_tech_pkg, default TECH_GENERIC)
//   N    : divide ratio, 1..65535 (default 2)

module claude_clk_div #(  // package names qualified: Yosys rejects an import
  parameter int unsigned TECH = claude_tech_pkg::TECH_GENERIC,  // technology
  parameter int unsigned N    = 2                               // divide ratio
) (
  input  logic clk_i,        // source clock
  input  logic rst_n,        // synchronous active-low reset (clk_i domain)
  input  logic test_mode_i,  // 1 = clk_o = clk_i (DFT bypass)
  output logic clk_o         // divided clock
);

  // -------------------------------------------------------------------------
  // Parameter checks (rtl.md 4f)
  // -------------------------------------------------------------------------
  localparam bit TechOk = (TECH <= claude_tech_pkg::TECH_MAX);
  localparam bit NOk    = (N >= 1) && (N <= 65535);
  generate                                  // explicit generate: Quartus needs it
    if (!TechOk) begin : g_chk_tech
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_tech ();  // Quartus has no elaboration $error
`else
      $error("claude_clk_div: TECH = %0d out of range [0, 6]", TECH);
`endif
    end
    if (!NOk) begin : g_chk_n
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_n ();
`else
      $error("claude_clk_div: N = %0d out of range [1, 65535]", N);
`endif
    end
  endgenerate
`ifdef __ICARUS__
  initial begin : p_chk_icarus              // Icarus 12 ignores $error in generate
    if (!TechOk) $fatal(1, "claude_clk_div: TECH = %0d out of range [0, 6]", TECH);
    if (!NOk) $fatal(1, "claude_clk_div: N = %0d out of range [1, 65535]", N);
  end
`endif

  // -------------------------------------------------------------------------
  // N = 1: pass-through
  // -------------------------------------------------------------------------
  generate
    if (N <= 1) begin : g_pass
      // Ignored inputs: read here so lint sees them used.
      //spyglass disable_block W528
      logic unused_in;
      assign unused_in = rst_n | test_mode_i;
      //spyglass enable_block W528
      assign clk_o = clk_i;
    end

    // -----------------------------------------------------------------------
    // N >= 2: counter, a_q (and b_q for odd N), test bypass
    // -----------------------------------------------------------------------
    if (N >= 2) begin : g_div
      localparam int unsigned CW = (N > 2) ? $clog2(N) : 1;   // counter width
      localparam int unsigned HA = N / 2;                     // a_q high cycles = floor(N/2)
      localparam bit          ODD = (N % 2) == 1;
      // The counter runs down from N - 1 (first cycle of a period) to 0 (last cycle);
      // a_q is high while it is >= N - HA.
      localparam logic [CW-1:0] TOP = CW'(N - 1);
      localparam logic [CW-1:0] AON = CW'(N - HA);

      logic [CW-1:0] cnt_q;
      logic [CW-1:0] cnt_d;
      logic          a_q;
      logic          div_clk;   // divided clock before the test bypass

      assign cnt_d = (cnt_q == '0) ? TOP : (cnt_q - 1'b1);

      always_ff @(posedge clk_i) begin : p_cnt
        if (!rst_n) begin
          cnt_q <= '0;          // the last cycle of a period: the next edge starts one
          a_q   <= 1'b0;
        end else begin
          cnt_q <= cnt_d;
          a_q   <= (cnt_d >= AON);
        end
      end

      if (ODD) begin : g_odd
        logic b_q;
        // a_q delayed by half a period: no reset (it follows a_q, low in reset).
        always_ff @(negedge clk_i) begin : p_half
          b_q <= a_q;
        end
        claude_clk_or_cell #(
          .TECH (TECH)
        ) u_or (
          .a_i   (a_q),
          .b_i   (b_q),
          .clk_o (div_clk)
        );
      end
      if (!ODD) begin : g_even
        assign div_clk = a_q;
      end

      claude_clk_mux_cell #(
        .TECH (TECH)
      ) u_mux (
        .clk0_i (div_clk),
        .clk1_i (clk_i),
        .s_i    (test_mode_i),
        .clk_o  (clk_o)
      );
    end
  endgenerate

endmodule : claude_clk_div
