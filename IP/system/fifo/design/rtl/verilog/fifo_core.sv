// fifo_core.sv - Core of the FIFO register IP (fifo_sync_<proto>).
//
// Spec: .agents/IP_SPEC_fifo.md v1.2, "Bus versions" and "Implementation notes v1.2".
// No bus protocol awareness: it sees the regfile's push / pop strobes and the native
// ports of the top.
//
// Contents:
//   - claude_fifo_sync (IP/common), entry width W = DATA_W. When the bus pops
//     (BUS_SIDE 0 / 2) the core runs with FWFT = 1, so a bus read of DATA is served
//     from the head in one cycle; with BUS_SIDE 1 the native reader gets FWFT as set.
//   - BUS_SIDE routing: who pushes (bus / fifo_wr_*) and who pops (bus / fifo_rd_*).
//     Native ports the mode does not use: inputs ignored, outputs driven 0, except
//     fifo_full / fifo_empty, which are driven in every mode.
//   - Overflow / underflow events: a refused push (push while full) or pop (pop while
//     empty) from either side, one pulse per refused access (the core's own sticky
//     flags are not used: the regfile keeps W1C copies).
//   - Thresholds from the regfile clipped to DEPTH.
//   - DMA requests (HAS_DMA = 1), registered:
//       dma_tx_req_o = TX_EN & free  >= max(unit, TX_WM)   (bus pushes, BUS_SIDE 0 / 1)
//       dma_rx_req_o = RX_EN & ready >= max(unit, RX_WM)   (bus pops,   BUS_SIDE 0 / 2)
//     unit = 1 << BURST; ready = count minus the accepted pushes of the last 4 cycles
//     (an entry needs up to RL + 2 = 4 cycles to reach the read port), so a burst never
//     reads an entry still in the prefetch pipeline. An ack with no request outstanding
//     pulses ev_*_ack_err.
//   - idle_o (registered, 0 in test mode; user 2026-12-07): BUS_SIDE 0 only, after 8
//     quiet cycles in a row at any fill level; a quiet cycle has no bus access, no DMA
//     request or ack and no flush. 8 cycles cover every delayed consequence of the last
//     access: the prefetch pipeline (RL + 2 <= 4), the DMA ready-count history (4 cycles)
//     and its registered request (1), and the registered status / interrupt path. A FIFO
//     holding data loses nothing when its clock is gated, and every access that could
//     change it comes through the bus or DMA, which the power manager ungates first.
//     BUS_SIDE 1 / 2: idle_o = 0 (sideband idle rules 2 and 5): the native port is
//     sampled every cycle and has no wake path, so a gated clock would lose a native
//     push or pop.
//   - Flush: clr_req (registered pulse from the regfile, CTRL.CLEAR or STD_CTRL.SOFT_RST)
//     gated by test_mode_i (DFT rule 2: an internally generated reset is inactive in
//     test mode).
//
// DFT (Claude_IP.md, Design-for-Test Rule): no clock logic, no latches; the only
// internally generated clear is gated as above; memories follow claude_fifo_sync
// (test_mode_i / scan_en_i passed through). scan_en_i is used only there.
//
// Parameters (checked here or in claude_fifo_sync):
//   DATA_W    : 32 or 64 (D-F9)
//   DEPTH     : 1..65535
//   BUS_SIDE  : 0 both, 1 push (native pops), 2 pop (native pushes)
//   FWFT      : 0 / 1, native read port with BUS_SIDE 1
//   MEM_STYLE : 0 flops, 1 inferred RAM, 2 sram macro
//   TECH      : MEM_STYLE 2: sram_pkg::TECH_* (0 = generic)
//   ECC_EN    : 0 / 1
//   HAS_DMA   : 0 / 1

module fifo_core #(
  parameter int unsigned DATA_W    = 32, // bus width = entry width
  parameter int unsigned DEPTH     = 16, // entries
  parameter int unsigned BUS_SIDE  = 0,  // 0 both, 1 push, 2 pop
  parameter int unsigned FWFT      = 0,  // native read port (BUS_SIDE 1)
  parameter int unsigned MEM_STYLE = 0,  // 0 flops, 1 RAM, 2 sram macro
  parameter int unsigned TECH      = 0,  // sram technology (MEM_STYLE 2)
  parameter int unsigned ECC_EN    = 0,  // 1 = SECDED per entry
  parameter int unsigned HAS_DMA   = 0   // 1 = DMA request / ack
) (
  input  logic              clk,             // clock
  input  logic              rst_n,           // sync active-low reset

  // From the register file
  input  logic              bus_push,        // bus write of DATA (push)
  input  logic [DATA_W-1:0] bus_push_data,   // entry pushed by the bus
  input  logic              bus_pop,         // bus read of DATA (pop)
  input  logic              bus_act,         // any register access this cycle
  input  logic              clr_req,         // flush request (registered pulse)
  input  logic [15:0]       af_thresh,       // THRESH.AF_THRESH
  input  logic [15:0]       ae_thresh,       // THRESH.AE_THRESH
  input  logic [1:0]        ecc_inj,         // arm 1-bit [0] / 2-bit [1] error (pulse)
  input  logic              dma_tx_en,       // DMA_CTRL.TX_EN
  input  logic              dma_rx_en,       // DMA_CTRL.RX_EN
  input  logic [1:0]        dma_burst,       // DMA_CTRL.BURST (unit = 1 << BURST)
  input  logic [11:0]       dma_tx_wm,       // DMA_CTRL.TX_WM
  input  logic [11:0]       dma_rx_wm,       // DMA_CTRL.RX_WM

  // To the register file
  output logic [DATA_W-1:0] head_data,       // head entry (0 while empty / no head)
  output logic              st_empty,        // no entry can be read
  output logic              st_full,         // no room
  output logic              st_almost_empty, // level <= ae threshold
  output logic              st_almost_full,  // level >= af threshold
  output logic [15:0]       st_level,        // fill level
  output logic              ev_overflow,     // pulse: push refused
  output logic              ev_underflow,    // pulse: pop refused
  output logic              ev_ecc_corr,     // pulse: corrected entry delivered
  output logic              ev_ecc_uncorr,   // pulse: uncorrectable entry delivered
  output logic              ev_tx_ack_err,   // pulse: TX ack with no request outstanding
  output logic              ev_rx_ack_err,   // pulse: RX ack with no request outstanding

  // Native FIFO ports (BUS_SIDE 2: write side, BUS_SIDE 1: read side)
  input  logic              fifo_wr_en,      // push (BUS_SIDE 2)
  input  logic [DATA_W-1:0] fifo_wr_data,    // entry to push (BUS_SIDE 2)
  output logic              fifo_full,       // no room (every mode)
  input  logic              fifo_rd_en,      // pop (BUS_SIDE 1)
  output logic [DATA_W-1:0] fifo_rd_data,    // popped entry / head (BUS_SIDE 1)
  output logic              fifo_empty,      // nothing to read (every mode)
  output logic              fifo_ecc_uncorr, // pulse with fifo_rd_data (BUS_SIDE 1, ECC)

  // Side-band
  output logic              idle_o,          // no clock needed (registered)
  output logic              dma_tx_req_o,    // room for a DMA unit (registered)
  input  logic              dma_tx_ack_i,    // DMA TX unit done (pulse)
  output logic              dma_rx_req_o,    // a DMA unit to read (registered)
  input  logic              dma_rx_ack_i,    // DMA RX unit done (pulse)

  // DFT
  input  logic              test_mode_i,     // test mode: gates the flush
  input  logic              scan_en_i        // scan shift enable (to claude_fifo_sync)
);

  // -------------------------------------------------------------------------
  // Parameter checks (rtl.md 4f); DEPTH, MEM_STYLE, TECH and ECC_EN are checked
  // by claude_fifo_sync. FWFT is checked here: with BUS_SIDE 0 / 2 the core gets
  // FWFT = 1 whatever the parameter says.
  // -------------------------------------------------------------------------
  generate
    if (!(DATA_W == 32 || DATA_W == 64)) begin : g_chk_data_w
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_data_w ();
`else
      $error("fifo_core: DATA_W = %0d out of range {32, 64}", DATA_W);
`endif
    end
    if (!(BUS_SIDE <= 2)) begin : g_chk_bus_side
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_bus_side ();
`else
      $error("fifo_core: BUS_SIDE = %0d out of range [0, 2]", BUS_SIDE);
`endif
    end
    if (!(FWFT <= 1)) begin : g_chk_fwft
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_fwft ();
`else
      $error("fifo_core: FWFT = %0d out of range [0, 1]", FWFT);
`endif
    end
    if (!(HAS_DMA <= 1)) begin : g_chk_has_dma
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_has_dma ();
`else
      $error("fifo_core: HAS_DMA = %0d out of range [0, 1]", HAS_DMA);
`endif
    end
  endgenerate
`ifdef __ICARUS__
  initial begin : p_chk_icarus
    if (!(DATA_W == 32 || DATA_W == 64)) $fatal(1, "fifo_core: DATA_W = %0d out of range", DATA_W);
    if (!(BUS_SIDE <= 2)) $fatal(1, "fifo_core: BUS_SIDE = %0d out of range", BUS_SIDE);
    if (!(FWFT <= 1)) $fatal(1, "fifo_core: FWFT = %0d out of range", FWFT);
    if (!(HAS_DMA <= 1)) $fatal(1, "fifo_core: HAS_DMA = %0d out of range", HAS_DMA);
  end
`endif

  // -------------------------------------------------------------------------
  // Derived constants
  // -------------------------------------------------------------------------
  localparam int unsigned CW        = $clog2(DEPTH + 1);           // count width
  localparam int unsigned CoreFwft  = (BUS_SIDE == 1) ? FWFT : 1;  // bus pops: FWFT head
  localparam logic [16:0]   Depth17 = 17'(DEPTH);                  // DEPTH, 17 bits
  localparam logic [CW-1:0] DepthC  = Depth17[CW-1:0];             // DEPTH, count width

  // -------------------------------------------------------------------------
  // BUS_SIDE routing
  // -------------------------------------------------------------------------
  logic              core_wr_en;    // push into the FIFO
  logic [DATA_W-1:0] core_wr_data;  // entry pushed
  logic              core_rd_en;    // pop from the FIFO
  logic [DATA_W-1:0] core_rd_data;  // popped entry / head
  logic              core_full;     // FIFO full
  logic              core_empty;    // FIFO empty (no head)
  logic              core_ecc_corr;   // corrected entry delivered
  logic              core_ecc_uncorr; // uncorrectable entry delivered
  logic              clr;           // flush, gated in test mode

  assign clr = clr_req & ~test_mode_i;

  generate
    if (BUS_SIDE == 2) begin : g_wr_native
      // Native side pushes; the bus push strobe is never raised (DATA is RO, the
      // regfile reports a write as an access error).
      assign core_wr_en   = fifo_wr_en;
      assign core_wr_data = fifo_wr_data;
      //spyglass disable_block W528
      logic unused_bus_push;  // bus push not used in this mode
      assign unused_bus_push = ^{bus_push, bus_push_data};
      //spyglass enable_block W528
    end else begin : g_wr_bus
      assign core_wr_en   = bus_push;
      assign core_wr_data = bus_push_data;
      //spyglass disable_block W528
      logic unused_fifo_wr;  // native write side not used in this mode (D-S1 convention)
      assign unused_fifo_wr = ^{fifo_wr_en, fifo_wr_data};
      //spyglass enable_block W528
    end

    if (BUS_SIDE == 1) begin : g_rd_native
      // Native side pops; DATA is WO for the bus.
      assign core_rd_en      = fifo_rd_en;
      assign fifo_rd_data    = core_rd_data;
      assign fifo_ecc_uncorr = core_ecc_uncorr;
      //spyglass disable_block W528
      logic unused_bus_pop;  // bus pop not used in this mode
      assign unused_bus_pop = bus_pop;
      //spyglass enable_block W528
    end else begin : g_rd_bus
      assign core_rd_en      = bus_pop;
      assign fifo_rd_data    = '0;
      assign fifo_ecc_uncorr = 1'b0;
      //spyglass disable_block W528
      logic unused_fifo_rd;  // native read side not used in this mode (D-S1 convention)
      assign unused_fifo_rd = fifo_rd_en;
      //spyglass enable_block W528
    end

    // Head for DATA reads and PEEK: valid whenever the core runs FWFT.
    if (CoreFwft == 1) begin : g_head
      assign head_data = core_rd_data;
    end else begin : g_no_head
      assign head_data = '0;  // BUS_SIDE 1, FWFT 0: no visible head (PEEK reads 0)
    end
  endgenerate

  // -------------------------------------------------------------------------
  // Thresholds clipped to DEPTH
  // -------------------------------------------------------------------------
  logic [CW-1:0] af_core;  // almost-full threshold for the core
  logic [CW-1:0] ae_core;  // almost-empty threshold for the core

  assign af_core = ({1'b0, af_thresh} > Depth17) ? DepthC : af_thresh[CW-1:0];
  assign ae_core = ({1'b0, ae_thresh} > Depth17) ? DepthC : ae_thresh[CW-1:0];

  // -------------------------------------------------------------------------
  // FIFO
  // -------------------------------------------------------------------------
  logic [CW-1:0] count;         // fill level
  logic          unused_ovf;    // core sticky flags: not used (see header)
  logic          unused_unf;

  claude_fifo_sync #(
    .W         (DATA_W),
    .DEPTH     (DEPTH),
    .FWFT      (CoreFwft),
    .MEM_STYLE (MEM_STYLE),
    .TECH      (TECH),
    .ECC_EN    (ECC_EN)
  ) u_fifo (
    .clk          (clk),
    .rst_n        (rst_n),
    .clr          (clr),
    .wr_en        (core_wr_en),
    .wr_data      (core_wr_data),
    .full         (core_full),
    .rd_en        (core_rd_en),
    .rd_data      (core_rd_data),
    .empty        (core_empty),
    .count        (count),
    .af_thresh    (af_core),
    .ae_thresh    (ae_core),
    .almost_full  (st_almost_full),
    .almost_empty (st_almost_empty),
    .overflow     (unused_ovf),
    .underflow    (unused_unf),
    .ecc_inj      (ecc_inj),
    .ecc_corr     (core_ecc_corr),
    .ecc_uncorr   (core_ecc_uncorr),
    .test_mode_i  (test_mode_i),
    .scan_en_i    (scan_en_i)
  );

  //spyglass disable_block W528
  logic unused_flags;  // core sticky flags: the regfile keeps W1C copies from the events
  assign unused_flags = unused_ovf ^ unused_unf;
  //spyglass enable_block W528

  assign st_full       = core_full;
  assign st_empty      = core_empty;
  assign fifo_full     = core_full;
  assign fifo_empty    = core_empty;
  assign st_level      = 16'(count);
  assign ev_ecc_corr   = core_ecc_corr;
  assign ev_ecc_uncorr = core_ecc_uncorr;

  // Refused accesses (the core ignores wr_en / rd_en during a flush).
  assign ev_overflow  = core_wr_en & core_full & ~clr;
  assign ev_underflow = core_rd_en & core_empty & ~clr;

  // -------------------------------------------------------------------------
  // DMA requests
  // -------------------------------------------------------------------------
  logic dma_act;  // DMA request or ack (idle detection)

  generate
    if (HAS_DMA == 1) begin : g_dma
      logic [3:0]  push_hist_q;    // accepted pushes of the last 4 cycles
      logic [2:0]  push_pend;      // number of them
      logic [16:0] free_e;         // free entries
      logic [16:0] ready_e;        // entries that have reached the read port
      logic [16:0] unit;           // DMA unit, 1 << BURST
      logic [16:0] tx_thr;         // max(unit, TX_WM)
      logic [16:0] rx_thr;         // max(unit, RX_WM)
      logic        tx_req_d, tx_req_q;
      logic        rx_req_d, rx_req_q;
      logic        tx_out_q, rx_out_q;  // a request was raised and not yet acked
      logic        push_acc;       // accepted push

      assign push_acc  = core_wr_en & ~core_full & ~clr;
      assign push_pend = 3'(push_hist_q[0]) + 3'(push_hist_q[1]) +
                         3'(push_hist_q[2]) + 3'(push_hist_q[3]);
      assign free_e    = Depth17 - 17'(count);
      assign ready_e   = (17'(count) > 17'(push_pend)) ? 17'(count) - 17'(push_pend) : '0;
      assign unit      = 17'(1) << dma_burst;
      assign tx_thr    = (17'(dma_tx_wm) > unit) ? 17'(dma_tx_wm) : unit;
      assign rx_thr    = (17'(dma_rx_wm) > unit) ? 17'(dma_rx_wm) : unit;
      assign tx_req_d  = (BUS_SIDE != 2) && dma_tx_en && (free_e >= tx_thr);
      assign rx_req_d  = (BUS_SIDE != 1) && dma_rx_en && (ready_e >= rx_thr);

      // Push history for the ready count
      always_ff @(posedge clk) begin : p_push_hist
        if (!rst_n) begin
          push_hist_q <= '0;
        end else begin
          push_hist_q <= {push_hist_q[2:0], push_acc};
        end
      end

      // Registered requests and outstanding flags (an ack clears the flag)
      always_ff @(posedge clk) begin : p_dma_req
        if (!rst_n) begin
          tx_req_q <= 1'b0;
          rx_req_q <= 1'b0;
          tx_out_q <= 1'b0;
          rx_out_q <= 1'b0;
        end else begin
          tx_req_q <= tx_req_d;
          rx_req_q <= rx_req_d;
          tx_out_q <= dma_tx_ack_i ? 1'b0 : (tx_out_q | tx_req_q);
          rx_out_q <= dma_rx_ack_i ? 1'b0 : (rx_out_q | rx_req_q);
        end
      end

      assign dma_tx_req_o  = tx_req_q;
      assign dma_rx_req_o  = rx_req_q;
      assign ev_tx_ack_err = dma_tx_ack_i & ~(tx_out_q | tx_req_q);
      assign ev_rx_ack_err = dma_rx_ack_i & ~(rx_out_q | rx_req_q);
      assign dma_act       = tx_req_q | rx_req_q | dma_tx_ack_i | dma_rx_ack_i;
    end else begin : g_no_dma
      assign dma_tx_req_o  = 1'b0;
      assign dma_rx_req_o  = 1'b0;
      assign ev_tx_ack_err = 1'b0;
      assign ev_rx_ack_err = 1'b0;
      assign dma_act       = 1'b0;
      //spyglass disable_block W528
      logic unused_dma;  // DMA ports and controls unused with HAS_DMA = 0
      assign unused_dma = ^{dma_tx_ack_i, dma_rx_ack_i, dma_tx_en, dma_rx_en, dma_burst,
                            dma_tx_wm, dma_rx_wm};
      //spyglass enable_block W528
    end
  endgenerate

  // -------------------------------------------------------------------------
  // idle_o
  // -------------------------------------------------------------------------
  generate
    if (BUS_SIDE == 0) begin : g_idle
      logic       quiet;    // no access, DMA activity or flush this cycle
      logic [6:0] quiet_q;  // the previous seven cycles were quiet
      logic       idle_q;   // registered idle_o

      assign quiet = ~bus_act & ~dma_act & ~clr_req;

      // Quiet-cycle history and the registered idle output (0 in test mode)
      always_ff @(posedge clk) begin : p_idle
        if (!rst_n) begin
          quiet_q <= '0;
          idle_q  <= 1'b0;
        end else begin
          quiet_q <= {quiet_q[5:0], quiet};
          idle_q  <= quiet & (&quiet_q) & ~test_mode_i;
        end
      end

      assign idle_o = idle_q;
    end else begin : g_no_idle
      // Native port present: sampled every cycle, no wake path -> never idle
      assign idle_o = 1'b0;
      //spyglass disable_block W528
      logic unused_idle;  // activity inputs not needed without idle detection
      assign unused_idle = bus_act ^ dma_act;
      //spyglass enable_block W528
    end
  endgenerate

endmodule : fifo_core
