// claude_std_regs_fv.sv - formal harness for claude_std_regs, bound into the verification
// wrapper claude_std_regs_syn (SV module or VHDL entity). Spec: .agents/IP_SPEC_sideband.md
// v1.1 (standard register block, interrupts, soft reset, register access errors).
//
// Every port is an input (bind-friendly); the solver drives every DUT input freely, no
// assumptions. Two kinds of checks:
//
//   miter     a shadow model of the whole block written from the spec (the same model as
//             the benches), reset and clocked with the DUT. Every output must equal the
//             model's every cycle after reset: a_rd_val (rd_val for any rd_addr), a_wr_bad,
//             a_rd_bad, a_freeze, a_err_en, a_frz_act, a_soft, a_halt, a_abort, a_irq,
//             a_evt_en, a_dma. With free inputs this is equivalence with the model.
//   spec      properties stated directly from the spec text, independent of the model:
//             a_set_wins    a sticky event shows in IRQ_STATUS at the next edge whatever is
//                           written that cycle (unless the soft reset clears it)
//             a_soft_clr    the cycle after a soft reset pulse no sticky cause is pending
//             a_tm_pulses   no soft reset or abort pulse in test mode
//             a_outside     addresses outside 0x3F0-0x3FF read 0 with no error
//             a_level       a level cause reads as its input
//             a_ro          STD_ID / STD_VERSION / STD_PARAMS read their constants
//   covers    irq_o rising, soft reset, abort, set-wins, IRQ_OVF set, EVT_MISS set
//
// Parameters come from the bind (claude_std_regs_fv_cfg.svh).

module claude_std_regs_fv #(
  parameter int unsigned IRQ_N          = 7,
  parameter int unsigned STICKY_LO      = 120,   // 0x0078
  parameter int unsigned STICKY_HI      = 0,
  parameter int unsigned HAS_DMA        = 1,
  parameter int unsigned HAS_FREEZE_ACT = 0,
  parameter int unsigned HAS_HALT       = 0,
  parameter int unsigned HAS_FRAME_ERR  = 0,
  parameter int unsigned EVT_N          = 0,
  parameter int unsigned MISS_LO        = 0,
  parameter int unsigned MISS_HI        = 0
) (
  input  logic             clk,
  input  logic             rst_n,
  input  logic             test_mode_i,
  input  logic             wr_en,
  input  logic [9:0]       wr_addr,
  input  logic [31:0]      wr_data,
  input  logic [3:0]       wr_strb,
  input  logic [9:0]       rd_addr,
  input  logic [31:0]      rd_val,
  input  logic             wr_bad,
  input  logic             rd_bad,
  input  logic             reg_err_i,
  input  logic             dbg_freeze_i,
  input  logic             freeze_o,
  input  logic             err_en_o,
  input  logic [1:0]       freeze_action_o,
  input  logic             soft_rst_o,
  input  logic             soft_busy_i,
  input  logic             halt_req_o,
  input  logic             abort_o,
  input  logic             halted_i,
  input  logic             frame_err_i,
  input  logic [IRQ_N-1:0] irq_level_i,
  input  logic [IRQ_N-1:0] irq_event_i,
  input  logic             irq_o,
  input  logic [31:0]      evt_en_o,
  input  logic [31:0]      evt_miss_i,
  input  logic             dma_tx_en_o,
  input  logic             dma_rx_en_o,
  input  logic [1:0]       dma_burst_o,
  input  logic [11:0]      dma_tx_wm_o,
  input  logic [11:0]      dma_rx_wm_o,
  input  logic             dma_tx_ack_err_i,
  input  logic             dma_rx_ack_err_i,
  input  logic [15:0]      dma_level_i
);

  localparam logic [31:0] STD_ID  = 32'h00FE_1234;
  localparam logic [31:0] STD_VER = 32'h0001_0203;
  localparam logic [31:0] STD_PAR = 32'h4321_0100;
  localparam logic [31:0] IMASK  = (IRQ_N >= 32) ? 32'hFFFF_FFFF : ((32'd1 << IRQ_N) - 32'd1);
  localparam logic [31:0] STICKY = {STICKY_HI[15:0], STICKY_LO[15:0]} & IMASK;
  localparam logic [31:0] LEVEL  = ~STICKY & IMASK;
  localparam logic [31:0] EMASK  = (EVT_N >= 32) ? 32'hFFFF_FFFF : ((32'd1 << EVT_N) - 32'd1);
  localparam logic [31:0] MMASK  = {MISS_HI[15:0], MISS_LO[15:0]};

  // ---- Shadow model --------------------------------------------------------------------
  logic        m_frz_en, m_err_en, m_halt, m_soft_q, m_abort_q, m_irq_q, m_fe, m_re;
  logic [1:0]  m_act;
  logic [31:0] m_ien, m_stk, m_ovf, m_een, m_miss;
  logic [27:0] m_dctl;
  logic [1:0]  m_ack;

  wire         wsel  = (wr_addr[9:4] == 6'h3F);
  wire  [3:0]  off   = wr_addr[3:0];
  wire         wbad  = wsel && (off <= 4'h2);
  wire         we    = wr_en && wsel && !wbad;
  wire  [31:0] wm    = {{8{wr_strb[3]}}, {8{wr_strb[2]}}, {8{wr_strb[1]}}, {8{wr_strb[0]}}};
  wire  [31:0] w1    = wr_data & wm;
  wire         sft   = m_soft_q && !test_mode_i;
  wire  [31:0] lvl   = 32'(irq_level_i);
  wire  [31:0] st    = (m_stk & STICKY) | (lvl & LEVEL);
  wire  [31:0] hw    = 32'(irq_event_i) & STICKY;
  wire  [31:0] swset = (we && off == 4'h6) ? (w1 & STICKY) : '0;
  wire  [31:0] w1c   = (we && off == 4'h4) ? (w1 & STICKY) : '0;
  wire  [31:0] ow1c  = (we && off == 4'h7) ? (w1 & STICKY) : '0;
  wire  [31:0] mset  = evt_miss_i & MMASK;
  wire  [31:0] mclr  = (we && off == 4'h9) ? (w1 & MMASK) : '0;
  wire  [1:0]  aset  = {dma_rx_ack_err_i, dma_tx_ack_err_i};
  wire  [1:0]  aclr  = (we && off == 4'hB) ? w1[1:0] : 2'b00;
  wire         fe_set = (HAS_FRAME_ERR != 0) && frame_err_i;
  wire         fe_clr = we && off == 4'hD && w1[2];
  wire         re_clr = we && off == 4'hD && w1[3];

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      m_frz_en <= 1'b1;  m_err_en <= 1'b1;  m_act <= 2'b00;  m_halt <= 1'b0;
      m_soft_q <= 1'b0;  m_abort_q <= 1'b0; m_irq_q <= 1'b0;
      m_ien <= '0;  m_stk <= '0;  m_ovf <= '0;  m_een <= '0;  m_miss <= '0;
      m_dctl <= '0; m_ack <= 2'b00;  m_fe <= 1'b0;  m_re <= 1'b0;
    end else begin
      m_irq_q <= ((st & m_ien) != '0);
      if (sft) begin
        m_stk <= '0;  m_ovf <= '0;  m_miss <= '0;  m_ack <= 2'b00;  m_fe <= 1'b0;  m_re <= 1'b0;
      end else begin
        m_ovf  <= (m_ovf & ~ow1c) | (hw & m_stk);
        m_stk  <= (m_stk & ~w1c) | hw | swset;
        m_miss <= (m_miss & ~mclr) | mset;
        if (HAS_DMA != 0) m_ack <= (m_ack & ~aclr) | aset;
        m_fe   <= fe_set | (m_fe & ~fe_clr);
        m_re   <= reg_err_i | (m_re & ~re_clr);
      end
      if (we && off == 4'h5) m_ien <= ((m_ien & ~wm) | w1) & IMASK;
      if (we && off == 4'h3) begin
        if (wr_strb[0]) begin
          m_frz_en <= wr_data[0];
          if (HAS_FREEZE_ACT != 0) m_act <= wr_data[2:1];
          m_err_en <= wr_data[3];
        end
        if (wr_strb[1] && HAS_HALT != 0) m_halt <= wr_data[9];
      end
      m_soft_q  <= we && off == 4'h3 && w1[8];
      m_abort_q <= we && off == 4'h3 && w1[10] && (HAS_HALT != 0);
      if (we && off == 4'h8) m_een <= ((m_een & ~wm) | w1) & EMASK;
      if (HAS_DMA != 0 && we && off == 4'hA) m_dctl <= (m_dctl & ~wm[27:0]) | w1[27:0];
    end
  end

  logic [31:0] exp_rd;
  always_comb begin
    exp_rd = '0;
    if (rd_addr[9:4] == 6'h3F) begin
      case (rd_addr[3:0])
        4'h0: exp_rd = STD_ID;
        4'h1: exp_rd = STD_VER;
        4'h2: exp_rd = STD_PAR;
        4'h3: exp_rd = 32'(m_frz_en) | (32'(m_act) << 1) | (32'(m_err_en) << 3) |
                       (32'(m_halt) << 9);
        4'h4: exp_rd = st;
        4'h5: exp_rd = m_ien;
        4'h7: exp_rd = m_ovf;
        4'h8: exp_rd = m_een;
        4'h9: exp_rd = m_miss;
        4'hA: exp_rd = (HAS_DMA != 0) ? {4'd0, m_dctl} : '0;
        4'hB: exp_rd = (HAS_DMA != 0) ? {dma_level_i, 14'd0, m_ack} : '0;
        4'hD: exp_rd = (32'(m_re) << 3) | (32'(m_fe) << 2) | (32'(sft | soft_busy_i) << 1) |
                       32'((HAS_HALT != 0) && halted_i);
        default: exp_rd = '0;
      endcase
    end
  end

  // ---- Miter ---------------------------------------------------------------------------
  default clocking @(posedge clk); endclocking
  default disable iff (!rst_n);

  a_rd_val   : assert property (rd_val == exp_rd);
  a_wr_bad   : assert property (wr_bad == wbad);
  a_rd_bad   : assert property (rd_bad == (rd_addr == 10'h3F6));
  a_freeze   : assert property (freeze_o == (dbg_freeze_i && m_frz_en));
  a_err_en   : assert property (err_en_o == m_err_en);
  a_frz_act  : assert property (freeze_action_o == m_act);
  a_soft     : assert property (soft_rst_o == sft);
  a_halt     : assert property (halt_req_o == m_halt);
  a_abort    : assert property (abort_o == (m_abort_q && !test_mode_i));
  a_irq      : assert property (irq_o == m_irq_q);
  a_evt_en   : assert property (evt_en_o == m_een);
  a_dma      : assert property ({dma_rx_wm_o, dma_tx_wm_o, dma_burst_o, dma_rx_en_o, dma_tx_en_o}
                                == ((HAS_DMA != 0) ? m_dctl : 28'd0));

  // ---- Spec properties (independent of the shadow model) ----------------------------------
  genvar gi;
  generate
    for (gi = 0; gi < IRQ_N; gi++) begin : g_irq
      if (STICKY[gi]) begin : g_sticky
        a_set_wins : assert property (irq_event_i[gi] && !soft_rst_o |=>
                                      (rd_addr == 10'h3F4) -> rd_val[gi]);
      end else begin : g_level
        a_level : assert property ((rd_addr == 10'h3F4) -> (rd_val[gi] == irq_level_i[gi]));
      end
    end
  endgenerate

  a_soft_clr  : assert property (soft_rst_o |=> (rd_addr == 10'h3F4) -> ((rd_val & STICKY) == '0));
  a_tm_pulses : assert property (test_mode_i -> (!soft_rst_o && !abort_o));
  a_outside   : assert property ((rd_addr[9:4] != 6'h3F) -> (rd_val == '0 && !rd_bad));
  a_ro        : assert property (((rd_addr == 10'h3F0) -> (rd_val == STD_ID)) &&
                                 ((rd_addr == 10'h3F1) -> (rd_val == STD_VER)) &&
                                 ((rd_addr == 10'h3F2) -> (rd_val == STD_PAR)));

  // ---- Covers ----------------------------------------------------------------------------
  c_irq_rise  : cover property (!irq_o ##1 irq_o);
  c_soft      : cover property (soft_rst_o);
  generate
    // Sticky causes only: with every cause level-sensitive (e.g. IRQ_N 1, STICKY_LO 0) hw
    // is constant 0 and both covers are uncoverable by construction (VC Formal, 2026-12-08).
    if (STICKY != '0) begin : g_c_sticky
      c_set_wins  : cover property ((hw & w1c) != '0);
      c_ovf       : cover property ((hw & m_stk) != '0);
    end
    if (HAS_HALT != 0) begin : g_c_abort
      c_abort : cover property (abort_o);
    end
    if (MMASK != '0) begin : g_c_miss
      c_miss : cover property (mset != '0 ##1 (rd_addr == 10'h3F9) && rd_val != '0);
    end
  endgenerate

endmodule : claude_std_regs_fv
