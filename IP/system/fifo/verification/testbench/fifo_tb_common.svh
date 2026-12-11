// fifo_tb_common.svh - Shared model, scoreboard and native-side driver of the
// tb_fifo_sync_<proto> benches (spec .agents/IP_SPEC_fifo.md v1.2, "Verification plan",
// bus versions).
//
// Included inside each tb_fifo_sync_<proto> module, after its DUT, before its bus driver.
// The bench drives its bus and monitors it; this file holds what is common to the four
// protocols: the register map, a model of the FIFO register IP, the native-side driver
// and checker, the per-cycle checks and the helpers the tests use (verification/tests/).
//
// Required in the including module:
//   parameters DATA_W, DEPTH, BUS_SIDE, FWFT, MEM_STYLE, ECC_EN, HAS_DMA
//   logic clk, rst_n; the DUT's native, side-band, DMA and DFT signals by their port names
//   (fifo_wr_en ... scan_en_i), the inputs driven by this file
// Tasks the bench provides:
//   drv_bus_reset()      bus master outputs to idle
//   drv_write(a, d, s)   issue a write to word address a; returns when the next transfer
//                        may start
//   drv_read(a)          issue a read of word a; same
//   drv_flush()          wait until no transfer is outstanding
// The bench monitor calls, at each sample point (smp_ev) out of reset, in this order:
//   sb_wr(a, d, s, err)  for a write completing in this cycle
//   sb_rd(a, d, err)     for a read completing in this cycle
//   sb_cycle()           last, once per cycle (native side, per-cycle checks)
// A bench whose read response can come later than the cycle after rd_en (AXI4-Lite with
// RREADY back-pressure) calls sb_rd_snap() in the rd_en cycle: the head state is taken
// there (the regfile registers the read data at that edge).
// It sets acc_cyc before sb_wr / sb_rd: the cycle (value of cyc) in which the bridge
// raised the regfile's wr_en / rd_en for that transfer (idle_o checks).
//
// Model timing. The scoreboard updates the model at the sample point (smp_ev) of the cycle in which
// a transfer completes on the bus; for every bridge (claude_<proto>_if_err) that is at most
// half a cycle from the regfile's wr_en / rd_en edge for writes, and at most two cycles
// after rd_en for reads. The native side is updated at the sample point before the edge
// that samples fifo_wr_en / fifo_rd_en, from the flags the DUT shows then. So:
//   - a bus push is accepted iff the model holds fewer than DEPTH entries (exact when
//     nothing else pops, or when the native reader is held near full: bus_push());
//   - a bus pop is accepted iff the head entry was pushed at least POP_AGE cycles before
//     the completion (an entry reaches the read port at most RL + 2 = 4 edges after its
//     write edge, implementation notes v1.1); a pop of an empty model is refused; a pop of
//     a younger entry is a bench error, except for pops of the DMA bench (DMA rule: the
//     request counts only entries that have reached the read port), which must be accepted.
// Register values that change with the FIFO (STATUS, LEVEL, IRQ_STATUS, ...) are checked
// in the settled state (chk_settled(): native side held, SETTLE quiet cycles).

localparam int unsigned STRB_W   = DATA_W / 8;
localparam int unsigned RL       = (ECC_EN != 0) ? 2 : 1;     // native read latency (FWFT 0)
localparam int unsigned POP_AGE  = 6;                          // see header
localparam int unsigned SETTLE   = 10;                         // quiet cycles before a check
localparam int unsigned IDLE_WIN = 8;                          // idle_o after 8 quiet cycles
localparam bit          BUS_PUSH = (BUS_SIDE != 2);
localparam bit          BUS_POP  = (BUS_SIDE != 1);
localparam bit          HAS_HEAD = (BUS_SIDE != 1) || (FWFT != 0);  // PEEK shows the head

// Word addresses (fifo_reg_pkg)
localparam int unsigned A_DATA = 'h000, A_STATUS = 'h001, A_LEVEL = 'h002, A_CTRL = 'h003,
                        A_THRESH = 'h004, A_PEEK = 'h005, A_CONFIG = 'h006, A_ECC_CNT = 'h007;
localparam int unsigned A_STD_ID = 'h3F0, A_STD_VER = 'h3F1, A_STD_PAR = 'h3F2,
                        A_STD_CTRL = 'h3F3, A_IRQ_STATUS = 'h3F4, A_IRQ_ENABLE = 'h3F5,
                        A_IRQ_SET = 'h3F6, A_IRQ_OVF = 'h3F7, A_EVT_EN = 'h3F8,
                        A_EVT_MISS = 'h3F9, A_DMA_CTRL = 'h3FA, A_DMA_STAT = 'h3FB,
                        A_OWNER = 'h3FC, A_STD_STAT = 'h3FD;

// Expected constant registers (IP_SPEC_fifo.md v1.2 notes, D-F10)
localparam logic [31:0] EXP_CONFIG = {10'd0, 1'(ECC_EN), 2'(MEM_STYLE), 1'(FWFT),
                                      2'(BUS_SIDE), 16'(DEPTH)};
localparam logic [31:0] EXP_STD_ID = {16'h0010, 8'd0, 1'(HAS_DMA), 1'(DATA_W == 64),
                                      1'(ECC_EN), 2'(MEM_STYLE), 1'(FWFT), 2'(BUS_SIDE)};
localparam logic [31:0] EXP_STD_VER = 32'h0000_0100;          // 0.1.0
localparam logic [31:0] EXP_STD_PAR = {16'd0, 8'd1, 7'd0, 1'(HAS_DMA)};

// Interrupt causes
localparam int unsigned IRQ_NOT_EMPTY = 0, IRQ_AF = 1, IRQ_AE = 2, IRQ_OVF = 3, IRQ_UNF = 4,
                        IRQ_CORR = 5, IRQ_UNCORR = 6;
localparam logic [6:0]  IRQ_STICKY = 7'h78;

// ---------------------------------------------------------------------------
// Bench state
// ---------------------------------------------------------------------------
int          fails = 0;
int unsigned rng_state = 32'h1234_5678;
int unsigned nrng_state = 32'h0BAD_5EED;                       // native driver's generator
string       cur_test = "none";
int unsigned cyc = 0;                                          // rising edges since start
int unsigned gap_max = 0;                                      // bus idle cycles 0..gap_max
int unsigned bp_max = 0;                                       // response back-pressure

// Model of the FIFO: entries as delivered (corrupted by a 2-bit error), their ECC class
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

// Native side
bit          nat_hold = 1'b1;                                  // driver stops
int unsigned nat_rate = 0;                                     // % of cycles with an access
bit          nat_respect = 1'b1;                               // only access when allowed
logic [DATA_W-1:0] nat_dl_data [3];                            // FWFT 0 delivery line
int          nat_dl_ecc [3];
bit          nat_dl_v [3];
logic [DATA_W-1:0] nat_hold_val = '0;                          // FWFT 0: rd_data held
int          nat_unc_next = 0;                                 // FWFT 1: pulse expected next
int unsigned nat_skip = 0;                                     // cycles without data checks
bit          dma_pop = 1'b0;                                   // pops issued by the DMA bench
bit          nat_force_wr = 1'b0;                              // one native push now
bit          nat_force_rd = 1'b0;                              // one native pop now
logic [DATA_W-1:0] nat_force_data = '0;
bit          tm_q = 1'b0;                                      // test_mode_i last cycle
int unsigned nat_quiet = 0;                                    // cycles with no native access
int unsigned acc_cyc = 0;                                      // set by the bench monitor
bit          snap_v = 1'b0;                                    // sb_rd_snap() taken
bit          snap_ready, snap_stable;
int unsigned snap_n;
logic [DATA_W-1:0] snap_head;
bit          act_hist [32];                                    // cycles that were not quiet

// Coverage-style counters (reported; the enabled features must be non-zero)
int unsigned c_push = 0, c_pop = 0, c_ovf = 0, c_unf = 0, c_npush = 0, c_npop = 0;
int unsigned c_corr = 0, c_unc = 0, c_err = 0, c_peek = 0, c_frz = 0, c_dma = 0;
int unsigned c_clr = 0, c_soft = 0, c_idle = 0, c_full = 0;

// ---------------------------------------------------------------------------
// Utilities
// ---------------------------------------------------------------------------
function automatic int unsigned xorshift(int unsigned x);
  x = x ^ (x << 13);
  x = x ^ (x >> 17);
  x = x ^ (x << 5);
  return x;
endfunction

function automatic int unsigned rnd();
  rng_state = xorshift(rng_state);
  return rng_state;
endfunction

function automatic int unsigned rnd_range(int unsigned n);       // 0 .. n
  return (n == 0) ? 0 : rnd() % (n + 1);
endfunction

function automatic logic [DATA_W-1:0] rnd_data();
  logic [63:0] d;
  d = {rnd(), rnd()};
  return d[DATA_W-1:0];
endfunction

function automatic int unsigned nrnd();
  nrng_state = xorshift(nrng_state);
  return nrng_state;
endfunction

task automatic fail(string msg);
  fails++;
  if (fails <= 20)
    $display("FAIL [%s] %s at %0t", cur_test, msg, $time);
endtask

int fails_at_start = 0;

task automatic t_begin(string name);
  cur_test = name;
  fails_at_start = fails;
  $display("=== %s ===", name);
endtask

task automatic t_end();
  if (fails == fails_at_start) $display("--- %s: ok", cur_test);
  else $display("--- %s: %0d errors", cur_test, fails - fails_at_start);
endtask

task automatic chk32(string what, logic [31:0] got, logic [31:0] exp);
  if (got !== exp)
    fail($sformatf("%s: got %h, expected %h", what, got, exp));
endtask

task automatic chkd(string what, logic [DATA_W-1:0] got, logic [DATA_W-1:0] exp);
  if (got !== exp)
    fail($sformatf("%s: got %h, expected %h", what, got, exp));
endtask

// Drive / sample at posedge + 3 ns (the synthesis IO_DELAY, as the if_err benches)
// Output sample point, 6 ns after the rising edge: the SDC lets outputs settle until
// period - IO_DELAY (40 % output budget, synthesis/designcompiler/synth.tcl), and the
// drivers change inputs 3 ns after the edge (step). The falling edge (5 ns) sampled too
// early for the SDF gate-level runs (SAED90 HRESP at 5.4 ns, 2026-12-10).
event smp_ev;
always @(posedge clk) begin #6; -> smp_ev; end

task automatic step();
  @(posedge clk); #3;
endtask

task automatic steps(int unsigned n);
  repeat (n) step();
endtask

always @(posedge clk) cyc <= cyc + 1;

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

// idle_o in this cycle: the previous IDLE_WIN cycles were quiet (fifo_core g_idle).
function automatic bit m_idle();
  for (int unsigned k = 1; k <= IDLE_WIN; k++)
    if (act_hist[(cyc - k) % 32]) return 1'b0;
  return 1'b1;
endfunction

task automatic sb_wr(int unsigned a, logic [DATA_W-1:0] d, logic [STRB_W-1:0] s, logic err);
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
    return;
  end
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
      if (ECC_EN != 0) begin
        // arms are ORed in the core and the 2-bit error wins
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

task automatic sb_rd(int unsigned a, logic [DATA_W-1:0] d, logic err);
  bit          ok;
  logic [31:0] v;
  logic [DATA_W-1:0] exp_d;
  int          cls;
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
  ok = map_rd_ok(a);
  last_rd = d;
  last_rd_err = err;
  if (err !== (m_err_en & ~ok))
    fail($sformatf("read %03h: error response %b, expected %b", a << 2, err, m_err_en & ~ok));
  if (!ok) begin
    m_reg_err = 1'b1;
    c_err++;
    chkd($sformatf("error read %03h data", a << 2), d, '0);
    return;
  end
  if (a == A_DATA) begin
    if (m_frz_en && dbg_freeze_i) begin           // debug freeze: head, no pop
      c_frz++;
      if (h_ready) chkd("freeze DATA read (head)", d, h_head);
      else if (h_n == 0 && h_stable) chkd("freeze DATA read (empty)", d, '0);
    end else if (m_n() == 0) begin                 // refused pop
      chkd("DATA read while empty", d, '0);
      m_event(IRQ_UNF);
      c_unf++;
    end else if (h_ready || dma_pop) begin         // accepted pop
      m_pop(exp_d, cls);
      m_ecc_event(cls);
      chkd($sformatf("DATA pop (%0d left)", m_n()), d, exp_d);
      c_pop++;
      if (dma_pop) c_dma++;
    end else begin
      fail("bench: DATA read of an entry younger than POP_AGE (outcome undefined)");
    end
  end else if (a == A_PEEK) begin
    if (!HAS_HEAD) chkd("PEEK without a head (BUS_SIDE 1, FWFT 0)", d, '0);
    else if (h_ready && h_stable) begin chkd("PEEK", d, h_head); c_peek++; end
    else if (h_n == 0 && h_stable) chkd("PEEK while empty", d, '0);
  end else begin
    v = 32'(64'(d) >> 32);
    if (v !== 32'd0)
      fail($sformatf("read %03h: upper bits %h, expected 0 (D-F9)", a << 2, d));
    if (is_static(a)) chk32($sformatf("read %03h", a << 2), d[31:0], static_val(a));
  end
endtask

// ---------------------------------------------------------------------------
// Per-cycle checks and native side (sb_cycle: sample point smp_ev, after sb_wr / sb_rd)
// ---------------------------------------------------------------------------
task automatic sb_cycle();
  logic [DATA_W-1:0] d;
  int                cls;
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
  if (BUS_SIDE == 0 && idle_o !== (!tm_q && m_idle()))
    fail($sformatf("idle_o %b, expected %b", idle_o, !tm_q && m_idle()));
  act_hist[(cyc + 12) % 32] = 1'b0;              // forget old cycles
  if ((HAS_DMA == 0 || BUS_SIDE == 2) && dma_tx_req_o !== 1'b0) fail("dma_tx_req_o not 0");
  if ((HAS_DMA == 0 || BUS_SIDE == 1) && dma_rx_req_o !== 1'b0) fail("dma_rx_req_o not 0");
  if (idle_o === 1'b1) c_idle++;
  tm_q = test_mode_i;
  if ((BUS_SIDE == 2 && fifo_wr_en === 1'b1) || (BUS_SIDE == 1 && fifo_rd_en === 1'b1))
    nat_quiet = 0;
  else if (nat_quiet < 100)
    nat_quiet++;

  // native write side (BUS_SIDE 2): accepted at the coming edge unless full
  if (BUS_SIDE == 2 && fifo_wr_en === 1'b1) begin
    if (fifo_full === 1'b1) begin
      m_event(IRQ_OVF);
      c_ovf++;
    end else begin
      m_push(fifo_wr_data);
      c_npush++;
    end
  end

  // native read side (BUS_SIDE 1)
  if (BUS_SIDE == 1) begin
    if (nat_skip != 0) nat_skip--;
    if (FWFT != 0) begin
      // head shown while not empty; uncorrectable pulse the cycle after the pop
      if (nat_skip == 0) begin
        if (fifo_empty === 1'b0) begin
          if (m_n() == 0) fail("fifo_empty low with an empty model");
          else chkd("native head (FWFT 1)", fifo_rd_data, q_data[0]);
        end else begin
          chkd("native rd_data while empty (FWFT 1)", fifo_rd_data, '0);
        end
        if (ECC_EN != 0 && fifo_ecc_uncorr !== (nat_unc_next == 2))
          fail($sformatf("fifo_ecc_uncorr %b, expected %0d", fifo_ecc_uncorr, nat_unc_next == 2));
      end
      m_ecc_event(nat_unc_next);
      nat_unc_next = 0;
    end else begin
      // delivery line: slot 0 is delivered now
      if (nat_dl_v[0]) begin
        nat_hold_val = nat_dl_data[0];
        m_ecc_event(nat_dl_ecc[0]);
        if (nat_skip == 0) begin
          chkd("native rd_data (FWFT 0)", fifo_rd_data, nat_dl_data[0]);
          if (ECC_EN != 0 && fifo_ecc_uncorr !== (nat_dl_ecc[0] == 2))
            fail($sformatf("fifo_ecc_uncorr %b, expected %0d", fifo_ecc_uncorr,
                           nat_dl_ecc[0] == 2));
        end
      end else if (nat_skip == 0) begin
        chkd("native rd_data held (FWFT 0)", fifo_rd_data, nat_hold_val);
        if (fifo_ecc_uncorr !== 1'b0) fail("fifo_ecc_uncorr without a delivery");
      end
      for (int i = 0; i < 2; i++) begin
        nat_dl_v[i]    = nat_dl_v[i + 1];
        nat_dl_data[i] = nat_dl_data[i + 1];
        nat_dl_ecc[i]  = nat_dl_ecc[i + 1];
      end
      nat_dl_v[2] = 1'b0;
    end
    if (fifo_rd_en === 1'b1) begin
      if (fifo_empty === 1'b1) begin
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
  m_irq_stk_q = m_irq_stk;   // last: next cycle's registered state
endtask

// Native driver: at posedge + 3 ns, random accesses at nat_rate %, never while held;
// with nat_respect only when the flag allows it (else also refused accesses).
initial begin : p_native
  fifo_wr_en = 1'b0; fifo_wr_data = '0; fifo_rd_en = 1'b0;
  forever begin
    step();
    if (nat_force_wr || nat_force_rd) begin       // one access requested by a test
      fifo_wr_en   = nat_force_wr;
      fifo_wr_data = nat_force_data;
      fifo_rd_en   = nat_force_rd;
      nat_force_wr = 1'b0;
      nat_force_rd = 1'b0;
    end else if (rst_n !== 1'b1 || nat_hold || (nrnd() % 100) >= nat_rate) begin
      fifo_wr_en = 1'b0;
      fifo_rd_en = 1'b0;
      if (BUS_SIDE != 2) fifo_wr_data = DATA_W'({nrnd(), nrnd()});  // ignored input
    end else begin
      if (BUS_SIDE == 2) begin
        fifo_wr_en   = !nat_respect || (fifo_full !== 1'b1);
        fifo_wr_data = DATA_W'({nrnd(), nrnd()});
      end else begin
        fifo_wr_en   = 1'(nrnd());                                   // ignored input
        fifo_wr_data = DATA_W'({nrnd(), nrnd()});
      end
      if (BUS_SIDE == 1) fifo_rd_en = !nat_respect || (fifo_empty !== 1'b1);
      else fifo_rd_en = 1'(nrnd());                                    // ignored input
    end
  end
end

// Hold the native side and let accesses in flight complete.
task automatic native_hold();
  nat_hold = 1'b1;
  steps(2 + RL);                                 // incl. the delivery of the last pop
endtask

task automatic native_run(int unsigned rate, bit respect);
  nat_rate    = rate;
  nat_respect = respect;
  nat_hold    = 1'b0;
endtask

// ---------------------------------------------------------------------------
// Helpers for the tests
// ---------------------------------------------------------------------------
task automatic do_reset();
  step();
  rst_n = 1'b0;
  drv_bus_reset();
  steps(3);
  m_reset();
  rst_n = 1'b1;
  foreach (act_hist[i]) act_hist[i] = 1'b0;
  mark_act(cyc - 1);                             // this cycle is the first quiet one
  step();
endtask

task automatic wr32(int unsigned a, logic [31:0] v);
  drv_write(a, DATA_W'(v), '1);
endtask

task automatic rd_now(int unsigned a, output logic [DATA_W-1:0] d);
  drv_read(a);
  drv_flush();
  d = last_rd;
endtask

// Read a register and compare [31:0] (the scoreboard has checked the response).
task automatic rd_chk(int unsigned a, logic [31:0] exp, string what);
  drv_read(a);
  drv_flush();
  chk32(what, last_rd[31:0], exp);
endtask

// Push from the bus (BUS_SIDE 0 / 1); holds the native reader when the outcome would
// depend on the cycle of a native pop.
task automatic bus_push(logic [DATA_W-1:0] d);
  if (BUS_SIDE == 1 && !nat_hold && m_n() + 2 >= DEPTH) begin
    native_hold();
    drv_write(A_DATA, d, '1);
    drv_flush();
    nat_hold = 1'b0;
  end else begin
    drv_write(A_DATA, d, '1);
  end
endtask

// Pop from the bus (BUS_SIDE 0 / 2): waits until the head is old enough; with an empty
// model, holds the native writer first (a refused pop).
task automatic bus_pop();
  int unsigned n;
  drv_flush();
  if (m_n() == 0 && BUS_SIDE == 2 && !nat_hold) begin
    native_hold();
    if (m_n() == 0) begin
      drv_read(A_DATA);                          // refused
      drv_flush();
      nat_hold = 1'b0;
      return;
    end
    nat_hold = 1'b0;
  end
  n = 0;
  while (m_n() != 0 && !head_ready() && n < 20) begin
    step();
    n++;
  end
  drv_read(A_DATA);
endtask

// One native access, whatever the flags say (refused when full / empty).
task automatic native_push(logic [DATA_W-1:0] d);
  nat_force_data = d;
  nat_force_wr = 1'b1;
  wait (nat_force_wr == 1'b0);
  step();
endtask

task automatic native_pop();
  nat_force_rd = 1'b1;
  wait (nat_force_rd == 1'b0);
  step();
endtask

// Settled state: native side held, quiet cycles, then every register and pin that
// follows the FIFO against the model.
task automatic chk_settled(string what);
  logic [DATA_W-1:0] d;
  bit was_held;
  was_held = nat_hold;
  drv_flush();
  native_hold();
  steps(SETTLE);
  chk32({what, ": fifo_full"}, 32'(fifo_full), 32'(m_n() == DEPTH));
  chk32({what, ": fifo_empty"}, 32'(fifo_empty), 32'(m_n() == 0));
  chk32({what, ": irq_o"}, 32'(irq_o), 32'(|(m_irq_status() & m_irq_en)));
  chk32({what, ": dma_tx_req_o"}, 32'(dma_tx_req_o), 32'(m_tx_req()));
  chk32({what, ": dma_rx_req_o"}, 32'(dma_rx_req_o), 32'(m_rx_req()));
  rd_chk(A_STATUS, m_status(), {what, ": STATUS"});
  rd_chk(A_LEVEL, 32'(m_n()), {what, ": LEVEL"});
  rd_chk(A_IRQ_STATUS, {25'd0, m_irq_status()}, {what, ": IRQ_STATUS"});
  rd_chk(A_IRQ_OVF, {25'd0, m_irq_ovf}, {what, ": IRQ_OVF"});
  rd_chk(A_ECC_CNT, {m_uncorr, m_corr}, {what, ": ECC_CNT"});
  rd_chk(A_STD_STAT, {28'd0, m_reg_err, 3'b000}, {what, ": STD_STAT"});
  rd_chk(A_DMA_STAT, (HAS_DMA != 0) ? {16'(m_n()), 14'd0, m_dma_stat} : 32'd0,
         {what, ": DMA_STAT"});
  rd_now(A_PEEK, d);           // checked by the scoreboard
  if (!was_held) nat_hold = 1'b0;
endtask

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

// ---------------------------------------------------------------------------
// Test sequence (tests in verification/tests/, included by the bench)
// ---------------------------------------------------------------------------
task automatic run_all_tests();
  m_reset();
  test_reset();
  test_rw();
  test_access_err();
  test_strobe();
  test_back2back();
  test_fill_drain();
  test_thresholds();
  test_clear_soft();
  test_peek_freeze();
  if (ECC_EN != 0) test_ecc();
  test_native();
  test_irq();
  test_idle();
  if (HAS_DMA != 0) test_dma();
  for (int s = 1; s <= 3; s++) test_random(s, 400);
  test_reset_mid();
  report_counters();
endtask
