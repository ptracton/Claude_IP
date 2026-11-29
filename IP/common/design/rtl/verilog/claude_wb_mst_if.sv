// claude_wb_mst_if.sv — Claude memory bus to Wishbone B4 master adapter (shared component).
//
// Takes requests on the Claude memory bus (mem_*, the adapter is the target)
// and issues them as Wishbone B4 classic master cycles. It is the
// initiator-side counterpart of claude_wb_mem_if; one claude_<proto>_mem_if
// followed by a claude_<proto>_mst_if is a protocol bridge. The bus rules are
// in .agents/IP_SPEC_mem_bus.md (rules 1-5) and
// .agents/IP_SPEC_mem_bus_initiator.md (rules 6-9, mem_prot, timing).
//
// Protocol notes:
//   - One transfer at a time. mem_gnt_o is high whenever the adapter is idle;
//     a request is captured in its handshake cycle (cycle 0).
//   - Cycle 1 onwards: CYC_O = STB_O = 1 with the request's fields, held until
//     the slave terminates the cycle with ACK_I, ERR_I or RTY_I (classic
//     cycle). The cycle after ACK_I / ERR_I: mem_rvalid_o, with mem_rdata_o =
//     DAT_I and mem_err_o = ERR_I captured at the termination (ERR_I wins if a
//     slave raises both). A slave that acknowledges one clock after STB_O:
//     mem_rvalid_o in cycle 3, one transfer per 4 cycles.
//   - RTY_I: the cycle ends (CYC_O = STB_O = 0 for one clock) and is issued
//     again with the same fields, up to MAX_RETRY times. An RTY_I with no
//     retries left is answered with mem_err_o (mem_rdata_o = 0) and no further
//     bus cycle.
//   - Every Wishbone output and every mem_* output comes from a flop.
//   - ADR_O is the byte address mem_addr_i unchanged; SEL_O = mem_be_i on reads
//     and writes; DAT_O = mem_wdata_i.
//   - mem_prot_i is accepted and ignored: Wishbone has no protection signal
//     (spec, "Optional protection attribute mem_prot").
//   - During reset the bus is idle (CYC_O = STB_O = 0) and mem_gnt_o is 0.
//   - Address decoding (several slaves) belongs to the bus demux or the
//     bus_matrix. No DFT ports: no clock, reset or memory logic of its own.
//
// Parameters:
//   DATA_W    : data width, 8, 16, 32 or 64 (Wishbone port sizes; default 32)
//   ADDR_W    : byte address width, 1..64 (default 32)
//   MAX_RETRY : retries of a cycle terminated by RTY_I, 0..255 (default 4)

module claude_wb_mst_if #(
  parameter int unsigned DATA_W    = 32, // data bus width (8, 16, 32 or 64)
  parameter int unsigned ADDR_W    = 32, // byte address width (1..64)
  parameter int unsigned MAX_RETRY = 4   // retries after RTY_I (0..255)
) (
  // Wishbone B4 signals (master side)
  input  logic                  CLK_I,         // Wishbone clock
  input  logic                  RST_I,         // active-high synchronous reset
  output logic                  CYC_O,         // bus cycle valid
  output logic                  STB_O,         // strobe
  output logic                  WE_O,          // 1 = write
  output logic [ADDR_W-1:0]     ADR_O,         // byte address
  output logic [DATA_W-1:0]     DAT_O,         // write data
  output logic [DATA_W/8-1:0]   SEL_O,         // byte selects (reads and writes)
  input  logic [DATA_W-1:0]     DAT_I,         // read data
  input  logic                  ACK_I,         // normal termination
  input  logic                  ERR_I,         // error termination
  input  logic                  RTY_I,         // retry termination

  // Memory bus (target side)
  input  logic                  mem_req_i,     // request valid
  output logic                  mem_gnt_o,     // request accepted (adapter idle)
  input  logic                  mem_we_i,      // 1 = write
  input  logic [ADDR_W-1:0]     mem_addr_i,    // byte address (rule 6)
  input  logic [DATA_W/8-1:0]   mem_be_i,      // byte enables (rules 7-9)
  input  logic [DATA_W-1:0]     mem_wdata_i,   // write data
  input  logic [2:0]            mem_prot_i,    // protection (ignored: no Wishbone equivalent)
  output logic                  mem_rvalid_o,  // response valid (one cycle)
  output logic [DATA_W-1:0]     mem_rdata_o,   // read data (valid with mem_rvalid_o)
  output logic                  mem_err_o      // response is an error
);

  // -------------------------------------------------------------------------
  // Parameter checks (IP_SPEC_sideband.md rule 6)
  // -------------------------------------------------------------------------
  localparam bit DataWOk = (DATA_W == 8) || (DATA_W == 16) || (DATA_W == 32) || (DATA_W == 64);
  localparam bit OtherOk = (ADDR_W >= 1) && (ADDR_W <= 64) && (MAX_RETRY <= 255);
  generate
    if (!DataWOk) begin : g_chk_data_w
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_data_w ();   // Quartus has no elaboration $error
`else
      $error("claude_wb_mst_if: DATA_W = %0d out of range (8, 16, 32 or 64)", DATA_W);
`endif
    end
  endgenerate
  generate
    if (!OtherOk) begin : g_chk_other
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_other ();    // Quartus has no elaboration $error
`else
      $error("claude_wb_mst_if: ADDR_W = %0d (1..64) or MAX_RETRY = %0d (0..255) out of range",
             ADDR_W, MAX_RETRY);
`endif
    end
  endgenerate
`ifdef __ICARUS__
  // Icarus 12 ignores elaboration-time $error in generate blocks: check at time 0.
  initial begin : p_chk_icarus
    if (!DataWOk || !OtherOk)
      $fatal(1, "claude_wb_mst_if: DATA_W = %0d / ADDR_W = %0d / MAX_RETRY = %0d out of range",
             DATA_W, ADDR_W, MAX_RETRY);
  end
`endif

  // Retry counter width (at least one bit, also for MAX_RETRY = 0).
  localparam int unsigned CntW = (MAX_RETRY > 0) ? $clog2(MAX_RETRY + 1) : 1;
  // Sized constants, not CntW'(...) casts: Quartus rejects parameter-width casts (rtl.md 4g).
  localparam logic [CntW-1:0] CntMax = MAX_RETRY;
  localparam logic [CntW-1:0] CntOne = 1;

  typedef enum logic [1:0] {
    ST_IDLE  = 2'd0,
    ST_CYCLE = 2'd1,
    ST_GAP   = 2'd2
  } state_t;

  state_t          state_q, state_d;
  logic            gnt_q, gnt_d;       // registered mem_gnt_o: high in IDLE, low in reset
  logic            cyc_q, cyc_d;       // registered CYC_O = STB_O
  logic [CntW-1:0] rty_q, rty_d;       // retries used by the current request
  logic            accept;             // request handshake this cycle
  logic            term;               // ACK_I or ERR_I ends the cycle
  logic            retry;              // RTY_I ends the cycle (no ACK_I / ERR_I)
  logic            give_up;            // ... with no retries left

  assign accept  = mem_req_i & gnt_q;
  assign term    = (state_q == ST_CYCLE) & (ACK_I | ERR_I);
  assign retry   = (state_q == ST_CYCLE) & ~(ACK_I | ERR_I) & RTY_I;
  assign give_up = retry & (rty_q == CntMax);

  // State machine, next-state decode. CYC_O, STB_O and mem_gnt_o are registered
  // outputs of the state register below.
  always_comb begin : p_fsm_comb
    state_d = state_q;
    gnt_d   = gnt_q;
    cyc_d   = cyc_q;
    rty_d   = rty_q;
    case (state_q)
      // ST_IDLE: no cycle; mem_gnt_o high. A handshake starts the cycle.
      ST_IDLE: begin
        gnt_d = 1'b1;
        if (accept) begin
          state_d = ST_CYCLE;
          gnt_d   = 1'b0;
          cyc_d   = 1'b1;
          rty_d   = '0;
        end
      end
      // ST_CYCLE: CYC_O / STB_O held until ACK_I, ERR_I or RTY_I.
      ST_CYCLE: begin
        if (term || give_up) begin
          state_d = ST_IDLE;
          gnt_d   = 1'b1;
          cyc_d   = 1'b0;
        end else if (retry) begin
          state_d = ST_GAP;
          cyc_d   = 1'b0;
          rty_d   = rty_q + CntOne;
        end
      end
      // ST_GAP: one idle clock after RTY_I, then the same cycle again.
      ST_GAP: begin
        state_d = ST_CYCLE;
        cyc_d   = 1'b1;
      end
      // Unused encoding: back to IDLE with the bus idle.
      default: begin
        state_d = ST_IDLE;
        gnt_d   = 1'b0;
        cyc_d   = 1'b0;
        rty_d   = '0;
      end
    endcase
  end

  // State register.
  always_ff @(posedge CLK_I) begin : p_fsm_reg
    if (RST_I) begin
      state_q <= ST_IDLE;
      gnt_q   <= 1'b0;
      cyc_q   <= 1'b0;
      rty_q   <= '0;
    end else begin
      state_q <= state_d;
      gnt_q   <= gnt_d;
      cyc_q   <= cyc_d;
      rty_q   <= rty_d;
    end
  end

  assign CYC_O = cyc_q;
  assign STB_O = cyc_q;

  // Address, direction, data and selects: captured at the handshake, held for
  // the whole request (every retry repeats them).
  always_ff @(posedge CLK_I) begin : p_payload
    if (RST_I) begin
      WE_O  <= 1'b0;
      ADR_O <= '0;
      DAT_O <= '0;
      SEL_O <= '0;
    end else if (accept) begin
      WE_O  <= mem_we_i;
      ADR_O <= mem_addr_i;
      DAT_O <= mem_wdata_i;
      SEL_O <= mem_be_i;
    end
  end

  // Response: one-cycle mem_rvalid_o after the termination; an exhausted retry
  // is an error with no data.
  always_ff @(posedge CLK_I) begin : p_rsp
    if (RST_I) begin
      mem_rvalid_o <= 1'b0;
      mem_rdata_o  <= '0;
      mem_err_o    <= 1'b0;
    end else begin
      mem_rvalid_o <= term | give_up;
      if (term) begin
        mem_rdata_o <= DAT_I;
        mem_err_o   <= ERR_I;
      end else if (give_up) begin
        mem_rdata_o <= '0;
        mem_err_o   <= 1'b1;
      end
    end
  end

  assign mem_gnt_o = gnt_q;

  // mem_prot_i has no Wishbone equivalent (spec). Deliberately unread sink
  // (Verilator *unused* pattern); see IP/common/verification/mst_if/lint/waivers.md.
  //spyglass disable_block W528
  logic unused_prot;
  assign unused_prot = ^mem_prot_i;
  //spyglass enable_block W528

endmodule : claude_wb_mst_if
