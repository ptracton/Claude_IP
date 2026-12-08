// fifo_uvm_pkg.sv - UVM environment and tests of the FIFO register IP fifo_sync_<proto>
// (spec .agents/IP_SPEC_fifo.md v1.2, "Bus versions"; step rules .agents/uvm.md).
//
// Benches tb_fifo_uvm_<proto>.sv, one per protocol:
//
//   bus agent (claude_uvm_bus_pkg, shared) - APB4 / AHB-Lite / AXI4-Lite / WB -> fifo_sync_<proto>
//   (DUT, SV or VHDL) - native side, side-band pins -> fifo_uvm_ctl_if <- fifo_native_drv, tests
//   bus monitor (one item per beat) -> fifo_scoreboard (model, per-cycle checks, coverage)
//
// Model and timing (port of the directed bench's model, verification/testbench/
// fifo_tb_common.svh, to classes). The scoreboard runs once per cycle at the falling edge:
// first the bus beats the agent's monitor completed at the rising edge before, then the pins,
// idle_o and the native side sampled one cycle earlier (the access the DUT took at that rising
// edge, from the flags it showed then): the AXI4-Lite and Wishbone bridges write the regfile
// one cycle before BVALID / ACK_O, so the push a native pop of that edge can take is in the
// model first. AXI4-Lite with BUS_SIDE 1 runs with BREADY always high (fifo_env). Every bus beat gets its start cycle s (address presented) and end cycle e
// (response); the regfile access lies in [s, e] for every bridge.
//   - Pushes and register writes update the model in bus order. Control writes that race with
//     FIFO events (CTRL, STD_CTRL, IRQ_*, STATUS, THRESH, DMA_*) are issued with the bus idle
//     by the tests, and pushes near full with the native reader running hold it first, so
//     their outcome does not depend on the cycle. Control writes also hold the native side
//     (an AXI write takes effect before its response: its completion cannot order it
//     against a native event of the same edge).
//   - A DATA pop returns the model's head (order, loss and duplication checked exactly) or 0
//     (refused: UNDERFLOW). Refusal is an error when the head was certainly at the read port
//     (pushed POP_AGE cycles before s), and so is any other value. Pushed data always has bit
//     8 set, so a popped entry is never 0. DMA pops must be accepted (DMA rule).
//   - Registers that move with the FIFO (STATUS, LEVEL, IRQ_STATUS, IRQ_OVF, ECC_CNT,
//     STD_STAT, DMA_STAT, PEEK of a young head) are compared in the settled state only
//     (native side held, SETTLE quiet cycles: fifo_base_test::settle_check), together with
//     fifo_full, fifo_empty, irq_o and the DMA requests; every other register on every read.
//   - Every response: error = access not allowed & STD_CTRL.ERR_EN; error reads return 0;
//     bits above [31:0] are 0 except DATA / PEEK.
//   - Per cycle: no X on outputs; outputs a configuration does not use are 0; native data
//     (FWFT 0 delivery after RL, FWFT 1 head) and fifo_ecc_uncorr; idle_o (BUS_SIDE 0) is 1
//     when the bus has been quiet for 10 cycles and 0 when a beat certainly accessed the
//     regfile in the last 8 cycles (or a DMA pin was active); 0 with BUS_SIDE 1 / 2.
// Slave-side bus rules the monitor does not see are checked in each top (p_bus_chk).
//
// Tests (each prints TEST PASSED / TEST FAILED):
//   fifo_random_test     rounds of random pushes / pops / register traffic with the native side
//                        running, freeze, ECC injection, clear, settled checks; register, error
//                        and freeze accesses at full and empty; coverage gate (reachable bins)
//   fifo_fill_drain_test fill to full and drain to empty back to back, thresholds settled at
//                        every level, overflow / underflow from the bus and the native side,
//                        STATUS W1C with byte 1's strobe off and on
//   fifo_access_test     every register and unmapped words read / written with ERR_EN 1 and 0,
//                        STD_STAT.REG_ERR, upper bits 0, constant registers
//   fifo_reset_test      reset between traffic rounds (bus idle): every register's reset value
//   fifo_dma_test        DMA (HAS_DMA 1): ack errors, requests at every level and burst unit,
//                        a DMA master serving requests; HAS_DMA 0: requests stay 0

package fifo_uvm_pkg;

  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import claude_uvm_bus_pkg::*;

  // Word addresses (fifo_reg_pkg)
  localparam int unsigned A_DATA = 'h000, A_STATUS = 'h001, A_LEVEL = 'h002, A_CTRL = 'h003,
                          A_THRESH = 'h004, A_PEEK = 'h005, A_CONFIG = 'h006, A_ECC_CNT = 'h007;
  localparam int unsigned A_STD_ID = 'h3F0, A_STD_VER = 'h3F1, A_STD_PAR = 'h3F2,
                          A_STD_CTRL = 'h3F3, A_IRQ_STATUS = 'h3F4, A_IRQ_ENABLE = 'h3F5,
                          A_IRQ_SET = 'h3F6, A_IRQ_OVF = 'h3F7, A_EVT_EN = 'h3F8,
                          A_EVT_MISS = 'h3F9, A_DMA_CTRL = 'h3FA, A_DMA_STAT = 'h3FB,
                          A_OWNER = 'h3FC, A_STD_STAT = 'h3FD;

  localparam int unsigned IRQ_NOT_EMPTY = 0, IRQ_AF = 1, IRQ_AE = 2, IRQ_OVF = 3, IRQ_UNF = 4,
                          IRQ_CORR = 5, IRQ_UNCORR = 6;
  localparam logic [6:0]  IRQ_STICKY = 7'h78;

  localparam int unsigned POP_AGE  = 6;    // an entry is at the read port 4 edges after its write
  localparam int unsigned SETTLE   = 10;   // quiet cycles before a settled check
  localparam int unsigned IDLE_WIN = 8;    // idle_o after 8 quiet cycles

  // -------------------------------------------------------------------------
  // Bench configuration (DUT parameters)
  // -------------------------------------------------------------------------
  class fifo_cfg extends uvm_object;
    `uvm_object_utils(fifo_cfg)

    string       proto;
    int unsigned dw        = 32;
    int unsigned depth     = 16;
    int unsigned bus_side  = 0;
    int unsigned fwft      = 0;
    int unsigned mem_style = 0;
    int unsigned ecc_en    = 0;
    int unsigned has_dma   = 0;

    function new(string name = "fifo_cfg");
      super.new(name);
    endfunction

    function bit bus_push();
      return bus_side != 2;
    endfunction

    function bit bus_pop();
      return bus_side != 1;
    endfunction

    function bit has_head();    // PEEK shows the head
      return (bus_side != 1) || (fwft != 0);
    endfunction

    function int unsigned rl();  // native read latency (FWFT 0)
      return (ecc_en != 0) ? 2 : 1;
    endfunction

    function logic [63:0] mask();
      return (dw >= 64) ? '1 : ((64'h1 << dw) - 1);
    endfunction

    function int unsigned max_size();
      return $clog2(dw / 8);
    endfunction

    function bit [7:0] all_strb();
      return (dw >= 64) ? 8'hFF : 8'h0F;
    endfunction

    function logic [31:0] exp_config();
      return {10'd0, 1'(ecc_en), 2'(mem_style), 1'(fwft), 2'(bus_side), 16'(depth)};
    endfunction

    function logic [31:0] exp_std_id();
      return {16'h0010, 8'd0, 1'(has_dma), 1'(dw == 64), 1'(ecc_en), 2'(mem_style), 1'(fwft),
              2'(bus_side)};
    endfunction

    function logic [31:0] exp_std_par();
      return {16'd0, 8'd1, 7'd0, 1'(has_dma)};
    endfunction

    function bit map_wr_ok(int unsigned a);
      if (a == A_DATA) return bus_push();
      if (a == A_STATUS || a == A_CTRL || a == A_THRESH || a == A_ECC_CNT) return 1'b1;
      if (a >= A_STD_ID) return !(a == A_STD_ID || a == A_STD_VER || a == A_STD_PAR);
      return 1'b0;
    endfunction

    function bit map_rd_ok(int unsigned a);
      if (a == A_DATA) return bus_pop();
      if (a >= A_STATUS && a <= A_ECC_CNT) return 1'b1;
      if (a >= A_STD_ID) return a != A_IRQ_SET;
      return 1'b0;
    endfunction

    function string describe();
      return $sformatf("%s DATA_W %0d DEPTH %0d BUS_SIDE %0d FWFT %0d MEM_STYLE %0d ECC_EN %0d HAS_DMA %0d",
                       proto, dw, depth, bus_side, fwft, mem_style, ecc_en, has_dma);
    endfunction
  endclass : fifo_cfg

  // -------------------------------------------------------------------------
  // Scoreboard: model of the FIFO register IP, response and per-cycle checks, coverage
  // -------------------------------------------------------------------------
  class fifo_scoreboard extends uvm_component;
    `uvm_component_utils(fifo_scoreboard)

    uvm_tlm_analysis_fifo #(claude_uvm_bus_item) bus_f;
    fifo_cfg                  cfg;
    virtual claude_uvm_bus_if vif;
    virtual fifo_uvm_ctl_if   ctl;

    // Cycle count (falling edges out of reset) and time of the last falling edge
    int          cyc;
    realtime     t_neg;
    realtime     period;

    // FIFO model: delivered data (a 2-bit error flips bits 1:0), ECC class (0 none, 1
    // corrected, 2 uncorrectable), cycle recorded, entry id
    logic [63:0] q_data [$];
    int          q_ecc  [$];
    int          q_cyc  [$];
    int          m_arm;

    // Register model
    logic [15:0] m_ae, m_af;
    logic [3:0]  m_stk;
    logic [15:0] m_corr, m_uncorr;
    logic        m_err_en, m_frz_en;
    logic [6:0]  m_irq_en, m_irq_stk, m_irq_ovf, m_irq_stk_q;
    logic        m_reg_err;
    logic        m_tx_en, m_rx_en;
    logic [1:0]  m_burst;
    logic [11:0] m_tx_wm, m_rx_wm;
    logic [1:0]  m_dma_stat;

    // Native side
    logic [63:0] nat_dl_data [3];
    int          nat_dl_ecc  [3];
    bit          nat_dl_v    [3];
    logic [63:0] nat_hold_val;
    int          nat_unc_next;
    int          nat_skip;
    int          last_npush, last_npop;    // cycles of the last native push / pop

    // Native pins, sampled at a falling edge and processed one cycle later, after the bus
    // beats that completed at the rising edge in between: the AXI4-Lite and Wishbone bridges
    // write the regfile (wr_en) one cycle before BVALID / ACK_O, so a native pop in the
    // completion cycle can already take a bus push (APB / AHB: same edge, no change).
    typedef struct {
      int          cyc;
      bit          v;
      logic        wr_en, full, rd_en, empty, ecc_uncorr;
      logic [63:0] wr_data, rd_data;
    } nat_smp_t;
    nat_smp_t    nat_prev;

    // Settled mode (set by the test) and DMA-pop mode
    bit          settled;
    bit          dma_pop;

    // Last completed read (for the tests)
    logic [63:0] last_rd;
    bit          last_rd_err;
    int unsigned n_rd_done, n_wr_done;

    // idle_o bookkeeping
    int          last_pin_busy;    // last cycle a bus request pin was active
    int          last_end;         // latest end cycle (+1 for flush writes) of a completed beat
    int          rst_cyc;          // last cycle in reset
    int          act_s [$];        // completed beats: start / end cycles (last 16)
    int          act_e [$];
    bit          dma_act [32];

    // Coverage counters (gated in fifo_random_test)
    int unsigned c_push, c_pop, c_ovf, c_unf, c_npush, c_npop, c_corr, c_unc, c_err, c_peek;
    int unsigned c_frz, c_dma, c_clr, c_soft, c_idle, c_full, c_irq, c_amb_pop, c_amb_unf;
    int unsigned n_checks, n_settled;
    int unsigned n_fail;                   // scoreboard errors (err())

    covergroup cg_xfer with function sample(int unsigned kind, int unsigned lvl);
      option.per_instance = 1;
      cp_kind: coverpoint kind {
        bins push    = {0};
        bins push_ov = {1};
        bins pop     = {2};
        bins pop_unf = {3};
        bins frz     = {4};
        bins peek    = {5};
        bins reg_rd  = {6};
        bins reg_wr  = {7};
        bins err     = {8};
      }
      cp_lvl: coverpoint lvl {
        bins empty = {0};
        bins mid   = {1};
        bins full  = {2};
      }
      x_kind_lvl: cross cp_kind, cp_lvl;
    endgroup

    // Gate of fifo_random_test: every kind x level bin this configuration can reach (the raw
    // cg_xfer figure also counts the unreachable ones). Left out: level "mid" with DEPTH 1; a
    // push at full (it is an overflow) and an overflow below full; a pop at empty (refused);
    // kinds of a side the bus does not have; PEEK without a head (BUS_SIDE 1, FWFT 0);
    // refused pops at mid / full (the head was pushed in the last POP_AGE cycles: timing,
    // not a target). Debug-freeze DATA reads count at every level.
    int unsigned cov_hit [9][3];

    function string bin_name(int unsigned kind, int unsigned lvl);
      string k, l;
      case (kind)
        0: k = "push";   1: k = "push_ov"; 2: k = "pop";    3: k = "pop_unf"; 4: k = "freeze";
        5: k = "peek";   6: k = "reg_rd";  7: k = "reg_wr"; default: k = "err";
      endcase
      case (lvl)
        0: l = "empty";  1: l = "mid";     default: l = "full";
      endcase
      return {k, "@", l};
    endfunction

    function void cov(int unsigned kind, int unsigned lvl);
      cg_xfer.sample(kind, lvl);
      cov_hit[kind][lvl]++;
    endfunction

    function bit reachable(int unsigned kind, int unsigned lvl);
      if (lvl == 1 && cfg.depth == 1) return 1'b0;
      case (kind)
        0:       return cfg.bus_push() && lvl != 2;
        1:       return cfg.bus_push() && lvl == 2;
        2:       return cfg.bus_pop() && lvl != 0;
        3:       return cfg.bus_pop() && lvl == 0;
        4:       return cfg.bus_pop();
        5:       return cfg.has_head();
        default: return 1'b1;
      endcase
    endfunction

    // Reachable bins hit, of reachable bins
    function void cov_count(output int unsigned hit, output int unsigned all);
      hit = 0;
      all = 0;
      for (int k = 0; k < 9; k++)
        for (int l = 0; l < 3; l++)
          if (reachable(k, l)) begin
            all++;
            if (cov_hit[k][l] != 0) hit++;
          end
    endfunction

    function new(string name, uvm_component parent);
      super.new(name, parent);
      cg_xfer = new();
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      bus_f = new("bus_f", this);
    endfunction

    // ---------------------------------------------------------------------
    // Model
    // ---------------------------------------------------------------------
    function int unsigned m_n();
      return q_data.size();
    endfunction

    function logic [15:0] clip(logic [15:0] t);
      return (t > 16'(cfg.depth)) ? 16'(cfg.depth) : t;
    endfunction

    function logic [6:0] m_irq_level();
      return {4'b0000, 1'(m_n() <= clip(m_ae)), 1'(m_n() >= clip(m_af)), 1'(m_n() != 0)};
    endfunction

    function logic [6:0] m_irq_status();
      return (m_irq_stk & IRQ_STICKY) | (m_irq_level() & ~IRQ_STICKY);
    endfunction

    function logic [31:0] m_status();
      return {20'd0, m_stk, 4'd0, 1'(m_n() >= clip(m_af)), 1'(m_n() <= clip(m_ae)),
              1'(m_n() == cfg.depth), 1'(m_n() == 0)};
    endfunction

    function logic [31:0] m_dma_ctrl();
      return (cfg.has_dma != 0) ? {4'd0, m_rx_wm, m_tx_wm, m_burst, m_rx_en, m_tx_en} : 32'd0;
    endfunction

    function bit m_tx_req();
      int unsigned unit, thr;
      unit = 1 << m_burst;
      thr  = (m_tx_wm > unit) ? m_tx_wm : unit;
      return (cfg.has_dma != 0) && cfg.bus_push() && m_tx_en && ((cfg.depth - m_n()) >= thr);
    endfunction

    function bit m_rx_req();
      int unsigned unit, thr;
      unit = 1 << m_burst;
      thr  = (m_rx_wm > unit) ? m_rx_wm : unit;
      return (cfg.has_dma != 0) && cfg.bus_pop() && m_rx_en && (m_n() >= thr);
    endfunction

    // Registers that do not move with the FIFO
    function bit is_static(int unsigned a);
      case (a)
        A_CTRL, A_THRESH, A_CONFIG, A_STD_ID, A_STD_VER, A_STD_PAR, A_STD_CTRL, A_IRQ_ENABLE,
        A_DMA_CTRL, A_EVT_EN, A_EVT_MISS, A_OWNER, 'h3FE, 'h3FF: return 1'b1;
        A_DMA_STAT: return cfg.has_dma == 0;
        default: return 1'b0;
      endcase
    endfunction

    function logic [31:0] static_val(int unsigned a);
      case (a)
        A_THRESH:     return {m_af, m_ae};
        A_CONFIG:     return cfg.exp_config();
        A_STD_ID:     return cfg.exp_std_id();
        A_STD_VER:    return 32'h0000_0100;
        A_STD_PAR:    return cfg.exp_std_par();
        A_STD_CTRL:   return {28'd0, m_err_en, 2'b00, m_frz_en};
        A_IRQ_ENABLE: return {25'd0, m_irq_en};
        A_DMA_CTRL:   return m_dma_ctrl();
        default:      return 32'd0;
      endcase
    endfunction

    // Registers that move with the FIFO, compared in the settled state
    function logic [31:0] dynamic_val(int unsigned a);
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

    function void m_event(int unsigned cause);
      m_stk[cause - 3] = 1'b1;
      // the DUT judges overflow against its registered pending bit (start of the cycle)
      if (m_irq_stk_q[cause]) m_irq_ovf[cause] = 1'b1;
      m_irq_stk[cause] = 1'b1;
    endfunction

    function void m_flush();
      q_data.delete();
      q_ecc.delete();
      q_cyc.delete();
      m_arm = 0;
      for (int i = 0; i < 3; i++) nat_dl_v[i] = 1'b0;
      nat_hold_val = '0;
      nat_unc_next = 0;
      nat_skip     = 4;
    endfunction

    function void m_soft_status();
      m_stk       = '0;
      m_corr      = '0;
      m_uncorr    = '0;
      m_irq_stk   = '0;
      m_irq_stk_q = '0;
      m_irq_ovf   = '0;
      m_reg_err   = 1'b0;
      m_dma_stat  = '0;
    endfunction

    // Reset state (called at build and by the tests' reset, bus idle)
    function void m_reset();
      m_flush();
      m_soft_status();
      m_ae       = 16'd0;
      m_af       = 16'(cfg.depth);
      m_err_en   = 1'b1;
      m_frz_en   = 1'b1;
      m_irq_en   = '0;
      m_tx_en    = 1'b0;
      m_rx_en    = 1'b0;
      m_burst    = '0;
      m_tx_wm    = '0;
      m_rx_wm    = '0;
      last_rd    = '0;
      last_npush = -100;
      last_npop  = -100;
      act_s.delete();
      act_e.delete();
      last_end   = -100;
      foreach (dma_act[i]) dma_act[i] = 1'b0;
    endfunction

    function void m_push(logic [63:0] d);
      int cls;
      cls   = (cfg.ecc_en != 0) ? m_arm : 0;
      m_arm = 0;
      d     = d & cfg.mask();
      q_data.push_back((cls == 2) ? (d ^ ((cfg.dw >= 2) ? 64'd3 : 64'd1)) : d);
      q_ecc.push_back(cls);
      q_cyc.push_back(cyc);
      if (q_data.size() == cfg.depth) c_full++;
    endfunction

    function void m_pop(output logic [63:0] d, output int cls);
      d   = q_data.pop_front();
      cls = q_ecc.pop_front();
      void'(q_cyc.pop_front());
    endfunction

    function void m_ecc_event(int cls);
      if (cls == 1) begin
        c_corr++;
        m_event(IRQ_CORR);
        if (m_corr != 16'hFFFF) m_corr++;
      end else if (cls == 2) begin
        c_unc++;
        m_event(IRQ_UNCORR);
        if (m_uncorr != 16'hFFFF) m_uncorr++;
      end
    endfunction

    // ---------------------------------------------------------------------
    // Helpers
    // ---------------------------------------------------------------------
    function void err(string tag, string msg);
      n_fail++;
      `uvm_error(tag, msg)
    endfunction

    function void chk(string what, logic [63:0] got, logic [63:0] exp);
      n_checks++;
      if (got !== exp) err("SCB", $sformatf("%s: got 0x%0h, expected 0x%0h", what, got, exp));
    endfunction

    // Cycle (falling-edge index) of the clock period that ends at the rising edge tp.
    function int cyc_of(realtime tp);
      return cyc - $rtoi((t_neg - (tp - period / 2.0)) / period + 0.5);
    endfunction

    function logic [31:0] wmask(bit [7:0] s);
      logic [31:0] m;
      for (int b = 0; b < 4; b++) m[8 * b +: 8] = {8{s[b]}};
      return m;
    endfunction

    function int unsigned lvl_class();
      if (m_n() == 0) return 0;
      if (m_n() >= cfg.depth) return 2;
      return 1;
    endfunction

    function bit head_ready(int s);
      return (m_n() != 0) && (q_cyc[0] + int'(POP_AGE) <= s);
    endfunction

    // The head cannot have changed during the beat [s, e]
    function bit head_stable(int s);
      if (cfg.bus_side == 1) return last_npop < s - 4;
      if (cfg.bus_side == 2 && m_n() == 0) return last_npush < s - 4;
      return 1'b1;
    endfunction

    // ---------------------------------------------------------------------
    // Bus beats
    // ---------------------------------------------------------------------
    function void bus_write(claude_uvm_bus_item t, int s, int e);
      int unsigned a;
      bit          ok, e_exp;
      logic [31:0] w, m, w1;
      a     = (t.addr >> 2) & 32'h3FF;
      ok    = cfg.map_wr_ok(a);
      e_exp = m_err_en & ~ok;
      n_wr_done++;
      n_checks++;
      if (t.err !== e_exp) begin
        err("SCB", $sformatf("write 0x%03h: error response %0b, expected %0b: %s", a << 2, t.err,
                             e_exp, t.convert2string()));
      end
      if (!ok) begin
        m_reg_err = 1'b1;
        c_err++;
        cov(8, lvl_class());
        return;
      end
      m  = wmask(t.be);
      w  = t.wdata[0][31:0];
      w1 = w & m;
      if (a == A_DATA) begin
        if (m_n() < cfg.depth) begin
          cov(0, lvl_class());
          m_push(t.wdata[0]);
          c_push++;
          `uvm_info("PUSH", $sformatf("cycle %0d (beat %0d..%0d): bus push, %0d entries", cyc, s, e, m_n()), UVM_HIGH)
        end else begin
          cov(1, lvl_class());
          m_event(IRQ_OVF);
          c_ovf++;
        end
        return;
      end
      cov(7, lvl_class());
      case (a)
        A_STATUS: m_stk = m_stk & ~w1[11:8];
        A_CTRL: begin
          if (w1[0]) begin
            m_flush();
            c_clr++;
            last_end = e + 1;                    // the flush request cycle
          end
          // ECC_INJ in the same write as CLEAR is dropped: the flush clears the arm in the
          // edge that would take it (claude_fifo_sync p_inject)
          if (cfg.ecc_en != 0 && !w1[0]) begin
            if (w1[5]) m_arm = 2;
            else if (w1[4] && m_arm == 0) m_arm = 1;
          end
        end
        A_THRESH: begin
          m_ae = (m_ae & ~m[15:0]) | w1[15:0];
          m_af = (m_af & ~m[31:16]) | w1[31:16];
        end
        A_ECC_CNT: if (cfg.ecc_en != 0) begin
          m_corr   = m_corr & ~w1[15:0];
          m_uncorr = m_uncorr & ~w1[31:16];
        end
        A_STD_CTRL: begin
          if (t.be[0]) begin
            m_frz_en = w[0];
            m_err_en = w[3];
          end
          if (t.be[1] && w[8]) begin             // SOFT_RST
            m_flush();
            m_soft_status();
            c_soft++;
            last_end = e + 1;
          end
        end
        A_IRQ_STATUS: m_irq_stk = m_irq_stk & ~(w1[6:0] & IRQ_STICKY);
        A_IRQ_ENABLE: m_irq_en  = (m_irq_en & ~m[6:0]) | w1[6:0];
        A_IRQ_SET:    m_irq_stk = m_irq_stk | (w1[6:0] & IRQ_STICKY);
        A_IRQ_OVF:    m_irq_ovf = m_irq_ovf & ~(w1[6:0] & IRQ_STICKY);
        A_DMA_CTRL: if (cfg.has_dma != 0) begin
          if (t.be[0]) begin
            m_tx_en      = w[0];
            m_rx_en      = w[1];
            m_burst      = w[3:2];
            m_tx_wm[3:0] = w[7:4];
          end
          if (t.be[1]) m_tx_wm[11:4] = w[15:8];
          if (t.be[2]) m_rx_wm[7:0]  = w[23:16];
          if (t.be[3]) m_rx_wm[11:8] = w[27:24];
        end
        A_DMA_STAT: if (cfg.has_dma != 0) m_dma_stat = m_dma_stat & ~w1[1:0];
        A_STD_STAT: if (w1[3]) m_reg_err = 1'b0;
        default: ;
      endcase
    endfunction

    function void bus_read(claude_uvm_bus_item t, int s, int e);
      int unsigned a;
      bit          ok, e_exp, rdy, stb;
      logic [63:0] d, hd, exp_d;
      int          cls;
      a     = (t.addr >> 2) & 32'h3FF;
      d     = t.rdata & cfg.mask();
      ok    = cfg.map_rd_ok(a);
      e_exp = m_err_en & ~ok;
      n_rd_done++;
      last_rd     = d;
      last_rd_err = t.err;
      n_checks++;
      if (t.err !== e_exp) begin
        err("SCB", $sformatf("read 0x%03h: error response %0b, expected %0b: %s", a << 2, t.err,
                             e_exp, t.convert2string()));
      end
      if (!ok) begin
        m_reg_err = 1'b1;
        c_err++;
        cov(8, lvl_class());
        chk($sformatf("error read 0x%03h data", a << 2), d, '0);
        return;
      end
      rdy = head_ready(s);
      stb = head_stable(s);
      hd  = (m_n() != 0) ? q_data[0] : '0;
      if (a == A_DATA) begin
        if (m_frz_en && ctl.dbg_freeze_i === 1'b1) begin       // debug freeze: head, no pop
          c_frz++;
          cov(4, lvl_class());
          if (rdy) chk("freeze DATA read (head)", d, hd);
          else if (m_n() == 0 && stb) chk("freeze DATA read (empty)", d, '0);
          else if (d !== '0 && d !== hd) chk("freeze DATA read (young head)", d, hd);
        end else if (m_n() == 0) begin                          // refused
          cov(3, 0);
          chk("DATA read while empty", d, '0);
          m_event(IRQ_UNF);
          c_unf++;
        end else if (d === hd) begin                                     // accepted
          if (!rdy) c_amb_pop++;
          cov(2, lvl_class());
          m_pop(exp_d, cls);
          m_ecc_event(cls);
          c_pop++;
          if (dma_pop) c_dma++;
          n_checks++;
        end else if (d === '0 && !rdy && !dma_pop) begin       // refused, head not yet there
          c_amb_unf++;
          cov(3, lvl_class());
          m_event(IRQ_UNF);
          c_unf++;
          n_checks++;
        end else begin
          err("SCB", $sformatf("DATA pop: got 0x%0h, expected the head 0x%0h%s (%0d entries, head pushed in cycle %0d, beat %0d..%0d)",
                               d, hd, (rdy || dma_pop) ? "" : " or 0 (refused)", m_n(), q_cyc[0], s, e));
        end
      end else if (a == A_PEEK) begin
        cov(5, lvl_class());
        if (!cfg.has_head()) chk("PEEK without a head (BUS_SIDE 1, FWFT 0)", d, '0);
        else if (rdy && stb) begin
          chk("PEEK", d, hd);
          c_peek++;
        end else if (m_n() == 0 && stb) chk("PEEK while empty", d, '0);
        else if (settled) chk("PEEK (settled)", d, hd);
      end else begin
        cov(6, lvl_class());
        chk($sformatf("read 0x%03h upper bits (D-F9)", a << 2), d >> 32, '0);
        if (is_static(a)) chk($sformatf("read 0x%03h", a << 2), d[31:0], static_val(a));
        else if (settled) chk($sformatf("read 0x%03h (settled)", a << 2), d[31:0], dynamic_val(a));
      end
    endfunction

    // ---------------------------------------------------------------------
    // Per cycle: pins, idle_o, native side
    // ---------------------------------------------------------------------
    function bit pins_busy();
      case (cfg.proto)
        "apb":   return vif.PSEL === 1'b1;
        "ahb":   return vif.HTRANS[1] === 1'b1 || vif.HREADY !== 1'b1;
        "axi4l": return (vif.AWVALID | vif.WVALID | vif.ARVALID | vif.BVALID | vif.RVALID) !== 1'b0;
        default: return vif.CYC === 1'b1 && vif.STB === 1'b1;
      endcase
    endfunction

    function void check_idle();
      bit exp0, exp1, any_dma;
      any_dma = 1'b0;
      for (int k = 1; k <= int'(IDLE_WIN); k++) any_dma |= dma_act[(cyc - k) % 32];
      exp0 = any_dma;
      foreach (act_s[i]) if (act_s[i] >= cyc - int'(IDLE_WIN) && act_e[i] <= cyc - 1) exp0 = 1'b1;
      exp1 = !any_dma && (cyc - last_pin_busy >= 10) && (cyc - last_end >= 9) &&
             (cyc - rst_cyc >= 10);
      if (exp0 && ctl.idle_o === 1'b1) err("IDLE", "idle_o high within 8 cycles of a regfile access or DMA activity");
      if (exp1 && ctl.idle_o !== 1'b1) err("IDLE", "idle_o low after 10 quiet cycles");
      n_checks++;
    endfunction

    function void cycle_checks();
      logic [63:0] rd;
      rd = ctl.fifo_rd_data;
      if ((^{ctl.fifo_full, ctl.fifo_empty, ctl.irq_o, ctl.idle_o, ctl.dma_tx_req_o,
             ctl.dma_rx_req_o, ctl.fifo_ecc_uncorr, rd}) === 1'bx) begin
        err("PIN", $sformatf("an output is X: full %b empty %b irq %b idle %b dma %b%b unc %b rd %h",
                             ctl.fifo_full, ctl.fifo_empty, ctl.irq_o, ctl.idle_o,
                             ctl.dma_tx_req_o, ctl.dma_rx_req_o, ctl.fifo_ecc_uncorr, rd));
      end
      if (cfg.bus_side != 1 && (rd !== '0 || ctl.fifo_ecc_uncorr !== 1'b0))
        err("PIN", "native read outputs not 0 with BUS_SIDE != 1");
      if (cfg.ecc_en == 0 && ctl.fifo_ecc_uncorr !== 1'b0) err("PIN", "fifo_ecc_uncorr with ECC_EN 0");
      if (cfg.bus_side != 0 && ctl.idle_o !== 1'b0) err("PIN", "idle_o with a native port (BUS_SIDE != 0)");
      if ((cfg.has_dma == 0 || cfg.bus_side == 2) && ctl.dma_tx_req_o !== 1'b0) err("PIN", "dma_tx_req_o not 0");
      if ((cfg.has_dma == 0 || cfg.bus_side == 1) && ctl.dma_rx_req_o !== 1'b0) err("PIN", "dma_rx_req_o not 0");
      // DMA pins count as activity with HAS_DMA 1 only (HAS_DMA 0: the acks are ignored)
      dma_act[cyc % 32] = (cfg.has_dma != 0) &&
                          (ctl.dma_tx_req_o === 1'b1 || ctl.dma_rx_req_o === 1'b1 ||
                           ctl.dma_tx_ack_i === 1'b1 || ctl.dma_rx_ack_i === 1'b1);
      if (pins_busy()) last_pin_busy = cyc;
      if (cfg.bus_side == 0) check_idle();
      if (ctl.idle_o === 1'b1) c_idle++;
      if (ctl.irq_o === 1'b1) c_irq++;
    endfunction

    function void native_cycle(nat_smp_t ns);
      logic [63:0] d, rd;
      int          cls;
      rd = ns.rd_data & cfg.mask();
      // native write side (BUS_SIDE 2): accepted at the coming edge unless full
      if (cfg.bus_side == 2 && ns.wr_en === 1'b1) begin
        last_npush = ns.cyc;
        if (ns.full === 1'b1) begin
          m_event(IRQ_OVF);
          c_ovf++;
        end else begin
          m_push(ns.wr_data);
          c_npush++;
        end
      end
      if (cfg.bus_side != 1) return;
      // native read side (BUS_SIDE 1)
      if (nat_skip != 0) nat_skip--;
      if (cfg.fwft != 0) begin
        if (nat_skip == 0) begin
          n_checks++;
          if (ns.empty === 1'b0) begin
            if (m_n() == 0) err("NAT", "fifo_empty low with an empty model");
            else chk("native head (FWFT 1)", rd, q_data[0]);
          end else begin
            chk("native rd_data while empty (FWFT 1)", rd, '0);
          end
          if (cfg.ecc_en != 0 && ns.ecc_uncorr !== (nat_unc_next == 2))
            err("NAT", $sformatf("fifo_ecc_uncorr %b, expected %0b", ns.ecc_uncorr, nat_unc_next == 2));
        end
        m_ecc_event(nat_unc_next);
        nat_unc_next = 0;
      end else begin
        if (nat_dl_v[0]) begin
          nat_hold_val = nat_dl_data[0];
          m_ecc_event(nat_dl_ecc[0]);
          if (nat_skip == 0) begin
            chk("native rd_data (FWFT 0)", rd, nat_dl_data[0]);
            if (cfg.ecc_en != 0 && ns.ecc_uncorr !== (nat_dl_ecc[0] == 2))
              err("NAT", $sformatf("fifo_ecc_uncorr %b, expected %0b", ns.ecc_uncorr, nat_dl_ecc[0] == 2));
          end
        end else if (nat_skip == 0) begin
          chk("native rd_data held (FWFT 0)", rd, nat_hold_val);
          if (ns.ecc_uncorr !== 1'b0) err("NAT", "fifo_ecc_uncorr without a delivery");
        end
        for (int i = 0; i < 2; i++) begin
          nat_dl_v[i]    = nat_dl_v[i + 1];
          nat_dl_data[i] = nat_dl_data[i + 1];
          nat_dl_ecc[i]  = nat_dl_ecc[i + 1];
        end
        nat_dl_v[2] = 1'b0;
      end
      if (ns.rd_en === 1'b1) begin
        last_npop = ns.cyc;
        if (ns.empty === 1'b1) begin
          m_event(IRQ_UNF);
          c_unf++;
        end else if (m_n() == 0) begin
          err("NAT", "native pop accepted with an empty model");
        end else begin
          m_pop(d, cls);
          c_npop++;
          `uvm_info("NAT", $sformatf("cycle %0d: native pop 0x%0h (ECC class %0d), %0d left", cyc, d, cls, m_n()), UVM_HIGH)
          if (cfg.fwft != 0) begin
            nat_unc_next = cls;
          end else begin
            nat_dl_v[cfg.rl() - 1]    = 1'b1;
            nat_dl_data[cfg.rl() - 1] = d;
            nat_dl_ecc[cfg.rl() - 1]  = cls;
          end
        end
      end
    endfunction

    // Pins that follow the model, compared by the tests in the settled state
    function void check_settled_pins(string what);
      n_settled++;
      chk({what, ": fifo_full"}, ctl.fifo_full, m_n() == cfg.depth);
      chk({what, ": fifo_empty"}, ctl.fifo_empty, m_n() == 0);
      chk({what, ": irq_o"}, ctl.irq_o, |(m_irq_status() & m_irq_en));
      chk({what, ": dma_tx_req_o"}, ctl.dma_tx_req_o, m_tx_req());
      chk({what, ": dma_rx_req_o"}, ctl.dma_rx_req_o, m_rx_req());
    endfunction

    task run_phase(uvm_phase phase);
      claude_uvm_bus_item t;
      realtime            prev;
      int                 s, e;
      cyc           = 0;
      prev          = 0.0;
      period        = 10.0;
      last_pin_busy = -100;
      rst_cyc       = 0;
      forever begin
        @(negedge vif.clk);
        cyc++;
        t_neg = $realtime;
        if (prev > 0.0) period = t_neg - prev;
        prev = t_neg;
        if (ctl.rst_n !== 1'b1) begin
          rst_cyc     = cyc;
          nat_prev.v  = 1'b0;
          while (bus_f.try_get(t)) ;               // beats cut by reset are not checked
          continue;
        end
        while (bus_f.try_get(t)) begin
          s = cyc_of(t.t_start);
          e = cyc_of(t.t_end);
          if (t.we) bus_write(t, s, e);
          else bus_read(t, s, e);
          act_s.push_back(s);
          act_e.push_back(e);
          if (e > last_end) last_end = e;
          if (act_s.size() > 16) begin
            void'(act_s.pop_front());
            void'(act_e.pop_front());
          end
        end
        cycle_checks();
        if (nat_prev.v) native_cycle(nat_prev);
        nat_prev = '{cyc: cyc, v: 1'b1, wr_en: ctl.fifo_wr_en, full: ctl.fifo_full,
                     rd_en: ctl.fifo_rd_en, empty: ctl.fifo_empty,
                     ecc_uncorr: ctl.fifo_ecc_uncorr, wr_data: ctl.fifo_wr_data,
                     rd_data: ctl.fifo_rd_data};
        m_irq_stk_q = m_irq_stk;
      end
    endtask

    // ---------------------------------------------------------------------
    // Coverage gate (fifo_random_test)
    // ---------------------------------------------------------------------
    function int unsigned missing(output string which);
      which = "";
      if (cfg.bus_push() && c_push == 0)              which = {which, " push"};
      if (cfg.bus_pop() && c_pop == 0)                which = {which, " pop"};
      if (c_full == 0)                                which = {which, " full"};
      if (c_ovf == 0)                                 which = {which, " overflow"};
      if (c_unf == 0)                                 which = {which, " underflow"};
      if (c_err == 0)                                 which = {which, " error"};
      if (c_clr == 0)                                 which = {which, " clear"};
      if (c_irq == 0)                                 which = {which, " irq"};
      if (cfg.bus_pop() && c_frz == 0)                which = {which, " freeze"};
      if (cfg.has_head() && c_peek == 0)              which = {which, " peek"};
      if (cfg.bus_side == 2 && c_npush == 0)          which = {which, " native-push"};
      if (cfg.bus_side == 1 && c_npop == 0)           which = {which, " native-pop"};
      if (cfg.ecc_en != 0 && (c_corr == 0 || c_unc == 0)) which = {which, " ecc"};
      if (cfg.bus_side == 0 && c_idle == 0)           which = {which, " idle"};
      for (int k = 0; k < 9; k++)
        for (int l = 0; l < 3; l++)
          if (reachable(k, l) && cov_hit[k][l] == 0)
            which = {which, " ", bin_name(k, l)};
      return (which == "") ? 0 : 1;
    endfunction

    function void report_phase(uvm_phase phase);
      `uvm_info("SCB", $sformatf("%s: %0d writes, %0d reads, %0d checks, %0d settled checks; push %0d pop %0d (young %0d) native push %0d pop %0d full %0d ovf %0d unf %0d (young %0d) err %0d peek %0d freeze %0d clr %0d soft %0d corr %0d unc %0d dma %0d idle %0d irq %0d; coverage %0.1f %%",
                                 cfg.describe(), n_wr_done, n_rd_done, n_checks, n_settled, c_push,
                                 c_pop, c_amb_pop, c_npush, c_npop, c_full, c_ovf, c_unf, c_amb_unf,
                                 c_err, c_peek, c_frz, c_clr, c_soft, c_corr, c_unc, c_dma, c_idle,
                                 c_irq, cg_xfer.get_inst_coverage()), UVM_NONE)
      begin
        int unsigned hit, all;
        cov_count(hit, all);
        $display("SCB: reachable coverage bins %0d/%0d", hit, all);
      end
      // a check that failed more than once is still one check, so PASS never goes negative
      $display("SCB: PASS=%0d FAIL=%0d", (n_checks > n_fail) ? n_checks - n_fail : 0, n_fail);
    endfunction
  endclass : fifo_scoreboard

  // -------------------------------------------------------------------------
  // Native-side driver: random accesses at `rate` % of cycles, never while held; with
  // `respect` only when the flag allows it (else refused accesses too). Inputs the
  // configuration ignores toggle at random.
  // -------------------------------------------------------------------------
  class fifo_native_drv extends uvm_component;
    `uvm_component_utils(fifo_native_drv)

    fifo_cfg                cfg;
    virtual fifo_uvm_ctl_if ctl;
    bit                     hold     = 1'b1;
    int unsigned            rate     = 0;
    bit                     respect  = 1'b1;
    bit                     force_wr = 1'b0;
    bit                     force_rd = 1'b0;
    logic [63:0]            force_data;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function logic [63:0] rnd_data();
      return {$urandom(), $urandom()} | 64'h100;   // never 0 (see the package header)
    endfunction

    task run_phase(uvm_phase phase);
      ctl.fifo_wr_en   = 1'b0;
      ctl.fifo_rd_en   = 1'b0;
      ctl.fifo_wr_data = '0;
      forever begin
        @(posedge ctl.clk);
        if (force_wr || force_rd) begin
          ctl.fifo_wr_en   <= force_wr;
          ctl.fifo_wr_data <= force_data;
          ctl.fifo_rd_en   <= force_rd;
          force_wr = 1'b0;
          force_rd = 1'b0;
        end else if (ctl.rst_n !== 1'b1 || hold || $urandom_range(99, 0) >= rate) begin
          ctl.fifo_wr_en <= 1'b0;
          ctl.fifo_rd_en <= 1'b0;
          if (cfg.bus_side != 2) ctl.fifo_wr_data <= rnd_data();   // ignored input
        end else begin
          if (cfg.bus_side == 2) ctl.fifo_wr_en <= !respect || (ctl.fifo_full !== 1'b1);
          else ctl.fifo_wr_en <= ($urandom_range(1, 0) == 1);       // ignored input
          ctl.fifo_wr_data <= rnd_data();
          if (cfg.bus_side == 1) ctl.fifo_rd_en <= !respect || (ctl.fifo_empty !== 1'b1);
          else ctl.fifo_rd_en <= ($urandom_range(1, 0) == 1);       // ignored input
        end
      end
    endtask
  endclass : fifo_native_drv

  // -------------------------------------------------------------------------
  // Environment
  // -------------------------------------------------------------------------
  class fifo_env extends uvm_env;
    `uvm_component_utils(fifo_env)

    claude_uvm_bus_agent      agt;
    fifo_scoreboard           scb;
    fifo_native_drv           nat;
    claude_uvm_bus_cfg        bcfg;
    fifo_cfg                  cfg;
    virtual claude_uvm_bus_if vif;
    virtual fifo_uvm_ctl_if   ctl;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db #(virtual claude_uvm_bus_if)::get(this, "", "vif", vif) ||
          !uvm_config_db #(virtual fifo_uvm_ctl_if)::get(this, "", "fifo_ctl", ctl)) begin
        `uvm_fatal("ENV", "virtual interfaces not set")
      end
      cfg = fifo_cfg::type_id::create("cfg");
      void'(uvm_config_db #(string)::get(this, "", "PROTO", cfg.proto));
      void'(uvm_config_db #(int unsigned)::get(this, "", "DATA_W", cfg.dw));
      void'(uvm_config_db #(int unsigned)::get(this, "", "DEPTH", cfg.depth));
      void'(uvm_config_db #(int unsigned)::get(this, "", "BUS_SIDE", cfg.bus_side));
      void'(uvm_config_db #(int unsigned)::get(this, "", "FWFT", cfg.fwft));
      void'(uvm_config_db #(int unsigned)::get(this, "", "MEM_STYLE", cfg.mem_style));
      void'(uvm_config_db #(int unsigned)::get(this, "", "ECC_EN", cfg.ecc_en));
      void'(uvm_config_db #(int unsigned)::get(this, "", "HAS_DMA", cfg.has_dma));
      bcfg        = claude_uvm_bus_cfg::type_id::create("bcfg");
      bcfg.proto  = cfg.proto;
      bcfg.width  = '{cfg.dw, cfg.dw};
      bcfg.stride = '{4, 4};          // word address = ADDR[11:2] at every DATA_W
      uvm_config_db #(claude_uvm_bus_cfg)::set(this, "*", "cfg", bcfg);
      // AXI4-Lite, bus pushes against a native reader (BUS_SIDE 1): BREADY always high. The
      // bridge writes the regfile one cycle before BVALID and the monitor reports the write at
      // the B handshake, so a withheld BREADY would let the native side pop a push the
      // scoreboard has not seen yet (no fixed lag covers a random stall). B back-pressure is
      // verified by the claude_axi4l_if_err UVM; BUS_SIDE 0 / 2 keep the random BREADY.
      if (cfg.proto == "axi4l" && cfg.bus_side == 1)
        uvm_config_db #(int unsigned)::set(this, "agt.*", "ready_pct", 100);
      agt =claude_uvm_bus_agent::type_id::create("agt", this);
      scb = fifo_scoreboard::type_id::create("scb", this);
      nat = fifo_native_drv::type_id::create("nat", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      agt.mon.ap.connect(scb.bus_f.analysis_export);
      scb.cfg = cfg;
      scb.vif = vif;
      scb.ctl = ctl;
      nat.cfg = cfg;
      nat.ctl = ctl;
      scb.m_reset();
    endfunction
  endclass : fifo_env

  // -------------------------------------------------------------------------
  // Sequence: one bus transfer (the tests issue them one by one; the driver takes each item
  // at once, so AHB / AXI still pipeline consecutive transfers)
  // -------------------------------------------------------------------------
  class fifo_xfer_seq extends uvm_sequence #(claude_uvm_bus_item);
    `uvm_object_utils(fifo_xfer_seq)

    fifo_cfg     cfg;
    bit          we;
    int unsigned word;
    logic [63:0] data;
    bit [7:0]    strb;
    int unsigned idle;

    function new(string name = "fifo_xfer_seq");
      super.new(name);
    endfunction

    task body();
      claude_uvm_bus_item it;
      it = claude_uvm_bus_item::type_id::create("it");
      start_item(it);
      it.we       = we;
      it.addr     = 32'(word) << 2;
      it.size     = cfg.max_size();
      it.max_size = cfg.max_size();
      it.strb     = we ? strb : 8'h00;
      it.kind     = BurstSingle;
      it.beats    = 1;
      it.wdata    = new [1];
      it.busy     = new [1];
      it.wdata[0] = data;
      it.busy[0]  = 0;
      it.idle     = idle;
      finish_item(it);
    endtask
  endclass : fifo_xfer_seq

  // -------------------------------------------------------------------------
  // Tests
  // -------------------------------------------------------------------------
  class fifo_base_test extends uvm_test;
    `uvm_component_utils(fifo_base_test)

    fifo_env     env;
    int unsigned max_idle = 0;    // idle cycles before a transfer: 0 .. max_idle

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      // Stop after a bounded number of errors: a broken DUT (mutant) can
      // otherwise flood the log until the runner's timeout.
      uvm_report_server::get_server().set_max_quit_count(20);
      env = fifo_env::type_id::create("env", this);
    endfunction

    function fifo_cfg cfg();
      return env.cfg;
    endfunction

    function fifo_scoreboard scb();
      return env.scb;
    endfunction

    function logic [63:0] rnd_data();
      return env.nat.rnd_data();
    endfunction

    task clocks(int unsigned n);
      repeat (n) @(posedge env.vif.clk);
    endtask

    // ---- bus access -------------------------------------------------------
    task xfer(bit we, int unsigned word, logic [63:0] data, bit [7:0] strb);
      fifo_xfer_seq seq;
      seq      = fifo_xfer_seq::type_id::create("xfer");
      seq.cfg  = env.cfg;
      seq.we   = we;
      seq.word = word;
      seq.data = data;
      seq.strb = strb;
      seq.idle = (max_idle == 0) ? 0 : $urandom_range(max_idle, 0);
      seq.start(env.agt.sqr);
    endtask

    task wr(int unsigned word, logic [31:0] v, bit [7:0] strb = 8'hFF);
      xfer(1'b1, word, 64'(v), strb & cfg().all_strb());
    endtask

    task rd(int unsigned word);
      xfer(1'b0, word, '0, 8'h00);
    endtask

    // Bus idle and every beat seen by the scoreboard
    task bus_flush();
      env.agt.sqr.wait_idle();
      clocks(2);
    endtask

    task rd_now(int unsigned word, output logic [63:0] v);
      rd(word);
      bus_flush();
      v = scb().last_rd;
    endtask

    // A control write with the bus idle and the native side held before and after (see the
    // package header): its order against FIFO events is then exact. (An AXI write takes
    // effect before its response, so the completion alone cannot order it against a native
    // event of the same edge, e.g. a W1C and a set: set wins in the DUT.)
    task wr_ctl(int unsigned word, logic [31:0] v, bit [7:0] strb = 8'hFF);
      bit was_held;
      was_held = env.nat.hold;
      bus_flush();
      if (!was_held) native_hold();
      wr(word, v, strb);
      bus_flush();
      if (!was_held) env.nat.hold = 1'b0;
    endtask

    // ---- native side ------------------------------------------------------
    task native_hold();
      env.nat.hold = 1'b1;
      clocks(3 + cfg().rl());
    endtask

    task native_run(int unsigned rate, bit respect);
      env.nat.rate    = rate;
      env.nat.respect = respect;
      env.nat.hold    = (cfg().bus_side == 0);
    endtask

    task native_push(logic [63:0] d);
      env.nat.force_data = d;
      env.nat.force_wr   = 1'b1;
      wait (env.nat.force_wr == 1'b0);
      clocks(2);
    endtask

    task native_pop();
      env.nat.force_rd = 1'b1;
      wait (env.nat.force_rd == 1'b0);
      clocks(2);
    endtask

    // ---- FIFO operations --------------------------------------------------
    // Push from the bus; holds the native reader when the outcome would depend on the cycle
    // of a native pop.
    task bus_push(logic [63:0] d);
      if (cfg().bus_side == 1 && !env.nat.hold && scb().m_n() + 4 >= cfg().depth) begin
        native_hold();
        xfer(1'b1, A_DATA, d, cfg().all_strb());
        bus_flush();
        env.nat.hold = 1'b0;
      end else begin
        xfer(1'b1, A_DATA, d, cfg().all_strb());
      end
    endtask

    // One entry in, from whichever side pushes (native side: held, forced)
    task push_one(logic [63:0] d);
      if (cfg().bus_push()) begin
        xfer(1'b1, A_DATA, d, cfg().all_strb());
        bus_flush();
      end else begin
        native_push(d);
      end
    endtask

    // One entry out, from whichever side pops; waits until the head is at the read port
    task pop_one();
      bus_flush();
      if (cfg().bus_pop()) begin
        clocks(POP_AGE);
        rd(A_DATA);
        bus_flush();
      end else begin
        clocks(POP_AGE);
        native_pop();
        clocks(cfg().rl() + 1);
      end
    endtask

    // ---- settled check ----------------------------------------------------
    task settle_check(string what);
      logic [63:0] v;
      bit          was_held;
      was_held = env.nat.hold;
      bus_flush();
      native_hold();
      clocks(SETTLE);
      scb().check_settled_pins(what);
      scb().settled = 1'b1;
      rd(A_STATUS);
      rd(A_LEVEL);
      rd(A_IRQ_STATUS);
      rd(A_IRQ_OVF);
      rd(A_ECC_CNT);
      rd(A_STD_STAT);
      rd(A_DMA_STAT);
      rd(A_PEEK);
      bus_flush();
      scb().settled = 1'b0;
      if (!was_held) env.nat.hold = 1'b0;
    endtask

    // Reset with the bus idle (the agent does not restart a transfer cut by reset)
    task do_reset();
      native_hold();
      bus_flush();
      env.ctl.dbg_freeze_i <= 1'b0;
      env.ctl.rst_req      <= 1'b1;
      clocks(3);
      scb().m_reset();
      env.ctl.rst_req <= 1'b0;
      clocks(3);
    endtask

    virtual task body();
    endtask

    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      wait (env.ctl.rst_n === 1'b1);
      clocks(3);
      `uvm_info("TEST", cfg().describe(), UVM_NONE)
      body();
      settle_check("end of test");
      phase.drop_objection(this);
    endtask

    function void check_phase(uvm_phase phase);
      if (scb().n_checks == 0) `uvm_error("SCB", "nothing checked")
    endfunction

    function void report_phase(uvm_phase phase);
      uvm_report_server srv;
      int unsigned      n_bad;
      srv   = uvm_report_server::get_server();
      n_bad = srv.get_severity_count(UVM_ERROR) + srv.get_severity_count(UVM_FATAL);
      if (n_bad == 0) $display("TEST PASSED: %s", get_type_name());
      else            $display("TEST FAILED: %s (%0d errors)", get_type_name(), n_bad);
    endfunction
  endclass : fifo_base_test

  // Random traffic in rounds (as the directed test_random, with the agent's timing)
  class fifo_random_test extends fifo_base_test;
    `uvm_component_utils(fifo_random_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task restart_native();
      if (cfg().bus_side != 0) native_run($urandom_range(90, 10), $urandom_range(1, 0) == 1);
    endtask

    task body();
      int unsigned bias;
      for (int r = 0; r < 6; r++) begin
        max_idle = r % 3;
        // fill-biased and drain-biased rounds
        bias = (r % 2 == 0) ? 70 : 30;
        wr_ctl(A_IRQ_ENABLE, $urandom());
        wr_ctl(A_STD_CTRL, {28'd0, 1'(r != 3), 2'b00, 1'(r != 5)}, 8'h01);   // ERR_EN, DBG_FREEZE_EN
        restart_native();
        for (int i = 0; i < 300; i++) begin
          int unsigned op;
          op = $urandom_range(99, 0);
          if (op < 60) begin
            if (cfg().bus_push() && (!cfg().bus_pop() || $urandom_range(99, 0) < bias))
              bus_push(rnd_data());
            else if (cfg().bus_pop()) rd(A_DATA);
            else bus_push(rnd_data());
          end else if (op < 68) begin
            rd($urandom_range(A_ECC_CNT, A_STATUS));
          end else if (op < 71) begin
            rd($urandom_range(A_STD_STAT, A_STD_ID));
          end else if (op < 73) begin
            rd(A_PEEK);
          end else if (op < 75) begin
            if ($urandom_range(1, 0) == 1) rd($urandom_range('h3EF, 'h008));      // unmapped
            else begin                                                            // RO
              int unsigned ro;
              ro = $urandom_range(2, 0);
              wr((ro == 0) ? A_LEVEL : (ro == 1) ? A_PEEK : A_CONFIG, $urandom());
            end
          end else if (op < 78) begin
            wr_ctl(A_THRESH, {16'($urandom_range(cfg().depth + 1, 0)),
                              16'($urandom_range(cfg().depth + 1, 0))});
          end else if (op < 81) begin
            wr_ctl(A_STATUS, $urandom(), 8'($urandom_range(15, 1)));
          end else if (op < 83) begin
            wr_ctl(A_IRQ_STATUS, $urandom());
          end else if (op < 85) begin
            wr_ctl(A_IRQ_SET, $urandom());
          end else if (op < 86) begin
            wr_ctl(A_IRQ_OVF, $urandom());
          end else if (op < 87) begin
            wr_ctl(A_STD_STAT, 32'h8);                                            // REG_ERR W1C
          end else if (op < 88) begin
            native_hold();                                                        // CLEAR
            wr_ctl(A_CTRL, 32'h1);
            clocks(2);
            restart_native();
          end else if (op < 90 && cfg().ecc_en != 0) begin
            native_hold();                                                        // next push errs
            wr_ctl(A_CTRL, ($urandom_range(1, 0) == 1) ? 32'h10 : 32'h20);
            clocks(3);
            if (cfg().bus_push()) bus_push(rnd_data());
            else native_push(rnd_data());
            bus_flush();                                // the push done before the native
            restart_native();                           // side runs again
          end else if (op < 92 && cfg().bus_pop()) begin
            bus_flush();                                                              // freeze reads
            env.ctl.dbg_freeze_i <= 1'b1;
            clocks(1);
            for (int k = 0; k < 3; k++) rd(A_DATA);
            bus_flush();
            env.ctl.dbg_freeze_i <= 1'b0;
            clocks(1);
          end else if (op < 95 && cfg().bus_side != 0) begin
            restart_native();
          end else begin
            bus_flush();
            clocks($urandom_range(12, 0));
          end
          if (i % 60 == 59) begin
            settle_check($sformatf("round %0d op %0d", r, i));
            restart_native();
          end
        end
        settle_check($sformatf("round %0d", r));
        if (r == 2) begin                                                         // SOFT_RST
          native_hold();
          wr_ctl(A_STD_CTRL, 32'h0000_0109, 8'h03);
          settle_check("soft reset");
        end
      end
      max_idle = 0;
      // make sure both ends were reached: fill, overflow, drain, underflow
      native_hold();
      while (scb().m_n() < cfg().depth) push_one(rnd_data());
      push_one(rnd_data());
      settle_check("full");
      level_traffic("full");
      while (scb().m_n() > 0) pop_one();
      pop_one();
      settle_check("empty");
      level_traffic("empty");
    endtask

    // Register, error and debug-freeze accesses at the level the FIFO is held at (native side
    // held): the random rounds rarely leave a native writer's FIFO empty or a native reader's
    // FIFO full, so these coverage bins are made sure of here.
    task level_traffic(string what);
      wr_ctl(A_STD_CTRL, 32'h9, 8'h01);                     // ERR_EN, DBG_FREEZE_EN
      wr_ctl(A_IRQ_ENABLE, $urandom());
      rd(A_STATUS);
      rd(A_STD_ID);
      rd(A_PEEK);
      rd('h100);                                            // unmapped: error
      wr(A_CONFIG, $urandom());                             // read-only: error
      if (cfg().bus_pop()) begin
        bus_flush();
        env.ctl.dbg_freeze_i <= 1'b1;
        clocks(1);
        for (int k = 0; k < 2; k++) rd(A_DATA);             // head (or 0), no pop
        bus_flush();
        env.ctl.dbg_freeze_i <= 1'b0;
        clocks(1);
      end
      settle_check({what, ": register traffic"});
    endtask

    function void check_phase(uvm_phase phase);
      string which;
      super.check_phase(phase);
      if (scb().missing(which) != 0) `uvm_error("COV", $sformatf("never reached:%s", which))
    endfunction
  endclass : fifo_random_test

  // Fill / drain back to back, thresholds at every level
  class fifo_fill_drain_test extends fifo_base_test;
    `uvm_component_utils(fifo_fill_drain_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function bit chk_level(int unsigned lv);
      return cfg().depth <= 20 || lv <= 4 || lv + 4 >= cfg().depth || lv == cfg().depth / 2;
    endfunction

    task body();
      native_hold();
      for (int pass = 0; pass < 2; pass++) begin
        if (pass == 1) begin
          wr_ctl(A_THRESH, {16'(cfg().depth / 2 + 1), 16'(cfg().depth / 3)});
          wr_ctl(A_IRQ_ENABLE, 32'h7F);
        end
        // fill back to back (bus pushes pipelined), then overflow
        if (cfg().bus_push()) begin
          for (int unsigned k = 0; k < cfg().depth + 2; k++)
            xfer(1'b1, A_DATA, rnd_data(), cfg().all_strb());
          bus_flush();
        end else begin
          for (int unsigned k = 0; k < cfg().depth + 2; k++) native_push(rnd_data());
        end
        settle_check($sformatf("pass %0d full", pass));
        // drain one at a time with settled checks
        for (int lv = cfg().depth; lv > 0; lv--) begin
          pop_one();
          if (chk_level(lv - 1)) settle_check($sformatf("pass %0d level %0d", pass, lv - 1));
        end
        pop_one();                                    // underflow
        settle_check($sformatf("pass %0d empty + underflow", pass));
        // fill one at a time with settled checks
        for (int unsigned lv = 1; lv <= cfg().depth; lv++) begin
          push_one(rnd_data());
          if (chk_level(lv)) settle_check($sformatf("pass %0d level %0d", pass, lv));
        end
        // drain back to back
        if (cfg().bus_pop()) begin
          clocks(POP_AGE);
          for (int unsigned k = 0; k < cfg().depth + 1; k++) rd(A_DATA);
          bus_flush();
        end else begin
          for (int unsigned k = 0; k < cfg().depth + 1; k++) native_pop();
          clocks(cfg().rl() + 1);
        end
        settle_check($sformatf("pass %0d drained", pass));
        // STATUS W1C honours the byte strobes: the sticky bits [11:8] (overflow and underflow
        // set above) stay with byte 1's strobe off, then clear with it on
        wr_ctl(A_STATUS, 32'hFFFF_FFFF, 8'h0D);
        settle_check($sformatf("pass %0d STATUS W1C, byte 1 strobe off", pass));
        wr_ctl(A_STATUS, 32'h0F00, 8'h02);
        settle_check($sformatf("pass %0d STATUS W1C, byte 1 strobe on", pass));
        wr_ctl(A_IRQ_STATUS, 32'h7F);
        wr_ctl(A_IRQ_OVF, 32'h7F);
      end
    endtask
  endclass : fifo_fill_drain_test

  // Every register and unmapped words, ERR_EN 1 and 0
  class fifo_access_test extends fifo_base_test;
    `uvm_component_utils(fifo_access_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task sweep();
      // reads of every defined word and a few unmapped ones
      for (int unsigned a = A_STATUS; a <= A_ECC_CNT; a++) rd(a);
      for (int unsigned a = A_STD_ID; a <= 'h3FF; a++) rd(a);
      for (int k = 0; k < 6; k++) rd($urandom_range('h3EF, 'h008));
      rd(A_DATA);                                     // a pop, or (BUS_SIDE 1) an error
      // writes that must be refused: read-only words, unmapped words, DATA without a push
      wr(A_LEVEL, $urandom());
      wr(A_PEEK, $urandom());
      wr(A_CONFIG, $urandom());
      wr(A_STD_ID, $urandom());
      wr(A_STD_VER, $urandom());
      wr(A_STD_PAR, $urandom());
      for (int k = 0; k < 6; k++) wr($urandom_range('h3EF, 'h008), $urandom());
      if (!cfg().bus_push()) wr(A_DATA, $urandom());
      bus_flush();
    endtask

    task body();
      native_hold();
      push_one(rnd_data());
      push_one(rnd_data());
      max_idle = 2;
      sweep();
      settle_check("ERR_EN 1");
      wr_ctl(A_STD_STAT, 32'h8);                      // REG_ERR W1C
      settle_check("REG_ERR cleared");
      wr_ctl(A_STD_CTRL, 32'h1, 8'h01);              // ERR_EN 0, freeze enable kept
      max_idle = 0;
      sweep();
      settle_check("ERR_EN 0");
      wr_ctl(A_STD_STAT, 32'h8, 8'h0E);              // strobe of byte 0 off: no clear
      settle_check("REG_ERR W1C without strobe");
      wr_ctl(A_STD_CTRL, 32'h9, 8'h01);
      wr_ctl(A_STD_STAT, 32'h8);
      settle_check("REG_ERR cleared again");
      // writable registers with partial strobes
      for (int k = 0; k < 8; k++) begin
        wr_ctl(A_THRESH, $urandom(), 8'($urandom_range(15, 1)));
        wr_ctl(A_IRQ_ENABLE, $urandom(), 8'($urandom_range(15, 1)));
        if (cfg().has_dma != 0) wr_ctl(A_DMA_CTRL, $urandom() & 32'h0FFF_FFFC, 8'($urandom_range(15, 1)));
        rd(A_THRESH);
        rd(A_IRQ_ENABLE);
        rd(A_DMA_CTRL);
        bus_flush();
      end
      settle_check("partial strobes");
    endtask
  endclass : fifo_access_test

  // Reset between traffic rounds; every register's reset value
  class fifo_reset_test extends fifo_base_test;
    `uvm_component_utils(fifo_reset_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task body();
      for (int r = 0; r < 3; r++) begin
        wr_ctl(A_THRESH, $urandom());
        wr_ctl(A_IRQ_ENABLE, $urandom());
        wr_ctl(A_IRQ_SET, 32'h78);
        if (cfg().has_dma != 0) wr_ctl(A_DMA_CTRL, 32'h0123_4567);
        wr_ctl(A_STD_CTRL, 32'h0, 8'h01);
        if (cfg().bus_side != 0) native_run(60, 1'b1);
        for (int i = 0; i < 40 + 30 * r; i++) begin
          if (cfg().bus_push() && (!cfg().bus_pop() || $urandom_range(1, 0) == 1)) bus_push(rnd_data());
          else if (cfg().bus_pop()) rd(A_DATA);
        end
        rd($urandom_range('h3EF, 'h008));            // error with ERR_EN 0: REG_ERR only
        settle_check($sformatf("before reset %0d", r));
        do_reset();
        // every register after reset (static ones on every read; the rest settled)
        for (int unsigned a = A_STATUS; a <= A_ECC_CNT; a++) rd(a);
        for (int unsigned a = A_STD_ID; a <= 'h3FF; a++) if (a != A_IRQ_SET) rd(a);
        bus_flush();
        settle_check($sformatf("after reset %0d", r));
      end
    endtask
  endclass : fifo_reset_test

  // DMA requests and acknowledges (port of the directed test_dma)
  class fifo_dma_test extends fifo_base_test;
    `uvm_component_utils(fifo_dma_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task ack(bit tx);
      @(posedge env.vif.clk);
      if (tx) env.ctl.dma_tx_ack_i <= 1'b1;
      else    env.ctl.dma_rx_ack_i <= 1'b1;
      @(posedge env.vif.clk);
      env.ctl.dma_tx_ack_i <= 1'b0;
      env.ctl.dma_rx_ack_i <= 1'b0;
    endtask

    task body();
      int unsigned unit, moved, lv;
      native_hold();
      // acknowledges without a request: DMA_STAT, W1C
      ack(1'b1);
      ack(1'b0);
      if (cfg().has_dma != 0) scb().m_dma_stat = 2'b11;
      settle_check("ack errors");
      wr_ctl(A_DMA_STAT, 32'h3);
      settle_check("ack errors cleared");
      for (int b = 0; b < 4; b++) begin
        unit = 1 << b;
        // odd bursts: watermarks below the unit (the unit is the threshold); even: above
        if (b % 2 != 0) wr_ctl(A_DMA_CTRL, {4'd0, 12'd1, 12'd0, 2'(b), 2'b11});
        else wr_ctl(A_DMA_CTRL, {4'd0, 12'(cfg().depth / 2), 12'(cfg().depth / 3), 2'(b), 2'b11});
        while (scb().m_n() > 0) pop_one();
        for (lv = 0; lv <= cfg().depth; lv++) begin
          if (cfg().depth <= 20 || lv <= 9 || lv + 9 >= cfg().depth || lv == cfg().depth / 2)
            settle_check($sformatf("dma burst %0d level %0d", unit, lv));
          if (lv < cfg().depth) push_one(rnd_data());
        end
      end
      // DMA master: serve requests while the native side runs
      wr_ctl(A_DMA_CTRL, {4'd0, 12'd0, 12'd0, 2'd1, 2'b11});
      while (scb().m_n() > 0) pop_one();
      unit  = 2;
      moved = 0;
      if (cfg().bus_side != 0) native_run(60, 1'b1);
      for (int t = 0; t < 600 && moved < 4 * cfg().depth + 16; t++) begin
        @(negedge env.vif.clk);
        if (env.ctl.dma_rx_req_o === 1'b1) begin
          scb().dma_pop = 1'b1;
          for (int i = 0; i < unit; i++) rd(A_DATA);
          bus_flush();
          scb().dma_pop = 1'b0;
          ack(1'b0);
          moved += unit;
          clocks(2);                                 // the request drops two cycles after
        end else if (env.ctl.dma_tx_req_o === 1'b1) begin
          for (int i = 0; i < unit; i++) bus_push(rnd_data());
          bus_flush();
          ack(1'b1);
          moved += unit;
          clocks(2);
        end
      end
      if (cfg().has_dma != 0 && moved == 0) `uvm_error("DMA", "the DMA master moved no data")
      native_hold();
      while (scb().m_n() > 0) pop_one();
    endtask
  endclass : fifo_dma_test

endpackage : fifo_uvm_pkg
