// claude_clk_pll_generic.sv - generic leaf of claude_clk_pll: behavioral PLL model.
//
// SIMULATION ONLY (delays, real time): not synthesizable, not for formal. Selected by
// claude_clk_pll (TECH_GENERIC); not for direct use. Spec: .agents/IP_SPEC_clk.md
// ("claude_clk_pll", generic leaf; user decision 2026-12-22: the model measures clk_i).
//
// Reference monitor: each rising edge of clk_i is timed against the previous one; a period
// within 1 % of CLKIN_PERIOD_PS is good. locked_o rises at the rising edge that completes
// SIM_LOCK_CYCLES good periods in a row with rst_i and pwrdn_i low. It falls at once when
// rst_i or pwrdn_i rises, at a rising edge that ends a bad period, or when clk_i has had no
// rising edge for 2 nominal periods (a watchdog that wakes only at "last edge + 2 periods"
// while clk_i runs: no free-running timer, so a simulation still ends when its clocks stop).
// Outputs: low while unlocked. From the locking edge t0 on, clk_o[k] has its edge n at
// t0 + n * Hk (Hk = CLKIN_PERIOD_PS * DIVIN * DIVOUT<k> / (2 * MULT) ps, rising for even
// n): 50 % duty, phase-aligned to clk_i at t0, each edge placed from t0 (no accumulated
// rounding). After locked_o falls an output ends its current phase and then stays low.

module claude_clk_pll_generic #(
  parameter int unsigned NOUT            = 1,      // output clocks, 1..4
  parameter int unsigned CLKIN_PERIOD_PS = 10000,  // nominal reference period (ps)
  parameter int unsigned MULT            = 8,      // feedback multiplier
  parameter int unsigned DIVIN           = 1,      // reference divider
  parameter int unsigned DIVOUT0         = 8,      // clk_o[0] divider
  parameter int unsigned DIVOUT1         = 8,      // clk_o[1] divider
  parameter int unsigned DIVOUT2         = 8,      // clk_o[2] divider
  parameter int unsigned DIVOUT3         = 8,      // clk_o[3] divider
  parameter int unsigned SIM_LOCK_CYCLES = 64      // good periods to lock
) (
  input  logic            clk_i,     // reference clock
  input  logic            rst_i,     // active-high reset (asynchronous)
  input  logic            pwrdn_i,   // power down (active high)
  output logic [NOUT-1:0] clk_o,     // output clocks
  output logic            locked_o   // lock indicator
);

  timeunit 1ns;
  timeprecision 1ps;

  localparam realtime TIN = real'(CLKIN_PERIOD_PS) / 1000.0;  // nominal period (ns)
  localparam realtime TOL = TIN / 100.0;                      // good-period tolerance

  // -------------------------------------------------------------------------
  // Reference monitor
  // -------------------------------------------------------------------------
  logic        lock_q   = 1'b0;   // locked by the monitor
  bit          have_last = 1'b0;  // t_last holds a rising edge since the last reset
  realtime     t_last   = 0.0;    // last rising edge of clk_i
  realtime     t_lock   = 0.0;    // the locking edge (t0 of the outputs)
  int unsigned good     = 0;      // good periods in a row (saturates)
  int unsigned lock_gen = 0;      // locks so far (an output restarts on a new one)
  realtime     t_clk    = 0.0;    // last rising edge of clk_i, reset or not (watchdog)
  logic        stall_q  = 1'b0;   // no rising edge of clk_i for 2 nominal periods
  logic        lk;                // locked_o

  always @(posedge clk_i or posedge rst_i or posedge pwrdn_i) begin : p_ref
    if (rst_i === 1'b1 || pwrdn_i === 1'b1) begin
      lock_q    = 1'b0;
      have_last = 1'b0;
      good      = 0;
    end else begin
      if (have_last) begin
        if (($realtime - t_last) >= (TIN - TOL) && ($realtime - t_last) <= (TIN + TOL)) begin
          if (good < SIM_LOCK_CYCLES) good = good + 1;
        end else begin
          good   = 0;
          lock_q = 1'b0;
        end
      end
      have_last = 1'b1;
      t_last    = $realtime;
      if (!lock_q && good >= SIM_LOCK_CYCLES) begin
        lock_q   = 1'b1;
        t_lock   = $realtime;
        lock_gen = lock_gen + 1;
      end
    end
  end

  // Stopped-clock watchdog. #0: the edge's own processes (t_clk, p_ref) act first.
  always @(posedge clk_i) t_clk = $realtime;

  initial begin : p_wd
    forever begin
      @(posedge clk_i);
      #0;
      stall_q = 1'b0;
      while (($realtime - t_clk) < 2.0 * TIN) #(t_clk + 2.0 * TIN - $realtime);
      stall_q = 1'b1;
    end
  end

  assign lk       = lock_q && !stall_q;
  assign locked_o = lk;

  // -------------------------------------------------------------------------
  // Output clocks
  // -------------------------------------------------------------------------
  function automatic int unsigned divout(input int unsigned k);
    case (k)
      0:       return DIVOUT0;
      1:       return DIVOUT1;
      2:       return DIVOUT2;
      default: return DIVOUT3;
    endcase
  endfunction

  for (genvar k = 0; k < NOUT; k++) begin : g_out
    // Half period, as a numerator over 2 * MULT ps: edge m at t0 + m * HNUM / HDEN ns.
    localparam real HNUM = real'(CLKIN_PERIOD_PS) * real'(DIVIN) * real'(divout(k));
    localparam real HDEN = 2.0 * real'(MULT) * 1000.0;
    logic ck = 1'b0;   // this output

    initial begin : p_out
      realtime     t0;
      int unsigned gen;
      longint      m;
      forever begin
        ck = 1'b0;
        wait (lk === 1'b1);
        t0  = t_lock;
        gen = lock_gen;
        // Edge interval now running (0 at the locking edge; later if this output starts
        // after a lock that it saw late).
        m = longint'($floor(($realtime - t0) * HDEN / HNUM));
        forever begin
          // #0: a reset or a clk_i edge at this instant acts first. The stopped-clock test
          // is on the edge time here, not on stall_q (the watchdog may wake later in this
          // time step): no new phase starts at the instant locked_o falls.
          #0;
          if (lock_q !== 1'b1 || lock_gen != gen || ($realtime - t_clk) >= 2.0 * TIN) break;
          ck = (m % 2 == 0);
          m  = m + 1;
          #(t0 + real'(m) * HNUM / HDEN - $realtime);
        end
        ck = 1'b0;
        wait (lk !== 1'b1 || lock_gen != gen);   // this lock is over
      end
    end

    assign clk_o[k] = ck;
  end

endmodule : claude_clk_pll_generic
