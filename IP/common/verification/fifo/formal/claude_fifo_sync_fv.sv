// claude_fifo_sync_fv.sv - formal harness for claude_fifo_sync (bound into the SV module or
// the VHDL entity). Spec: .agents/IP_SPEC_fifo.md, "Verification plan / Formal".
//
// Every port is an input (bind-friendly). The solver drives wr_en, wr_data, rd_en, clr,
// thresholds and the DFT pins freely; assumptions: ecc_inj[1] = 0 (no double-bit
// injection, so every entry must come back correct), ecc_inj[0] free (single-bit errors
// must be corrected), and clr only every so often is not needed (any pattern is legal).
//
//   a_count      count = accepted pushes - accepted pops since reset / clr (own counter)
//   a_count_max  count <= DEPTH
//   a_full       full  = (count == DEPTH)
//   a_empty_std  FWFT = 0: empty = (count == 0)
//   a_empty_fwft FWFT = 1: not empty -> count > 0, and empty -> rd_data = 0
//   a_visible    FWFT = 1 with prefetch: count > 0 while empty -> not empty within WLAT
//                edges (bounded prefetch latency, spec "Timing"); without prefetch (flops,
//                no ECC) a_empty_direct: empty = (count == 0)
//   a_not_both   never full and empty together
//   a_ovf / a_unf  the sticky flags follow refused writes / reads exactly
//   a_order      tracked entry: the push with sequence number `pick` (a free constant)
//                comes back, bit for bit, as the pop with the same sequence number (FWFT 1:
//                rd_data at that pop; FWFT 0: rd_data RL cycles later). With a_count this
//                proves order, no loss and no duplicate.
//   a_no_uncorr  never an uncorrectable pulse (no double injection)
//   covers       full, empty after full, a pop of the tracked entry, a corrected pulse
//                (ECC_EN = 1 only)
// Parameters come from the bind (claude_fifo_sync_fv_cfg.svh).

module claude_fifo_sync_fv #(
  parameter int unsigned W         = 8,
  parameter int unsigned DEPTH     = 3,
  parameter int unsigned FWFT      = 0,
  parameter int unsigned MEM_STYLE = 0,
  parameter int unsigned ECC_EN    = 0,
  parameter int unsigned CW        = $clog2(DEPTH + 1)
) (
  input  logic          clk,
  input  logic          rst_n,
  input  logic          clr,
  input  logic          wr_en,
  input  logic [W-1:0]  wr_data,
  input  logic          full,
  input  logic          rd_en,
  input  logic [W-1:0]  rd_data,
  input  logic          empty,
  input  logic [CW-1:0] count,
  input  logic [CW-1:0] af_thresh,
  input  logic [CW-1:0] ae_thresh,
  input  logic          almost_full,
  input  logic          almost_empty,
  input  logic          overflow,
  input  logic          underflow,
  input  logic [1:0]    ecc_inj,
  input  logic          ecc_corr,
  input  logic          ecc_uncorr
);

  localparam int unsigned RL     = 1 + ECC_EN;
  localparam bit          DIRECT = (MEM_STYLE == 0) && (ECC_EN == 0);
  localparam bit          PREF   = (FWFT != 0) && !DIRECT;
  localparam int unsigned WLAT   = PREF ? 2 + RL : 1;

  wire wr_acc = wr_en && !full && !clr;
  wire rd_acc = rd_en && !empty && !clr;

  m_no_double : assume property (@(posedge clk) ecc_inj[1] == 1'b0);

  // ---- Own fill counter and sticky flags --------------------------------------------
  logic [CW-1:0] cnt;
  logic          ovf, unf;
  always_ff @(posedge clk) begin
    if (!rst_n || clr) begin
      cnt <= '0;
      ovf <= 1'b0;
      unf <= 1'b0;
    end else begin
      cnt <= cnt + (wr_acc ? 1'b1 : 1'b0) - (rd_acc ? 1'b1 : 1'b0);
      ovf <= ovf | (wr_en & full);
      unf <= unf | (rd_en & empty);
    end
  end

  a_count     : assert property (@(posedge clk) disable iff (!rst_n) count == cnt);
  a_count_max : assert property (@(posedge clk) disable iff (!rst_n) count <= DEPTH);
  a_full      : assert property (@(posedge clk) disable iff (!rst_n) full == (count == DEPTH));
  a_not_both  : assert property (@(posedge clk) disable iff (!rst_n) !(full && empty));
  a_ovf       : assert property (@(posedge clk) disable iff (!rst_n) overflow == ovf);
  a_unf       : assert property (@(posedge clk) disable iff (!rst_n) underflow == unf);
  a_no_uncorr : assert property (@(posedge clk) disable iff (!rst_n) !ecc_uncorr);

  generate
    if (FWFT == 0) begin : g_std
      a_empty_std : assert property (@(posedge clk) disable iff (!rst_n) empty == (count == 0));
    end else begin : g_fwft
      a_empty_fwft : assert property (@(posedge clk) disable iff (!rst_n)
                                      (!empty |-> count != 0) and (empty |-> rd_data == '0));
      if (DIRECT) begin : g_direct
        // No prefetch (flop array read directly): empty follows the fill level, so the
        // a_visible antecedent never holds (vacuous, VC Formal 2026-12-06); check equality.
        a_empty_direct : assert property (@(posedge clk) disable iff (!rst_n)
                                          empty == (count == 0));
      end else begin : g_pref
        a_visible    : assert property (@(posedge clk) disable iff (!rst_n || clr)
                                        (count != 0 && empty) |-> ##[1:WLAT] (!empty || clr));
      end
    end
  endgenerate

  // ---- Tracked entry ------------------------------------------------------------------
  // Sequence numbers count accepted pushes / pops since reset or clr, modulo 2**SQ. At most
  // DEPTH entries are in the FIFO (a_count), and a popped entry reaches rd_data within RL
  // edges, so wr_seq - rd_seq <= DEPTH and the next push with seq = pick comes only after
  // the previous one has been delivered while 2**SQ > DEPTH + RL: every push with
  // seq = pick (mod 2**SQ) is checked, i.e. one entry in 2**SQ, from the first on. 4 bits
  // (was 8, first VC Formal run 2026-12-06: a_order inconclusive in 30 min on the FWFT /
  // ECC / SRAM configurations) keeps the state small for the provers.
  localparam int unsigned SQ = 4;
  if (DEPTH + RL + 1 >= 2 ** SQ) begin : g_sq_check
    $error("claude_fifo_sync_fv: DEPTH + RL too large for %0d-bit sequence numbers", SQ);
  end
  logic [SQ-1:0] pick;                 // free constant chosen by the solver
  logic [SQ-1:0] wr_seq, rd_seq;
  logic [W-1:0] tdata;
  logic         tvalid;                // tracked entry is in the FIFO
  logic [RL:0]  due;                   // FWFT 0: delivery countdown (bit RL-1 = this cycle)

  m_pick_const : assume property (@(posedge clk) $stable(pick));

  always_ff @(posedge clk) begin
    if (!rst_n || clr) begin
      wr_seq <= '0;
      rd_seq <= '0;
      tvalid <= 1'b0;
      due    <= '0;
    end else begin
      due <= due << 1;
      if (wr_acc) begin
        wr_seq <= wr_seq + 1'b1;
        if (wr_seq == pick) begin
          tdata  <= wr_data;
          tvalid <= 1'b1;
        end
      end
      if (rd_acc) begin
        rd_seq <= rd_seq + 1'b1;
        if (rd_seq == pick) begin
          tvalid <= 1'b0;
          due[0] <= 1'b1;              // FWFT 0: on rd_data after RL - 1 more edges
        end
      end
    end
  end

  // Helper lemmas on the tracking state (proved first and then used as assumptions,
  // verify_fifo.py "formal_assume_proven"): the sequence numbers differ by the fill level,
  // and the tracked entry is in the FIFO exactly while pick lies between them.
  wire [SQ-1:0] in_fifo  = wr_seq - rd_seq;
  wire [SQ-1:0] ahead    = pick - rd_seq;
  l_seq    : assert property (@(posedge clk) disable iff (!rst_n || clr) in_fifo == SQ'(cnt));
  l_tvalid : assert property (@(posedge clk) disable iff (!rst_n || clr)
                              tvalid == (ahead < in_fifo));
  l_due    : assert property (@(posedge clk) disable iff (!rst_n || clr) (|due) |-> !tvalid);

  generate
    if (FWFT == 0) begin : g_order_std
      a_order : assert property (@(posedge clk) disable iff (!rst_n || clr)
                                 due[RL-1] |-> rd_data == tdata);
    end else begin : g_order_fwft
      a_order : assert property (@(posedge clk) disable iff (!rst_n || clr)
                                 (rd_acc && rd_seq == pick && tvalid) |-> rd_data == tdata);
    end
  endgenerate

  c_full       : cover property (@(posedge clk) disable iff (!rst_n) full);
  c_drain      : cover property (@(posedge clk) disable iff (!rst_n) full ##[1:$] empty);
  c_tracked    : cover property (@(posedge clk) disable iff (!rst_n) rd_acc && rd_seq == pick && tvalid);
  generate
    if (ECC_EN != 0) begin : g_cov_ecc   // no corrected pulse without ECC (uncoverable)
      c_corr     : cover property (@(posedge clk) disable iff (!rst_n) ecc_corr);
    end
  endgenerate

endmodule : claude_fifo_sync_fv
