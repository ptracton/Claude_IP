// fifo_model.sv - Behavioral reference model of the FIFO register IP (fifo_sync_<proto>).
//
// Non-synthesizable, transaction-level model for the directed benches (Step 4,
// verification/testbench/tb_fifo_sync_<proto>.sv: one instance per bench, u_model). The
// bench's bus monitor reports every completed bus transfer; the model predicts its response
// and the FIFO's state, and checks the native port and the side-band pins each cycle. It works
// for every bus protocol (the bench translates its bus to the calls below) and for the SV and
// VHDL tops and the gate-level netlists alike (it only sees top-level pins). Spec:
// .agents/IP_SPEC_fifo.md v1.3; functional mode (rtl.md 4c): test_mode_i is only used for the
// two effects the spec defines in test mode (CLEAR / SOFT_RST do not flush, idle_o is 0).
//
// What it models:
//   - the FIFO contents as a queue of entries as delivered (an injected 2-bit error corrupts
//     the data, bits [1:0]) with their ECC class (0 none, 1 corrected, 2 uncorrectable)
//   - every register (register map in fifo_model_defs.svh): STATUS sticky bits, THRESH,
//     ECC_CNT, the standard block (STD_CTRL, IRQ_*, DMA_CTRL / DMA_STAT, STD_STAT.REG_ERR)
//   - bus error responses (unmapped or read-only addresses, STD_CTRL.ERR_EN)
//   - push / pop over the bus, overflow, underflow, CLEAR, SOFT_RST, ECC_INJ, debug freeze
//     (DATA reads become peeks), PEEK
//   - the native port (BUS_SIDE 2: push; BUS_SIDE 1: pop, FWFT 0 with read latency RL,
//     FWFT 1 with the head shown, fifo_ecc_uncorr)
//   - irq_o, dma_tx_req_o / dma_rx_req_o, idle_o (exactly 8 quiet cycles, BUS_SIDE 0)
//
// Timing. The model is updated at the bench's sample point (smp_ev, 6 ns after the rising
// edge) of the cycle in which a transfer completes on the bus; for every bridge
// (claude_<proto>_if_err) that is at most half a cycle from the regfile's wr_en / rd_en edge
// for writes, and at most two cycles after rd_en for reads. The native side is updated at the
// sample point before the edge that samples fifo_wr_en / fifo_rd_en, from the flags the DUT
// shows then. So:
//   - a bus push is accepted iff the model holds fewer than DEPTH entries (exact when nothing
//     else pops, or when the native reader is held near full);
//   - a bus pop is accepted iff the head entry was pushed at least POP_AGE cycles before the
//     completion (an entry reaches the read port at most RL + 2 = 4 edges after its write
//     edge, implementation notes v1.1); a pop of an empty model is refused; a pop of a younger
//     entry is reported as a bench error, except for pops of the DMA bench (dma_pop = 1: the
//     DMA request counts only entries that have reached the read port), which must be
//     accepted.
// Registers that change with the FIFO (STATUS, LEVEL, IRQ_STATUS, ...) are predicted for the
// settled state (native side held, quiet cycles): the bench reads them then (chk_settled).
//
// Interface (the bench calls, at each sample point out of reset, in this order):
//   sb_wr(acc, a, d, s, err)  a write to word address a completing in this cycle; acc = the
//                             cycle (value of cyc) in which the bridge raised the regfile's
//                             wr_en for it (idle_o window)
//   sb_rd(acc, a, d, err)     a read completing in this cycle; acc = its rd_en cycle
//   sb_cycle()                last, once per cycle (native side, per-cycle checks)
//   sb_rd_snap()              in the rd_en cycle of a read whose response can come later than
//                             the next cycle (AXI4-Lite with RREADY back-pressure)
//   m_reset(), clr_act()      with the DUT reset; mark_act(c) for other non-quiet cycles
// sb_cycle() = sb_pins() (output checks, idle_o), sb_native(...) (native side, from the pin
// values passed in) and sb_end(); the directed benches call sb_cycle().
//
// UVM scoreboard (verification/tasks/uvm/fifo_uvm_pkg.sv, through fifo_model_api; set
// amb_ok = 1, chk_idle = 0): it calls at the falling edge, the native side one cycle late
// (sb_native with the cycle it was sampled in), and reads with sb_rd_beat(s, ...), s = the
// cycle the beat started. Knobs (all 0 / off for the directed benches, which keeps their
// checks unchanged):
//   amb_ok    a pop of a head younger than POP_AGE at the beat start may return the head
//             (accepted, c_amb_pop) or 0 (refused, c_amb_unf); anything else is a mismatch
//   settled   the bench holds the FIFO still: PEEK and the registers that move with the FIFO
//             (dynamic_val) are compared too
//   chk_idle  1: idle_o checked exactly (sb_pins); the UVM checks it with its own windows
//   dma_pop   pops issued by the DMA bench / test (must be accepted)
// State the bench reads: m_n(), m_head(), head_ready(), m_status(), m_irq_status(), ...,
// last_rd (data of the last read), fails (mismatches found here; the bench adds them to its
// own), last_msg (the last mismatch), last_kind (class of the last bus access, for
// coverage: 0 push, 1 overflow push, 2 pop, 3 refused pop, 4 freeze read, 5 PEEK, 6 register
// read, 7 register write, 8 error, 9 none), cur_test (set by the bench, printed with each
// mismatch), the c_* counters
// (report_counters() fails on a coverage hole).
//
// This file uses non-synthesizable constructs (queues, strings, $display) and must NOT be
// placed in synthesis file lists.

`ifndef FIFO_MODEL_SV
`define FIFO_MODEL_SV

module fifo_model #(
  parameter int unsigned DATA_W    = 32,
  parameter int unsigned DEPTH     = 16,
  parameter int unsigned BUS_SIDE  = 0,
  parameter int unsigned FWFT      = 0,
  parameter int unsigned MEM_STYLE = 0,
  parameter int unsigned ECC_EN    = 0,
  parameter int unsigned HAS_DMA   = 0
) (
  input logic              clk,
  // top-level pins of the DUT (observed)
  input logic              fifo_wr_en,
  input logic [DATA_W-1:0] fifo_wr_data,
  input logic              fifo_full,
  input logic              fifo_rd_en,
  input logic [DATA_W-1:0] fifo_rd_data,
  input logic              fifo_empty,
  input logic              fifo_ecc_uncorr,
  input logic              irq_o,
  input logic              dbg_freeze_i,
  input logic              idle_o,
  input logic              dma_tx_req_o,
  input logic              dma_tx_ack_i,
  input logic              dma_rx_req_o,
  input logic              dma_rx_ack_i,
  input logic              test_mode_i
);

  `include "fifo_model_defs.svh"

  // -------------------------------------------------------------------------
  // State
  // -------------------------------------------------------------------------
  int          fails = 0;                                        // mismatches found here
  string       cur_test = "none";                                // set by the bench
  int unsigned cyc = 0;                                          // rising edges since start

  // FIFO contents: entries as delivered (corrupted by a 2-bit error), their ECC class
  // (0 none, 1 corrected, 2 uncorrectable) and the cycle they were recorded.
  logic [DATA_W-1:0] q_data [$];
  int                q_ecc  [$];
  int unsigned       q_cyc  [$];
  int                m_arm = 0;                                  // armed ECC injection

  // Model of the registers
  logic [15:0] m_ae, m_af;                                       // THRESH
  logic [3:0]  m_stk;                                            // STATUS [11:8]
  logic [15:0] m_corr, m_uncorr;                                 // ECC_CNT
  logic        m_err_en, m_frz_en;                               // STD_CTRL
  logic [6:0]  m_irq_en, m_irq_stk, m_irq_ovf;                   // IRQ_ENABLE / sticky / IRQ_OVF
  logic [6:0]  m_irq_stk_q;   // sticky causes at the start of this cycle (the DUT's registered state)
  logic        m_reg_err;                                        // STD_STAT.REG_ERR
  logic        m_tx_en, m_rx_en;                                 // DMA_CTRL
  logic [1:0]  m_burst;
  logic [11:0] m_tx_wm, m_rx_wm;
  logic [1:0]  m_dma_stat;                                       // DMA_STAT [1:0] (set by tests)

  // Last read / write completed on the bus
  logic [DATA_W-1:0] last_rd;
  logic              last_rd_err, last_wr_err;
  int unsigned       n_wr_done = 0, n_rd_done = 0;

  // Native side (prediction of the native ports)
  logic [DATA_W-1:0] nat_dl_data [3];                            // FWFT 0 delivery line
  int          nat_dl_ecc [3];
  bit          nat_dl_v [3];
  logic [DATA_W-1:0] nat_hold_val = '0;                          // FWFT 0: rd_data held
  int          nat_unc_next = 0;                                 // FWFT 1: pulse expected next
  int unsigned nat_skip = 0;                                     // cycles without data checks
  bit          dma_pop = 1'b0;                                   // pops issued by the DMA bench
  bit          amb_ok = 1'b0;                                    // UVM: young pops either way
  bit          settled = 1'b0;                                   // FIFO held still: dynamic checks
  bit          chk_idle = 1'b1;                                  // idle_o checked exactly
  int          last_npush = -100, last_npop = -100;              // cycles of native accesses
  int unsigned last_kind = 9;                                    // class of the last access
  string       last_msg = "";                                    // last mismatch
  bit          tm_q = 1'b0;                                      // test_mode_i last cycle
  int unsigned nat_quiet = 0;                                    // cycles with no native access
  bit          snap_v = 1'b0;                                    // sb_rd_snap() taken
  bit          snap_ready, snap_stable;
  int unsigned snap_n;
  logic [DATA_W-1:0] snap_head;
  bit          act_hist [32];                                    // cycles that were not quiet

  // Coverage-style counters (reported; the enabled features must be non-zero)
  int unsigned c_push = 0, c_pop = 0, c_ovf = 0, c_unf = 0, c_npush = 0, c_npop = 0;
  int unsigned c_corr = 0, c_unc = 0, c_err = 0, c_peek = 0, c_frz = 0, c_dma = 0;
  int unsigned c_clr = 0, c_soft = 0, c_idle = 0, c_full = 0;
  int unsigned c_irq = 0, c_amb_pop = 0, c_amb_unf = 0;          // UVM gate / report

  always @(posedge clk) cyc <= cyc + 1;

  task automatic fail(string msg);
    fails++;
    last_msg = msg;
    if (fails <= 20)
      $display("FAIL [%s] %s at %0t", cur_test, msg, $time);
  endtask

  task automatic chk32(string what, logic [31:0] got, logic [31:0] exp);
    if (got !== exp)
      fail($sformatf("%s: got %h, expected %h", what, got, exp));
  endtask

  task automatic chkd(string what, logic [DATA_W-1:0] got, logic [DATA_W-1:0] exp);
    if (got !== exp)
      fail($sformatf("%s: got %h, expected %h", what, got, exp));
  endtask

  // ---------------------------------------------------------------------------
  // Register map (IP_SPEC_fifo.md register map, implementation notes v1.2)
  // ---------------------------------------------------------------------------
  function automatic bit map_wr_ok(int unsigned a);
    if (a == A_DATA) return BUS_PUSH;
    if (a == A_STATUS || a == A_CTRL || a == A_THRESH || a == A_ECC_CNT) return 1'b1;
    if (a >= A_STD_ID) return !(a == A_STD_ID || a == A_STD_VER || a == A_STD_PAR);
    return 1'b0;
  endfunction

  function automatic bit map_rd_ok(int unsigned a);
    if (a == A_DATA) return BUS_POP;
    if (a >= A_STATUS && a <= A_ECC_CNT) return 1'b1;
    if (a >= A_STD_ID) return a != A_IRQ_SET;
    return 1'b0;
  endfunction

  function automatic logic [15:0] clip(logic [15:0] t);
    return (t > 16'(DEPTH)) ? 16'(DEPTH) : t;
  endfunction

  function automatic int unsigned m_n();
    return q_data.size();
  endfunction

  function automatic logic [DATA_W-1:0] m_head();                 // '0 when empty
    return (q_data.size() != 0) ? q_data[0] : '0;
  endfunction

  function automatic logic [6:0] m_irq_level();
    int unsigned n;
    n = m_n();
    return {4'b0000, 1'(n <= clip(m_ae)), 1'(n >= clip(m_af)), 1'(n != 0)};
  endfunction

  function automatic logic [6:0] m_irq_status();
    return (m_irq_stk & IRQ_STICKY) | (m_irq_level() & ~IRQ_STICKY);
  endfunction

  function automatic logic [31:0] m_status();
    int unsigned n;
    n = m_n();
    return {20'd0, m_stk, 4'd0, 1'(n >= clip(m_af)), 1'(n <= clip(m_ae)), 1'(n == DEPTH),
            1'(n == 0)};
  endfunction

  function automatic logic [31:0] m_dma_ctrl();
    return (HAS_DMA != 0) ? {4'd0, m_rx_wm, m_tx_wm, m_burst, m_rx_en, m_tx_en} : 32'd0;
  endfunction

  function automatic logic m_tx_req();
    int unsigned unit, thr;
    unit = 1 << m_burst;
    thr  = (m_tx_wm > unit) ? m_tx_wm : unit;
    return (HAS_DMA != 0) && BUS_PUSH && m_tx_en && ((DEPTH - m_n()) >= thr);
  endfunction

  function automatic logic m_rx_req();
    int unsigned unit, thr;
    unit = 1 << m_burst;
    thr  = (m_rx_wm > unit) ? m_rx_wm : unit;
    return (HAS_DMA != 0) && BUS_POP && m_rx_en && (m_n() >= thr);
  endfunction

  // Registers that do not change with the FIFO: is_static() and their value.
  function automatic bit is_static(int unsigned a);
    case (a)
      A_CTRL, A_THRESH, A_CONFIG, A_STD_ID, A_STD_VER, A_STD_PAR, A_STD_CTRL, A_IRQ_ENABLE,
      A_DMA_CTRL, A_EVT_EN, A_EVT_MISS, A_OWNER, 'h3FE, 'h3FF: return 1'b1;
      A_DMA_STAT: return HAS_DMA == 0;
      default: return 1'b0;
    endcase
  endfunction

  function automatic logic [31:0] static_val(int unsigned a);
    case (a)
      A_THRESH:     return {m_af, m_ae};
      A_CONFIG:     return EXP_CONFIG;
      A_STD_ID:     return EXP_STD_ID;
      A_STD_VER:    return EXP_STD_VER;
      A_STD_PAR:    return EXP_STD_PAR;
      A_STD_CTRL:   return {28'd0, m_err_en, 2'b00, m_frz_en};
      A_IRQ_ENABLE: return {25'd0, m_irq_en};
      A_DMA_CTRL:   return m_dma_ctrl();
      default:      return 32'd0;
    endcase
  endfunction

  // Registers that change with the FIFO, in the settled state (native side held, quiet).
  function automatic logic [31:0] dynamic_val(int unsigned a);
    case (a)
      A_STATUS:     return m_status();
      A_LEVEL:      return 32'(m_n());
      A_ECC_CNT:    return {m_uncorr, m_corr};
      A_IRQ_STATUS: return {25'd0, m_irq_status()};
      A_IRQ_OVF:    return {25'd0, m_irq_ovf};
      A_DMA_STAT:   return {16'(m_n()), 14'd0, m_dma_stat};
      A_STD_STAT:   return {28'd0, m_reg_err, 3'b000};
      default:      return 32'd0;
    endcase
  endfunction

  // ---------------------------------------------------------------------------
  // Model events
  // ---------------------------------------------------------------------------
  task automatic m_event(int unsigned cause);   // sticky cause 3..6 (= STATUS bit cause + 5)
    m_stk[cause - 3] = 1'b1;
    // The DUT judges overflow against its registered pending bit: an IRQ_SET or W1C
    // written in this cycle (already in m_irq_stk) does not count until the next one.
    if (m_irq_stk_q[cause]) m_irq_ovf[cause] = 1'b1;
    m_irq_stk[cause] = 1'b1;
  endtask

  task automatic m_flush();
    q_data.delete();
    q_ecc.delete();
    q_cyc.delete();
    m_arm = 0;
    for (int i = 0; i < 3; i++) nat_dl_v[i] = 1'b0;
    nat_hold_val = '0;
    nat_unc_next = 0;
    nat_skip = 4;
  endtask

  task automatic m_soft_status();   // SOFT_RST: status cleared, configuration kept
    m_stk = '0;
    m_corr = '0;
    m_uncorr = '0;
    m_irq_stk = '0;
    m_irq_stk_q = '0;
    m_irq_ovf = '0;
    m_reg_err = 1'b0;
    m_dma_stat = '0;
  endtask

  task automatic m_reset();
    m_flush();
    m_soft_status();
    m_ae = 16'd0;
    m_af = 16'(DEPTH);
    m_err_en = 1'b1;
    m_frz_en = 1'b1;
    m_irq_en = '0;
    m_tx_en = 1'b0; m_rx_en = 1'b0; m_burst = '0; m_tx_wm = '0; m_rx_wm = '0;
    last_rd = '0;
    last_rd_err = 1'b0;
    last_wr_err = 1'b0;
    last_npush = -100;
    last_npop = -100;
  endtask

  task automatic m_push(logic [DATA_W-1:0] d);
    int cls;
    cls = (ECC_EN != 0) ? m_arm : 0;
    m_arm = 0;
    q_data.push_back((cls == 2) ? (d ^ ((DATA_W >= 2) ? 3 : 1)) : d);
    q_ecc.push_back(cls);
    q_cyc.push_back(cyc);
    if (q_data.size() == DEPTH) c_full++;
  endtask

  // Pop the head; returns its delivered data and ECC class. The ECC event is counted by
  // m_ecc_event() in the cycle the DUT reports it (bus pops: at once; native pops: when the
  // entry is delivered).
  task automatic m_pop(output logic [DATA_W-1:0] d, output int cls);
    d   = q_data.pop_front();
    cls = q_ecc.pop_front();
    void'(q_cyc.pop_front());
  endtask

  task automatic m_ecc_event(int cls);
    if (cls == 1) begin
      c_corr++;
      m_event(IRQ_CORR);
      if (m_corr != 16'hFFFF) m_corr++;
    end else if (cls == 2) begin
      c_unc++;
      m_event(IRQ_UNCORR);
      if (m_uncorr != 16'hFFFF) m_uncorr++;
    end
  endtask

  // The head cannot have changed during the read: nothing else pops (BUS_SIDE 1: native
  // reader quiet), and with an empty model nothing else pushed (BUS_SIDE 2: writer quiet).
  function automatic bit head_stable();
    if (BUS_SIDE == 1) return nat_quiet >= 4;
    if (BUS_SIDE == 2 && q_data.size() == 0) return nat_quiet >= 4;
    return 1'b1;
  endfunction

  function automatic bit head_ready();
    return (q_data.size() != 0) && (cyc - q_cyc[0] >= POP_AGE);
  endfunction

  // The same two, judged at the cycle s a beat started (UVM: called after the beat).
  function automatic bit head_ready_at(int s);
    return (q_data.size() != 0) && (int'(q_cyc[0]) + int'(POP_AGE) <= s);
  endfunction

  function automatic bit head_stable_at(int s);
    if (BUS_SIDE == 1) return last_npop < s - 4;
    if (BUS_SIDE == 2 && q_data.size() == 0) return last_npush < s - 4;
    return 1'b1;
  endfunction

  function automatic logic [31:0] wmask(logic [STRB_W-1:0] s);
    logic [31:0] m;
    for (int b = 0; b < 4; b++) m[8*b +: 8] = {8{s[b]}};
    return m;
  endfunction

  // ---------------------------------------------------------------------------
  // Scoreboard: bus transfers
  // ---------------------------------------------------------------------------
  // A cycle that was not quiet for idle_o (access, DMA request / ack, flush request).
  task automatic mark_act(int unsigned c);
    act_hist[c % 32] = 1'b1;
  endtask

  // Forget every cycle (reset): the next IDLE_WIN cycles decide idle_o.
  task automatic clr_act();
    foreach (act_hist[i]) act_hist[i] = 1'b0;
  endtask

  // idle_o in this cycle: the previous IDLE_WIN cycles were quiet (fifo_core g_idle).
  function automatic bit m_idle();
    for (int unsigned k = 1; k <= IDLE_WIN; k++)
      if (act_hist[(cyc - k) % 32]) return 1'b0;
    return 1'b1;
  endfunction

  task automatic sb_wr(int unsigned acc_cyc, int unsigned a, logic [DATA_W-1:0] d,
                       logic [STRB_W-1:0] s, logic err);
    bit          ok;
    logic [31:0] w, m, w1;
    n_wr_done++;
    mark_act(acc_cyc);
    ok = map_wr_ok(a);
    last_wr_err = err;
    if (err !== (m_err_en & ~ok))
      fail($sformatf("write %03h: error response %b, expected %b", a << 2, err, m_err_en & ~ok));
    if (!ok) begin
      m_reg_err = 1'b1;
      c_err++;
      last_kind = 8;
      return;
    end
    last_kind = (a == A_DATA) ? ((m_n() < DEPTH) ? 0 : 1) : 7;
    m  = wmask(s);
    w  = d[31:0];
    w1 = w & m;
    case (a)
      A_DATA: begin                                // push; strobes ignored
        if (m_n() < DEPTH) begin
          m_push(d);
          c_push++;
        end else begin
          m_event(IRQ_OVF);
          c_ovf++;
        end
      end
      A_STATUS: m_stk = m_stk & ~w1[11:8];
      A_CTRL: begin
        if (w1[0] && !test_mode_i) begin
          m_flush();
          c_clr++;
        end
        if (w1[0]) mark_act(acc_cyc + 1);            // the flush request cycle
        // arms are ORed in the core and the 2-bit error wins; ECC_INJ in the same write as a
        // CLEAR that flushes is dropped (the flush clears the arm in the edge that would take
        // it: claude_fifo_sync p_inject)
        if (ECC_EN != 0 && !(w1[0] && !test_mode_i)) begin
          if (w1[5]) m_arm = 2;
          else if (w1[4] && m_arm == 0) m_arm = 1;
        end
      end
      A_THRESH: begin
        m_ae = (m_ae & ~m[15:0]) | w1[15:0];
        m_af = (m_af & ~m[31:16]) | w1[31:16];
      end
      A_ECC_CNT: if (ECC_EN != 0) begin
        m_corr   = m_corr & ~w1[15:0];
        m_uncorr = m_uncorr & ~w1[31:16];
      end
      A_STD_CTRL: begin
        if (s[0]) begin
          m_frz_en = w[0];
          m_err_en = w[3];
        end
        if (s[1] && w[8] && !test_mode_i) begin    // SOFT_RST
          m_flush();
          m_soft_status();
          c_soft++;
          mark_act(acc_cyc + 1);
        end
      end
      A_IRQ_STATUS: begin
        m_irq_stk = m_irq_stk & ~(w1[6:0] & IRQ_STICKY);
      end
      A_IRQ_ENABLE: m_irq_en  = (m_irq_en & ~m[6:0]) | w1[6:0];
      A_IRQ_SET:    m_irq_stk = m_irq_stk | (w1[6:0] & IRQ_STICKY);
      A_IRQ_OVF:    m_irq_ovf = m_irq_ovf & ~(w1[6:0] & IRQ_STICKY);
      A_DMA_CTRL: if (HAS_DMA != 0) begin
        if (s[0]) begin m_tx_en = w[0]; m_rx_en = w[1]; m_burst = w[3:2]; m_tx_wm[3:0] = w[7:4]; end
        if (s[1]) m_tx_wm[11:4] = w[15:8];
        if (s[2]) m_rx_wm[7:0] = w[23:16];
        if (s[3]) m_rx_wm[11:8] = w[27:24];
      end
      A_DMA_STAT: if (HAS_DMA != 0) m_dma_stat = m_dma_stat & ~w1[1:0];
      A_STD_STAT: if (w1[3]) m_reg_err = 1'b0;
      default: ;
    endcase
  endtask

  task automatic sb_rd_snap();
    snap_v      = 1'b1;
    snap_ready  = head_ready();
    snap_stable = head_stable();
    snap_n      = m_n();
    snap_head   = (m_n() != 0) ? q_data[0] : '0;
  endtask

  task automatic sb_rd(int unsigned acc_cyc, int unsigned a, logic [DATA_W-1:0] d, logic err);
    bit          h_ready, h_stable;
    int unsigned h_n;
    logic [DATA_W-1:0] h_head;
    n_rd_done++;
    mark_act(acc_cyc);
    if (snap_v) begin
      h_ready = snap_ready; h_stable = snap_stable; h_n = snap_n; h_head = snap_head;
    end else begin
      h_ready = head_ready(); h_stable = head_stable(); h_n = m_n();
      h_head = (m_n() != 0) ? q_data[0] : '0;
    end
    snap_v = 1'b0;
    rd_core(h_ready, h_stable, h_n, h_head, a, d, err);
  endtask

  // UVM: a read that started in cycle s (head age and stability judged there).
  task automatic sb_rd_beat(int s, int unsigned a, logic [DATA_W-1:0] d, logic err);
    n_rd_done++;
    rd_core(head_ready_at(s), head_stable_at(s), m_n(), m_head(), a, d, err);
  endtask

  task automatic rd_core(bit h_ready, bit h_stable, int unsigned h_n, logic [DATA_W-1:0] h_head,
                         int unsigned a, logic [DATA_W-1:0] d, logic err);
    bit          ok;
    logic [31:0] v;
    logic [DATA_W-1:0] exp_d;
    int          cls;
    ok = map_rd_ok(a);
    last_rd = d;
    last_rd_err = err;
    if (err !== (m_err_en & ~ok))
      fail($sformatf("read %03h: error response %b, expected %b", a << 2, err, m_err_en & ~ok));
    if (!ok) begin
      m_reg_err = 1'b1;
      c_err++;
      last_kind = 8;
      chkd($sformatf("error read %03h data", a << 2), d, '0);
      return;
    end
    if (a == A_DATA) begin
      if (m_frz_en && dbg_freeze_i) begin           // debug freeze: head, no pop
        c_frz++;
        last_kind = 4;
        if (h_ready) chkd("freeze DATA read (head)", d, h_head);
        else if (h_n == 0 && h_stable) chkd("freeze DATA read (empty)", d, '0);
        else if (amb_ok && d !== '0 && d !== h_head) chkd("freeze DATA read (young head)", d, h_head);
      end else if (m_n() == 0) begin                 // refused pop
        last_kind = 3;
        chkd("DATA read while empty", d, '0);
        m_event(IRQ_UNF);
        c_unf++;
      end else if (amb_ok) begin                     // UVM: a young head either way
        if (d === h_head) begin                      // accepted
          last_kind = 2;
          if (!h_ready) c_amb_pop++;
          m_pop(exp_d, cls);
          m_ecc_event(cls);
          c_pop++;
          if (dma_pop) c_dma++;
        end else if (d === '0 && !h_ready && !dma_pop) begin   // refused, head not yet there
          last_kind = 3;
          c_amb_unf++;
          m_event(IRQ_UNF);
          c_unf++;
        end else begin
          last_kind = 9;
          fail($sformatf("DATA pop: got %h, expected the head %h%s (%0d entries, head pushed in cycle %0d)",
                         d, h_head, (h_ready || dma_pop) ? "" : " or 0 (refused)", m_n(), q_cyc[0]));
        end
      end else if (h_ready || dma_pop) begin         // accepted pop
        last_kind = 2;
        m_pop(exp_d, cls);
        m_ecc_event(cls);
        chkd($sformatf("DATA pop (%0d left)", m_n()), d, exp_d);
        c_pop++;
        if (dma_pop) c_dma++;
      end else begin
        last_kind = 9;
        fail("bench: DATA read of an entry younger than POP_AGE (outcome undefined)");
      end
    end else if (a == A_PEEK) begin
      last_kind = 5;
      if (!HAS_HEAD) chkd("PEEK without a head (BUS_SIDE 1, FWFT 0)", d, '0);
      else if (h_ready && h_stable) begin chkd("PEEK", d, h_head); c_peek++; end
      else if (h_n == 0 && h_stable) chkd("PEEK while empty", d, '0);
      else if (settled) chkd("PEEK (settled)", d, h_head);
    end else begin
      last_kind = 6;
      v = 32'(64'(d) >> 32);
      if (v !== 32'd0)
        fail($sformatf("read %03h: upper bits %h, expected 0 (D-F9)", a << 2, d));
      if (is_static(a)) chk32($sformatf("read %03h", a << 2), d[31:0], static_val(a));
      else if (settled) chk32($sformatf("read %03h (settled)", a << 2), d[31:0], dynamic_val(a));
    end
  endtask

  // ---------------------------------------------------------------------------
  // Per-cycle checks and native side (sb_cycle: sample point smp_ev, after sb_wr / sb_rd)
  // ---------------------------------------------------------------------------
  task automatic sb_cycle();
    sb_pins();
    if ((BUS_SIDE == 2 && fifo_wr_en === 1'b1) || (BUS_SIDE == 1 && fifo_rd_en === 1'b1))
      nat_quiet = 0;
    else if (nat_quiet < 100)
      nat_quiet++;
    sb_native(cyc, fifo_wr_en, fifo_wr_data, fifo_full, fifo_rd_en, fifo_rd_data, fifo_empty,
              fifo_ecc_uncorr);
    sb_end();
  endtask

  // Output checks of this cycle (the pins as they are now)
  task automatic sb_pins();
    // outputs never X
    // (reduction XOR, not $isunknown of a concatenation: Icarus 13 reports X there)
    if ((^{fifo_full, fifo_empty, irq_o, idle_o, dma_tx_req_o, dma_rx_req_o,
           fifo_ecc_uncorr, fifo_rd_data}) === 1'bx)
      fail($sformatf("an output is X: full %b empty %b irq %b idle %b dma %b%b unc %b rd %h",
                     fifo_full, fifo_empty, irq_o, idle_o, dma_tx_req_o, dma_rx_req_o,
                     fifo_ecc_uncorr, fifo_rd_data));
    // outputs that must be 0 in this configuration (D-S1 convention, idle rules)
    if (BUS_SIDE != 1 && (fifo_rd_data !== '0 || fifo_ecc_uncorr !== 1'b0))
      fail("native read outputs not 0 with BUS_SIDE != 1");
    if (ECC_EN == 0 && fifo_ecc_uncorr !== 1'b0) fail("fifo_ecc_uncorr with ECC_EN 0");
    if (BUS_SIDE != 0 && idle_o !== 1'b0) fail("idle_o with a native port (BUS_SIDE != 0)");
    if (tm_q && idle_o !== 1'b0) fail("idle_o in test mode");
    // BUS_SIDE 0: idle_o exactly after 8 quiet cycles (no access, DMA request / ack, flush)
    if (dma_tx_req_o === 1'b1 || dma_rx_req_o === 1'b1 || dma_tx_ack_i === 1'b1 ||
        dma_rx_ack_i === 1'b1)
      mark_act(cyc);
    if (BUS_SIDE == 0 && chk_idle && idle_o !== (!tm_q && m_idle()))
      fail($sformatf("idle_o %b, expected %b", idle_o, !tm_q && m_idle()));
    act_hist[(cyc + 12) % 32] = 1'b0;              // forget old cycles
    if ((HAS_DMA == 0 || BUS_SIDE == 2) && dma_tx_req_o !== 1'b0) fail("dma_tx_req_o not 0");
    if ((HAS_DMA == 0 || BUS_SIDE == 1) && dma_rx_req_o !== 1'b0) fail("dma_rx_req_o not 0");
    if (idle_o === 1'b1) c_idle++;
    if (irq_o === 1'b1) c_irq++;
    tm_q = test_mode_i;
  endtask

  // Native side: the access the DUT takes at the coming edge (sampled in cycle ncyc), from the
  // flags it shows (directed: now; UVM: the falling edge before, after that edge's bus beats)
  task automatic sb_native(int ncyc, logic wr_en, logic [DATA_W-1:0] wr_data, logic full,
                           logic rd_en, logic [DATA_W-1:0] rd_data, logic empty,
                           logic ecc_uncorr);
    logic [DATA_W-1:0] d;
    int                cls;
    // native write side (BUS_SIDE 2): accepted at the coming edge unless full
    if (BUS_SIDE == 2 && wr_en === 1'b1) begin
      last_npush = ncyc;
      if (full === 1'b1) begin
        m_event(IRQ_OVF);
        c_ovf++;
      end else begin
        m_push(wr_data);
        c_npush++;
      end
    end

    // native read side (BUS_SIDE 1)
    if (BUS_SIDE == 1) begin
      if (nat_skip != 0) nat_skip--;
      if (FWFT != 0) begin
        // head shown while not empty; uncorrectable pulse the cycle after the pop
        if (nat_skip == 0) begin
          if (empty === 1'b0) begin
            if (m_n() == 0) fail("fifo_empty low with an empty model");
            else chkd("native head (FWFT 1)", rd_data, q_data[0]);
          end else begin
            chkd("native rd_data while empty (FWFT 1)", rd_data, '0);
          end
          if (ECC_EN != 0 && ecc_uncorr !== (nat_unc_next == 2))
            fail($sformatf("fifo_ecc_uncorr %b, expected %0d", ecc_uncorr, nat_unc_next == 2));
        end
        m_ecc_event(nat_unc_next);
        nat_unc_next = 0;
      end else begin
        // delivery line: slot 0 is delivered now
        if (nat_dl_v[0]) begin
          nat_hold_val = nat_dl_data[0];
          m_ecc_event(nat_dl_ecc[0]);
          if (nat_skip == 0) begin
            chkd("native rd_data (FWFT 0)", rd_data, nat_dl_data[0]);
            if (ECC_EN != 0 && ecc_uncorr !== (nat_dl_ecc[0] == 2))
              fail($sformatf("fifo_ecc_uncorr %b, expected %0d", ecc_uncorr,
                             nat_dl_ecc[0] == 2));
          end
        end else if (nat_skip == 0) begin
          chkd("native rd_data held (FWFT 0)", rd_data, nat_hold_val);
          if (ecc_uncorr !== 1'b0) fail("fifo_ecc_uncorr without a delivery");
        end
        for (int i = 0; i < 2; i++) begin
          nat_dl_v[i]    = nat_dl_v[i + 1];
          nat_dl_data[i] = nat_dl_data[i + 1];
          nat_dl_ecc[i]  = nat_dl_ecc[i + 1];
        end
        nat_dl_v[2] = 1'b0;
      end
      if (rd_en === 1'b1) begin
        last_npop = ncyc;
        if (empty === 1'b1) begin
          m_event(IRQ_UNF);
          c_unf++;
        end else if (m_n() == 0) begin
          fail("native pop accepted with an empty model");
        end else begin
          m_pop(d, cls);
          c_npop++;
          if (FWFT != 0) begin
            nat_unc_next = cls;
          end else begin
            nat_dl_v[RL - 1]    = 1'b1;
            nat_dl_data[RL - 1] = d;
            nat_dl_ecc[RL - 1]  = cls;
          end
        end
      end
    end
  endtask

  // End of the cycle
  task automatic sb_end();
    m_irq_stk_q = m_irq_stk;   // last: next cycle's registered state
  endtask

  // -------------------------------------------------------------------------
  // Coverage-style counters: every enabled feature must have been exercised
  // -------------------------------------------------------------------------
  task automatic report_counters();
    $display("INFO push %0d pop %0d native push %0d pop %0d full %0d ovf %0d unf %0d err %0d",
             c_push, c_pop, c_npush, c_npop, c_full, c_ovf, c_unf, c_err);
    $display("INFO peek %0d freeze %0d clr %0d soft %0d corr %0d unc %0d dma %0d idle %0d",
             c_peek, c_frz, c_clr, c_soft, c_corr, c_unc, c_dma, c_idle);
    if (c_full == 0 || c_ovf == 0 || c_unf == 0 || c_err == 0 || c_clr == 0 || c_soft == 0 ||
        (BUS_POP && c_frz == 0) || (HAS_HEAD && c_peek == 0) ||
        (BUS_PUSH && c_push == 0) || (BUS_POP && c_pop == 0) ||
        (BUS_SIDE == 2 && c_npush == 0) || (BUS_SIDE == 1 && c_npop == 0) ||
        (ECC_EN != 0 && (c_corr == 0 || c_unc == 0)) || (HAS_DMA != 0 && BUS_POP && c_dma == 0) ||
        (BUS_SIDE == 0 && c_idle == 0))
      fail("coverage hole (see the INFO counters)");
  endtask

endmodule

`endif  // FIFO_MODEL_SV
