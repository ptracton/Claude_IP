// tb_claude_clk_en_tick.sv - SV bench for claude_clk_en_tick (.agents/IP_SPEC_clk.md), RTL
// and gate level (+define+CLAUDE_POSTSYN +define+CLAUDE_DUT=<netlist module>).
//
// Structure:
//   driver   the tests change the inputs at the falling edge (first rising edge at 35 ns)
//   model    at every rising edge: the microsecond accumulator of the spec (rate 1e6 /
//            CLK_HZ, reduced here with the bench's own gcd) and the millisecond count
//   monitor  at every falling edge: tick_us_o and tick_ms_o must equal the model;
//            tick_ms_o only with tick_us_o; exactly 1000 tick_us_o from one tick_ms_o to
//            the next; every microsecond gap floor or ceil of CLK_HZ / 1e6 enabled cycles
//   tests    reset, window (from reset, CLK_HZ a multiple of 1 kHz: every CLK_HZ / 1000
//            enabled cycles hold exactly 1000 tick_us_o and one tick_ms_o, two windows up
//            to 100 MHz, one above), enable (random en_i over a millisecond: counts in
//            enabled cycles; up to 100 MHz), reset_mid, random; a CLK_HZ that is not a
//            multiple of 1 kHz runs two milliseconds under the monitor's checks instead
// Prints "PASS tb_claude_clk_en_tick: ..." or "FAIL ...".

`timescale 1ns/1ps

module tb_claude_clk_en_tick;

  parameter int unsigned CLK_HZ = 100000000;

  logic clk = 1'b0;
  logic rst_n;
  logic en_i;
  logic tick_us_o;
  logic tick_ms_o;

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
  claude_clk_en_tick #(
    .CLK_HZ (CLK_HZ)
  ) u_dut (
`endif
    .clk       (clk),
    .rst_n     (rst_n),
    .en_i      (en_i),
    .tick_us_o (tick_us_o),
    .tick_ms_o (tick_ms_o)
  );

  // ---------------------------------------------------------------------------
  // Rate (the bench's own reduction)
  // ---------------------------------------------------------------------------
  function automatic longint unsigned gcd(input longint unsigned a, input longint unsigned b);
    longint unsigned t;
    while (b != 0) begin
      t = a % b;
      a = b;
      b = t;
    end
    gcd = a;
  endfunction

  longint unsigned num, den, lo, hi;

  // ---------------------------------------------------------------------------
  // PRNG
  // ---------------------------------------------------------------------------
  logic [31:0] rng = 32'hC0FF_EE11;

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
  longint unsigned m_acc;     // microsecond accumulator
  int unsigned     m_ms;      // microsecond ticks in this millisecond
  logic            m_us;      // expected tick_us_o
  logic            m_msp;     // expected tick_ms_o
  longint unsigned en_cnt;    // enabled edges
  longint unsigned last_en;   // en_cnt at the last tick_us_o
  longint unsigned n_us;      // tick_us_o seen
  longint unsigned n_ms;      // tick_ms_o seen
  int unsigned     us_in_ms;  // tick_us_o since the last tick_ms_o (-1: none yet)
  bit              ms_seen;   // a tick_ms_o since reset
  bit              us_seen;   // a tick_us_o since reset (gap valid)
  int unsigned     errors;
  longint unsigned checks;

  task automatic fail(input string msg);
    errors = errors + 1;
    if (errors <= 10) $display("ERROR %0t: %s", $time, msg);
  endtask

  initial begin : p_model_init
    m_acc  = 0;
    m_ms   = 0;
    m_us   = 1'b0;
    m_msp  = 1'b0;
    en_cnt = 0;
  end

  // Advance the model at every rising edge.
  always @(posedge clk) begin : p_model
    m_us  = 1'b0;
    m_msp = 1'b0;
    if (rst_n !== 1'b1) begin
      m_acc = 0;
      m_ms  = 0;
    end else if (en_i === 1'b1) begin
      en_cnt = en_cnt + 1;
      if (m_acc + num >= den) begin
        m_acc = m_acc + num - den;
        m_us  = 1'b1;
        if (m_ms == 999) begin
          m_ms  = 0;
          m_msp = 1'b1;
        end else begin
          m_ms = m_ms + 1;
        end
      end else begin
        m_acc = m_acc + num;
      end
    end
  end

  // Compare at every falling edge; spec checks on the ticks.
  always @(negedge clk) begin : p_monitor
    if ($time > 40) begin
      checks = checks + 1;
      if (tick_us_o !== m_us || tick_ms_o !== m_msp)
        fail($sformatf("tick_us_o = %b, tick_ms_o = %b, expected %b %b", tick_us_o,
                       tick_ms_o, m_us, m_msp));
      if (rst_n !== 1'b1) begin
        ms_seen = 1'b0;
        us_seen = 1'b0;
      end
      if (tick_ms_o === 1'b1 && tick_us_o !== 1'b1) fail("tick_ms_o without tick_us_o");
      if (tick_us_o === 1'b1) begin
        if (us_seen && (en_cnt - last_en < lo || en_cnt - last_en > hi))
          fail($sformatf("microsecond gap %0d not in [%0d, %0d]", en_cnt - last_en, lo, hi));
        us_seen  = 1'b1;
        last_en  = en_cnt;
        n_us     = n_us + 1;
        us_in_ms = us_in_ms + 1;
      end
      if (tick_ms_o === 1'b1) begin
        if (ms_seen && us_in_ms != 1000)
          fail($sformatf("%0d tick_us_o between two tick_ms_o", us_in_ms));
        ms_seen  = 1'b1;
        us_in_ms = 0;
        n_ms     = n_ms + 1;
      end
    end
  end

  // ---------------------------------------------------------------------------
  // Helpers and tests
  // ---------------------------------------------------------------------------
  task automatic cycles(input longint unsigned n);
    for (longint unsigned i = 0; i < n; i++) @(negedge clk);
  endtask

  task automatic do_reset;
    rst_n = 1'b0;
    cycles(2);
    rst_n = 1'b1;
  endtask

  task automatic t_reset;
    rst_n = 1'b0;
    en_i  = 1'b1;
    cycles(4);
    if (tick_us_o !== 1'b0 || tick_ms_o !== 1'b0) fail("reset: a tick in reset");
    rst_n = 1'b1;
  endtask

  // Windows of CLK_HZ / 1000 enabled cycles from reset: 1000 us ticks and one ms tick each.
  task automatic t_window(input bit rnd_en, input int wins);
    longint unsigned u0, m0, de;
    logic [31:0] r;
    en_i = 1'b1;
    do_reset();
    for (int k = 0; k < wins; k++) begin
      u0 = n_us;
      m0 = n_ms;
      de = 0;
      while (de < CLK_HZ / 1000) begin
        if (rnd_en) begin
          rnd(r);
          en_i = (r[1:0] != 2'd0);
        end
        if (en_i) de = de + 1;
        @(negedge clk);
        #1;                                       // after the monitor's update
      end
      if (n_us - u0 != 1000 || n_ms - m0 != 1)
        fail($sformatf("window %0d: %0d tick_us_o, %0d tick_ms_o in %0d enabled cycles", k,
                       n_us - u0, n_ms - m0, CLK_HZ / 1000));
    end
    en_i = 1'b1;
  endtask

  task automatic t_reset_mid;
    en_i = 1'b1;
    cycles(hi + 3);                               // mid-way through a microsecond
    do_reset();
    cycles(3 * hi + 2);
  endtask

  task automatic t_random;
    logic [31:0] r;
    for (int i = 0; i < 20000; i++) begin
      rnd(r);
      en_i  = (r[2:0] != 3'd0);
      rst_n = (r[31:20] != 12'd0);
      @(negedge clk);
    end
    rst_n = 1'b1;
  endtask

  initial begin : p_main
    longint unsigned g;
    g    = gcd(64'(CLK_HZ), 64'd1000000);
    num  = 64'd1000000 / g;
    den  = 64'(CLK_HZ) / g;
    lo   = den / num;
    hi   = (den + num - 1) / num;
    errors   = 0;
    checks   = 0;
    n_us     = 0;
    n_ms     = 0;
    us_in_ms = 0;
    ms_seen  = 1'b0;
    us_seen  = 1'b0;
    last_en  = 0;
    rst_n    = 1'b0;
    en_i     = 1'b0;
    @(negedge clk);
    t_reset();
    if (CLK_HZ % 1000 == 0) begin
      // Above 100 MHz one plain window only (2e6 cycles at 2 GHz: simulation time).
      t_window(1'b0, (CLK_HZ <= 100000000) ? 2 : 1);
      if (CLK_HZ <= 100000000) t_window(1'b1, 1);
    end else begin
      en_i = 1'b1;
      cycles(64'(CLK_HZ) / 500);                    // two milliseconds (monitor checks)
    end
    t_reset_mid();
    t_random();
    cycles(4);
    if (errors == 0 && n_ms > 0 && checks > 1000)
      $display("PASS tb_claude_clk_en_tick: CLK_HZ = %0d (%0d / %0d), %0d cycles, %0d us, %0d ms",
               CLK_HZ, num, den, checks, n_us, n_ms);
    else
      $display("FAIL tb_claude_clk_en_tick: CLK_HZ = %0d, %0d error(s), %0d cycles, %0d ms",
               CLK_HZ, errors, checks, n_ms);
    $finish;
  end

endmodule : tb_claude_clk_en_tick
