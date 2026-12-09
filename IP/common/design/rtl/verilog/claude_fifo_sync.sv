// claude_fifo_sync.sv - Single-clock FIFO, native (non-bus) interface (shared component).
//
// Spec: .agents/IP_SPEC_fifo.md ("claude_fifo_sync (native)"). The bus versions
// (IP/system/fifo, fifo_sync_<proto>) wrap this core.
//
// Behaviour:
//   - Any DEPTH (not only powers of 2): the pointers wrap at DEPTH - 1 by compare.
//     A separate fill counter gives count / full / empty / almost_*; every status
//     output comes from a flop (no input -> flag combinational path).
//   - Accepted write = wr_en & !full; accepted read = rd_en & !empty. A write when
//     full (even with a read in the same cycle) or a read when empty is refused,
//     changes nothing and sets the sticky overflow / underflow flag.
//   - clr: synchronous flush (empties the FIFO, clears the sticky flags and any
//     read in flight); wr_en / rd_en in the same cycle are ignored.
//   - FWFT = 0: rd_data is the entry popped by an accepted rd_en, RL cycles later
//     (RL = 1, or 2 with ECC_EN = 1), held until the next pop; 0 after reset.
//   - FWFT = 1: rd_data shows the head while !empty (0 while empty); rd_en pops it.
//     MEM_STYLE 0 without ECC reads the flop array directly. Every other
//     configuration prefetches through the storage read pipeline into an output
//     buffer of RL + 1 entries (full throughput); the prefetched entries count in
//     count, and the capacity stays exactly DEPTH. A pushed entry reaches the
//     buffer 2 + RL edges later, so these configurations need DEPTH >= 2 + RL
//     (3, or 4 with ECC): full and empty are then never high together.
//   - Storage (MEM_STYLE): 0 = flops, 1 = inferred two-port RAM (synchronous read),
//     2 = sram_macro_dp from IP/system/sram (port A writes, port B reads, one clock;
//     macro depth = DEPTH rounded up to a power of 2). The storage array is never
//     reset (spec D-F5).
//   - ECC_EN = 1: every entry is stored as a SECDED codeword (claude_ecc_enc /
//     claude_ecc_dec, .agents/IP_SPEC_ecc.md); the decoder has its own pipeline
//     cycle. ecc_corr / ecc_uncorr: one registered pulse per delivered entry
//     (FWFT = 0: in the first cycle the entry is on rd_data; FWFT = 1: in the
//     cycle after the entry is popped). ecc_inj arms a 1-bit ([0]) or 2-bit ([1])
//     flip of codeword bit 0 (bits 0 and 1) for the next accepted write, as the
//     sram's ecc_inj_i.
//   - DFT: no clocks, resets or oscillators. test_mode_i / scan_en_i are present
//     in every configuration (uniform interface) and unused: the flop and RAM
//     styles need nothing (DFT0), and the SRAM style follows the sram IP, which has
//     no memory bypass (same waiver class).
//
// Parameters:
//   W         : entry width, 1..65536 (default 32); MEM_STYLE 2: 1..128;
//               ECC_EN 1: 1..4096
//   DEPTH     : entries, 1..65535 (default 16), any value; FWFT 1 with MEM_STYLE 1 / 2
//               or ECC_EN 1 (prefetch): >= 2 + RL (3, or 4 with ECC)
//   FWFT      : 0 = standard read (default), 1 = first-word fall-through
//   MEM_STYLE : 0 = flops (default), 1 = inferred RAM, 2 = sram macro
//   TECH      : MEM_STYLE 2 only: sram_pkg::TECH_* code, 0..6 (default 0 = GENERIC)
//   ECC_EN    : 1 = SECDED on every entry, 0 = none (default)

module claude_fifo_sync #(  // package functions are called qualified: Yosys rejects a header import
  parameter int unsigned W         = 32,  // entry width
  parameter int unsigned DEPTH     = 16,  // entries (any value)
  parameter int unsigned FWFT      = 0,   // 1 = first-word fall-through
  parameter int unsigned MEM_STYLE = 0,   // 0 flops, 1 inferred RAM, 2 sram macro
  parameter int unsigned TECH      = 0,   // MEM_STYLE 2: sram_pkg::TECH_* (0 = GENERIC)
  parameter int unsigned ECC_EN    = 0    // 1 = SECDED per entry
) (
  input  logic          clk,           // clock
  input  logic          rst_n,         // sync active-low reset
  input  logic          clr,           // sync flush (empties, clears sticky flags)

  // Write side
  input  logic          wr_en,         // push wr_data (ignored while full)
  input  logic [W-1:0]  wr_data,       // entry to push
  output logic          full,          // no room

  // Read side
  input  logic          rd_en,         // pop (ignored while empty)
  output logic [W-1:0]  rd_data,       // popped entry (FWFT 0) / head (FWFT 1)
  output logic          empty,         // nothing to read (FWFT 1: rd_data not valid)

  // Level and flags
  output logic [$clog2(DEPTH+1)-1:0] count,      // fill level, 0..DEPTH
  input  logic [$clog2(DEPTH+1)-1:0] af_thresh,  // almost_full  = count >= af_thresh
  input  logic [$clog2(DEPTH+1)-1:0] ae_thresh,  // almost_empty = count <= ae_thresh
  output logic          almost_full,   // registered
  output logic          almost_empty,  // registered
  output logic          overflow,      // sticky: wr_en while full
  output logic          underflow,     // sticky: rd_en while empty

  // ECC (ECC_EN = 1; otherwise inputs ignored, outputs 0)
  input  logic [1:0]    ecc_inj,       // arm 1-bit [0] / 2-bit [1] error on next write
  output logic          ecc_corr,      // pulse: delivered entry was corrected
  output logic          ecc_uncorr,    // pulse: delivered entry is uncorrectable

  // DFT
  input  logic          test_mode_i,   // test mode (unused, see header)
  input  logic          scan_en_i      // scan shift enable (unused, see header)
);

  // -------------------------------------------------------------------------
  // Parameter checks (rtl.md 4f)
  // -------------------------------------------------------------------------
  localparam bit WOk     = (W >= 1) && (W <= 65536) &&
                           ((MEM_STYLE != 2) || (W <= 128)) &&
                           ((ECC_EN == 0) || (W <= 4096));
  localparam bit DepthOk = (DEPTH >= 1) && (DEPTH <= 65535);
  localparam bit FwftOk  = (FWFT <= 1);
  localparam bit StyleOk = (MEM_STYLE <= 2);
  localparam bit TechOk  = (TECH <= 6);
  localparam bit EccOk   = (ECC_EN <= 1);
  // FWFT prefetch: an entry needs 2 + RL edges to reach the output buffer, so a smaller
  // DEPTH would be full and empty at once (spec v1.3, user decision 2026-12-08).
  localparam bit PrefOk  = !((FWFT == 1) && ((MEM_STYLE != 0) || (ECC_EN != 0)) &&
                             (DEPTH < 3 + ECC_EN));
  generate
    if (!WOk) begin : g_chk_w
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_w ();        // Quartus has no elaboration $error
`else
      $error("claude_fifo_sync: W = %0d out of range [1, 65536] (MEM_STYLE 2: 128, ECC_EN 1: 4096)",
             W);
`endif
    end
  endgenerate
  generate
    if (!DepthOk) begin : g_chk_depth
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_depth ();    // Quartus has no elaboration $error
`else
      $error("claude_fifo_sync: DEPTH = %0d out of range [1, 65535]", DEPTH);
`endif
    end
  endgenerate
  generate
    if (!FwftOk) begin : g_chk_fwft
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_fwft ();     // Quartus has no elaboration $error
`else
      $error("claude_fifo_sync: FWFT = %0d out of range [0, 1]", FWFT);
`endif
    end
  endgenerate
  generate
    if (!StyleOk) begin : g_chk_style
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_style ();    // Quartus has no elaboration $error
`else
      $error("claude_fifo_sync: MEM_STYLE = %0d out of range [0, 2]", MEM_STYLE);
`endif
    end
  endgenerate
  generate
    if (!TechOk) begin : g_chk_tech
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_tech ();     // Quartus has no elaboration $error
`else
      $error("claude_fifo_sync: TECH = %0d out of range [0, 6]", TECH);
`endif
    end
  endgenerate
  generate
    if (!EccOk) begin : g_chk_ecc
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_ecc ();      // Quartus has no elaboration $error
`else
      $error("claude_fifo_sync: ECC_EN = %0d out of range [0, 1]", ECC_EN);
`endif
    end
  endgenerate
  generate
    if (!PrefOk) begin : g_chk_pref
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_pref ();     // Quartus has no elaboration $error
`else
      $error("claude_fifo_sync: DEPTH = %0d below 2 + RL = %0d for FWFT with MEM_STYLE %0d / ECC_EN %0d",
             DEPTH, 3 + ECC_EN, MEM_STYLE, ECC_EN);
`endif
    end
  endgenerate
`ifdef __ICARUS__
  // Icarus 12 ignores elaboration-time $error in generate blocks: check at time 0.
  initial begin : p_chk_icarus
    if (!WOk || !DepthOk || !FwftOk || !StyleOk || !TechOk || !EccOk || !PrefOk)
      $fatal(1, "claude_fifo_sync: W/DEPTH/FWFT/MEM_STYLE/TECH/ECC_EN = %0d/%0d/%0d/%0d/%0d/%0d out of range",
             W, DEPTH, FWFT, MEM_STYLE, TECH, ECC_EN);
  end
`endif

  // -------------------------------------------------------------------------
  // Derived sizes
  // -------------------------------------------------------------------------
  localparam int unsigned CW   = $clog2(DEPTH + 1);                         // fill-count width
  localparam int unsigned AW   = (DEPTH > 1) ? $clog2(DEPTH) : 1;           // storage address
  localparam int unsigned CB   = (ECC_EN != 0) ? claude_ecc_pkg::ecc_check_bits(W) : 0;      // check bits
  localparam int unsigned SW   = W + CB;                                     // stored width
  localparam int unsigned DIRECT = ((MEM_STYLE == 0) && (ECC_EN == 0)) ? 1 : 0; // flop read, no pipe
  localparam int unsigned RL   = 1 + ECC_EN;                                 // read pipeline stages
  localparam int unsigned PREF = ((FWFT != 0) && (DIRECT == 0)) ? 1 : 0;     // FWFT prefetch
  localparam int unsigned OBD  = RL + 1;                                     // output buffer depth

  localparam logic [31:0] LastAddr32 = DEPTH - 1;                            // pointer wrap
  localparam logic [31:0] Depth32    = DEPTH;
  localparam logic [AW-1:0] LastAddr = LastAddr32[AW-1:0];
  localparam logic [CW-1:0] DepthCnt = Depth32[CW-1:0];

  // -------------------------------------------------------------------------
  // Control: accepted accesses, pointers, fill count, flags
  // -------------------------------------------------------------------------
  logic          full_q;          // full (flop)
  logic          empty_q;         // empty (flop): FWFT prefetch = output buffer empty
  logic          wr_acc;          // accepted write
  logic          rd_acc;          // accepted read
  logic          st_re;           // storage read issued this cycle
  logic          adv_rd;          // advance the storage read pointer
  logic [AW-1:0] wr_ptr_q;        // storage write pointer
  logic [AW-1:0] rd_ptr_q;        // storage read pointer
  logic [AW-1:0] wr_ptr_d;
  logic [AW-1:0] rd_ptr_d;
  logic [CW-1:0] count_q;         // fill level (every entry, incl. prefetched)
  logic [CW-1:0] count_d;
  logic          empty_d;         // empty next cycle (set in the read-path generate below)
  logic          almost_full_q;
  logic          almost_empty_q;
  logic          overflow_q;
  logic          underflow_q;

  assign wr_acc = wr_en & ~full_q & ~clr;
  assign rd_acc = rd_en & ~empty_q & ~clr;
  assign adv_rd = (PREF != 0) ? st_re : rd_acc;

  // Fill level: +1 per accepted write, -1 per accepted read.
  always_comb begin : p_count_d
    count_d = count_q;
    if (clr) begin
      count_d = '0;
    end else if (wr_acc && !rd_acc) begin
      count_d = count_q + 1'b1;
    end else if (!wr_acc && rd_acc) begin
      count_d = count_q - 1'b1;
    end
  end

  // Fill level and flags, all registered from the next-state values.
  always_ff @(posedge clk) begin : p_count
    if (!rst_n) begin
      count_q        <= '0;
      full_q         <= 1'b0;
      almost_full_q  <= (af_thresh == '0);
      almost_empty_q <= 1'b1;
    end else begin
      count_q        <= count_d;
      full_q         <= (count_d == DepthCnt);
      almost_full_q  <= (count_d >= af_thresh);
      almost_empty_q <= (count_d <= ae_thresh);
    end
  end

  // Empty: fill level 0, or (FWFT prefetch) nothing in the output buffer;
  // empty_d is decoded in the read-path generate (g_prefetch / g_direct_read).
  always_ff @(posedge clk) begin : p_empty
    if (!rst_n) begin
      empty_q <= 1'b1;
    end else begin
      empty_q <= empty_d;
    end
  end

  // Sticky refused-access flags.
  always_ff @(posedge clk) begin : p_sticky
    if (!rst_n || clr) begin
      overflow_q  <= 1'b0;
      underflow_q <= 1'b0;
    end else begin
      overflow_q  <= overflow_q  | (wr_en & full_q);
      underflow_q <= underflow_q | (rd_en & empty_q);
    end
  end

  // Storage pointers, wrapping at DEPTH - 1: next-state decode (defaults hold) ...
  always_comb begin : p_ptr_d
    wr_ptr_d = wr_ptr_q;
    rd_ptr_d = rd_ptr_q;
    if (clr) begin
      wr_ptr_d = '0;
      rd_ptr_d = '0;
    end else begin
      if (wr_acc) begin
        if (wr_ptr_q == LastAddr) wr_ptr_d = '0;
        else                      wr_ptr_d = wr_ptr_q + 1'b1;
      end
      if (adv_rd) begin
        if (rd_ptr_q == LastAddr) rd_ptr_d = '0;
        else                      rd_ptr_d = rd_ptr_q + 1'b1;
      end
    end
  end

  // ... and the registers only.
  always_ff @(posedge clk) begin : p_ptr
    if (!rst_n) begin
      wr_ptr_q <= '0;
      rd_ptr_q <= '0;
    end else begin
      wr_ptr_q <= wr_ptr_d;
      rd_ptr_q <= rd_ptr_d;
    end
  end

  assign full         = full_q;
  assign empty        = empty_q;
  assign count        = count_q;
  assign almost_full  = almost_full_q;
  assign almost_empty = almost_empty_q;
  assign overflow     = overflow_q;
  assign underflow    = underflow_q;

  // -------------------------------------------------------------------------
  // Write data: ECC encode and error injection
  // -------------------------------------------------------------------------
  logic [SW-1:0] st_wdata;  // stored word

  generate
    if (ECC_EN != 0) begin : g_enc
      logic [1:0]    inj_q;  // armed injection, consumed by the next accepted write
      logic [SW-1:0] code;   // encoded entry
      logic [SW-1:0] flip;   // injected bit flips

      claude_ecc_enc #(
        .K (W)
      ) u_enc (
        .data_i (wr_data),
        .code_o (code)
      );

      assign flip     = inj_q[1] ? {{(SW-2){1'b0}}, 2'b11} :
                        inj_q[0] ? {{(SW-1){1'b0}}, 1'b1}  : '0;
      assign st_wdata = code ^ flip;

      // Armed error injection (as the sram's ecc_inj_i).
      always_ff @(posedge clk) begin : p_inject
        if (!rst_n || clr) begin
          inj_q <= 2'b00;
        end else begin
          inj_q <= (wr_acc ? 2'b00 : inj_q) | ecc_inj;
        end
      end
    end else begin : g_no_enc
      assign st_wdata = wr_data;
      //spyglass disable_block W528
      logic unused_inj;
      assign unused_inj = ^ecc_inj;
      //spyglass enable_block W528
    end
  endgenerate

  // -------------------------------------------------------------------------
  // Storage: write port (wr_ptr) and read port (rd_ptr).
  //   st_rdata: word read by st_re, valid in the cycle after st_re.
  //   mem_comb: MEM_STYLE 0 only, the word at rd_ptr (combinational).
  // -------------------------------------------------------------------------
  logic [SW-1:0] st_rdata;
  logic [SW-1:0] mem_comb;

  generate
    if (MEM_STYLE == 0) begin : g_flops

      logic [SW-1:0] mem_q [DEPTH];  // storage array, not reset (D-F5)
      logic [SW-1:0] raw_q;          // read register (pipelined configurations)

      // Storage array: written only on an accepted write.
      always_ff @(posedge clk) begin : p_mem
        if (wr_acc) mem_q[wr_ptr_q] <= st_wdata;
      end

      assign mem_comb = mem_q[rd_ptr_q];

      // Read register: loads only on a storage read; reset so it is never X.
      always_ff @(posedge clk) begin : p_raw
        if (!rst_n || clr) begin
          raw_q <= '0;
        end else if (st_re) begin
          raw_q <= mem_comb;
        end
      end
      assign st_rdata = raw_q;

    end else if (MEM_STYLE == 1) begin : g_ram

      logic [SW-1:0] ram [DEPTH];    // inferred two-port RAM, not reset
      logic [SW-1:0] ram_q;          // RAM read register (no reset: RAM inference)

      // RAM write port.
      always_ff @(posedge clk) begin : p_ram_wr
        if (wr_acc) ram[wr_ptr_q] <= st_wdata;
      end

      // RAM read port, synchronous read.
      always_ff @(posedge clk) begin : p_ram_rd
        if (st_re) ram_q <= ram[rd_ptr_q];
      end

      assign st_rdata = ram_q;
      assign mem_comb = '0;

    end else begin : g_sram

      localparam int unsigned MD = 2 ** AW;  // macro depth: DEPTH rounded up to 2**n
      logic [SW-1:0] unused_a_rdata;         // port A only writes: read data not used

      sram_macro_dp #(
        .TECH       (TECH),
        .W          (SW),
        .D          (MD),
        .NLANES     (1),
        .COMMON_CLK (1'b1)
      ) u_mem (
        .a_clk       (clk),
        .a_cs_i      (wr_acc),
        .a_we_i      (1'b1),
        .a_addr_i    (wr_ptr_q),
        .a_wdata_i   (st_wdata),
        .a_lane_we_i (1'b1),
        // SpyGlass reports W528 on the connection, so the block covers it.
        //spyglass disable_block W528
        .a_rdata_o   (unused_a_rdata),
        //spyglass enable_block W528
        .b_clk       (clk),
        .b_cs_i      (st_re),
        .b_we_i      (1'b0),
        .b_addr_i    (rd_ptr_q),
        .b_wdata_i   ('0),
        .b_lane_we_i (1'b0),
        .b_rdata_o   (st_rdata),
        .ls_i        (1'b0),
        .ds_i        (1'b0),
        .sd_i        (1'b0)
      );

      assign mem_comb = '0;

    end
  endgenerate

  // -------------------------------------------------------------------------
  // Read pipeline: storage read (v1) [-> ECC decode register (v2)] -> result
  // -------------------------------------------------------------------------
  logic          v1_q;      // st_rdata valid this cycle
  logic          res_v;     // result valid this cycle (one per storage read)
  logic [W-1:0]  res_data;  // result data
  logic          res_corr;  // result was corrected
  logic          res_unc;   // result is uncorrectable

  // Storage read valid.
  always_ff @(posedge clk) begin : p_v1
    if (!rst_n || clr) begin
      v1_q <= 1'b0;
    end else begin
      v1_q <= st_re;
    end
  end

  generate
    if (ECC_EN != 0) begin : g_dec
      logic [W-1:0] dec_data;
      logic         dec_single;
      logic         dec_double;
      logic         v2_q;       // decoded result valid
      logic [W-1:0] dec_q;      // decoded result
      logic         corr_q;     // decoded result was corrected (pulse with v2_q)
      logic         unc_q;      // decoded result is uncorrectable (pulse with v2_q)

      claude_ecc_dec #(
        .K (W)
      ) u_dec (
        .code_i   (st_rdata),
        .data_o   (dec_data),
        .single_o (dec_single),
        .double_o (dec_double)
      );

      // Decoder register: its own pipeline cycle; loads only on a valid read.
      always_ff @(posedge clk) begin : p_dec
        if (!rst_n || clr) begin
          dec_q <= '0;
        end else if (v1_q) begin
          dec_q <= dec_data;
        end
      end

      // Decoder flags: one-cycle pulses, valid with v2_q.
      always_ff @(posedge clk) begin : p_dec_flags
        if (!rst_n || clr) begin
          corr_q <= 1'b0;
          unc_q  <= 1'b0;
        end else begin
          corr_q <= v1_q & dec_single;
          unc_q  <= v1_q & dec_double;
        end
      end

      // Decoded result valid.
      always_ff @(posedge clk) begin : p_v2
        if (!rst_n || clr) begin
          v2_q <= 1'b0;
        end else begin
          v2_q <= v1_q;
        end
      end

      assign res_v    = v2_q;
      assign res_data = dec_q;
      assign res_corr = corr_q;
      assign res_unc  = unc_q;
    end else begin : g_no_dec
      assign res_v    = v1_q;
      assign res_data = st_rdata[W-1:0];
      assign res_corr = 1'b0;
      assign res_unc  = 1'b0;
    end
  endgenerate

  // -------------------------------------------------------------------------
  // Read side
  // -------------------------------------------------------------------------
  logic ecc_corr_s;  // ECC pulses (from flops in every configuration)
  logic ecc_unc_s;

  generate
    if (PREF != 0) begin : g_prefetch

      // FWFT with a read pipeline: issue storage reads ahead into an output
      // buffer of OBD = RL + 1 entries. Issue rule (pop-adjusted, so one entry
      // per clock is sustained): entries in storage, and buffered + in flight
      // - popped this cycle < OBD.
      localparam int unsigned OPW = (OBD > 2) ? 2 : 1;  // buffer pointer width

      logic [W+1:0]   ob_mem [OBD];  // {uncorr, corr, data}
      logic [OPW-1:0] ob_wp_q;
      logic [OPW-1:0] ob_rp_q;
      logic [OPW-1:0] ob_wp_d;
      logic [OPW-1:0] ob_rp_d;
      logic [2:0]     ob_cnt_q;      // buffered entries
      logic [2:0]     ob_cnt_d;
      logic [2:0]     infl_q;        // storage reads issued, result not yet buffered
      logic [CW-1:0]  st_cnt_q;      // entries in storage not yet read
      logic [W+1:0]   head;

      localparam logic [31:0]    ObLast32 = OBD - 1;
      localparam logic [OPW-1:0] ObLast   = ObLast32[OPW-1:0];  // buffer pointer wrap

      assign st_re = (st_cnt_q != '0) &&
                     ((32'(ob_cnt_q) + 32'(infl_q) - 32'(rd_acc)) < OBD);

      // Buffered-entry count next cycle (drives empty_q).
      always_comb begin : p_ob_cnt_d
        ob_cnt_d = ob_cnt_q;
        if (clr) begin
          ob_cnt_d = 3'd0;
        end else if (res_v && !rd_acc) begin
          ob_cnt_d = ob_cnt_q + 3'd1;
        end else if (!res_v && rd_acc) begin
          ob_cnt_d = ob_cnt_q - 3'd1;
        end
      end
      assign empty_d = (ob_cnt_d == 3'd0);

      // Output buffer pointers, wrapping at OBD - 1: next-state decode.
      always_comb begin : p_ob_ptr_d
        ob_wp_d = ob_wp_q;
        ob_rp_d = ob_rp_q;
        if (clr) begin
          ob_wp_d = '0;
          ob_rp_d = '0;
        end else begin
          if (res_v) begin
            if (ob_wp_q == ObLast) ob_wp_d = '0;
            else                   ob_wp_d = ob_wp_q + 1'b1;
          end
          if (rd_acc) begin
            if (ob_rp_q == ObLast) ob_rp_d = '0;
            else                   ob_rp_d = ob_rp_q + 1'b1;
          end
        end
      end

      // Prefetch bookkeeping.
      always_ff @(posedge clk) begin : p_pref
        if (!rst_n || clr) begin
          ob_wp_q  <= '0;
          ob_rp_q  <= '0;
          ob_cnt_q <= 3'd0;
          infl_q   <= 3'd0;
          st_cnt_q <= '0;
        end else begin
          ob_cnt_q <= ob_cnt_d;
          ob_wp_q  <= ob_wp_d;
          ob_rp_q  <= ob_rp_d;
          infl_q   <= infl_q + {2'b00, st_re} - {2'b00, res_v};
          st_cnt_q <= st_cnt_q + {{(CW-1){1'b0}}, wr_acc} - {{(CW-1){1'b0}}, st_re};
        end
      end

      // Output buffer storage: loads only when a result arrives.
      always_ff @(posedge clk) begin : p_ob
        if (!rst_n) begin
          for (int unsigned i = 0; i < OBD; i++) ob_mem[i] <= '0;
        end else if (res_v) begin
          ob_mem[ob_wp_q] <= {res_unc, res_corr, res_data};
        end
      end

      assign head    = ob_mem[ob_rp_q];
      assign rd_data = empty_q ? '0 : head[W-1:0];

      logic ecc_corr_q;
      logic ecc_unc_q;

      // ECC pulses: the cycle after the entry is popped.
      always_ff @(posedge clk) begin : p_ecc_pulse
        if (!rst_n || clr) begin
          ecc_corr_q <= 1'b0;
          ecc_unc_q  <= 1'b0;
        end else begin
          ecc_corr_q <= rd_acc & head[W];
          ecc_unc_q  <= rd_acc & head[W+1];
        end
      end
      assign ecc_corr_s = ecc_corr_q;
      assign ecc_unc_s  = ecc_unc_q;

    end else begin : g_direct_read

      // Standard read, or FWFT straight from the flop array: the storage read
      // pointer moves with the pop.
      assign st_re      = rd_acc & (FWFT == 0);
      assign empty_d    = (count_d == '0);  // no output buffer: empty with the fill level

      if (FWFT != 0) begin : g_fwft_flops
        // FWFT, MEM_STYLE 0, no ECC: head straight from the flop array.
        assign rd_data = empty_q ? '0 : mem_comb[W-1:0];
      end else if ((ECC_EN != 0) || (MEM_STYLE == 0)) begin : g_hold_self
        // The result register (decoder or flop read register) holds by itself.
        assign rd_data = res_data;
      end else begin : g_hold_mux
        // RAM / SRAM, no ECC: show the fresh read, then hold it.
        logic [W-1:0] hold_q;

        // Last delivered entry.
        always_ff @(posedge clk) begin : p_hold
          if (!rst_n || clr) begin
            hold_q <= '0;
          end else if (res_v) begin
            hold_q <= res_data;
          end
        end
        assign rd_data = res_v ? res_data : hold_q;
      end

      // ECC pulses: the decoder's flag flops, in the entry's first cycle on
      // rd_data (always 0 without ECC, and for FWFT from the flop array).
      assign ecc_corr_s = res_corr;
      assign ecc_unc_s  = res_unc;

    end
  endgenerate

  assign ecc_corr   = ecc_corr_s;
  assign ecc_uncorr = ecc_unc_s;

  // Signals that only some configurations read (flop read port, result
  // stream), sunk so every configuration lints clean.
  //spyglass disable_block W528
  logic unused_cfg;
  assign unused_cfg = res_v ^ (^res_data) ^ (^mem_comb);
  //spyglass enable_block W528

  // DFT inputs: nothing to act on (see header, waiver class DFT0).
  //spyglass disable_block W528
  logic unused_dft;
  assign unused_dft = test_mode_i ^ scan_en_i;
  //spyglass enable_block W528

endmodule : claude_fifo_sync
