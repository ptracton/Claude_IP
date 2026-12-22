// tb_claude_clk_en_div.sv - SV bench for claude_clk_en_div (.agents/IP_SPEC_clk.md), RTL and
// gate level (+define+CLAUDE_POSTSYN +define+CLAUDE_DUT=<netlist module>).
//
// Structure:
//   driver   the tests change every input at the falling edge (the clock starts at 0, first
//            rising edge at 35 ns: a gate-level netlist settles from its time-0 X state)
//   model    at every rising edge: advance a cycle model written from the spec with the
//            inputs of that edge (an up-counter of enabled cycles against the interval
//            length taken at the last pulse; the RTL uses a down-counter)
//   monitor  at every falling edge: tick_o must equal the model; the gap between pulses
//            is measured in enabled cycles for the tests
//   tests    reset (tick_o 0 in reset, first pulse in the first enabled cycle), spacing
//            (N = 0 .. 5, 1000, 2^W - 1 up to 65535: every gap max(N, 1)), change
//            (div_i changed mid-count: the running interval keeps the old length, the next
//            one has the new; no gap shorter than either), enable (en_i toggled: gaps
//            counted in enabled cycles, no pulse after a disabled edge), wide (div_i all
//            ones, then reset mid-count: every counter bit toggles), reset_mid,
//            random (random div_i / en_i / reset against the model)
// Prints "PASS tb_claude_clk_en_div: ..." or "FAIL ...".
// Own xorshift32 PRNG (Icarus and xsim cannot share $urandom seeding).

`timescale 1ns/1ps

module tb_claude_clk_en_div;

  parameter int unsigned W = 16;

  localparam longint unsigned DMAX = (64'd1 << W) - 64'd1;      // largest div_i
  localparam longint unsigned TMAX = (DMAX > 64'd65535) ? 64'd65535 : DMAX;  // largest tested

  logic         clk = 1'b0;
  logic         rst_n;
  logic         en_i;
  logic [W-1:0] div_i;
  logic         tick_o;

  // Clock starts at 30 ns, first edge at 35 ns (.agents/directed_tests.md).
  initial begin : p_clk_start
    #30;
`ifdef CLAUDE_POSTSYN
    // Gate level: high 2 ns, low 8 ns (same 10 ns period). The inputs change at the falling
    // edge, so the netlist gets 8 ns from an input to the next rising edge (DC constrains
    // 7 ns: 30% input delay); a 50% duty cycle would give only 5 ns. tick outputs come
    // straight from flops and settle well inside the 2 ns high phase.
    #5;
    forever begin
      clk = 1'b1;
      #2;
      clk = 1'b0;
      #8;
    end
`else
    forever #5 clk = ~clk;
`endif
  end

`ifdef CLAUDE_POSTSYN
  `CLAUDE_DUT u_dut (
`else
  claude_clk_en_div #(
    .W (W)
  ) u_dut (
`endif
    .clk    (clk),
    .rst_n  (rst_n),
    .en_i   (en_i),
    .div_i  (div_i),
    .tick_o (tick_o)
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
  // Model (spec): after a pulse the next comes after max(N, 1) enabled cycles, N = div_i at
  // the edge of the pulse; the first comes in the first enabled cycle after reset.
  // ---------------------------------------------------------------------------
  logic            m_first;    // no pulse since reset
  longint unsigned m_len;      // length of the running interval (enabled cycles)
  longint unsigned m_el;       // enabled cycles of it so far
  logic            m_tick;     // expected tick_o after this edge
  longint unsigned en_cnt;     // enabled edges since time 0
  longint unsigned last_en;    // en_cnt at the last pulse
  longint unsigned last_gap;   // enabled cycles between the last two pulses
  int unsigned     npulse;     // pulses seen (monitor)
  int unsigned     errors;
  int unsigned     checks;

  function automatic longint unsigned max1(input logic [W-1:0] d);
    max1 = (d == '0) ? 64'd1 : 64'(d);
  endfunction

  initial begin : p_model_init
    m_first = 1'b1;
    m_len   = 1;
    m_el    = 0;
    m_tick  = 1'b0;
    en_cnt  = 0;
  end

  // Advance the model at every rising edge (inputs are stable here: they change at the
  // falling edge).
  always @(posedge clk) begin : p_model
    if (rst_n !== 1'b1) begin
      m_first = 1'b1;
      m_tick  = 1'b0;
    end else if (en_i === 1'b1) begin
      en_cnt = en_cnt + 1;
      if (m_first || (m_el + 1 == m_len)) begin
        m_tick  = 1'b1;
        m_len   = max1(div_i);
        m_el    = 0;
        m_first = 1'b0;
      end else begin
        m_tick = 1'b0;
        m_el   = m_el + 1;
      end
    end else begin
      m_tick = 1'b0;
    end
  end

  // Compare at every falling edge; measure gaps.
  always @(negedge clk) begin : p_monitor
    if ($time > 40) begin
      checks = checks + 1;
      if (tick_o !== m_tick) begin
        errors = errors + 1;
        if (errors <= 10)
          $display("ERROR %0t: tick_o = %b, expected %b (div_i %0d, en_i %b, rst_n %b)",
                   $time, tick_o, m_tick, div_i, en_i, rst_n);
      end
      if (tick_o === 1'b1) begin
        last_gap = en_cnt - last_en;
        last_en  = en_cnt;
        npulse   = npulse + 1;
      end
    end
  end

  // ---------------------------------------------------------------------------
  // Driver helpers
  // ---------------------------------------------------------------------------
  task automatic cycles(input longint unsigned n);
    for (longint unsigned i = 0; i < n; i++) @(negedge clk);
  endtask

  // Wait (falling edges) until the monitor has counted a new pulse; give up after limit.
  task automatic wait_pulse(input longint unsigned limit, input string what);
    int unsigned n0;
    longint unsigned i;
    n0 = npulse;
    i = 0;
    while (npulse == n0 && i <= limit) begin
      @(negedge clk);
      #1;
      i = i + 1;
    end
    if (npulse == n0) begin
      errors = errors + 1;
      $display("ERROR %0t: %s: no pulse within %0d cycles", $time, what, limit);
    end
  endtask

  task automatic check_gap(input longint unsigned exp, input string what);
    if (last_gap != exp) begin
      errors = errors + 1;
      $display("ERROR %0t: %s: gap %0d enabled cycles, expected %0d", $time, what, last_gap,
               exp);
    end
  endtask

  task automatic do_reset(input int unsigned n);
    rst_n = 1'b0;
    cycles(n);
    rst_n = 1'b1;
  endtask

  // ---------------------------------------------------------------------------
  // Tests
  // ---------------------------------------------------------------------------
  task automatic t_reset;
    // tick_o stays 0 in reset (enabled, div 1); the first enabled cycle after it pulses.
    rst_n = 1'b0;
    en_i  = 1'b1;
    div_i = '0;
    @(negedge clk);
    cycles(4);
    if (tick_o !== 1'b0) begin
      errors = errors + 1;
      $display("ERROR %0t: reset: tick_o = %b in reset", $time, tick_o);
    end
    div_i = (W > 2) ? W'(3) : '1;
    rst_n = 1'b1;
    @(negedge clk);
    #1;
    if (tick_o !== 1'b1) begin
      errors = errors + 1;
      $display("ERROR %0t: reset: no pulse in the first enabled cycle", $time);
    end
  endtask

  task automatic t_spacing;
    longint unsigned vals [8];
    vals = '{0, 1, 2, 3, 4, 5, 1000, TMAX};
    en_i = 1'b1;
    foreach (vals[k]) begin
      if (vals[k] <= DMAX) begin
        div_i = W'(vals[k]);
        // The interval running when div_i changes keeps its length: flush it.
        wait_pulse(TMAX + 2, "spacing flush");
        for (int j = 0; j < 3; j++) begin
          wait_pulse(vals[k] + 2, "spacing");
          check_gap((vals[k] == 0) ? 1 : vals[k], $sformatf("spacing N = %0d", vals[k]));
        end
      end
    end
  endtask

  task automatic t_change;
    // Larger N needs W >= 4 (div 10).
    longint unsigned a, b;
    for (int r = 0; r < ((W >= 4) ? 2 : 0); r++) begin
      a = (r == 0) ? 10 : 4;
      b = (r == 0) ? 4 : 10;
      en_i  = 1'b1;
      div_i = W'(a);
      wait_pulse(TMAX + 2, "change flush");
      wait_pulse(a + 2, "change settle");
      cycles(2);
      div_i = W'(b);                                  // mid-count
      wait_pulse(a + 2, "change old");
      check_gap(a, $sformatf("change %0d -> %0d: running interval", a, b));
      if (last_gap < ((a < b) ? a : b)) begin
        errors = errors + 1;
        $display("ERROR %0t: change: gap %0d shorter than both periods", $time, last_gap);
      end
      wait_pulse(b + 2, "change new");
      check_gap(b, $sformatf("change %0d -> %0d: next interval", a, b));
    end
  endtask

  task automatic t_enable;
    logic [31:0] r;
    longint unsigned n;
    n = (W >= 3) ? 5 : DMAX;
    div_i = W'(n);
    en_i  = 1'b1;
    wait_pulse(TMAX + 2, "enable flush");
    for (int j = 0; j < 40; j++) begin
      // Each pulse: random enable pattern; gaps in enabled cycles stay N.
      while (1) begin
        rnd(r);
        en_i = r[0] | r[1];
        @(negedge clk);
        #1;
        if (tick_o === 1'b1) break;
      end
      if (j > 0) check_gap(n, "enable");
    end
    en_i = 1'b0;
    cycles(3 * n + 3);                                // no pulse while disabled (model)
    en_i = 1'b1;
  endtask

  task automatic t_wide;
    // div_i all ones: every bit of div_i / reload / the counter goes to 1 (the pulse loads
    // 2^W - 2), then a reset mid-count with div_i 0 takes them back to 0 (toggle coverage at
    // W 32, where spacing stops at 65535). SV bench only: the VHDL bench models div_i as an
    // integer (32 bits).
    div_i = '1;
    en_i  = 1'b1;
    wait_pulse(TMAX + 2, "wide flush");
    cycles(3);
    div_i = '0;
    do_reset(2);
    wait_pulse(2, "wide after reset");
  endtask

  task automatic t_reset_mid;
    longint unsigned n;
    n = (W >= 4) ? 9 : DMAX;
    div_i = W'(n);
    en_i  = 1'b1;
    wait_pulse(TMAX + 2, "reset_mid flush");
    cycles(3);
    do_reset(2);
    @(negedge clk);
    #1;
    if (tick_o !== 1'b1) begin
      errors = errors + 1;
      $display("ERROR %0t: reset_mid: no pulse in the first enabled cycle", $time);
    end
    wait_pulse(n + 2, "reset_mid next");
    check_gap(n, "reset_mid");
  endtask

  task automatic t_random;
    logic [31:0] r;
    for (int i = 0; i < 20000; i++) begin
      rnd(r);
      if (r[3:0] == 4'd0) begin
        // New divider: mostly small, sometimes any value up to 64.
        if (r[4]) div_i = W'(r[7:5]);
        else      div_i = W'(r[13:8] & ((W >= 6) ? 6'h3F : 6'(DMAX)));
      end
      en_i = (r[18:16] != 3'd0);
      if (r[31:20] == 12'd0) rst_n = 1'b0;
      else                   rst_n = 1'b1;
      @(negedge clk);
    end
    rst_n = 1'b1;
  endtask

  // ---------------------------------------------------------------------------
  // Main
  // ---------------------------------------------------------------------------
  initial begin : p_main
    errors   = 0;
    checks   = 0;
    npulse   = 0;
    last_en  = 0;
    last_gap = 0;
    rst_n    = 1'b0;
    en_i     = 1'b0;
    div_i    = '0;
    @(negedge clk);
    t_reset();
    t_spacing();
    t_change();
    t_enable();
    t_wide();
    t_reset_mid();
    t_random();
    cycles(4);
    if (errors == 0 && checks > 1000)
      $display("PASS tb_claude_clk_en_div: W = %0d, %0d cycles checked, %0d pulses", W,
               checks, npulse);
    else
      $display("FAIL tb_claude_clk_en_div: W = %0d, %0d error(s), %0d cycles checked", W,
               errors, checks);
    $finish;
  end

endmodule : tb_claude_clk_en_div
