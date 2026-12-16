// timer_model.sv — Behavioral reference model for Timer IP.
//
// Non-synthesizable functional model of timer_regfile + timer_core, written from
// doc/spec.md and .agents/IP_SPEC_sideband.md (side-band retrofit 2026-12-16).
// It works on the same bus-agnostic register interface as the synthesizable
// regfile (10-bit word addresses, 4 KiB window), so any protocol BFM can drive it,
// and is cycle-accurate at that interface and at the side-band outputs:
//
//   - write takes effect at the clock edge with wr_en; read data and read error are
//     registered at rd_en and held until the next read
//   - access errors: writes outside CTRL, LOAD and the standard block, writes to
//     STD_ID / STD_VERSION / STD_PARAMS, reads outside 0x000..0x010 and the standard
//     block, and reads of IRQ_SET; reported (wr_err / rd_err) when STD_CTRL.ERR_EN = 1,
//     recorded in STD_STAT.REG_ERR (W1C); an error read returns 0
//   - CTRL.RESTART / CTRL.SNAPSHOT are pulses one cycle after the write; COUNT and
//     STATUS.ACTIVE are copies of the counter one cycle late; CAPTURE latches the
//     counter one cycle after the SNAPSHOT pulse
//   - IRQ_STATUS[0] (UNDERFLOW) sticky: set by an underflow (one cycle after it) or by
//     IRQ_SET, W1C, set wins; IRQ_OVF[0] set by an underflow while IRQ_STATUS[0] is set;
//     irq_o = registered IRQ_STATUS[0] & IRQ_ENABLE[0]
//   - evt_underflow_o: one-cycle pulse one cycle after the underflow, gated by EVT_EN[0]
//   - debug freeze (dbg_freeze_i & STD_CTRL.DBG_FREEZE_EN) holds the prescaler and counter
//   - STD_CTRL.SOFT_RST: one cycle after the write (unless test_mode_i), clears the
//     counter, IRQ_STATUS, IRQ_OVF and STD_STAT.REG_ERR; registers keep their values
//   - idle_o: high after four quiet cycles (no access, counter stopped, no pending
//     enable edge, prescaler at its reload value, no pulse); low in test mode
//
// This file uses non-synthesizable constructs and must NOT be placed in synthesis
// file lists.

`ifndef SYNTHESIS

module timer_model #(
  parameter int unsigned DATA_W = 32
) (
  input  logic              clk,            // system clock
  input  logic              rst_n,          // synchronous active-low reset

  // Register-file write channel (driven by BFM)
  input  logic              wr_en,          // write enable
  input  logic [9:0]        wr_addr,        // word address
  input  logic [31:0]       wr_data,        // write data
  input  logic [3:0]        wr_strb,        // byte enables

  // Register-file read channel (driven by BFM)
  input  logic              rd_en,          // read enable
  input  logic [9:0]        rd_addr,        // word address
  output logic [31:0]       rd_data,        // read data (registered, valid next cycle)

  // Access errors
  output logic              wr_err,         // with wr_en
  output logic              rd_err,         // with rd_data

  // Side-band
  input  logic              dbg_freeze_i,   // debug freeze request
  input  logic              test_mode_i,    // DFT
  output logic              irq_o,          // expected interrupt
  output logic              evt_underflow_o,// expected event pulse
  output logic              idle_o,         // expected idle

  // Expected core state
  output logic              hw_active,      // counter running
  output logic [DATA_W-1:0] hw_count_val    // counter value
);

  // -------------------------------------------------------------------------
  // Word addresses
  // -------------------------------------------------------------------------
  localparam logic [9:0] A_CTRL = 10'h000, A_STATUS = 10'h001, A_LOAD = 10'h002,
                         A_COUNT = 10'h003, A_CAPTURE = 10'h004;
  localparam logic [9:0] A_STD_ID = 10'h3F0, A_STD_VER = 10'h3F1, A_STD_PAR = 10'h3F2,
                         A_STD_CTRL = 10'h3F3, A_IRQ_STATUS = 10'h3F4,
                         A_IRQ_ENABLE = 10'h3F5, A_IRQ_SET = 10'h3F6, A_IRQ_OVF = 10'h3F7,
                         A_EVT_EN = 10'h3F8, A_STD_STAT = 10'h3FD;

  localparam logic [31:0] STD_ID_VAL  = 32'h0001_0000;  // type 0x0001, no options
  localparam logic [31:0] STD_VER_VAL = 32'h0000_0100;  // 0.1.0
  localparam logic [31:0] STD_PAR_VAL = 32'h0001_0100;  // 1 event output, IRQ_W 1
  localparam logic [31:0] CTRL_MASK   = 32'h0000_0FF3;  // EN, MODE, PRESCALE

  // -------------------------------------------------------------------------
  // State
  // -------------------------------------------------------------------------
  // registers
  logic [31:0]       ctrl_q, load_q, capture_q, count_cp_q;
  logic              active_cp_q, restart_q, snapshot_q;
  logic              frz_en_q, err_en_q, soft_q, reg_err_q;
  logic              ien_q, stk_q, ovf_q, evt_en_q, irq_q;
  logic              rd_err_q;
  logic [31:0]       rd_q;
  // core
  logic [7:0]        pre_q;
  logic [DATA_W-1:0] cnt_q;
  logic              act_q, en_prev_q, ev_q, evt_q;
  logic [1:0]        quiet_q;
  logic              idle_q;

  // -------------------------------------------------------------------------
  // Access map
  // -------------------------------------------------------------------------
  function automatic logic wr_bad_f(input logic [9:0] a);
    return !((a == A_CTRL) || (a == A_LOAD) || (a >= A_STD_ID)) ||
           (a == A_STD_ID) || (a == A_STD_VER) || (a == A_STD_PAR);
  endfunction

  function automatic logic rd_bad_f(input logic [9:0] a);
    return !((a <= A_CAPTURE) || (a >= A_STD_ID)) || (a == A_IRQ_SET);
  endfunction

  function automatic logic [31:0] strb_mask(input logic [3:0] s);
    return {{8{s[3]}}, {8{s[2]}}, {8{s[1]}}, {8{s[0]}}};
  endfunction

  function automatic logic [31:0] rval_f(input logic [9:0] a);
    case (a)
      A_CTRL:       return ctrl_q;
      A_STATUS:     return {30'd0, active_cp_q, 1'b0};
      A_LOAD:       return load_q;
      A_COUNT:      return count_cp_q;
      A_CAPTURE:    return capture_q;
      A_STD_ID:     return STD_ID_VAL;
      A_STD_VER:    return STD_VER_VAL;
      A_STD_PAR:    return STD_PAR_VAL;
      A_STD_CTRL:   return {28'd0, err_en_q, 2'b00, frz_en_q};
      A_IRQ_STATUS: return {31'd0, stk_q};
      A_IRQ_ENABLE: return {31'd0, ien_q};
      A_IRQ_OVF:    return {31'd0, ovf_q};
      A_EVT_EN:     return {31'd0, evt_en_q};
      A_STD_STAT:   return {28'd0, reg_err_q, 1'b0, soft_q && !test_mode_i, 1'b0};
      default:      return 32'd0;
    endcase
  endfunction

  // -------------------------------------------------------------------------
  // Combinational view of this cycle
  // -------------------------------------------------------------------------
  logic              wbad, rbad, we, soft_p, freeze, tick, uf, load_pulse, quiet;
  logic [31:0]       wm, w1;
  logic [DATA_W-1:0] safe_load;

  always_comb begin
    wbad       = wr_bad_f(wr_addr);
    rbad       = rd_bad_f(rd_addr);
    we         = wr_en && !wbad;
    wm         = strb_mask(wr_strb);
    w1         = wr_data & wm;
    soft_p     = soft_q && !test_mode_i;
    freeze     = dbg_freeze_i && frz_en_q;
    tick       = ctrl_q[0] && !freeze && (pre_q == 8'h00);
    uf         = act_q && tick && (cnt_q == '0);
    load_pulse = ctrl_q[0] && !en_prev_q;
    safe_load  = (load_q[DATA_W-1:0] == '0) ? DATA_W'(1) : load_q[DATA_W-1:0];
    quiet      = !(wr_en || rd_en) && !act_q && (ctrl_q[0] == en_prev_q) &&
                 (pre_q == ctrl_q[11:4]) && !ev_q && !evt_q;
  end

  // -------------------------------------------------------------------------
  // Clocked model
  // -------------------------------------------------------------------------
  always @(posedge clk) begin : p_model
    if (!rst_n) begin
      ctrl_q <= '0; load_q <= '0; capture_q <= '0; count_cp_q <= '0;
      active_cp_q <= 1'b0; restart_q <= 1'b0; snapshot_q <= 1'b0;
      frz_en_q <= 1'b1; err_en_q <= 1'b1; soft_q <= 1'b0; reg_err_q <= 1'b0;
      ien_q <= 1'b0; stk_q <= 1'b0; ovf_q <= 1'b0; evt_en_q <= 1'b0; irq_q <= 1'b0;
      rd_q <= '0; rd_err_q <= 1'b0;
      pre_q <= 8'h00; cnt_q <= '0; act_q <= 1'b0; en_prev_q <= 1'b0;
      ev_q <= 1'b0; evt_q <= 1'b0; quiet_q <= 2'd0; idle_q <= 1'b0;
    end else begin
      // ---- registers --------------------------------------------------------------
      if (we && wr_addr == A_CTRL) ctrl_q <= ((ctrl_q & ~wm) | w1) & CTRL_MASK;
      if (we && wr_addr == A_LOAD) load_q <= (load_q & ~wm) | w1;
      restart_q   <= we && (wr_addr == A_CTRL) && w1[12];
      snapshot_q  <= we && (wr_addr == A_CTRL) && w1[14];
      active_cp_q <= act_q;
      count_cp_q  <= 32'(cnt_q);
      if (snapshot_q) capture_q <= 32'(cnt_q);

      if (we && wr_addr == A_STD_CTRL && wr_strb[0]) begin
        frz_en_q <= wr_data[0];
        err_en_q <= wr_data[3];
      end
      soft_q <= we && (wr_addr == A_STD_CTRL) && w1[8];
      if (we && wr_addr == A_IRQ_ENABLE && wr_strb[0]) ien_q <= wr_data[0];
      if (we && wr_addr == A_EVT_EN && wr_strb[0]) evt_en_q <= wr_data[0];
      if (soft_p)                                     reg_err_q <= 1'b0;
      else if ((wr_en && wbad) || (rd_en && rbad))    reg_err_q <= 1'b1;
      else if (we && wr_addr == A_STD_STAT && w1[3])  reg_err_q <= 1'b0;

      if (soft_p) begin
        stk_q <= 1'b0;
        ovf_q <= 1'b0;
      end else begin
        stk_q <= (stk_q && !(we && wr_addr == A_IRQ_STATUS && w1[0])) || ev_q ||
                 (we && wr_addr == A_IRQ_SET && w1[0]);
        ovf_q <= (ovf_q && !(we && wr_addr == A_IRQ_OVF && w1[0])) || (ev_q && stk_q);
      end
      irq_q <= stk_q && ien_q;

      if (rd_en) begin
        rd_q     <= rbad ? 32'd0 : rval_f(rd_addr);
        rd_err_q <= rbad && err_en_q;
      end

      // ---- core -----------------------------------------------------------------
      if (soft_p) begin
        pre_q <= 8'h00; cnt_q <= '0; act_q <= 1'b0; en_prev_q <= 1'b0;
        ev_q <= 1'b0; evt_q <= 1'b0;
      end else begin
        en_prev_q <= ctrl_q[0];
        if (!ctrl_q[0] || restart_q || (!act_q && !load_pulse)) pre_q <= ctrl_q[11:4];
        else if (!freeze) pre_q <= (pre_q == 8'h00) ? ctrl_q[11:4] : pre_q - 8'h01;

        if (load_pulse) begin
          cnt_q <= safe_load; act_q <= 1'b1;
        end else if (ctrl_q[0] && restart_q && act_q) begin
          cnt_q <= safe_load;
        end else if (act_q && tick) begin
          if (cnt_q == '0) begin
            if (!ctrl_q[1]) cnt_q <= safe_load;
            else begin cnt_q <= '0; act_q <= 1'b0; end
          end else begin
            cnt_q <= cnt_q - DATA_W'(1);
          end
        end else if (!ctrl_q[0]) begin
          act_q <= 1'b0;
        end
        ev_q  <= uf;
        evt_q <= uf && evt_en_q;
      end

      // ---- idle (reset only by rst_n) ---------------------------------------------
      if (!quiet)              quiet_q <= 2'd0;
      else if (quiet_q != 2'd3) quiet_q <= quiet_q + 2'd1;
      idle_q <= quiet && (quiet_q == 2'd3) && !test_mode_i;
    end
  end

  // -------------------------------------------------------------------------
  // Outputs
  // -------------------------------------------------------------------------
  assign rd_data         = rd_q;
  assign rd_err          = rd_err_q;
  assign wr_err          = wbad && err_en_q;
  assign irq_o           = irq_q;
  assign evt_underflow_o = evt_q;
  assign idle_o          = idle_q;
  assign hw_active       = act_q;
  assign hw_count_val    = cnt_q;

endmodule : timer_model

`endif // SYNTHESIS
