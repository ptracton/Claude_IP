// claude_clk_mux2.sv - glitch-free 2:1 clock multiplexer (shared clock cell).
//
// clk_o is clk0_i (sel_i = 0) or clk1_i (sel_i = 1), switched without a runt pulse: the old
// clock is stopped after a full high phase, clk_o stays low, and the new clock starts with a
// full high phase. The two clocks may be unrelated (any ratio, any phase). Spec:
// .agents/IP_SPEC_clk.md ("claude_clk_mux2"); DFT rule 1: .agents/IP_PLAN.md §3.9.
//
// Behaviour (generic structure, every TECH but TECH_XILINX):
//   - Side k (k = 0, 1) has an enable chain of SYNC_STAGES rising-edge flops in clk<k>_i,
//     input req<k> = (sel_i selects k) and the other side not busy; en<k> = the last chain
//     flop. busy<k>_q (one flop, set from the same edge as the chain) is 1 while any chain
//     flop is set and for one clk<k> cycle after en<k> falls, i.e. until the last gated high
//     phase of clk<k> has ended. The other side samples only this one flop (no glitch from a
//     multi-bit compare across the clock domains), so it starts only once side k is off.
//   - busy0_q and busy1_q are never 1 together (outside reset). The one remaining race is a
//     sel_i change within a flop's metastability window of busy<k>_q rising: the same class
//     of event as any synchronizer failure (both sides sample sel_i in their own chain).
//   - Each side's clock goes through claude_clk_icg (the enable is latched while the clock is
//     low), the two gated clocks are or-ed (claude_clk_or_cell), and claude_clk_mux_cell
//     selects test_clk_i while test_mode_i = 1 (a static select, DFT rule 1). test_mode_i
//     also drives the gates' te_i, so scan can clock the side flops through them.
//   - A switch takes SYNC_STAGES + 1 cycles of the old clock, then SYNC_STAGES + 1 of the new
//     one, plus the synchronizer uncertainty; clk_o is low in between. Both clocks must run
//     during a switch (a stopped old clock holds clk_o on it).
//   - Reset: rst0_n / rst1_n are synchronous, each in its own clock domain. A side in reset
//     goes through the same handshake as a switch: the RST_SEL side requests (sel_i ignored)
//     and comes on once the other side is not busy; the other side turns off. So clk_o runs
//     on the RST_SEL clock during reset (after one switch time), without a runt pulse whatever
//     was on before, and the two resets may be asserted in any order. After reset sel_i takes
//     over. The RST_SEL side's flops take their values from that handshake (its chain fills
//     with 1s), the other side's chain clears.
//   - sel_o = en1: 1 while clk1_i drives clk_o (a clk1_i-domain flop), 0 otherwise.
// TECH_XILINX: BUFGMUX_CTRL (glitch-free in hardware) switched by sel_i directly; rst0_n,
// rst1_n, test_clk_i and test_mode_i are ignored (tied 0 on FPGA) and sel_o = sel_i.
// Constraints: IP/common/synthesis/clk/claude_clk_mux2.sdc.
//
// Parameters:
//   TECH        : technology, 0..6 (claude_tech_pkg, default TECH_GENERIC)
//   SYNC_STAGES : enable synchronizer flops per side, 2..4 (default 2)
//   RST_SEL     : clock selected in reset, 0..1 (default 0)

module claude_clk_mux2 #(  // package names qualified: Yosys rejects an import
  parameter int unsigned TECH        = claude_tech_pkg::TECH_GENERIC,  // technology
  parameter int unsigned SYNC_STAGES = 2,                              // flops per side
  parameter int unsigned RST_SEL     = 0                               // clock in reset
) (
  input  logic clk0_i,       // clock 0
  input  logic clk1_i,       // clock 1 (unrelated to clk0_i)
  input  logic rst0_n,       // synchronous active-low reset, clk0_i domain
  input  logic rst1_n,       // synchronous active-low reset, clk1_i domain
  input  logic sel_i,        // 0 = clk0_i, 1 = clk1_i; asynchronous level
  input  logic test_clk_i,   // test clock
  input  logic test_mode_i,  // 1 = clk_o = test_clk_i (DFT)
  output logic clk_o,        // selected clock
  output logic sel_o         // 1 = clk1_i drives clk_o
);

  // -------------------------------------------------------------------------
  // Parameter checks (rtl.md 4f)
  // -------------------------------------------------------------------------
  localparam bit TechOk = (TECH <= claude_tech_pkg::TECH_MAX);
  localparam bit SyncOk = (SYNC_STAGES >= 2) && (SYNC_STAGES <= 4);
  localparam bit RstOk  = (RST_SEL <= 1);
  generate                                  // explicit generate: Quartus needs it
    if (!TechOk) begin : g_chk_tech
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_tech ();  // Quartus has no elaboration $error
`else
      $error("claude_clk_mux2: TECH = %0d out of range [0, 6]", TECH);
`endif
    end
    if (!SyncOk) begin : g_chk_sync
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_sync ();
`else
      $error("claude_clk_mux2: SYNC_STAGES = %0d out of range [2, 4]", SYNC_STAGES);
`endif
    end
    if (!RstOk) begin : g_chk_rst
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_rst ();
`else
      $error("claude_clk_mux2: RST_SEL = %0d out of range [0, 1]", RST_SEL);
`endif
    end
  endgenerate
`ifdef __ICARUS__
  initial begin : p_chk_icarus              // Icarus 12 ignores $error in generate
    if (!TechOk) $fatal(1, "claude_clk_mux2: TECH = %0d out of range [0, 6]", TECH);
    if (!SyncOk) $fatal(1, "claude_clk_mux2: SYNC_STAGES = %0d out of range [2, 4]",
                        SYNC_STAGES);
    if (!RstOk) $fatal(1, "claude_clk_mux2: RST_SEL = %0d out of range [0, 1]", RST_SEL);
  end
`endif

  // Side state (module scope: the formal harness binds to it).
  logic en0;       // side 0 enable (last chain flop)
  logic en1;       // side 1 enable
  logic busy0_q;   // side 0 on, coming on, or in its last cycle
  logic busy1_q;   // side 1 on, coming on, or in its last cycle

  generate
    // -----------------------------------------------------------------------
    // Generic structure: enable chains, ICGs, OR, test mux
    // -----------------------------------------------------------------------
    if (TECH != claude_tech_pkg::TECH_XILINX) begin : g_gen
      localparam int unsigned SS = SyncOk ? SYNC_STAGES : 2;
      logic [SS-1:0] s0_q;     // side 0 enable chain, s0_q[SS-1] = en0
      logic [SS-1:0] s1_q;     // side 1 enable chain
      logic          req0;     // side 0 may come on
      logic          req1;     // side 1 may come on
      logic          gclk0;    // clk0_i gated by en0
      logic          gclk1;    // clk1_i gated by en1
      logic          mclk;     // gclk0 | gclk1

      // In reset the request is RST_SEL's choice instead of sel_i's.
      assign req0 = (rst0_n ? !sel_i : (RST_SEL == 0)) && !busy1_q;
      assign req1 = (rst1_n ?  sel_i : (RST_SEL == 1)) && !busy0_q;

      // busy<k>_q <= any flop of the next chain value or of the chain now (the last flop now
      // is the trailing cycle): |{s<k>_q[SS-2:0], req<k>} | s<k>_q[SS-1]. The side that is not
      // RST_SEL clears its chain in reset (busy keeps the trailing cycle).
      always_ff @(posedge clk0_i) begin : p_side0
        if (!rst0_n && RST_SEL != 0) begin
          s0_q    <= '0;
          busy0_q <= (s0_q != '0);
        end else begin
          s0_q    <= {s0_q[SS-2:0], req0};
          busy0_q <= req0 || (s0_q != '0);
        end
      end

      always_ff @(posedge clk1_i) begin : p_side1
        if (!rst1_n && RST_SEL != 1) begin
          s1_q    <= '0;
          busy1_q <= (s1_q != '0);
        end else begin
          s1_q    <= {s1_q[SS-2:0], req1};
          busy1_q <= req1 || (s1_q != '0);
        end
      end

      assign en0   = s0_q[SS-1];
      assign en1   = s1_q[SS-1];
      assign sel_o = en1;

      claude_clk_icg #(
        .TECH (TECH)
      ) u_icg0 (
        .clk_i (clk0_i),
        .en_i  (en0),
        .te_i  (test_mode_i),  // DFT: test mode opens the gate (clk_o is test_clk_i then)
        .clk_o (gclk0)
      );

      claude_clk_icg #(
        .TECH (TECH)
      ) u_icg1 (
        .clk_i (clk1_i),
        .en_i  (en1),
        .te_i  (test_mode_i),  // DFT: test mode opens the gate (clk_o is test_clk_i then)
        .clk_o (gclk1)
      );

      claude_clk_or_cell #(
        .TECH (TECH)
      ) u_or (
        .a_i   (gclk0),
        .b_i   (gclk1),
        .clk_o (mclk)
      );

      claude_clk_mux_cell #(
        .TECH (TECH)
      ) u_mux (
        .clk0_i (mclk),
        .clk1_i (test_clk_i),
        .s_i    (test_mode_i),
        .clk_o  (clk_o)
      );
    end

    // -----------------------------------------------------------------------
    // TECH_XILINX: BUFGMUX_CTRL (claude_clk_mux_cell's Xilinx leaf) on sel_i
    // -----------------------------------------------------------------------
    if (TECH == claude_tech_pkg::TECH_XILINX) begin : g_xilinx
      // Ignored inputs (tied 0 on FPGA): read here so lint sees them used.
      //spyglass disable_block W528
      logic unused_in;
      assign unused_in = rst0_n | rst1_n | test_clk_i | test_mode_i;
      //spyglass enable_block W528
      assign en0     = !sel_i;
      assign en1     = sel_i;
      assign busy0_q = !sel_i;
      assign busy1_q = sel_i;
      assign sel_o   = sel_i;

      claude_clk_mux_cell #(
        .TECH (TECH)
      ) u_mux (
        .clk0_i (clk0_i),
        .clk1_i (clk1_i),
        .s_i    (sel_i),
        .clk_o  (clk_o)
      );
    end
  endgenerate

endmodule : claude_clk_mux2
