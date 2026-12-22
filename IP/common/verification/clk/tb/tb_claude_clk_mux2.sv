// tb_claude_clk_mux2.sv - SV bench for claude_clk_mux2 (.agents/IP_SPEC_clk.md), RTL and
// gate level (+define+CLAUDE_POSTSYN +define+CLAUDE_DUT=<netlist module>).
//
// Structure:
//   clocks   clk0_i period T0_PS, clk1_i period T1_PS with every half period moved by up to
//            +-JIT_PS at random (unrelated clocks), test_clk_i period TT_PS; all start after
//            30 ns, at different phases
//   checks   every high phase of clk_o is one source's high phase: clk_o rises with a rising
//            edge of clk0_i, clk1_i or test_clk_i (its owner) and falls with that clock's
//            next falling edge (to TOL); claude_clk_checker: no low phase shorter than the
//            shortest half period (less the jitter), never X / Z. Settled (sel_i, the resets
//            and test_mode_i unchanged for SETTLE): the owner is the selected clock (reset:
//            RST_SEL's; test mode: test_clk_i) and sel_o = the selected side; clk_o keeps
//            running (pulses counted per settled window)
//   tests    reset (both, from time 0), switches held long, switches toggled back before they
//            complete, reset in either state and mid-switch (both resets, then each alone),
//            test mode (entered and left with the checks paused: a static select), random run
// Each reset changes a quarter period after a rising edge of its own clock.
// Prints "PASS tb_claude_clk_mux2: ..." or "FAIL ...".
// Own xorshift32 PRNG (Icarus and xsim cannot share $urandom seeding).

`timescale 1ns/1ps

module tb_claude_clk_mux2;

  parameter int unsigned SYNC_STAGES = 2;
  parameter int unsigned RST_SEL     = 0;
  parameter int unsigned T0_PS       = 10000;  // clk0_i period
  parameter int unsigned T1_PS       = 10000;  // clk1_i mean period
  parameter int unsigned JIT_PS      = 0;      // clk1_i jitter per half period (+-)
  parameter int unsigned TT_PS       = 8000;   // test_clk_i period

`ifdef CLAUDE_POSTSYN
  localparam real TOL = 1.5;                   // edge matching (ns): cell delays
`else
  localparam real TOL = 0.001;
`endif
  localparam real DLY = 0.001;                 // owner checks 1 ps after a clk_o edge: every
                                               // source edge of that time step is recorded
  localparam real T0 = T0_PS / 1000.0;
  localparam real T1 = T1_PS / 1000.0;
  localparam real J1 = JIT_PS / 1000.0;
  localparam real TT = TT_PS / 1000.0;
  localparam real TMAX = (T0 > T1 + 2.0 * J1) ? T0 : T1 + 2.0 * J1;
  localparam real TMIN = (T0 < T1 ? (T0 < TT ? T0 : TT) : (T1 < TT ? T1 : TT));
  localparam real HMIN = TMIN / 2.0 - J1 - 2.0 * TOL;      // shortest allowed phase
  // A switch: SYNC_STAGES + 1 cycles of each clock plus the synchronizer uncertainty.
  localparam real SETTLE = (SYNC_STAGES + 3) * 2.0 * TMAX + 5.0;

  logic        clk0_i      = 1'b0;
  logic        clk1_i      = 1'b0;
  logic        test_clk_i  = 1'b0;
  logic        rst0_n      = 1'b0;
  logic        rst1_n      = 1'b0;
  logic        sel_i       = RST_SEL[0];
  logic        test_mode_i = 1'b0;
  logic        clk_o;
  logic        sel_o;
  int unsigned rises;            // checker: rising edges of clk_o
  int unsigned ck_errors;        // checker: phase / X errors
  logic        check_en = 1'b0;  // checks on

  // ---------------------------------------------------------------------------
  // PRNG
  // ---------------------------------------------------------------------------
  logic [31:0] rng  = 32'h9E37_79B9;
  logic [31:0] rngc = 32'h1234_5678;           // clock jitter stream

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
  // Clocks (after 30 ns, .agents/directed_tests.md; different phases)
  // ---------------------------------------------------------------------------
  initial begin : p_clk0
    #30;
    forever #(T0 / 2.0) clk0_i = ~clk0_i;
  end

  initial begin : p_clk1
    real h;
    #(31.37);
    forever begin
      rngc = xs32(rngc);
      h = T1 / 2.0;
      if (JIT_PS > 0) h = h - J1 + 2.0 * J1 * (rngc % 1001) / 1000.0;
      #(h) clk1_i = ~clk1_i;
    end
  end

  initial begin : p_test_clk
    #(32.11);
    forever #(TT / 2.0) test_clk_i = ~test_clk_i;
  end

`ifdef CLAUDE_POSTSYN
  `CLAUDE_DUT u_dut (
`else
  claude_clk_mux2 #(
    .SYNC_STAGES (SYNC_STAGES),
    .RST_SEL     (RST_SEL)
  ) u_dut (
`endif
    .clk0_i      (clk0_i),
    .clk1_i      (clk1_i),
    .rst0_n      (rst0_n),
    .rst1_n      (rst1_n),
    .sel_i       (sel_i),
    .test_clk_i  (test_clk_i),
    .test_mode_i (test_mode_i),
    .clk_o       (clk_o),
    .sel_o       (sel_o)
  );

  claude_clk_checker #(
    .MIN_HIGH (HMIN),
    .MIN_LOW  (HMIN),
    .NAME     ("clk_o")
  ) u_ck (
    .clk    (clk_o),
    .en     (check_en),
    .rises  (rises),
    .errors (ck_errors)
  );

  // ---------------------------------------------------------------------------
  // Source edges and owner checks
  // ---------------------------------------------------------------------------
  realtime t_r[3];               // last rising edge of clk0_i, clk1_i, test_clk_i
  realtime t_f[3];               // last falling edge
  realtime t_settle;             // last change of sel_i, a reset or test_mode_i
  int      owner;                // source of the current high phase of clk_o (-1: none)
  int unsigned errors;
  int unsigned checks;
  int unsigned settled_pulses;   // owner checked against the selection
  int unsigned switches;         // owner changes seen while checking
  int          last_owner;

  initial begin : p_init
    for (int i = 0; i < 3; i++) begin
      t_r[i] = -1000.0;
      t_f[i] = -1000.0;
    end
    t_settle       = 0.0;
    owner          = -1;
    last_owner     = -1;
    errors         = 0;
    checks         = 0;
    settled_pulses = 0;
    switches       = 0;
  end

  always @(posedge clk0_i)     t_r[0] = $realtime;
  always @(negedge clk0_i)     t_f[0] = $realtime;
  always @(posedge clk1_i)     t_r[1] = $realtime;
  always @(negedge clk1_i)     t_f[1] = $realtime;
  always @(posedge test_clk_i) t_r[2] = $realtime;
  always @(negedge test_clk_i) t_f[2] = $realtime;

  task automatic err(input string msg);
    errors = errors + 1;
    if (errors <= 10) $display("ERROR %0t: %s", $time, msg);
  endtask

  // The selected source now: test clock, RST_SEL's clock in reset (both resets), sel_i.
  function automatic int expected_owner();
    if (test_mode_i === 1'b1) return 2;
    if (rst0_n === 1'b0 && rst1_n === 1'b0) return RST_SEL;
    if (rst0_n === 1'b1 && rst1_n === 1'b1) return sel_i ? 1 : 0;
    return -1;                                  // one side in reset: no expectation
  endfunction

  always @(posedge clk_o) begin : p_rise
    #(DLY);
    owner = -1;
    begin
      realtime best;
      best = TOL + DLY + 1.0;
      for (int i = 0; i < 3; i++) begin
        if ($realtime - t_r[i] <= TOL + DLY && $realtime - t_r[i] < best) begin
          best  = $realtime - t_r[i];
          owner = i;
        end
      end
    end
    if (check_en) begin
      checks = checks + 1;
      if (owner < 0) begin
        err("clk_o rose without a rising edge of a source clock");
      end else begin
        if (last_owner >= 0 && owner != last_owner) switches = switches + 1;
        last_owner = owner;
        if ($realtime - t_settle > SETTLE && expected_owner() >= 0) begin
          settled_pulses = settled_pulses + 1;
          if (owner != expected_owner())
            err($sformatf("clk_o from source %0d, expected %0d (settled)", owner,
                          expected_owner()));
          if (expected_owner() < 2 && sel_o !== (expected_owner() == 1))
            err($sformatf("sel_o = %b with source %0d", sel_o, expected_owner()));
        end
      end
    end
  end

  always @(negedge clk_o) begin : p_fall
    #(DLY);
    if (check_en && owner >= 0 && $realtime - t_f[owner] > TOL + DLY)
      err($sformatf("clk_o fell %0.3f ns after the falling edge of source %0d",
                    $realtime - t_f[owner] - DLY, owner));
  end

  // A settled selection must keep clk_o running: a pulse at least every 2 slow periods.
  realtime t_last_rise = 0.0;
  always @(posedge clk_o) t_last_rise = $realtime;
  always @(posedge clk0_i) begin : p_alive
    if (check_en && expected_owner() >= 0 && $realtime - t_settle > SETTLE + 4.0 * TMAX
        && $realtime - t_last_rise > 2.0 * (TMAX > TT ? TMAX : TT))
      err("clk_o stopped with a settled selection");
  end

  // ---------------------------------------------------------------------------
  // Driver helpers
  // ---------------------------------------------------------------------------
  task automatic wait_ns(input real ns);
    #(ns);
  endtask

  task automatic set_rst0(input logic v);
    @(posedge clk0_i);
    #(T0 / 4.0);
    rst0_n   = v;
    t_settle = $realtime;
  endtask

  task automatic set_rst1(input logic v);
    @(posedge clk1_i);
    #(T1 / 4.0);
    rst1_n   = v;
    t_settle = $realtime;
  endtask

  task automatic set_rst_both(input logic v);
    fork
      set_rst0(v);
      set_rst1(v);
    join
  endtask

  task automatic set_sel(input logic v);
    sel_i    = v;
    t_settle = $realtime;
  endtask

  // A random wait: 0.1 .. f periods of the slower clock.
  task automatic rnd_wait(input real f);
    logic [31:0] r;
    rnd(r);
    #(0.1 * TMAX + (f - 0.1) * TMAX * (r % 1000) / 1000.0);
  endtask

  // ---------------------------------------------------------------------------
  // Tests
  // ---------------------------------------------------------------------------
  task automatic t_switch_long(input int unsigned n);
    for (int unsigned i = 0; i < n; i++) begin
      rnd_wait(3.0);
      set_sel(~sel_i);
      wait_ns(SETTLE);
      rnd_wait(6.0);
    end
  endtask

  task automatic t_switch_toggle(input int unsigned n);
    // sel_i changed again before the switch completes (0.1 .. 2(SYNC_STAGES + 2) periods).
    logic [31:0] r;
    for (int unsigned i = 0; i < n; i++) begin
      rnd(r);
      for (int unsigned j = 0; j <= r % 3; j++) begin
        set_sel(~sel_i);
        rnd_wait(2.0 * (SYNC_STAGES + 2));
      end
      wait_ns(SETTLE);
      rnd_wait(4.0);
    end
  endtask

  task automatic t_reset_states;
    logic [31:0] r;
    for (int unsigned i = 0; i < 12; i++) begin
      rnd(r);
      // settled on sel_i = i % 2, or mid-switch
      set_sel(i[0]);
      if (r[0]) wait_ns(SETTLE);
      else rnd_wait(2.0 * (SYNC_STAGES + 1));
      case (i % 3)
        0: begin set_rst_both(1'b0); wait_ns(SETTLE); rnd_wait(4.0); set_rst_both(1'b1); end
        1: begin set_rst0(1'b0); wait_ns(SETTLE); rnd_wait(4.0); set_rst0(1'b1); end
        default: begin set_rst1(1'b0); wait_ns(SETTLE); rnd_wait(4.0); set_rst1(1'b1); end
      endcase
      wait_ns(SETTLE);
    end
  endtask

  task automatic t_test_mode;
    // test_mode_i is a static select: changed with the checks paused.
    check_en = 1'b0;
    rnd_wait(2.0);
    test_mode_i = 1'b1;
    t_settle    = $realtime;
    wait_ns(2.0 * TMAX + 2.0 * TT);
    check_en = 1'b1;
    for (int unsigned i = 0; i < 6; i++) begin   // the selection moves underneath
      rnd_wait(8.0);
      sel_i = ~sel_i;
    end
    wait_ns(SETTLE);
    check_en = 1'b0;
    test_mode_i = 1'b0;
    t_settle    = $realtime;
    wait_ns(2.0 * TMAX + 2.0 * TT);
    check_en = 1'b1;
    wait_ns(SETTLE);
  endtask

  task automatic t_random(input int unsigned n);
    logic [31:0] r;
    for (int unsigned i = 0; i < n; i++) begin
      rnd(r);
      set_sel(~sel_i);
      if (r[1:0] == 2'd0) wait_ns(SETTLE);
      rnd_wait(r[2] ? 2.0 * (SYNC_STAGES + 2) : 12.0);
    end
    wait_ns(SETTLE);
  endtask

  // ---------------------------------------------------------------------------
  // Main
  // ---------------------------------------------------------------------------
  initial begin : p_main
    // Both resets from time 0: clk_o settles on RST_SEL's clock (X until the handshake has
    // run, so the checks start one switch time after the clocks).
    wait_ns(40.0);
    t_settle = $realtime;
    wait_ns(SETTLE);
    check_en = 1'b1;
    rnd_wait(10.0);
    set_rst_both(1'b1);
    wait_ns(SETTLE);
    t_switch_long(20);
    t_switch_toggle(30);
    t_reset_states();
    t_test_mode();
    t_random(150);
    check_en = 1'b0;
    errors = errors + ck_errors;
    if (switches < 20) begin
      errors = errors + 1;
      $display("ERROR %0t: only %0d source changes of clk_o", $time, switches);
    end
    if (errors == 0 && settled_pulses > 500)
      $display("PASS tb_claude_clk_mux2: SYNC_STAGES = %0d, RST_SEL = %0d, T0 %0d ps, %s%0d%s",
               SYNC_STAGES, RST_SEL, T0_PS, "T1 ", T1_PS,
               $sformatf(" ps (+-%0d), %0d pulses, %0d settled, %0d source changes", JIT_PS,
                         checks, settled_pulses, switches));
    else
      $display("FAIL tb_claude_clk_mux2: SYNC_STAGES = %0d, RST_SEL = %0d, %0d error(s), %s",
               SYNC_STAGES, RST_SEL, errors,
               $sformatf("%0d pulses, %0d settled, %0d source changes", checks,
                         settled_pulses, switches));
    $finish;
  end

endmodule : tb_claude_clk_mux2
