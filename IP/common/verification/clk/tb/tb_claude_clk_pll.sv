// tb_claude_clk_pll.sv - self-checking bench of claude_clk_pll, generic model
// (.agents/IP_SPEC_clk.md "claude_clk_pll"; verify_clk.py, component clk_pll).
//
// The bench drives clk_i itself (nominal period, stopped, 2 % off, jittered) and checks:
//   - lock: locked_o rises at a rising edge of clk_i, the (SIM_LOCK_CYCLES + 1)-th since the
//     reference became good (reset released, or clk_i restarted: the first edge only starts
//     the measurement); every output rises at that same instant (phase-aligned);
//   - outputs: every period CLKIN_PERIOD_PS * DIVIN * DIVOUT<k> / MULT and every high phase
//     half of it (+-2 ps: one rounding per edge); no rising edge while locked_o = 0; an
//     output low half a period after locked_o falls; the shared clock checker (no runt
//     phase, no X / Z);
//   - loss of lock: at the instant rst_i or pwrdn_i rises; 2 nominal periods after the last
//     rising edge of a stopped clk_i; at a rising edge within 3 periods of a 2 % frequency
//     step (and no lock while it lasts); never under 0.4 % per-edge jitter.
// Prints "PASS tb_claude_clk_pll: ..." or "FAIL ...".

`timescale 1ns/1ps

module tb_claude_clk_pll #(
  parameter int unsigned NOUT            = 1,      // output clocks, 1..4
  parameter int unsigned CLKIN_PERIOD_PS = 10000,  // nominal reference period (ps)
  parameter int unsigned MULT            = 8,      // feedback multiplier
  parameter int unsigned DIVIN           = 1,      // reference divider
  parameter int unsigned DIVOUT0         = 8,      // clk_o[0] divider
  parameter int unsigned DIVOUT1         = 8,      // clk_o[1] divider
  parameter int unsigned DIVOUT2         = 8,      // clk_o[2] divider
  parameter int unsigned DIVOUT3         = 8,      // clk_o[3] divider
  parameter int unsigned SIM_LOCK_CYCLES = 64      // good periods to lock
);

  localparam realtime TIN = real'(CLKIN_PERIOD_PS) / 1000.0;  // nominal period (ns)
  localparam realtime TOL = 0.002;                            // edge tolerance (ns)

  function automatic realtime per_of(input int unsigned k);
    int unsigned d;
    case (k)
      0:       d = DIVOUT0;
      1:       d = DIVOUT1;
      2:       d = DIVOUT2;
      default: d = DIVOUT3;
    endcase
    return real'(CLKIN_PERIOD_PS) * real'(DIVIN) * real'(d) / real'(MULT) / 1000.0;
  endfunction

  function automatic realtime pmax();
    realtime p = 0.0;
    for (int unsigned k = 0; k < NOUT; k++) if (per_of(k) > p) p = per_of(k);
    return p;
  endfunction

  localparam realtime TRUN = (40.0 * pmax() > 50.0 * TIN) ? 40.0 * pmax() : 50.0 * TIN;

  // -------------------------------------------------------------------------
  // DUT
  // -------------------------------------------------------------------------
  logic            clk_i   = 1'b0;
  logic            rst_i   = 1'b1;
  logic            pwrdn_i = 1'b0;
  logic [NOUT-1:0] clk_o;
  logic            locked_o;

  claude_clk_pll #(
    .NOUT            (NOUT),
    .CLKIN_PERIOD_PS (CLKIN_PERIOD_PS),
    .MULT            (MULT),
    .DIVIN           (DIVIN),
    .DIVOUT0         (DIVOUT0),
    .DIVOUT1         (DIVOUT1),
    .DIVOUT2         (DIVOUT2),
    .DIVOUT3         (DIVOUT3),
    .SIM_LOCK_CYCLES (SIM_LOCK_CYCLES)
  ) u_dut (
    .clk_i    (clk_i),
    .rst_i    (rst_i),
    .pwrdn_i  (pwrdn_i),
    .clk_o    (clk_o),
    .locked_o (locked_o)
  );

  // -------------------------------------------------------------------------
  // Reference clock: per (period), jit (per-edge jitter amplitude), run
  // -------------------------------------------------------------------------
  realtime per = TIN;
  realtime jit = 0.0;
  bit      run = 1'b1;

  function automatic realtime rnd_jit();
    return jit * (real'($urandom_range(0, 2000)) / 1000.0 - 1.0);
  endfunction

  initial begin : p_clk
    forever begin
      if (!run) begin
        clk_i = 1'b0;
        wait (run);
      end
      #(per / 2.0 + rnd_jit());
      if (run) clk_i = ~clk_i;
    end
  end

  // -------------------------------------------------------------------------
  // Checks
  // -------------------------------------------------------------------------
  int unsigned errors  = 0;
  int unsigned n_edges = 0;     // rising edges of clk_i since the reference became good
  int unsigned exp_lock = 0;    // locked_o must rise at this edge (0: not checked)
  realtime     t_clk   = 0.0;   // last rising edge of clk_i
  realtime     t_lock  = 0.0;   // last rise of locked_o
  realtime     t_unl   = 0.0;   // last fall of locked_o
  realtime     exp_unl = -1.0;  // locked_o must fall at this time (< 0: not checked)
  int unsigned locks   = 0;     // rises of locked_o (the epoch of the outputs)
  int unsigned unlocks = 0;     // falls of locked_o
  bit          unl_edge = 1'b0; // the last fall of locked_o was at a rising edge of clk_i

  task automatic err(input string msg);
    errors = errors + 1;
    if (errors <= 20) $display("ERROR %0t: %s", $time, msg);
  endtask

  always @(posedge clk_i) begin : p_edges
    t_clk = $realtime;
    if (rst_i === 1'b0 && pwrdn_i === 1'b0) n_edges = n_edges + 1;
  end

  always @(posedge locked_o) begin : p_lock
    locks  = locks + 1;
    t_lock = $realtime;
    if ($realtime != t_clk)
      err($sformatf("locked_o rose %0.3f ns after the last rising edge of clk_i",
                    $realtime - t_clk));
    if (exp_lock != 0 && n_edges != exp_lock)
      err($sformatf("locked_o rose at reference edge %0d (expected %0d)", n_edges, exp_lock));
    exp_lock = 0;
  end

  always @(negedge locked_o) begin : p_unlock
    unlocks  = unlocks + 1;
    t_unl    = $realtime;
    unl_edge = ($realtime == t_clk);
    if (exp_unl >= 0.0 && ($realtime - exp_unl > TOL || exp_unl - $realtime > TOL))
      err($sformatf("locked_o fell %0.3f ns after the expected time", $realtime - exp_unl));
    exp_unl = -1.0;
  end

  always @(locked_o) begin : p_lock_x
    if (locked_o !== 1'b0 && locked_o !== 1'b1) err("locked_o is X / Z");
  end

  int unsigned rises [NOUT];   // output rising edges

  for (genvar k = 0; k < NOUT; k++) begin : g_chk
    localparam realtime PK = per_of(k);
    realtime     t_r   = 0.0;
    int unsigned ep_r  = 0;     // epoch of the last rising edge
    bit          have_r = 1'b0;
    int unsigned ck_rises;
    int unsigned ck_errors;

    claude_clk_checker #(
      .MIN_HIGH (PK / 2.0 - TOL),
      .MIN_LOW  (PK / 2.0 - TOL),
      .NAME     ("clk_o")
    ) u_chk (
      .clk    (clk_o[k]),
      .en     (1'b1),
      .rises  (ck_rises),
      .errors (ck_errors)
    );

    int unsigned ck_prev = 0;   // clock-checker errors already counted

    initial rises[k] = 0;

    always @(ck_errors) begin : p_ck
      errors  = errors + (ck_errors - ck_prev);
      ck_prev = ck_errors;
    end

    always @(posedge clk_o[k]) begin : p_rise
      rises[k] = rises[k] + 1;
      if (locked_o !== 1'b1) err($sformatf("clk_o[%0d] rose while locked_o = 0", k));
      if (have_r && ep_r == locks) begin
        if ($realtime - t_r - PK > TOL || PK - ($realtime - t_r) > TOL)
          err($sformatf("clk_o[%0d] period %0.3f ns (expected %0.3f)", k, $realtime - t_r, PK));
      end else if ($realtime != t_lock) begin
        err($sformatf("clk_o[%0d] first rise %0.3f ns after locked_o", k, $realtime - t_lock));
      end
      t_r    = $realtime;
      ep_r   = locks;
      have_r = 1'b1;
    end

    always @(negedge clk_o[k]) begin : p_fall
      if (have_r && ($realtime - t_r - PK / 2.0 > TOL || PK / 2.0 - ($realtime - t_r) > TOL))
        err($sformatf("clk_o[%0d] high %0.3f ns (expected %0.3f)", k, $realtime - t_r,
                      PK / 2.0));
    end

    always @(negedge locked_o) begin : p_stop
      #(PK / 2.0 + TOL);
      if (locked_o === 1'b0 && clk_o[k] !== 1'b0)
        err($sformatf("clk_o[%0d] still high half a period after locked_o fell", k));
    end
  end

  // -------------------------------------------------------------------------
  // Tests
  // -------------------------------------------------------------------------
  // Wait for locked_o with a time-out of n reference periods.
  task automatic wait_lock(input int unsigned n);
    for (int unsigned i = 0; i < 4 * n + 8 && locked_o !== 1'b1; i++) #(TIN / 4.0);
    if (locked_o !== 1'b1) err("no lock");
  endtask

  task automatic t_lock_from_reset();
    rst_i = 1'b1;
    #(5.0 * TIN + TIN / 4.0);
    if (locked_o !== 1'b0) err("locked_o = 1 in reset");
    if (clk_o !== '0) err("clk_o running in reset");
    n_edges  = 0;
    exp_lock = SIM_LOCK_CYCLES + 1;
    rst_i    = 1'b0;
    wait_lock(SIM_LOCK_CYCLES + 2);
    #(TRUN);
  endtask

  task automatic t_reset_pin(input bit pd);
    #(TIN * real'($urandom_range(0, 999)) / 1000.0);   // any phase of clk_i
    exp_unl = $realtime;
    if (pd) pwrdn_i = 1'b1;
    else rst_i = 1'b1;
    #(3.0 * TIN + TIN / 3.0);
    if (locked_o !== 1'b0) err("locked_o = 1 in reset / power-down");
    n_edges  = 0;
    exp_lock = SIM_LOCK_CYCLES + 1;
    if (pd) pwrdn_i = 1'b0;
    else rst_i = 1'b0;
    wait_lock(SIM_LOCK_CYCLES + 2);
    #(TRUN / 4.0);
  endtask

  task automatic t_stop();
    run = 1'b0;
    #(TIN);                                        // the generator has parked clk_i low
    exp_unl = t_clk + 2.0 * TIN;
    #(3.0 * TIN);
    if (locked_o !== 1'b0) err("locked_o = 1 with clk_i stopped");
    n_edges  = 0;
    exp_lock = SIM_LOCK_CYCLES + 1;
    run      = 1'b1;
    wait_lock(SIM_LOCK_CYCLES + 2);
    #(TRUN / 4.0);
  endtask

  task automatic t_freq(input real scale);
    int unsigned u0;
    u0  = unlocks;
    per = TIN * scale;
    #(3.0 * TIN * scale + TOL);
    if (unlocks == u0) err($sformatf("still locked 3 periods after a %0.1f %% step",
                                     (scale - 1.0) * 100.0));
    else if (!unl_edge) err("locked_o fell between reference edges after a step");
    #(real'(SIM_LOCK_CYCLES + 5) * TIN);
    if (locked_o !== 1'b0) err("locked with the reference off frequency");
    per = TIN;
    wait_lock(SIM_LOCK_CYCLES + 4);
    #(TRUN / 4.0);
  endtask

  task automatic t_jitter();
    int unsigned u0;
    u0  = unlocks;
    jit = TIN * 0.004;
    #(200.0 * TIN);
    jit = 0.0;
    #(2.0 * TIN);
    if (unlocks != u0) err("lost lock under 0.4 % jitter");
  endtask

  initial begin : p_main
    t_lock_from_reset();
    t_reset_pin(1'b0);
    t_reset_pin(1'b1);
    t_stop();
    t_freq(1.02);
    t_freq(0.98);
    t_jitter();
    t_reset_pin(1'b0);
    // End: reset, then stop the reference (all activity ends).
    exp_unl = -1.0;
    rst_i   = 1'b1;
    run     = 1'b0;
    #(4.0 * TIN + pmax());

    for (int unsigned k = 0; k < NOUT; k++)
      if (rises[k] < 40) err($sformatf("clk_o[%0d]: only %0d rising edges", k, rises[k]));
    if (locks != 7) err($sformatf("%0d locks (expected 7)", locks));
    if (errors == 0) begin
      $write("PASS tb_claude_clk_pll: NOUT = %0d, CLKIN %0d ps, MULT %0d, DIVIN %0d, ", NOUT,
             CLKIN_PERIOD_PS, MULT, DIVIN);
      $display("DIVOUT %0d/%0d/%0d/%0d, lock %0d, %0d locks, %0d unlocks, clk_o[0] %0d rises",
               DIVOUT0, DIVOUT1, DIVOUT2, DIVOUT3, SIM_LOCK_CYCLES, locks, unlocks, rises[0]);
    end else
      $display("FAIL tb_claude_clk_pll: NOUT = %0d, CLKIN %0d ps, MULT %0d: %0d error(s)",
               NOUT, CLKIN_PERIOD_PS, MULT, errors);
    $finish;
  end

endmodule : tb_claude_clk_pll
