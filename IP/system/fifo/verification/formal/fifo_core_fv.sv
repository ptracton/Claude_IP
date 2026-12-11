// fifo_core_fv.sv - formal checker for fifo_core (FIFO register IP, fifo_sync_<proto>).
// Spec: .agents/IP_SPEC_fifo.md v1.2 ("Bus versions", "Implementation notes v1.2"),
// .agents/IP_SPEC_sideband.md (idle_o, DMA). Step rules: .agents/formal.md.
//
// Ports only (every port an input), so the same file is
//   - bound into fifo_core (SV module or VHDL entity) by the VC Formal flow (vcf/), and
//   - instantiated in the SymbiYosys flat wrappers that formal_fifo.py generates.
// Immediate assertions in clocked blocks only: the open-source Yosys front end has no
// concurrent SVA. Every input of fifo_core is free except for three assumptions (m_*) about
// the regfile side, which fifo_regfile_fv asserts as guarantees (a_g_*), so both flows
// discharge them: a push or pop strobe comes with bus_act; the configuration inputs
// (thresholds, DMA_CTRL fields) change only at the edge after a bus access; clr_req and
// ecc_inj pulse only the cycle after a bus access. Only a_idle_hold needs them (on a free
// core input a push without bus_act would change the FIFO while idle_o = 1).
//
// claude_fifo_sync (storage, ordering, ECC) is signed off with its own harness; this
// checker states what fifo_core adds and the FIFO behaviour seen at its ports:
//   a_level / a_full / a_empty0 / a_empty_eq / a_not_both
//                     own fill counter: accepted pushes - accepted pops since reset or
//                     flush, from the routed strobes (BUS_SIDE) and the flush gated by
//                     test_mode_i; full = level == DEPTH; level 0 -> empty; without a
//                     prefetch stage empty = (level == 0); full and empty never together
//                     (claude_fifo_sync rejects DEPTH < 2 + RL with a prefetch stage)
//   a_ovf / a_unf     overflow / underflow pulses = refused push / pop (not during a flush)
//   a_almost_*        almost flags = registered level compared with the clipped thresholds
//   a_order_*         tracked entry (sequence number `pick`, a free constant): the entry
//                     pushed with that number comes back bit for bit at the pop with that
//                     number (head_data / fifo_rd_data, FWFT 0: RL cycles later) unless a
//                     2-bit error was injected into it; with a_level: order, no loss, no
//                     duplicate, and the BUS_SIDE data routing
//   a_ecc_flags       the delivery of the tracked entry pulses ev_ecc_uncorr (and, with
//                     BUS_SIDE 1, fifo_ecc_uncorr) exactly when it was 2-bit injected and
//                     ev_ecc_corr exactly when it was 1-bit injected
//   a_unused_*        outputs a configuration does not use are 0 (native read side with
//                     BUS_SIDE 0 / 2, head with BUS_SIDE 1 FWFT 0, DMA with HAS_DMA 0,
//                     idle_o with BUS_SIDE 1 / 2, ECC events with ECC_EN 0)
//   a_dma_*           DMA requests (registered): TX = TX_EN & free >= max(unit, TX_WM),
//                     RX = RX_EN & ready >= max(unit, RX_WM), ready = level minus the
//                     accepted pushes of the last 4 cycles; ack errors = ack with no request
//                     outstanding (IP README "DMA")
//   a_idle_def        idle_o = 8 quiet cycles in a row, 0 in test mode (BUS_SIDE 0)
//   a_idle_hold       sideband rule: idle_o = 1 and no input active -> no output that
//                     depends on state changes at the next edge (so gating the clock is safe)
//   covers            full, overflow, underflow, tracked delivery, flush with data, DMA
//                     requests and ack errors, idle_o, ECC corrected / uncorrectable

module fifo_core_fv #(
  parameter int unsigned DATA_W    = 32,
  parameter int unsigned DEPTH     = 4,
  parameter int unsigned BUS_SIDE  = 0,
  parameter int unsigned FWFT      = 0,
  parameter int unsigned MEM_STYLE = 0,
  parameter int unsigned ECC_EN    = 0,
  parameter int unsigned HAS_DMA   = 0
) (
  input  logic              clk,
  input  logic              rst_n,
  input  logic              bus_push,
  input  logic [DATA_W-1:0] bus_push_data,
  input  logic              bus_pop,
  input  logic              bus_act,
  input  logic              clr_req,
  input  logic [15:0]       af_thresh,
  input  logic [15:0]       ae_thresh,
  input  logic [1:0]        ecc_inj,
  input  logic              dma_tx_en,
  input  logic              dma_rx_en,
  input  logic [1:0]        dma_burst,
  input  logic [11:0]       dma_tx_wm,
  input  logic [11:0]       dma_rx_wm,
  input  logic [DATA_W-1:0] head_data,
  input  logic              st_empty,
  input  logic              st_full,
  input  logic              st_almost_empty,
  input  logic              st_almost_full,
  input  logic [15:0]       st_level,
  input  logic              ev_overflow,
  input  logic              ev_underflow,
  input  logic              ev_ecc_corr,
  input  logic              ev_ecc_uncorr,
  input  logic              ev_tx_ack_err,
  input  logic              ev_rx_ack_err,
  input  logic              fifo_wr_en,
  input  logic [DATA_W-1:0] fifo_wr_data,
  input  logic              fifo_full,
  input  logic              fifo_rd_en,
  input  logic [DATA_W-1:0] fifo_rd_data,
  input  logic              fifo_empty,
  input  logic              fifo_ecc_uncorr,
  input  logic              idle_o,
  input  logic              dma_tx_req_o,
  input  logic              dma_tx_ack_i,
  input  logic              dma_rx_req_o,
  input  logic              dma_rx_ack_i,
  input  logic              test_mode_i,
  input  logic              scan_en_i
);

  localparam int unsigned CoreFwft = (BUS_SIDE == 1) ? FWFT : 1;   // as fifo_core
  localparam int unsigned RL       = 1 + ECC_EN;                    // claude_fifo_sync
  localparam bit          Direct   = (MEM_STYLE == 0) && (ECC_EN == 0);
  localparam bit          Pref     = (CoreFwft != 0) && !Direct;     // prefetch stage
  localparam logic [16:0] Depth17  = 17'(DEPTH);
  localparam int unsigned SQ       = 4;                              // sequence-number bits

  if (DEPTH + RL + 1 >= 2 ** SQ) begin : g_sq_check
    $error("fifo_core_fv: DEPTH + RL too large for %0d-bit sequence numbers", SQ);
  end

  // ---------------------------------------------------------------------------------------
  // Check enable: after a reset has been seen, outside reset
  // ---------------------------------------------------------------------------------------
  logic seen_q;
  always @(posedge clk) begin
    if (!rst_n) seen_q <= 1'b1;
  end
  wire chk = rst_n && (seen_q === 1'b1);

  // ---------------------------------------------------------------------------------------
  // Assumptions on the regfile side (guaranteed by fifo_regfile_fv, a_g_*)
  // ---------------------------------------------------------------------------------------
  wire [59:0] cfg_all = {af_thresh, ae_thresh, dma_tx_en, dma_rx_en, dma_burst, dma_tx_wm,
                         dma_rx_wm};
  logic [59:0] cfg_prev_q;
  logic        act_prev_q;
  always @(posedge clk) begin
    cfg_prev_q <= cfg_all;
    act_prev_q <= bus_act;
  end
  always @(posedge clk) begin
    if (chk) begin
      m_act   : assume (!(bus_push || bus_pop) || bus_act);
      m_cfg   : assume (act_prev_q || (cfg_all == cfg_prev_q));
      m_pulse : assume (act_prev_q || (!clr_req && (ecc_inj == 2'b00)));
    end
  end

  // ---------------------------------------------------------------------------------------
  // Routing (BUS_SIDE), flush, accepted accesses
  // ---------------------------------------------------------------------------------------
  wire              wr_r  = (BUS_SIDE == 2) ? fifo_wr_en : bus_push;
  wire [DATA_W-1:0] wd_r  = (BUS_SIDE == 2) ? fifo_wr_data : bus_push_data;
  wire              rd_r  = (BUS_SIDE == 1) ? fifo_rd_en : bus_pop;
  wire              clr   = clr_req && !test_mode_i;

  logic [16:0] cnt_q;                              // own fill level
  wire         full_m = (cnt_q == Depth17);
  wire         wacc   = wr_r && !full_m && !clr;
  wire         racc   = rd_r && !st_empty && !clr;
  wire  [16:0] cnt_d  = clr ? 17'd0 : cnt_q + (wacc ? 17'd1 : 17'd0) - (racc ? 17'd1 : 17'd0);

  wire  [16:0] af_c = ({1'b0, af_thresh} > Depth17) ? Depth17 : {1'b0, af_thresh};
  wire  [16:0] ae_c = ({1'b0, ae_thresh} > Depth17) ? Depth17 : {1'b0, ae_thresh};

  logic alf_q, ale_q;                              // expected almost flags
  always @(posedge clk) begin
    if (!rst_n) begin
      cnt_q <= 17'd0;
      alf_q <= (af_c == 17'd0);
      ale_q <= 1'b1;
    end else begin
      cnt_q <= cnt_d;
      alf_q <= (cnt_d >= af_c);
      ale_q <= (cnt_d <= ae_c);
    end
  end

  always @(posedge clk) begin
    if (chk) begin
      a_level     : assert (st_level == cnt_q[15:0]);
      a_level_max : assert (cnt_q <= Depth17);
      a_full      : assert (st_full == full_m);
      a_full_pin  : assert (fifo_full == st_full);
      a_empty_pin : assert (fifo_empty == st_empty);
      a_empty0    : assert ((cnt_q != 17'd0) || st_empty);
      a_not_both  : assert (!(st_full && st_empty));
      a_ovf       : assert (ev_overflow == (wr_r && full_m && !clr));
      a_unf       : assert (ev_underflow == (rd_r && st_empty && !clr));
      a_almost_f  : assert (st_almost_full == alf_q);
      a_almost_e  : assert (st_almost_empty == ale_q);
    end
  end

  // Configuration-specific properties are in generate blocks, not under a procedural
  // if (PARAM): VC Formal reports an assertion in a constant-false branch as vacuous and a
  // cover as uncoverable (first csun.edu run, 2026-12-08); a generate block that is not
  // elaborated has no property, in both flows.
  if (!Pref) begin : g_empty_eq
    always @(posedge clk) begin
      if (chk) a_empty_eq : assert (st_empty == (cnt_q == 17'd0));
    end
  end

  // ---------------------------------------------------------------------------------------
  // Outputs a configuration does not use
  // ---------------------------------------------------------------------------------------
  if (BUS_SIDE != 1) begin : g_unused_rd
    always @(posedge clk) begin
      if (chk) a_unused_rd : assert ((fifo_rd_data == '0) && !fifo_ecc_uncorr);
    end
  end else if (FWFT != 0) begin : g_native_head
    always @(posedge clk) begin
      if (chk) a_native_head : assert (fifo_rd_data == head_data);
    end
  end
  if (CoreFwft == 0) begin : g_unused_head
    always @(posedge clk) begin
      if (chk) a_unused_head : assert (head_data == '0);
    end
  end else begin : g_head_empty
    always @(posedge clk) begin
      if (chk) a_head_empty : assert (!st_empty || (head_data == '0));
    end
  end
  if (HAS_DMA == 0) begin : g_unused_dma
    always @(posedge clk) begin
      if (chk) a_unused_dma : assert (!dma_tx_req_o && !dma_rx_req_o && !ev_tx_ack_err &&
                                      !ev_rx_ack_err);
    end
  end
  if (BUS_SIDE != 0) begin : g_unused_idle
    always @(posedge clk) begin
      if (chk) a_unused_idle : assert (!idle_o);
    end
  end
  if (ECC_EN == 0) begin : g_unused_ecc
    always @(posedge clk) begin
      if (chk) a_unused_ecc : assert (!ev_ecc_corr && !ev_ecc_uncorr && !fifo_ecc_uncorr);
    end
  end

  // ---------------------------------------------------------------------------------------
  // Tracked entry. Sequence numbers count accepted pushes / pops since reset or flush,
  // modulo 2**SQ; the push with number `pick` is recorded and compared when it is
  // delivered. At most DEPTH entries are stored and a pop is delivered within RL edges, so
  // the numbers never alias while 2**SQ > DEPTH + RL + 1 (as claude_fifo_sync_fv).
  // ---------------------------------------------------------------------------------------
`ifdef YOSYS
  (* anyconst *) logic [SQ-1:0] pick;            // free constant (SymbiYosys)
`elsif FIFO_FV_SIM
  logic [SQ-1:0] pick;                            // simulation: a random constant
  initial pick = SQ'($urandom_range(2 ** SQ - 1, 0));
`else
  logic [SQ-1:0] pick;                            // undriven: free for VC Formal, held
  m_pick_const : assume property (@(posedge clk) $stable(pick));
`endif

  logic [1:0]        arm_q;                       // ECC injection armed for the next push
  logic [SQ-1:0]     wr_seq_q, rd_seq_q;
  logic [DATA_W-1:0] tdata_q;
  logic              tvalid_q;                    // tracked entry is stored
  logic              tbad_q, tone_q;              // it was 2-bit / 1-bit injected
  logic [RL:0]       due_q;                       // FWFT 0: delivery countdown
  logic              popped_q;                    // FWFT 1: popped at the last edge

  wire tpop = racc && (rd_seq_q == pick) && tvalid_q;

  always @(posedge clk) begin
    if (!rst_n || clr) begin
      arm_q    <= 2'b00;
      wr_seq_q <= '0;
      rd_seq_q <= '0;
      tvalid_q <= 1'b0;
      due_q    <= '0;
      popped_q <= 1'b0;
    end else begin
      arm_q    <= ((ECC_EN != 0) ? ((wacc ? 2'b00 : arm_q) | ecc_inj) : 2'b00);
      due_q    <= {due_q[RL-1:0], 1'b0};
      popped_q <= tpop;
      if (wacc) begin
        wr_seq_q <= wr_seq_q + 1'b1;
        if (wr_seq_q == pick) begin
          tdata_q  <= wd_r;
          tvalid_q <= 1'b1;
          tbad_q   <= arm_q[1];
          tone_q   <= !arm_q[1] && arm_q[0];
        end
      end
      if (racc) begin
        rd_seq_q <= rd_seq_q + 1'b1;
        if (tpop) begin
          tvalid_q <= 1'b0;
          due_q[0] <= 1'b1;
        end
      end
    end
  end

  wire [DATA_W-1:0] head_r = (BUS_SIDE == 1) ? fifo_rd_data : head_data;  // delivered (FWFT 1)
  wire              deliv  = (CoreFwft != 0) ? popped_q : due_q[RL-1];   // ECC pulse cycle

  if (CoreFwft != 0) begin : g_order_fwft
    always @(posedge clk) begin
      if (chk && !clr && tpop && !tbad_q) a_order_fwft : assert (head_r == tdata_q);
    end
  end else begin : g_order_std
    always @(posedge clk) begin
      if (chk && !clr && due_q[RL-1] && !tbad_q) a_order_std : assert (fifo_rd_data == tdata_q);
    end
  end
  if (ECC_EN != 0) begin : g_ecc
    always @(posedge clk) begin
      if (chk && !clr && deliv) begin
        a_ecc_unc  : assert (ev_ecc_uncorr == tbad_q);
        a_ecc_corr : assert (ev_ecc_corr == tone_q);
      end
    end
    if (BUS_SIDE == 1) begin : g_ecc_pin
      always @(posedge clk) begin
        if (chk && !clr && deliv) a_ecc_pin : assert (fifo_ecc_uncorr == ev_ecc_uncorr);
      end
    end
  end

  // ---------------------------------------------------------------------------------------
  // DMA requests (HAS_DMA = 1)
  // ---------------------------------------------------------------------------------------
  logic [3:0] hist_q;                             // accepted pushes of the last 4 cycles
  logic       txr_q, rxr_q, txo_q, rxo_q;         // expected requests, outstanding flags
  wire  [16:0] pend   = 17'(hist_q[0]) + 17'(hist_q[1]) + 17'(hist_q[2]) + 17'(hist_q[3]);
  wire  [16:0] free_e = Depth17 - cnt_q;
  wire  [16:0] rdy_e  = (cnt_q > pend) ? cnt_q - pend : 17'd0;
  wire  [16:0] unit   = 17'd1 << dma_burst;
  wire  [16:0] tx_thr = (17'(dma_tx_wm) > unit) ? 17'(dma_tx_wm) : unit;
  wire  [16:0] rx_thr = (17'(dma_rx_wm) > unit) ? 17'(dma_rx_wm) : unit;

  always @(posedge clk) begin
    if (!rst_n) begin
      hist_q <= 4'd0;
      txr_q  <= 1'b0;
      rxr_q  <= 1'b0;
      txo_q  <= 1'b0;
      rxo_q  <= 1'b0;
    end else begin
      hist_q <= {hist_q[2:0], wacc};
      txr_q  <= (BUS_SIDE != 2) && dma_tx_en && (free_e >= tx_thr);
      rxr_q  <= (BUS_SIDE != 1) && dma_rx_en && (rdy_e >= rx_thr);
      txo_q  <= dma_tx_ack_i ? 1'b0 : (txo_q || txr_q);
      rxo_q  <= dma_rx_ack_i ? 1'b0 : (rxo_q || rxr_q);
    end
  end

  if (HAS_DMA != 0) begin : g_dma
    always @(posedge clk) begin
      if (chk) begin
        a_dma_tx     : assert (dma_tx_req_o == txr_q);
        a_dma_rx     : assert (dma_rx_req_o == rxr_q);
        a_dma_tx_err : assert (ev_tx_ack_err == (dma_tx_ack_i && !(txo_q || txr_q)));
        a_dma_rx_err : assert (ev_rx_ack_err == (dma_rx_ack_i && !(rxo_q || rxr_q)));
      end
    end
  end

  // ---------------------------------------------------------------------------------------
  // idle_o (BUS_SIDE 0)
  // ---------------------------------------------------------------------------------------
  wire       dma_act = (HAS_DMA != 0) &&
                       (dma_tx_req_o || dma_rx_req_o || dma_tx_ack_i || dma_rx_ack_i);
  wire       quiet   = !bus_act && !dma_act && !clr_req;
  logic [6:0] qh_q;
  logic       idle_q;
  always @(posedge clk) begin
    if (!rst_n) begin
      qh_q   <= 7'd0;
      idle_q <= 1'b0;
    end else begin
      qh_q   <= {qh_q[5:0], quiet};
      idle_q <= quiet && (&qh_q) && !test_mode_i;
    end
  end

  // a_idle_hold: snapshot of every state-dependent output while idle with no input active
  wire in_quiet = !bus_push && !bus_pop && !bus_act && !clr_req && (ecc_inj == 2'b00) &&
                  !dma_tx_ack_i && !dma_rx_ack_i;
  logic              hold_q;
  logic [15:0]       s_level_q, s_af_q, s_ae_q;
  logic [DATA_W-1:0] s_head_q;
  logic [5:0]        s_flags_q;
  logic [27:0]       s_cfg_q;
  wire  [5:0]        flags_now = {st_empty, st_full, st_almost_empty, st_almost_full,
                                  dma_tx_req_o, dma_rx_req_o};
  wire  [27:0]       cfg_now   = {dma_tx_en, dma_rx_en, dma_burst, dma_tx_wm, dma_rx_wm};
  always @(posedge clk) begin
    hold_q    <= chk && (BUS_SIDE == 0) && idle_o && in_quiet && !test_mode_i;
    s_level_q <= st_level;
    s_head_q  <= head_data;
    s_flags_q <= flags_now;
    s_af_q    <= af_thresh;
    s_ae_q    <= ae_thresh;
    s_cfg_q   <= cfg_now;
  end

  if (BUS_SIDE == 0) begin : g_idle
    always @(posedge clk) begin
      if (chk) begin
        a_idle_def : assert (idle_o == idle_q);
        // The configuration inputs come from regfile flops that only a bus write changes;
        // with a quiet bus they keep their value, which the antecedent states.
        if (hold_q && af_thresh == s_af_q && ae_thresh == s_ae_q && cfg_now == s_cfg_q) begin
          a_idle_hold : assert ((st_level == s_level_q) && (head_data == s_head_q) &&
                                (flags_now == s_flags_q));
        end
      end
    end
  end

  // ---------------------------------------------------------------------------------------
  // Covers
  // ---------------------------------------------------------------------------------------
  always @(posedge clk) begin
    if (chk) begin
      c_full      : cover (st_full);
      c_overflow  : cover (ev_overflow);
      c_underflow : cover (ev_underflow);
      c_tracked   : cover ((CoreFwft != 0) ? tpop : due_q[RL-1]);
      c_flush     : cover (clr && (cnt_q != 17'd0));
    end
  end
  if (HAS_DMA != 0 && BUS_SIDE != 2) begin : g_c_dma_tx
    always @(posedge clk) begin
      if (chk) c_dma_tx : cover (dma_tx_req_o);
    end
  end
  if (HAS_DMA != 0 && BUS_SIDE != 1) begin : g_c_dma_rx
    always @(posedge clk) begin
      if (chk) c_dma_rx : cover (dma_rx_req_o);
    end
  end
  if (HAS_DMA != 0) begin : g_c_ack_err
    always @(posedge clk) begin
      if (chk) c_ack_err : cover (ev_tx_ack_err || ev_rx_ack_err);
    end
  end
  if (BUS_SIDE == 0) begin : g_c_idle
    always @(posedge clk) begin
      if (chk) c_idle : cover (idle_o && (cnt_q != 17'd0));
    end
  end
  if (ECC_EN != 0) begin : g_c_ecc
    always @(posedge clk) begin
      if (chk) begin
        c_corr   : cover (ev_ecc_corr);
        c_uncorr : cover (ev_ecc_uncorr);
      end
    end
  end

  // scan_en_i only reaches the storage (claude_fifo_sync); nothing to check here
  wire unused_scan = scan_en_i;

endmodule : fifo_core_fv
