// tb_claude_clk_div.sv - SV bench for claude_clk_div (.agents/IP_SPEC_clk.md), RTL and gate
// level (+define+CLAUDE_POSTSYN +define+CLAUDE_DUT=<netlist module>).
//
// Structure:
//   clock    clk_i 100 MHz (50 % duty, also at gate level: odd N uses the falling edge),
//            0 until 30 ns, first rising edge at 35 ns
//   model    written from the spec, at every rising edge of clk_i: the period counter k
//            (0 at the first edge that samples rst_n = 1, then mod N) and a = (k < N / 2);
//            in the first half of the cycle clk_o = a, or-ed for odd N with a of the cycle
//            before (the falling-edge copy), in the second half clk_o = a; test_mode_i = 1:
//            clk_o = clk_i; N = 1: clk_o = clk_i always
//   checks   2.5 ns after every rising and every falling edge of clk_i clk_o must equal the
//            model (so every high and low phase has the spec's length, to a half period);
//            claude_clk_checker: no high or low phase of clk_o shorter than 4 ns (glitch
//            check), never X / Z; at the end the rising edges of clk_o must equal the model's
//   tests    reset (clk_o low; the first period starts with the edge that releases it),
//            run (6 N cycles, at least 400), reset at random points of the period (50 times,
//            1 to 3 cycles), test mode (clk_o = clk_i, entered and left in reset: a static
//            select), run again
// rst_n changes 1 ns after a rising edge of clk_i (DC input delay 3 ns), test_mode_i 1 ns
// after a falling edge while in reset (the divided clock is low then).
// Prints "PASS tb_claude_clk_div: ..." or "FAIL ...".
// Own xorshift32 PRNG (Icarus and xsim cannot share $urandom seeding).

`timescale 1ns/1ps

module tb_claude_clk_div;

  parameter int unsigned N = 2;

  logic        clk_i       = 1'b0;
  logic        rst_n       = 1'b0;
  logic        test_mode_i = 1'b0;
  logic        clk_o;
  int unsigned rises;            // checker: rising edges of clk_o
  int unsigned ck_errors;        // checker: phase / X errors
  logic        check_en = 1'b0;  // checks on

  // Clock starts at 30 ns, first edge at 35 ns (.agents/directed_tests.md).
  initial begin : p_clk_start
    #30;
    forever #5 clk_i = ~clk_i;
  end

`ifdef CLAUDE_POSTSYN
  `CLAUDE_DUT u_dut (
`else
  claude_clk_div #(
    .N (N)
  ) u_dut (
`endif
    .clk_i       (clk_i),
    .rst_n       (rst_n),
    .test_mode_i (test_mode_i),
    .clk_o       (clk_o)
  );

  claude_clk_checker #(
    .MIN_HIGH (4.0),
    .MIN_LOW  (4.0),
    .NAME     ("clk_o")
  ) u_ck (
    .clk    (clk_o),
    .en     (check_en),
    .rises  (rises),
    .errors (ck_errors)
  );

  // ---------------------------------------------------------------------------
  // PRNG
  // ---------------------------------------------------------------------------
  logic [31:0] rng = 32'h9E37_79B9;

  function automatic logic [31:0] xs32(input logic [31:0] s);
    logic [31:0] x;
    x = s;
    x = x ^ (x << 13);
    x = x ^ (x >> 17);
    x = x ^ (x << 5);
    xs32 = x;
  endfunction

  task automatic rnd(output logic [31:0] v);
    rng = xs32(rng);
    v = rng;
  endtask

  // ---------------------------------------------------------------------------
  // Model and checks
  // ---------------------------------------------------------------------------
  int unsigned m_k;               // period counter (cycle index in the period)
  logic        m_a;               // a of this cycle
  logic        m_a_prev;          // a of the cycle before
  logic        m_last;            // model clk_o at the last check
  int unsigned m_pulses;          // expected rising edges of clk_o while check_en = 1
  int unsigned errors;
  int unsigned checks;

  initial begin : p_model_init
    m_k      = N - 1;
    m_a      = 1'b0;
    m_a_prev = 1'b0;
    m_last   = 1'b0;
    m_pulses = 0;
    errors   = 0;
    checks   = 0;
  end

  // Expected clk_o in the first (high clk_i) or second (low clk_i) half of the cycle.
  function automatic logic expected(input logic first_half);
    if (N == 1 || test_mode_i === 1'b1) return first_half;
    if (first_half) return m_a | ((N % 2 == 1) & m_a_prev);
    return m_a;
  endfunction

  task automatic check_half(input logic first_half);
    logic  e;
    string half;                        // if / else: a ?: of literals pads the shorter one
    if (first_half) half = "first";
    else half = "second";
    e = expected(first_half);
    if (check_en) begin
      checks = checks + 1;
      if (e && !m_last) m_pulses = m_pulses + 1;
      if (clk_o !== e) begin
        errors = errors + 1;
        if (errors <= 10)
          $display("ERROR %0t: clk_o = %b in the %s half, expected %b (k %0d, rst_n %b, %s %b)",
                   $time, clk_o, half, e, m_k, rst_n, "test", test_mode_i);
      end
    end
    m_last = e;
  endtask

  always @(posedge clk_i) begin : p_model
    m_a_prev = m_a;
    if (rst_n !== 1'b1) begin
      m_k = N - 1;
      m_a = 1'b0;
    end else begin
      m_k = (m_k + 1) % N;
      m_a = (m_k < N / 2);
    end
    #2.5;
    check_half(1'b1);
  end

  always @(negedge clk_i) begin : p_low
    #2.5;
    check_half(1'b0);
  end

  // ---------------------------------------------------------------------------
  // Driver helpers
  // ---------------------------------------------------------------------------
  task automatic cycles(input int unsigned n);
    for (int unsigned i = 0; i < n; i++) @(posedge clk_i);
  endtask

  // rst_n set 1 ns after the next rising edge.
  task automatic set_rst(input logic v);
    @(posedge clk_i);
    #1;
    rst_n = v;
  endtask

  // test_mode_i changed in reset (divided clock low), 1 ns after a falling edge.
  task automatic set_test(input logic v);
    set_rst(1'b0);
    cycles(2);
    @(negedge clk_i);
    #1;
    test_mode_i = v;
    cycles(2);
  endtask

  // ---------------------------------------------------------------------------
  // Tests
  // ---------------------------------------------------------------------------
  task automatic t_run;
    cycles((6 * N > 400) ? 6 * N : 400);
  endtask

  task automatic t_reset_mid;
    logic [31:0] r;
    for (int unsigned i = 0; i < 50; i++) begin
      rnd(r);
      cycles(r % (2 * N + 3));          // anywhere in the period
      set_rst(1'b0);
      rnd(r);
      cycles(r % 3);                    // 1 to 3 cycles in reset
      set_rst(1'b1);
    end
  endtask

  task automatic t_test;
    set_test(1'b1);
    cycles(20);                         // test mode in reset
    set_rst(1'b1);
    cycles(100);                        // test mode, counter running
    set_test(1'b0);
    set_rst(1'b1);
  endtask

  // ---------------------------------------------------------------------------
  // Main
  // ---------------------------------------------------------------------------
  initial begin : p_main
    // In reset from time 0; checks start in a low phase of clk_i after 3 reset edges.
    cycles(3);
    @(negedge clk_i);
    check_en = 1'b1;
    cycles(3);
    set_rst(1'b1);
    t_run();
    t_reset_mid();
    t_run();
    t_test();
    t_run();
    // End in reset with clk_o low, after a falling edge.
    set_rst(1'b0);
    cycles(3);
    @(negedge clk_i);
    #2.6;
    check_en = 1'b0;
    if (rises != m_pulses) begin
      errors = errors + 1;
      $display("ERROR %0t: %0d rising edges of clk_o, expected %0d", $time, rises, m_pulses);
    end
    errors = errors + ck_errors;
    if (errors == 0 && checks > 1000)
      $display("PASS tb_claude_clk_div: N = %0d, %0d half cycles checked, %0d pulses",
               N, checks, rises);
    else
      $display("FAIL tb_claude_clk_div: N = %0d, %0d error(s), %0d half cycles checked",
               N, errors, checks);
    $finish;
  end

endmodule : tb_claude_clk_div
