// fifo_regfile_fv.sv - formal checker for fifo_regfile (FIFO register IP, fifo_sync_<proto>).
// Spec: .agents/IP_SPEC_fifo.md v1.2 (register map, "Implementation notes v1.2"),
// .agents/IP_SPEC_sideband.md (standard block, interrupts, debug freeze, access errors,
// soft reset). Step rules: .agents/formal.md.
//
// Ports only (every port an input): bound into fifo_regfile (SV module or VHDL entity) by
// the VC Formal flow and instantiated in the SymbiYosys flat wrappers. Immediate assertions
// in clocked blocks (Yosys has no concurrent SVA). No assumptions: every input is free.
//
// A shadow model written from the spec, clocked with the DUT: the access map, STD_CTRL
// (DBG_FREEZE_EN, ERR_EN, SOFT_RST), THRESH, the STATUS sticky flags, ECC_CNT, CTRL pulses
// and the interrupt (IRQ_ENABLE, sticky causes, irq_o). The rest of the standard block is
// claude_std_regs, signed off with its own harness: its read values are not compared here
// (the bus-level register map of vcf/ covers the RW ones).
//
//   a_push / a_push_data / a_pop / a_act
//                     the core strobes: a DATA write pushes all DATA_W bits (BUS_SIDE 0 / 1),
//                     a DATA read pops (BUS_SIDE 0 / 2) unless it is a peek or a debug-freeze
//                     read (dbg_freeze_i & DBG_FREEZE_EN); bus_act = any access
//   a_wr_err          write error = access-map error & ERR_EN, with wr_en
//   a_rd_data / a_rd_err
//                     the cycle after rd_en: rd_data = the register's value (DATA / PEEK: the
//                     head; STATUS, LEVEL, THRESH, CONFIG, ECC_CNT from the model; CTRL,
//                     unmapped and error reads 0; bits above 31 0 except DATA / PEEK), held
//                     until the next read; rd_err = access-map error & ERR_EN
//   a_thresh          ae_thresh / af_thresh = THRESH (strobed writes, reset 0 / DEPTH, kept
//                     by the soft reset)
//   a_clr / a_inj     clr_req = CTRL.CLEAR or STD_CTRL.SOFT_RST the cycle after the write
//                     (SOFT_RST gated by test_mode_i); ecc_inj = CTRL.ECC_INJ1 / 2 likewise
//                     (ECC_EN = 1)
//   a_irq             irq_o = registered |(IRQ_STATUS & IRQ_ENABLE): level causes NOT_EMPTY,
//                     ALMOST_FULL, ALMOST_EMPTY; sticky OVERFLOW, UNDERFLOW, ECC_CORR,
//                     ECC_UNCORR with W1C, IRQ_SET, set wins, cleared by the soft reset
//   a_g_act / a_g_cfg / a_g_pulse
//                     guarantees that fifo_core_fv assumes (m_*): strobes come with bus_act,
//                     configuration outputs change only at the edge after an access, clr_req /
//                     ecc_inj pulse only the cycle after an access
//   covers            push, pop, freeze read (no pop), write / read errors, clear, soft reset,
//                     ECC injection, set-wins on a STATUS flag, irq_o, ECC count, and a read
//                     of every FIFO register

module fifo_regfile_fv #(
  parameter int unsigned DATA_W    = 32,
  parameter int unsigned ADDR_W    = 10,
  parameter int unsigned DEPTH     = 4,
  parameter int unsigned BUS_SIDE  = 0,
  parameter int unsigned FWFT      = 0,
  parameter int unsigned MEM_STYLE = 0,
  parameter int unsigned ECC_EN    = 0,
  parameter int unsigned HAS_DMA   = 0
) (
  input  logic                clk,
  input  logic                rst_n,
  input  logic                wr_en,
  input  logic [ADDR_W-1:0]   wr_addr,
  input  logic [DATA_W-1:0]   wr_data,
  input  logic [DATA_W/8-1:0] wr_strb,
  input  logic                rd_en,
  input  logic [ADDR_W-1:0]   rd_addr,
  input  logic [DATA_W-1:0]   rd_data,
  input  logic                rd_peek,
  input  logic                wr_err,
  input  logic                rd_err,
  input  logic                bus_push,
  input  logic [DATA_W-1:0]   bus_push_data,
  input  logic                bus_pop,
  input  logic                bus_act,
  input  logic                clr_req,
  input  logic [15:0]         af_thresh,
  input  logic [15:0]         ae_thresh,
  input  logic [1:0]          ecc_inj,
  input  logic                dma_tx_en,
  input  logic                dma_rx_en,
  input  logic [1:0]          dma_burst,
  input  logic [11:0]         dma_tx_wm,
  input  logic [11:0]         dma_rx_wm,
  input  logic [DATA_W-1:0]   head_data,
  input  logic                st_empty,
  input  logic                st_full,
  input  logic                st_almost_empty,
  input  logic                st_almost_full,
  input  logic [15:0]         st_level,
  input  logic                ev_overflow,
  input  logic                ev_underflow,
  input  logic                ev_ecc_corr,
  input  logic                ev_ecc_uncorr,
  input  logic                ev_tx_ack_err,
  input  logic                ev_rx_ack_err,
  input  logic                irq_o,
  input  logic                dbg_freeze_i,
  input  logic                test_mode_i
);

  // Word addresses (fifo.rdl / fifo_reg_pkg, claude_std_regs.rdl / claude_std_regs_pkg)
  localparam logic [9:0] A_DATA = 10'h000, A_STATUS = 10'h001, A_LEVEL = 10'h002,
                         A_CTRL = 10'h003, A_THRESH = 10'h004, A_PEEK = 10'h005,
                         A_CONFIG = 10'h006, A_ECC_CNT = 10'h007;
  localparam logic [9:0] A_STD_ID = 10'h3F0, A_STD_VER = 10'h3F1, A_STD_PAR = 10'h3F2,
                         A_STD_CTRL = 10'h3F3, A_IRQ_STATUS = 10'h3F4,
                         A_IRQ_ENABLE = 10'h3F5, A_IRQ_SET = 10'h3F6;

  localparam bit          BusPushes = (BUS_SIDE != 2);
  localparam bit          BusPops   = (BUS_SIDE != 1);
  localparam logic [15:0] Depth16   = 16'(DEPTH);
  localparam logic [31:0] ConfigVal = {10'd0, 1'(ECC_EN), 2'(MEM_STYLE), 1'(FWFT),
                                       2'(BUS_SIDE), Depth16};

  // ---------------------------------------------------------------------------------------
  // Check enable: after a reset has been seen, outside reset
  // ---------------------------------------------------------------------------------------
  logic seen_q;
  always @(posedge clk) begin
    if (!rst_n) seen_q <= 1'b1;
  end
  wire chk = rst_n && (seen_q === 1'b1);

  // ---------------------------------------------------------------------------------------
  // Access map (IP_SPEC_fifo.md "Register map", sideband "Register access errors")
  // ---------------------------------------------------------------------------------------
  function automatic logic wr_bad_f(input logic [9:0] a);
    logic ok;
    ok = ((a == A_DATA) && BusPushes) || (a == A_STATUS) || (a == A_CTRL) ||
         (a == A_THRESH) || (a == A_ECC_CNT) || (a >= A_STD_ID);
    wr_bad_f = !ok || (a == A_STD_ID) || (a == A_STD_VER) || (a == A_STD_PAR);
  endfunction

  function automatic logic rd_bad_f(input logic [9:0] a);
    logic ok;
    ok = ((a == A_DATA) && BusPops) || ((a >= A_STATUS) && (a <= A_ECC_CNT)) ||
         (a >= A_STD_ID);
    rd_bad_f = !ok || (a == A_IRQ_SET);
  endfunction

  wire [9:0]  wa  = 10'(wr_addr);
  wire [9:0]  ra  = 10'(rd_addr);
  wire        wbad = wr_bad_f(wa);
  wire        rbad = rd_bad_f(ra);
  wire        we   = wr_en && !wbad;                              // effective write
  wire [31:0] wd   = wr_data[31:0];
  wire [31:0] wm   = {{8{wr_strb[3]}}, {8{wr_strb[2]}}, {8{wr_strb[1]}}, {8{wr_strb[0]}}};
  wire [31:0] w1   = wd & wm;

  // ---------------------------------------------------------------------------------------
  // Model state
  // ---------------------------------------------------------------------------------------
  logic        frz_en_q, err_en_q, soft_q;                       // STD_CTRL
  logic [15:0] ae_q, af_q;                                        // THRESH
  logic [3:0]  stk_q;                                             // STATUS [11:8]
  logic [15:0] corr_q, uncorr_q;                                  // ECC_CNT
  logic        clr_q;
  logic [1:0]  inj_q;
  logic [6:0]  ien_q;                                             // IRQ_ENABLE
  logic [3:0]  istk_q;                                            // IRQ_STATUS [6:3]
  logic        irq_q;

  wire        soft_p   = soft_q && !test_mode_i;                    // soft reset pulse
  wire        freeze = dbg_freeze_i && frz_en_q;
  wire [3:0]  ev     = {ev_ecc_uncorr, ev_ecc_corr, ev_underflow, ev_overflow};
  wire [3:0]  st_clr = (we && wa == A_STATUS) ? w1[11:8] : 4'b0000;
  wire [15:0] c_clr  = (we && wa == A_ECC_CNT) ? w1[15:0] : 16'd0;
  wire [15:0] u_clr  = (we && wa == A_ECC_CNT) ? w1[31:16] : 16'd0;
  wire [15:0] c_kept = corr_q & ~c_clr;
  wire [15:0] u_kept = uncorr_q & ~u_clr;
  wire [3:0]  i_clr  = (we && wa == A_IRQ_STATUS) ? w1[6:3] : 4'b0000;
  wire [3:0]  i_set  = (we && wa == A_IRQ_SET) ? w1[6:3] : 4'b0000;
  wire [6:0]  istat  = {istk_q, st_almost_empty, st_almost_full, !st_empty};

  always @(posedge clk) begin
    if (!rst_n) begin
      frz_en_q <= 1'b1;
      err_en_q <= 1'b1;
      soft_q   <= 1'b0;
      ae_q     <= 16'd0;
      af_q     <= Depth16;
      clr_q    <= 1'b0;
      inj_q    <= 2'b00;
      ien_q    <= 7'd0;
      irq_q    <= 1'b0;
    end else begin
      if (we && wa == A_STD_CTRL && wr_strb[0]) begin
        frz_en_q <= wd[0];
        err_en_q <= wd[3];
      end
      soft_q <= we && (wa == A_STD_CTRL) && w1[8];
      if (we && wa == A_THRESH) begin
        ae_q <= (ae_q & ~wm[15:0])  | w1[15:0];
        af_q <= (af_q & ~wm[31:16]) | w1[31:16];
      end
      clr_q <= we && (wa == A_CTRL) && w1[0];
      inj_q <= (ECC_EN != 0) ? {we && (wa == A_CTRL) && w1[5],
                                we && (wa == A_CTRL) && w1[4]} : 2'b00;
      if (we && wa == A_IRQ_ENABLE) ien_q <= (ien_q & ~wm[6:0]) | w1[6:0];
      irq_q <= |(istat & ien_q);
    end
    if (!rst_n || soft_p) begin
      stk_q    <= 4'b0000;
      corr_q   <= 16'd0;
      uncorr_q <= 16'd0;
      istk_q   <= 4'b0000;
    end else begin
      stk_q  <= (stk_q & ~st_clr) | ev;
      istk_q <= (istk_q & ~i_clr) | ev | i_set;
      if (ECC_EN != 0) begin
        corr_q   <= (c_kept == 16'hFFFF) ? 16'hFFFF : c_kept + 16'(ev_ecc_corr);
        uncorr_q <= (u_kept == 16'hFFFF) ? 16'hFFFF : u_kept + 16'(ev_ecc_uncorr);
      end
    end
  end

  // ---------------------------------------------------------------------------------------
  // Read data and read error, registered at rd_en and held
  // ---------------------------------------------------------------------------------------
  function automatic logic [31:0] rval_f(input logic [9:0] a);
    case (a)
      A_STATUS:  rval_f = {20'd0, stk_q, 4'd0, st_almost_full, st_almost_empty, st_full,
                           st_empty};
      A_LEVEL:   rval_f = {16'd0, st_level};
      A_THRESH:  rval_f = {af_q, ae_q};
      A_CONFIG:  rval_f = ConfigVal;
      A_ECC_CNT: rval_f = {uncorr_q, corr_q};
      default:   rval_f = 32'd0;                                  // CTRL, unmapped
    endcase
  endfunction

  logic [DATA_W-1:0] rexp_q;     // expected rd_data
  logic              rknown_q;   // the last read is modelled (not a standard-block read)
  logic              rerr_q;     // expected rd_err
  always @(posedge clk) begin
    if (!rst_n) begin
      rexp_q   <= '0;
      rknown_q <= 1'b1;
      rerr_q   <= 1'b0;
    end else if (rd_en) begin
      rerr_q <= rbad && err_en_q;
      if (rbad) begin
        rexp_q   <= '0;
        rknown_q <= 1'b1;
      end else if (ra == A_DATA || ra == A_PEEK) begin
        rexp_q   <= head_data;
        rknown_q <= 1'b1;
      end else if (ra >= A_STD_ID) begin
        rknown_q <= 1'b0;                                         // claude_std_regs
      end else begin
        rexp_q   <= DATA_W'(rval_f(ra));
        rknown_q <= 1'b1;
      end
    end
  end

  // ---------------------------------------------------------------------------------------
  // Guarantees for fifo_core_fv (its m_* assumptions)
  // ---------------------------------------------------------------------------------------
  wire [59:0] cfg_all = {af_thresh, ae_thresh, dma_tx_en, dma_rx_en, dma_burst, dma_tx_wm,
                         dma_rx_wm};
  logic [59:0] cfg_prev_q;
  logic        act_prev_q;
  always @(posedge clk) begin
    cfg_prev_q <= cfg_all;
    act_prev_q <= bus_act;
  end

  // ---------------------------------------------------------------------------------------
  // Assertions
  // ---------------------------------------------------------------------------------------
  always @(posedge clk) begin
    if (chk) begin
      a_push      : assert (bus_push == (wr_en && wa == A_DATA && BusPushes));
      a_pop       : assert (bus_pop == (rd_en && ra == A_DATA && BusPops && !rd_peek &&
                                        !freeze));
      a_act       : assert (bus_act == (wr_en || rd_en));
      if (wr_en) begin
        a_wr_err  : assert (wr_err == (wbad && err_en_q));
      end
      if (rknown_q) begin
        a_rd_data : assert (rd_data == rexp_q);
      end
      a_rd_err    : assert (rd_err == rerr_q);
      a_thresh    : assert ((ae_thresh == ae_q) && (af_thresh == af_q));
      a_clr       : assert (clr_req == (clr_q || soft_p));
      a_inj       : assert (ecc_inj == inj_q);
      a_irq       : assert (irq_o == irq_q);
      a_g_act     : assert (!(bus_push || bus_pop) || bus_act);
      a_g_cfg     : assert (act_prev_q || (cfg_all == cfg_prev_q));
      a_g_pulse   : assert (act_prev_q || (!clr_req && (ecc_inj == 2'b00)));
    end
  end

  // ---------------------------------------------------------------------------------------
  // Covers
  // ---------------------------------------------------------------------------------------
  // Push data: only where the bus pushes (BUS_SIDE 2 never pushes from the bus, so the
  // antecedent would never hold and VC Formal would report the assertion vacuous).
  if (BusPushes) begin : g_push_data
    always @(posedge clk) begin
      if (chk && bus_push) a_push_data : assert (bus_push_data == wr_data);
    end
  end

  // Configuration-specific covers are in generate blocks, not under a procedural if: VC
  // Formal reports a cover in a constant-false branch as uncoverable (first csun.edu run,
  // 2026-12-08); a block that is not elaborated has no cover, in both flows.
  always @(posedge clk) begin
    if (chk) begin
      c_wr_err   : cover (wr_en && wr_err);
      c_rd_err   : cover (rd_err);
      c_clear    : cover (clr_q);
      c_soft     : cover (soft_p);
      c_irq      : cover (irq_o);
      c_rd_status : cover (rd_en && ra == A_STATUS);
      c_rd_level  : cover (rd_en && ra == A_LEVEL);
      c_rd_ctrl   : cover (rd_en && ra == A_CTRL);
      c_rd_thresh : cover (rd_en && ra == A_THRESH && ae_q != 16'd0);
      c_rd_peek   : cover (rd_en && ra == A_PEEK && !st_empty);
      c_rd_config : cover (rd_en && ra == A_CONFIG);
      c_rd_ecc    : cover (rd_en && ra == A_ECC_CNT);
    end
  end
  if (BusPushes) begin : g_c_push
    always @(posedge clk) begin
      if (chk) c_push : cover (bus_push);
    end
  end
  if (BusPops) begin : g_c_pop
    always @(posedge clk) begin
      if (chk) begin
        c_pop     : cover (bus_pop);
        c_freeze  : cover (rd_en && ra == A_DATA && freeze);
        c_rd_data : cover (rd_en && ra == A_DATA && !st_empty);
      end
    end
  end
  // Set wins needs an event and a STATUS write in the same cycle. With BUS_SIDE 0 every
  // event comes from the bus access of that cycle, so only a bus with a write and a read in
  // one cycle (AXI4-Lite) reaches it; the native side reaches it on any bus. The behaviour
  // itself is asserted in every configuration (a_irq, a_rd_data).
  if (BUS_SIDE != 0) begin : g_c_set_wins
    always @(posedge clk) begin
      if (chk) c_set_wins : cover ((ev & st_clr) != 4'b0000);
    end
  end
  if (ECC_EN != 0) begin : g_c_ecc
    always @(posedge clk) begin
      if (chk) begin
        c_inj     : cover (ecc_inj != 2'b00);
        c_ecc_cnt : cover ((corr_q != 16'd0) && (uncorr_q != 16'd0));
      end
    end
  end

endmodule : fifo_regfile_fv
