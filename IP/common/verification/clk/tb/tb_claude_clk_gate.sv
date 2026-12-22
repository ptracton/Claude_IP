// tb_claude_clk_gate.sv - SV bench for claude_clk_gate (.agents/IP_SPEC_clk.md), RTL and
// gate level (+define+CLAUDE_POSTSYN +define+CLAUDE_DUT=<netlist module>).
//
// Structure:
//   clock    clk_i 100 MHz, 0 until 30 ns, first rising edge at 35 ns
//   model    at every rising edge of clk_i: the gate passes this cycle iff CLK_GATE_EN = 0
//            or (en_i | te_i) just before the edge (the latch closes at the edge)
//   checks   2.5 ns after every rising edge clk_o must equal the model, 2.5 ns after every
//            falling edge clk_o must be 0; claude_clk_checker: no high or low phase of
//            clk_o shorter than 4 ns (glitch check), never X / Z; at the end the rising
//            edges of clk_o must equal the model's count
//   tests    static (en_i held 0 / 1), random (en_i changed once per cycle at a random
//            time, also while clk_i = 1), burst (en_i toggled several times inside one
//            cycle, high and low phase: no glitch, only the value at the edge counts),
//            te (te_i forces the clock on whatever en_i does), mixed random en_i / te_i
// en_i and te_i never change within 1.5 ns before to 0.5 ns after a rising edge of clk_i:
// the gate's setup / hold window (en_i comes from flops on clk_i, sideband rule 2).
// Prints "PASS tb_claude_clk_gate: ..." or "FAIL ...".
// Own xorshift32 PRNG (Icarus and xsim cannot share $urandom seeding).

`timescale 1ns/1ps

module tb_claude_clk_gate;

  parameter int unsigned CLK_GATE_EN = 1;

  logic        clk_i = 1'b0;
  logic        en_i  = 1'b0;
  logic        te_i  = 1'b0;
  logic        clk_o;
  int unsigned rises;          // checker: rising edges of clk_o
  int unsigned ck_errors;      // checker: phase / X errors
  logic        check_en = 1'b0;  // checks on, from the first falling edge of clk_i

  // Clock starts at 30 ns, first edge at 35 ns (.agents/directed_tests.md).
  initial begin : p_clk_start
    #30;
    forever #5 clk_i = ~clk_i;
  end

`ifdef CLAUDE_POSTSYN
  `CLAUDE_DUT u_dut (
`else
  claude_clk_gate #(
    .CLK_GATE_EN (CLK_GATE_EN)
  ) u_dut (
`endif
    .clk_i (clk_i),
    .en_i  (en_i),
    .te_i  (te_i),
    .clk_o (clk_o)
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
  logic        m_on;              // the gate passes the current cycle
  int unsigned m_pulses;          // expected rising edges of clk_o while check_en = 1
  int unsigned errors;
  int unsigned checks;

  initial begin : p_model_init
    m_on     = 1'b0;
    m_pulses = 0;
    errors   = 0;
    checks   = 0;
  end

  always @(posedge clk_i) begin : p_model
    m_on = (CLK_GATE_EN == 0) || (en_i === 1'b1) || (te_i === 1'b1);
    if (check_en && m_on) m_pulses = m_pulses + 1;
    #2.5;
    if (check_en) begin
      checks = checks + 1;
      if (clk_o !== m_on) begin
        errors = errors + 1;
        if (errors <= 10)
          $display("ERROR %0t: clk_o = %b in the high phase, expected %b", $time, clk_o,
                   m_on);
      end
    end
  end

  always @(negedge clk_i) begin : p_low
    #2.5;
    if (check_en && clk_o !== 1'b0) begin
      errors = errors + 1;
      if (errors <= 10) $display("ERROR %0t: clk_o = %b in the low phase", $time, clk_o);
    end
  end

  // ---------------------------------------------------------------------------
  // Driver helpers: every change lands in [edge + 0.5, edge + 8.5] ns
  // ---------------------------------------------------------------------------
  task automatic cycles(input int unsigned n);
    for (int unsigned i = 0; i < n; i++) @(posedge clk_i);
  endtask

  // One cycle: after the rising edge, wait a random 0.5 .. 8.5 ns, set en_i / te_i, then
  // wait for the next rising edge.
  task automatic one_cycle(input logic en, input logic te);
    logic [31:0] r;
    rnd(r);
    #(0.5 + 0.001 * (r % 8001));
    en_i = en;
    te_i = te;
    @(posedge clk_i);
  endtask

  // ---------------------------------------------------------------------------
  // Tests (each starts just after a rising edge of clk_i)
  // ---------------------------------------------------------------------------
  task automatic t_static;
    // en_i held 0, then held 1, then 0 again.
    one_cycle(1'b0, 1'b0);
    cycles(20);
    one_cycle(1'b1, 1'b0);
    cycles(20);
    one_cycle(1'b0, 1'b0);
    cycles(20);
  endtask

  task automatic t_random(input int unsigned n, input bit use_te);
    logic [31:0] r;
    for (int unsigned i = 0; i < n; i++) begin
      rnd(r);
      one_cycle(r[0], use_te ? (r[3:1] == 3'd0) : 1'b0);
    end
  endtask

  task automatic t_burst(input int unsigned n);
    // Several en_i edges inside one cycle, in the high and in the low phase: only the value
    // just before the next rising edge may count, and clk_o must not glitch.
    logic [31:0] r;
    int unsigned k;
    for (int unsigned i = 0; i < n; i++) begin
      rnd(r);
      k = 2 + r % 5;                               // 2 .. 6 changes
      for (int unsigned j = 0; j < k; j++) begin
        rnd(r);
        #(0.5 + 0.001 * (r % 801));                // 0.5 .. 1.3 ns apart: ends by 7.8 ns
        en_i = ~en_i;
      end
      @(posedge clk_i);
    end
  endtask

  task automatic t_te;
    // te_i forces the clock on while en_i toggles at random.
    logic [31:0] r;
    for (int unsigned i = 0; i < 200; i++) begin
      rnd(r);
      one_cycle(r[0], 1'b1);
    end
    one_cycle(1'b0, 1'b0);
    cycles(10);
  endtask

  // ---------------------------------------------------------------------------
  // Main
  // ---------------------------------------------------------------------------
  initial begin : p_main
    // Checks start in a low phase: the model and the checker then count from the same edge.
    @(negedge clk_i);
    check_en = 1'b1;
    @(posedge clk_i);
    t_static();
    t_random(3000, 1'b0);
    t_burst(1000);
    t_te();
    t_random(3000, 1'b1);
    one_cycle(1'b0, 1'b0);
    cycles(4);
    #2.6;
    check_en = 1'b0;
    if (rises != m_pulses) begin
      errors = errors + 1;
      $display("ERROR %0t: %0d rising edges of clk_o, expected %0d", $time, rises, m_pulses);
    end
    errors = errors + ck_errors;
    if (errors == 0 && checks > 1000)
      $display("PASS tb_claude_clk_gate: CLK_GATE_EN = %0d, %0d cycles checked, %0d pulses",
               CLK_GATE_EN, checks, rises);
    else
      $display("FAIL tb_claude_clk_gate: CLK_GATE_EN = %0d, %0d error(s), %0d cycles checked",
               CLK_GATE_EN, errors, checks);
    $finish;
  end

endmodule : tb_claude_clk_gate
