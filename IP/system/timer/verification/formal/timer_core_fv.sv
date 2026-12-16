// timer_core_fv.sv - formal checker for timer_core (timer_<proto>, SV and VHDL).
// Spec: IP/system/timer/doc/spec.md (counter, prescaler, modes, timing),
// .agents/IP_SPEC_sideband.md (debug freeze, soft reset, idle_o),
// .agents/IP_SPEC_event.md (evt_underflow_o: one-cycle registered pulse, EVT_EN gate).
//
// Ports only (every port an input): bound into timer_core (SV module or VHDL entity) by the
// VC Formal flow (vcf/timer_block_binds.svh) and instantiated in the SymbiYosys flat
// wrappers that formal_timer.py writes. Immediate assertions in clocked blocks (Yosys has no
// concurrent SVA); earlier values are kept in registers (p_* = last cycle, pp_* = two cycles
// back), valid once enough cycles have passed since reset (hist_q). No assumptions: in the
// bound design the inputs come from timer_regfile, whose outputs timer_regfile_fv checks.
//
//   a_soft_rst        the cycle after soft_rst: counter stopped and 0, no pulse pending
//   a_active_off      the cycle after ctrl_en = 0: hw_active = 0
//   a_count_frozen    ctrl_en = 0 (no soft reset): COUNT holds
//   a_load_on_enable  the cycle after an enable edge: COUNT = LOAD (0 counts as 1), running
//   a_count_step      running, no restart: COUNT holds or decrements by 1
//   a_restart         RESTART while running: COUNT reloads, keeps running
//   a_freeze_hold / a_freeze_no_ev
//                     debug freeze: COUNT and ACTIVE hold (no enable edge / restart / soft
//                     reset), no underflow
//   a_repeat_reload / a_oneshot_stop
//                     at an underflow: repeat reloads and runs on, one-shot stops
//   a_ev_pulse / a_evt_pulse / a_evt_def
//                     ev_underflow and evt_underflow_o are one-cycle pulses;
//                     evt_underflow_o = ev_underflow & EVT_EN of the underflow cycle
//   a_idle_test / a_idle_active / a_idle_bus / a_idle_stable
//                     idle_o: 0 the cycle after test mode, only while stopped, only after
//                     four cycles without a bus access, and while it is 1 with no access the
//                     counter does not change and no pulse occurs

module timer_core_fv #(
  parameter int unsigned DATA_W = 32
) (
  input  logic              clk,
  input  logic              rst_n,
  input  logic              ctrl_en,
  input  logic              ctrl_mode,
  input  logic [7:0]        ctrl_prescale,
  input  logic              ctrl_restart,
  input  logic [DATA_W-1:0] load_val,
  input  logic              freeze,
  input  logic              soft_rst,
  input  logic              evt_en,
  input  logic              bus_act,
  input  logic [DATA_W-1:0] hw_count_val,
  input  logic              hw_active,
  input  logic              ev_underflow,
  input  logic              evt_underflow_o,
  input  logic              idle_o,
  input  logic              test_mode_i
);

  // ---------------------------------------------------------------------------------------
  // Check enable and history depth (cycles since reset, saturating at 4)
  // ---------------------------------------------------------------------------------------
  logic       seen_q;
  logic [2:0] hist_q;
  always @(posedge clk) begin
    if (!rst_n) seen_q <= 1'b1;
    if (!rst_n)              hist_q <= 3'd0;
    else if (hist_q != 3'd4) hist_q <= hist_q + 3'd1;
  end
  wire chk = rst_n && (seen_q === 1'b1);
  wire h1  = chk && (hist_q >= 3'd1);   // p_*  valid
  wire h2  = chk && (hist_q >= 3'd2);   // pp_* valid
  wire h4  = chk && (hist_q >= 3'd4);   // four cycles of bus history

  wire [DATA_W-1:0] safe_load = (load_val == '0) ? DATA_W'(1) : load_val;

  // ---------------------------------------------------------------------------------------
  // Earlier values
  // ---------------------------------------------------------------------------------------
  logic              p_en, pp_en, p_mode, p_restart, p_soft, pp_soft, p_freeze, p_evt_en;
  logic              p_test, p_active, p_ev, p_evt, p_idle;
  logic [3:0]        p_bus;            // p_bus[k] = bus_act k + 1 cycles back
  logic [DATA_W-1:0] p_count, p_safe_load;

  always @(posedge clk) begin
    p_en        <= ctrl_en;
    pp_en       <= p_en;
    p_mode      <= ctrl_mode;
    p_restart   <= ctrl_restart;
    p_soft      <= soft_rst;
    pp_soft     <= p_soft;
    p_freeze    <= freeze;
    p_evt_en    <= evt_en;
    p_test      <= test_mode_i;
    p_active    <= hw_active;
    p_ev        <= ev_underflow;
    p_evt       <= evt_underflow_o;
    p_idle      <= idle_o;
    p_bus       <= {p_bus[2:0], bus_act};
    p_count     <= hw_count_val;
    p_safe_load <= safe_load;
  end

  // Enable edge as the core saw it last cycle (a soft reset clears its edge detector)
  wire p_en_edge = p_en && !pp_en && !p_soft;

  // ---------------------------------------------------------------------------------------
  // Assertions
  // ---------------------------------------------------------------------------------------
  always @(posedge clk) begin
    if (h1) begin
      if (p_soft) begin
        a_soft_rst : assert (!hw_active && (hw_count_val == '0) && !ev_underflow &&
                             !evt_underflow_o);
      end
      if (!p_en) begin
        a_active_off : assert (!hw_active);
      end
      if (!p_en && !p_soft) begin
        a_count_frozen : assert (hw_count_val == p_count);
      end
      if (p_en && p_restart && p_active && !p_soft) begin
        a_restart : assert ((hw_count_val == p_safe_load) && hw_active);
      end
      if (p_freeze) begin
        a_freeze_no_ev : assert (!ev_underflow);
      end
      if (ev_underflow && !p_mode) begin
        a_repeat_reload : assert (hw_active && (hw_count_val == p_safe_load));
      end
      if (ev_underflow && p_mode && !p_restart) begin
        a_oneshot_stop : assert (!hw_active);
      end
      if (p_ev) begin
        a_ev_pulse : assert (!ev_underflow);
      end
      if (p_evt) begin
        a_evt_pulse : assert (!evt_underflow_o);
      end
      a_evt_def : assert (evt_underflow_o == (ev_underflow && p_evt_en));
      if (p_test) begin
        a_idle_test : assert (!idle_o);
      end
      if (idle_o) begin
        a_idle_active : assert (!hw_active);
      end
      if (p_idle && !p_bus[0] && !p_soft && !p_restart) begin
        a_idle_stable : assert ((hw_count_val == p_count) && (hw_active == p_active) &&
                                !ev_underflow && !evt_underflow_o);
      end
    end
    if (h2) begin
      if (p_en_edge) begin
        a_load_on_enable : assert ((hw_count_val == p_safe_load) && hw_active);
      end
      if (p_en && pp_en && !p_restart && !p_soft && p_active && (p_count != '0)) begin
        a_count_step : assert ((hw_count_val == p_count) ||
                               (hw_count_val == p_count - DATA_W'(1)));
      end
      if (p_freeze && p_en && !p_en_edge && !p_restart && !p_soft && !pp_soft) begin
        a_freeze_hold : assert ((hw_count_val == p_count) && (hw_active == p_active));
      end
    end
    if (h4 && idle_o) begin
      a_idle_bus : assert (p_bus == 4'b0000);
    end
  end

  // ---------------------------------------------------------------------------------------
  // Covers
  // ---------------------------------------------------------------------------------------
  always @(posedge clk) begin
    if (h1) begin
      c_underflow_repeat : cover (ev_underflow && !p_mode);
      c_oneshot_done     : cover (p_active && !hw_active && ctrl_en);
      c_evt              : cover (evt_underflow_o);
      c_evt_masked       : cover (ev_underflow && !evt_underflow_o);
      c_restart          : cover (ctrl_restart && hw_active);
      c_freeze_hold      : cover (freeze && hw_active && ctrl_en);
      c_soft_rst_active  : cover (soft_rst && hw_active);
      c_idle             : cover (idle_o);
      c_idle_exit        : cover (p_idle && !idle_o);
      c_prescaled_step   : cover ((ctrl_prescale != 8'h00) && hw_active && p_active &&
                                  (hw_count_val != p_count));
    end
  end

endmodule : timer_core_fv
