// claude_skid_buffer.sv - 2-entry full-throughput register slice for the claude stream
// (shared component).
//
// Cuts every combinational path through a claude stream connection and keeps
// one beat per clock. It is what REG_IN = 1 and REG_OUT = 1 mean in
// .agents/IP_SPEC_stream.md ("Boundary registering"); the component spec is
// .agents/IP_SPEC_skid_buffer.md.
//
// Behaviour (REG = 1):
//   - Two beat registers: main drives m_data_*, skid catches the one beat that
//     arrives in the cycle the output stalls (s_data_tready is registered, so
//     it cannot drop in that cycle).
//   - s_data_tready, m_data_tvalid and the whole m_data_* payload come straight
//     from flops. m_data_tready reaches only flop enables and the main-register
//     source select. No combinational path between s_* and m_*.
//   - Latency 1 cycle, 1 beat per clock whenever the sink is ready, capacity
//     2 beats, strict order, nothing lost or duplicated.
//   - Reset: m_data_tvalid = 0 and s_data_tready = 0 while rst_n is low;
//     s_data_tready rises at the first edge after reset. Every flop is reset.
//   - Ready-less streams need nothing extra: with m_data_tready tied to 1 the
//     cell never fills and s_data_tready stays 1.
// REG = 0: wires (m_data_* = s_data_*, s_data_tready = m_data_tready), latency 0.
//
// Absent optional signals (UW = 0, IW = 0, HAS_KEEP = 0, spec decision D-S1):
// the port is still there, 1 bit wide; the input is ignored and the output is 0.
// No DFT ports: ordinary flops only (DFT rules 3 and 6), as for the bus cells.
//
// Parameters:
//   DW       : tdata width, 1..4096 (default 16)
//   UW       : tuser width, 0..64 (default 2; 0 = no tuser)
//   IW       : tid width, 0..16 (default 0; 0 = no tid)
//   HAS_KEEP : 1 = tkeep present (DW a multiple of 8), 0 = absent (default 0)
//   REG      : 1 = skid buffer (default), 0 = pass-through wires

module claude_skid_buffer #(
  parameter int unsigned DW       = 16, // tdata width (1..4096)
  parameter int unsigned UW       = 2,  // tuser width (0..64, 0 = absent)
  parameter int unsigned IW       = 0,  // tid width (0..16, 0 = absent)
  parameter int unsigned HAS_KEEP = 0,  // 1 = tkeep present (DW multiple of 8)
  parameter int unsigned REG      = 1   // 1 = skid buffer, 0 = pass-through
) (
  input  logic                                      clk,            // clock
  input  logic                                      rst_n,          // sync active-low reset

  // Input stream (the cell is the sink)
  input  logic                                      s_data_tvalid,  // input beat valid
  output logic                                      s_data_tready,  // input beat accepted
  input  logic [DW-1:0]                             s_data_tdata,   // payload
  input  logic                                      s_data_tlast,   // last beat of a frame
  input  logic [((UW > 0) ? UW : 1)-1:0]            s_data_tuser,   // UW = 0: ignored
  input  logic [((IW > 0) ? IW : 1)-1:0]            s_data_tid,     // IW = 0: ignored
  input  logic [((HAS_KEEP != 0) ? DW / 8 : 1)-1:0] s_data_tkeep,   // HAS_KEEP = 0: ignored

  // Output stream (the cell is the source)
  output logic                                      m_data_tvalid,  // output beat valid
  input  logic                                      m_data_tready,  // output beat accepted
  output logic [DW-1:0]                             m_data_tdata,   // payload
  output logic                                      m_data_tlast,   // last beat of a frame
  output logic [((UW > 0) ? UW : 1)-1:0]            m_data_tuser,   // UW = 0: 0
  output logic [((IW > 0) ? IW : 1)-1:0]            m_data_tid,     // IW = 0: 0
  output logic [((HAS_KEEP != 0) ? DW / 8 : 1)-1:0] m_data_tkeep    // HAS_KEEP = 0: 0
);

  // -------------------------------------------------------------------------
  // Parameter checks (rtl.md 4f)
  // -------------------------------------------------------------------------
  localparam bit DwOk   = (DW >= 1) && (DW <= 4096);
  localparam bit UwOk   = (UW <= 64);
  localparam bit IwOk   = (IW <= 16);
  localparam bit KeepOk = (HAS_KEEP <= 1) && ((HAS_KEEP == 0) || ((DW % 8) == 0));
  localparam bit RegOk  = (REG <= 1);
  generate
    if (!DwOk) begin : g_chk_dw
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_dw ();       // Quartus has no elaboration $error
`else
      $error("claude_skid_buffer: DW = %0d out of range [1, 4096]", DW);
`endif
    end
  endgenerate
  generate
    if (!UwOk) begin : g_chk_uw
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_uw ();       // Quartus has no elaboration $error
`else
      $error("claude_skid_buffer: UW = %0d out of range [0, 64]", UW);
`endif
    end
  endgenerate
  generate
    if (!IwOk) begin : g_chk_iw
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_iw ();       // Quartus has no elaboration $error
`else
      $error("claude_skid_buffer: IW = %0d out of range [0, 16]", IW);
`endif
    end
  endgenerate
  generate
    if (!KeepOk) begin : g_chk_keep
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_keep ();     // Quartus has no elaboration $error
`else
      $error("claude_skid_buffer: HAS_KEEP = %0d needs 0 or 1, and 1 needs DW a multiple of 8",
             HAS_KEEP);
`endif
    end
  endgenerate
  generate
    if (!RegOk) begin : g_chk_reg
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_reg ();      // Quartus has no elaboration $error
`else
      $error("claude_skid_buffer: REG = %0d out of range [0, 1]", REG);
`endif
    end
  endgenerate
`ifdef __ICARUS__
  // Icarus 12 ignores elaboration-time $error in generate blocks: check at time 0.
  initial begin : p_chk_icarus
    if (!DwOk || !UwOk || !IwOk || !KeepOk || !RegOk)
      $fatal(1, "claude_skid_buffer: DW/UW/IW/HAS_KEEP/REG = %0d/%0d/%0d/%0d/%0d out of range",
             DW, UW, IW, HAS_KEEP, REG);
  end
`endif

  // -------------------------------------------------------------------------
  // Beat packing: {tkeep, tid, tuser, tlast, tdata}, absent fields take no bits
  // -------------------------------------------------------------------------
  localparam int unsigned KW    = (HAS_KEEP != 0) ? DW / 8 : 0;  // tkeep bits stored
  localparam int unsigned UOff  = DW + 1;                        // tuser offset
  localparam int unsigned IOff  = UOff + UW;                     // tid offset
  localparam int unsigned KOff  = IOff + IW;                     // tkeep offset
  localparam int unsigned BeatW = KOff + KW;                     // stored beat width

  logic [BeatW-1:0] s_beat;  // input beat, packed
  logic [BeatW-1:0] m_beat;  // output beat, packed

  assign s_beat[DW-1:0] = s_data_tdata;
  assign s_beat[DW]     = s_data_tlast;
  assign m_data_tdata   = m_beat[DW-1:0];
  assign m_data_tlast   = m_beat[DW];

  // Absent inputs are deliberately unread (Verilator *unused* pattern);
  // see IP/common/verification/stream/lint/waivers.md.
  generate
    if (UW > 0) begin : g_user
      assign s_beat[UOff +: UW] = s_data_tuser;
      assign m_data_tuser       = m_beat[UOff +: UW];
    end else begin : g_no_user
      assign m_data_tuser = 1'b0;
      //spyglass disable_block W528
      logic unused_tuser;
      assign unused_tuser = s_data_tuser[0];
      //spyglass enable_block W528
    end
  endgenerate

  generate
    if (IW > 0) begin : g_id
      assign s_beat[IOff +: IW] = s_data_tid;
      assign m_data_tid         = m_beat[IOff +: IW];
    end else begin : g_no_id
      assign m_data_tid = 1'b0;
      //spyglass disable_block W528
      logic unused_tid;
      assign unused_tid = s_data_tid[0];
      //spyglass enable_block W528
    end
  endgenerate

  generate
    if (HAS_KEEP != 0) begin : g_keep
      assign s_beat[KOff +: KW] = s_data_tkeep;
      assign m_data_tkeep       = m_beat[KOff +: KW];
    end else begin : g_no_keep
      assign m_data_tkeep = 1'b0;
      //spyglass disable_block W528
      logic unused_tkeep;
      assign unused_tkeep = s_data_tkeep[0];
      //spyglass enable_block W528
    end
  endgenerate

  // Fill state of the skid buffer (REG = 1). Bit 0 is "main full" and drives
  // m_data_tvalid directly, so the output valid comes from a flop with no decode
  // after it. Declared at module scope: Icarus does not take typedefs inside
  // generate blocks.
  typedef enum logic [1:0] {
    ST_EMPTY = 2'b00,  // nothing held
    ST_ONE   = 2'b01,  // main full, skid empty
    ST_TWO   = 2'b11   // main and skid full
  } state_t;

  // -------------------------------------------------------------------------
  // REG = 1: skid buffer
  // -------------------------------------------------------------------------
  generate
    if (REG != 0) begin : g_reg

      state_t           state_q, state_d;
      logic             ready_q, ready_d;  // s_data_tready (own flop, no gate after it)
      logic             s_xfer;            // input transfer this cycle
      logic             m_xfer;            // output transfer this cycle
      logic             load_main;         // main register loads this cycle
      logic             main_from_skid;    // ... from skid (else from the input)
      logic             load_skid;         // skid register captures the input
      logic [BeatW-1:0] main_q;            // beat on m_data_*
      logic [BeatW-1:0] skid_q;            // second beat

      assign s_xfer = s_data_tvalid & ready_q;
      assign m_xfer = state_q[0] & m_data_tready;

      // Next-state decode.
      always_comb begin : p_fsm_comb
        state_d        = state_q;
        load_main      = 1'b0;
        main_from_skid = 1'b0;
        load_skid      = 1'b0;
        case (state_q)
          // ST_EMPTY: an input beat goes straight to main.
          ST_EMPTY: begin
            if (s_xfer) begin
              state_d   = ST_ONE;
              load_main = 1'b1;
            end
          end
          // ST_ONE: main drives the output. In + out: main takes the new beat;
          // in only: the new beat waits in skid; out only: empty.
          ST_ONE: begin
            if (s_xfer && m_xfer) begin
              load_main = 1'b1;
            end else if (s_xfer) begin
              state_d   = ST_TWO;
              load_skid = 1'b1;
            end else if (m_xfer) begin
              state_d = ST_EMPTY;
            end
          end
          // ST_TWO: input stalled (s_data_tready = 0). When main leaves,
          // skid moves into main.
          ST_TWO: begin
            if (m_xfer) begin
              state_d        = ST_ONE;
              load_main      = 1'b1;
              main_from_skid = 1'b1;
            end
          end
          // Unused encoding (2'b10): back to empty.
          default: begin
            state_d = ST_EMPTY;
          end
        endcase
      end

      // s_data_tready is high in every state but ST_TWO (state bit 1 clear).
      assign ready_d = ~state_d[1];

      // State register.
      always_ff @(posedge clk) begin : p_fsm_reg
        if (!rst_n) begin
          state_q <= ST_EMPTY;
          ready_q <= 1'b0;
        end else begin
          state_q <= state_d;
          ready_q <= ready_d;
        end
      end

      // Beat registers: load only on their enable (clock-gating friendly).
      always_ff @(posedge clk) begin : p_main
        if (!rst_n) begin
          main_q <= '0;
        end else if (load_main) begin
          main_q <= main_from_skid ? skid_q : s_beat;
        end
      end

      always_ff @(posedge clk) begin : p_skid
        if (!rst_n) begin
          skid_q <= '0;
        end else if (load_skid) begin
          skid_q <= s_beat;
        end
      end

      assign s_data_tready = ready_q;
      assign m_data_tvalid = state_q[0];
      assign m_beat        = main_q;

    end else begin : g_wire

      // -----------------------------------------------------------------------
      // REG = 0: pass-through wires
      // -----------------------------------------------------------------------
      assign s_data_tready = m_data_tready;
      assign m_data_tvalid = s_data_tvalid;
      assign m_beat        = s_beat;

      // No flops: clk and rst_n are deliberately unread.
      //spyglass disable_block W528
      logic unused_clk_rst;
      assign unused_clk_rst = clk ^ rst_n;
      //spyglass enable_block W528

    end
  endgenerate

endmodule : claude_skid_buffer
