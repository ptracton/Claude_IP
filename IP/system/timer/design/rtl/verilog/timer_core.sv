// timer_core.sv — Timer IP core logic.
//
// 32-bit down-counter with 8-bit pre-scaler, repeat / one-shot modes, RESTART
// force-reload, LOAD=0 minimum-count protection, the underflow interrupt cause and
// event, debug freeze, soft reset and idle_o (.agents/IP_SPEC_sideband.md,
// IP_SPEC_event.md; side-band retrofit 2026-12-16).
//
// This module is bus-protocol-agnostic: register-file outputs come in as inputs and
// hardware-update signals go out as outputs.
//
// Behaviour:
//   - Prescaler: reloads from CTRL.PRESCALE while EN = 0, on RESTART and while the
//     counter is stopped (one-shot finished); otherwise counts down and gives one tick
//     per PRESCALE + 1 cycles.
//   - Counter: loads LOAD (min 1) when EN rises; RESTART reloads it while running; on
//     a tick it counts down; at 0 it underflows: reload (repeat) or stop (one-shot).
//   - ev_underflow: registered one-cycle pulse per underflow (interrupt cause 0).
//   - evt_underflow_o: the same pulse gated by EVT_EN[0] (event, IP_SPEC_event.md).
//   - freeze (dbg_freeze_i & STD_CTRL.DBG_FREEZE_EN): prescaler and counter hold, so no
//     tick, underflow, interrupt or event; EN, RESTART and LOAD writes still act. On
//     release counting resumes from the held values.
//   - soft_rst: the core state (prescaler, counter, running flag, EN edge detector,
//     pulses) goes to its reset values; with EN still 1 the counter then reloads.
//   - idle_o (registered): 1 after 4 consecutive cycles with no bus access, counter
//     stopped, no EN edge pending, prescaler at its reload value and no pulse in
//     flight, so nothing in the IP changes while it is 1 (the interrupt has settled);
//     0 in test mode.
//
// Parameters: DATA_W — counter / load width (32; checked in the tops).

module timer_core #(
  parameter int unsigned DATA_W = 32  // counter / load value width
) (
  // Clock and synchronous active-low reset
  input  logic                  clk,             // system clock
  input  logic                  rst_n,           // synchronous active-low reset

  // From the register file
  input  logic                  ctrl_en,         // CTRL.EN
  input  logic                  ctrl_mode,       // CTRL.MODE (0=repeat, 1=one-shot)
  input  logic [7:0]            ctrl_prescale,   // CTRL.PRESCALE (divide = PRESCALE+1)
  input  logic                  ctrl_restart,    // CTRL.RESTART pulse
  input  logic [DATA_W-1:0]     load_val,        // LOAD
  input  logic                  freeze,          // debug freeze (with DBG_FREEZE_EN)
  input  logic                  soft_rst,        // soft reset pulse
  input  logic                  evt_en,          // EVT_EN[0]
  input  logic                  bus_act,         // register access this cycle

  // To the register file
  output logic [DATA_W-1:0]     hw_count_val,    // current count value
  output logic                  hw_active,       // counter running
  output logic                  ev_underflow,    // underflow (registered pulse)

  // Side-band outputs
  output logic                  evt_underflow_o, // event: one-cycle pulse per underflow
  output logic                  idle_o,          // no clock edges needed (registered)
  input  logic                  test_mode_i      // DFT: forces idle_o to 0
);

  // -------------------------------------------------------------------------
  // Internal signals
  // -------------------------------------------------------------------------
  logic [7:0]        prescale_cnt_q; // prescaler down-counter
  logic [DATA_W-1:0] count_q;        // main down-counter
  logic              active_q;       // counter running flag
  logic              tick;           // one-cycle pulse from prescaler
  logic              en_prev_q;      // previous-cycle ctrl_en for edge detect
  logic              load_pulse;     // asserted one cycle when EN asserts
  logic              core_rst;       // reset or soft reset
  logic              underflow;      // counter underflows this cycle
  logic              evt_q;          // evt_underflow_o
  logic              ev_q;           // ev_underflow

  // LOAD=0 protection: minimum reload value is 1 to prevent infinite underflow
  // in repeat mode.  One-shot mode already halts after one underflow.
  logic [DATA_W-1:0] safe_load_val;

  assign core_rst = !rst_n || soft_rst;

  // -------------------------------------------------------------------------
  // EN rising-edge detection: reload counter when EN transitions 0->1
  // -------------------------------------------------------------------------
  always_ff @(posedge clk) begin : p_en_edge
    if (core_rst) begin
      en_prev_q <= 1'b0;
    end else begin
      en_prev_q <= ctrl_en;
    end
  end

  assign load_pulse    = ctrl_en & ~en_prev_q;
  assign safe_load_val = (load_val == {DATA_W{1'b0}}) ?
                         {{(DATA_W-1){1'b0}}, 1'b1} : load_val;

  // -------------------------------------------------------------------------
  // Pre-scaler: counts from ctrl_prescale down to 0, then wraps and asserts
  // tick for one cycle.  When ctrl_prescale == 0 tick fires every cycle.
  // Holds while frozen.
  // -------------------------------------------------------------------------
  // SpyGlass STARC05-2.11.3.1: next-value logic inline in the always_ff (plain
  // synchronous counter, accepted style deviation).
  //spyglass disable_block STARC05-2.11.3.1
  always_ff @(posedge clk) begin : p_prescaler
    if (core_rst) begin
      prescale_cnt_q <= 8'h00;
    end else if (!ctrl_en || ctrl_restart || (!active_q && !load_pulse)) begin
      // Disabled, force-reload, or counter stopped: hold at the reload value.
      prescale_cnt_q <= ctrl_prescale;
    end else if (!freeze) begin
      if (prescale_cnt_q == 8'h00) begin
        prescale_cnt_q <= ctrl_prescale; // reload prescaler
      end else begin
        prescale_cnt_q <= prescale_cnt_q - 8'h01;
      end
    end
  end
  //spyglass enable_block STARC05-2.11.3.1

  // tick fires when the prescaler wraps to zero (output phase)
  assign tick = ctrl_en & ~freeze & (prescale_cnt_q == 8'h00);

  // -------------------------------------------------------------------------
  // Main down-counter and active flag
  // Uses safe_load_val (min 1) to prevent infinite zero-period loops.
  // RESTART force-reloads the counter without toggling EN.
  // -------------------------------------------------------------------------
  always_ff @(posedge clk) begin : p_counter
    if (core_rst) begin
      count_q  <= {DATA_W{1'b0}};
      active_q <= 1'b0;
    end else begin
      if (load_pulse) begin
        // EN just asserted: load counter and mark as active.
        count_q  <= safe_load_val;
        active_q <= 1'b1;
      end else if (ctrl_en && ctrl_restart && active_q) begin
        // Force-reload while running; a no-op when disabled.
        count_q <= safe_load_val;
      end else if (active_q && tick) begin
        if (count_q == {DATA_W{1'b0}}) begin
          // Underflow event
          if (ctrl_mode == 1'b0) begin
            // Repeat mode: reload with LOAD=0 protection and continue.
            count_q  <= safe_load_val;
            active_q <= 1'b1;
          end else begin
            // One-shot mode: stop after underflow.
            count_q  <= {DATA_W{1'b0}};
            active_q <= 1'b0;
          end
        end else begin
          count_q <= count_q - {{(DATA_W-1){1'b0}}, 1'b1};
        end
      end else if (!ctrl_en) begin
        // EN deasserted: stop counter.
        active_q <= 1'b0;
      end
    end
  end

  // Underflow: count_q == 0 when a tick fires while running (tick is 0 when frozen)
  assign underflow = active_q & tick & (count_q == {DATA_W{1'b0}});

  // -------------------------------------------------------------------------
  // Underflow pulses: interrupt cause and event (registered)
  // -------------------------------------------------------------------------
  always_ff @(posedge clk) begin : p_pulses
    if (core_rst) begin
      ev_q  <= 1'b0;
      evt_q <= 1'b0;
    end else begin
      ev_q  <= underflow;
      evt_q <= underflow & evt_en;
    end
  end

  assign ev_underflow    = ev_q;
  assign evt_underflow_o = evt_q;
  assign hw_count_val    = count_q;
  assign hw_active       = active_q;

  // -------------------------------------------------------------------------
  // idle_o: nothing in the IP will change without an input
  // -------------------------------------------------------------------------
  logic       quiet;      // no state change pending this cycle
  logic [1:0] quiet_cnt;  // consecutive quiet cycles (saturates at 3)
  logic       idle_q;     // idle_o

  assign quiet = ~bus_act & ~active_q & (ctrl_en == en_prev_q) &
                 (prescale_cnt_q == ctrl_prescale) & ~ev_q & ~evt_q;

  // Quiet-cycle counter and registered idle_o (rst_n only: soft reset is a bus access)
  always_ff @(posedge clk) begin : p_idle
    if (!rst_n) begin
      quiet_cnt <= 2'd0;
      idle_q    <= 1'b0;
    end else begin
      if (!quiet) begin
        quiet_cnt <= 2'd0;
      end else if (quiet_cnt != 2'd3) begin
        quiet_cnt <= quiet_cnt + 2'd1;
      end
      idle_q <= quiet & (quiet_cnt == 2'd3) & ~test_mode_i;
    end
  end

  assign idle_o = idle_q;

endmodule : timer_core
