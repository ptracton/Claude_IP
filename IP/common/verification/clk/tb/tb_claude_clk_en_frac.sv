// tb_claude_clk_en_frac.sv - SV bench for claude_clk_en_frac (.agents/IP_SPEC_clk.md), RTL
// and gate level (+define+CLAUDE_POSTSYN +define+CLAUDE_DUT=<netlist module>).
//
// Structure:
//   driver   the tests change every input at the falling edge (clock starts at 0, first
//            rising edge at 35 ns)
//   model    at every rising edge: the spec's accumulator (acc += num; acc >= den: acc -= den
//            and pulse; num = 0: hold, no pulse; num >= den: pulse, acc = 0) with the inputs
//            of that edge
//   monitor  at every falling edge: tick_o must equal the model; gaps between pulses are
//            measured in enabled cycles
//   tests    reset, edge (num = 0: none; num = den, num > den, den = 0: every cycle),
//            rate (fixed num / den, from reset: every window of den enabled cycles holds
//            exactly num pulses, every gap is floor(den / num) or ceil(den / num); pairs
//            1/2, 3/7, 2/9, 5/6, 1/max, 115200 x 16 from 50 MHz (4608 / 125000, W >= 17),
//            random pairs), enable (en_i toggled: windows in enabled cycles), den_drop (den_i
//            lowered below the accumulator: every-cycle pulses until it drains, then the
//            new rate), wide (den_i all ones, num_i = den_i - 1: every accumulator bit
//            toggles), random (random num / den / en / reset against the model)
// Prints "PASS tb_claude_clk_en_frac: ..." or "FAIL ...".

`timescale 1ns/1ps

module tb_claude_clk_en_frac;

  parameter int unsigned W = 32;

  localparam longint unsigned VMAX = (64'd1 << W) - 64'd1;          // largest num / den
  localparam longint unsigned DLIM = (VMAX > 64'd2000) ? 64'd2000 : VMAX;  // random den bound

  logic         clk = 1'b0;
  logic         rst_n;
  logic         en_i;
  logic [W-1:0] num_i;
  logic [W-1:0] den_i;
  logic         tick_o;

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
  claude_clk_en_frac #(
    .W (W)
  ) u_dut (
`endif
    .clk    (clk),
    .rst_n  (rst_n),
    .en_i   (en_i),
    .num_i  (num_i),
    .den_i  (den_i),
    .tick_o (tick_o)
  );

  // ---------------------------------------------------------------------------
  // PRNG
  // ---------------------------------------------------------------------------
  logic [31:0] rng = 32'h1234_5678;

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
  // Model and monitor
  // ---------------------------------------------------------------------------
  longint unsigned m_acc;     // accumulator
  logic            m_tick;    // expected tick_o after this edge
  longint unsigned en_cnt;    // enabled edges
  longint unsigned last_en;   // en_cnt at the last pulse
  longint unsigned last_gap;  // enabled cycles between the last two pulses
  longint unsigned npulse;    // pulses seen
  int unsigned     errors;
  longint unsigned checks;

  initial begin : p_model_init
    m_acc  = 0;
    m_tick = 1'b0;
    en_cnt = 0;
  end

  // Advance the model at every rising edge (inputs change at the falling edge).
  always @(posedge clk) begin : p_model
    longint unsigned n, d;
    n = 64'(num_i);
    d = 64'(den_i);
    if (rst_n !== 1'b1) begin
      m_acc  = 0;
      m_tick = 1'b0;
    end else if (en_i === 1'b1) begin
      en_cnt = en_cnt + 1;
      if (n == 0) begin
        m_tick = 1'b0;
      end else if (n >= d) begin
        m_acc  = 0;
        m_tick = 1'b1;
      end else if (m_acc + n >= d) begin
        m_acc  = m_acc + n - d;
        m_tick = 1'b1;
      end else begin
        m_acc  = m_acc + n;
        m_tick = 1'b0;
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
          $display("ERROR %0t: tick_o = %b, expected %b (num %0d, den %0d, en %b, rst_n %b)",
                   $time, tick_o, m_tick, num_i, den_i, en_i, rst_n);
      end
      if (tick_o === 1'b1) begin
        last_gap = en_cnt - last_en;
        last_en  = en_cnt;
        npulse   = npulse + 1;
      end
    end
  end

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------
  task automatic cycles(input longint unsigned n);
    for (longint unsigned i = 0; i < n; i++) @(negedge clk);
  endtask

  task automatic fail(input string msg);
    errors = errors + 1;
    if (errors <= 10) $display("ERROR %0t: %s", $time, msg);
  endtask

  task automatic do_reset;
    rst_n = 1'b0;
    cycles(2);
    rst_n = 1'b1;
  endtask

  // Fixed num / den from reset, en_i = 1 (or a random enable pattern): `wins` windows of
  // den enabled cycles, each with exactly num pulses; every gap floor or ceil of den / num.
  task automatic rate(input longint unsigned n, input longint unsigned d, input int wins,
                      input bit rnd_en);
    longint unsigned lo, hi, p0, done_en, cnt;
    logic [31:0] r;
    bit first;
    lo = d / n;
    hi = (d + n - 1) / n;
    num_i = W'(n);
    den_i = W'(d);
    en_i  = 1'b1;
    do_reset();
    first = 1'b1;
    for (int w = 0; w < wins; w++) begin
      p0 = npulse;
      done_en = 0;
      while (done_en < d) begin
        if (rnd_en) begin
          rnd(r);
          en_i = (r[1:0] != 2'd0);
        end
        if (en_i) done_en = done_en + 1;
        @(negedge clk);
        #1;
        if (tick_o === 1'b1) begin
          if (!first && (last_gap < lo || last_gap > hi))
            fail($sformatf("rate %0d/%0d: gap %0d not in [%0d, %0d]", n, d, last_gap, lo, hi));
          first = 1'b0;
        end
      end
      // Pulses of the window's enabled edges: the last edge's pulse is visible now.
      cnt = npulse - p0;
      if (cnt != n)
        fail($sformatf("rate %0d/%0d: %0d pulses in window %0d of %0d enabled cycles", n, d,
                       cnt, w, d));
    end
    en_i = 1'b1;
  endtask

  // ---------------------------------------------------------------------------
  // Tests
  // ---------------------------------------------------------------------------
  task automatic t_reset;
    rst_n = 1'b0;
    en_i  = 1'b1;
    num_i = W'(1);
    den_i = W'(1);
    cycles(4);
    if (tick_o !== 1'b0) fail("reset: tick_o = 1 in reset");
    rst_n = 1'b1;
    @(negedge clk);
    #1;
    if (tick_o !== 1'b1) fail("reset: num = den = 1: no pulse in the first enabled cycle");
  endtask

  task automatic t_edge;
    longint unsigned p0;
    // num = 0: no pulse.
    num_i = '0;
    den_i = W'(3);
    do_reset();
    p0 = npulse;
    cycles(50);
    if (npulse != p0) fail("edge: num = 0 pulsed");
    // num = den, num > den, den = 0: every cycle.
    for (int k = 0; k < 3; k++) begin
      num_i = (k == 2) ? W'(1) : W'(3);
      den_i = (k == 0) ? W'(3) : (k == 1) ? W'(2) : '0;
      do_reset();
      @(negedge clk);
      p0 = npulse;
      cycles(50);
      if (npulse != p0 + 50) fail($sformatf("edge %0d: %0d pulses in 50 cycles", k,
                                            npulse - p0));
    end
  endtask

  task automatic t_rate;
    logic [31:0] r;
    longint unsigned n, d;
    if (W >= 2) begin
      rate(1, 2, 3, 1'b0);
      rate(1, 3, 3, 1'b0);
      rate(2, 3, 3, 1'b0);
    end
    if (W >= 3) rate(3, 7, 4, 1'b0);
    if (W >= 4) begin
      rate(2, 9, 4, 1'b0);
      rate(5, 6, 4, 1'b0);
    end
    rate(1, (VMAX > 64'd65535) ? 64'd65535 : VMAX, 2, 1'b0);
    if (W >= 17) rate(4608, 125000, 2, 1'b0);   // 115200 x 16 from 50 MHz, exact
    for (int i = 0; i < 30; i++) begin
      rnd(r);
      d = 2 + (64'(r[15:0]) % (DLIM - 1));       // 2 .. DLIM
      rnd(r);
      n = 1 + (64'(r[15:0]) % (d - 1));          // 1 .. d - 1
      rate(n, d, 2, 1'b0);
    end
  endtask

  task automatic t_enable;
    if (W >= 4) begin
      rate(3, 10, 3, 1'b1);
      rate(7, 9, 3, 1'b1);
    end else begin
      rate(1, 3, 3, 1'b1);
    end
  endtask

  task automatic t_den_drop;
    // num 1, den = max: the accumulator climbs; den lowered below it drains one per cycle.
    longint unsigned p0, d0;
    d0 = (W >= 8) ? 200 : VMAX;
    num_i = W'(1);
    den_i = W'(d0);
    do_reset();
    cycles(d0 - 2);                               // acc close to d0 - 1
    num_i = W'(1);
    den_i = W'(2);                                // acc >> new den
    cycles(d0 + 4);                               // drains (model compares every cycle)
    p0 = npulse;
    cycles(20);
    if (npulse != p0 + 10) fail($sformatf("den_drop: %0d pulses in 20 cycles at 1/2",
                                          npulse - p0));
  endtask

  task automatic t_wide;
    // den_i all ones, num_i = den_i - 1: every bit of num_i / den_i / the accumulator and the
    // carry of the sum goes to 1 (the model checks every cycle), then a reset with small
    // values takes them back to 0 (toggle coverage at W 32 / 48, where the rate tests stop
    // near 2^16). SV bench only: the VHDL bench models num / den as integers (32 bits).
    den_i = '1;
    num_i = '1;
    num_i[0] = 1'b0;
    do_reset();
    cycles(8);
    num_i = W'(1);
    den_i = W'(2);
    do_reset();
    cycles(4);
  endtask

  task automatic t_random;
    logic [31:0] r;
    for (int i = 0; i < 20000; i++) begin
      rnd(r);
      if (r[4:0] == 5'd0) begin
        num_i = W'(r[12:5]);                      // 0 .. 255, truncated to W
        rnd(r);
        den_i = W'(r[9:0]);                       // 0 .. 1023, truncated to W
        rnd(r);
      end
      en_i  = (r[22:20] != 3'd0);
      rst_n = (r[31:23] != 9'd0);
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
    num_i    = '0;
    den_i    = '0;
    @(negedge clk);
    t_reset();
    t_edge();
    t_rate();
    t_enable();
    t_den_drop();
    t_wide();
    t_random();
    cycles(4);
    if (errors == 0 && checks > 1000)
      $display("PASS tb_claude_clk_en_frac: W = %0d, %0d cycles checked, %0d pulses", W,
               checks, npulse);
    else
      $display("FAIL tb_claude_clk_en_frac: W = %0d, %0d error(s), %0d cycles checked", W,
               errors, checks);
    $finish;
  end

endmodule : tb_claude_clk_en_frac
