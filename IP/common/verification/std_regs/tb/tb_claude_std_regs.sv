// tb_claude_std_regs.sv - SV bench for claude_std_regs (.agents/IP_SPEC_sideband.md v1.1,
// standard register block; layouts IP_SPEC_fifo.md v1.2 notes), RTL and gate level
// (+define+CLAUDE_POSTSYN +define+CLAUDE_DUT=<netlist module>). The DUT is the verification
// wrapper claude_std_regs_syn (integer parameters, fixed STD_ID / VERSION / PARAMS).
//
// Structure:
//   driver   the tests drive every input with non-blocking assignments at the rising edge
//            (plus the Verilator drive skew)
//   monitor  at every falling edge: compare every output with the reference model (state
//            after the last rising edge, inputs as applied), then advance the model by the
//            next rising edge with those inputs. Checked every cycle: rd_val for the
//            current rd_addr (the tests sweep rd_addr), wr_bad, rd_bad, freeze_o, err_en_o,
//            freeze_action_o, soft_rst_o, halt_req_o, abort_o, irq_o, evt_en_o and the DMA
//            outputs. The model is written from the spec: decode of the block (0x3F0-0x3FF
//            only), read-only constants, write-only IRQ_SET, byte strobes, sticky / level
//            interrupt causes with set-wins W1C, IRQ_SET, IRQ_OVF, registered irq_o,
//            EVT_EN mask, EVT_MISS, DMA_CTRL / DMA_STAT, STD_STAT, soft reset (status
//            cleared, configuration kept, pulse gated by test_mode_i), ABORT pulse,
//            features off by parameter (fields read 0, writes ignored).
//   tests    reset_values, decode (read-only / write-only errors, unused and reserved
//            offsets, addresses outside the block), strobes, irq (set wins, IRQ_SET,
//            IRQ_OVF, level causes, irq_o timing), soft_reset (and test mode), halt_abort,
//            events, dma, reset_mid, random (3 seeds x 2 traffic mixes). Explicit
//            expectations in the directed tests guard the model itself; coverage counters
//            at the end make sure every feature the parameters enable was exercised.
// Prints "PASS tb_claude_std_regs: ..." or "FAIL ...".
// Own xorshift32 PRNG (Icarus and xsim cannot share $urandom seeding).

`timescale 1ns/1ps

`ifdef VERILATOR
`define CLAUDE_TB_DRV #1
`else
`define CLAUDE_TB_DRV
`endif

module tb_claude_std_regs;

  parameter int unsigned IRQ_N          = 7;
  parameter int unsigned STICKY_LO      = 120;    // 0x0078
  parameter int unsigned STICKY_HI      = 0;
  parameter int unsigned HAS_DMA        = 1;
  parameter int unsigned HAS_FREEZE_ACT = 0;
  parameter int unsigned HAS_HALT       = 0;
  parameter int unsigned HAS_FRAME_ERR  = 0;
  parameter int unsigned EVT_N          = 0;
  parameter int unsigned MISS_LO        = 0;
  parameter int unsigned MISS_HI        = 0;

  // Test patterns of claude_std_regs_syn
  localparam logic [31:0] STD_ID  = 32'h00FE_1234;
  localparam logic [31:0] STD_VER = 32'h0001_0203;
  localparam logic [31:0] STD_PAR = 32'h4321_0100;

  localparam logic [31:0] IMASK  = (IRQ_N >= 32) ? 32'hFFFF_FFFF : ((32'd1 << IRQ_N) - 32'd1);
  localparam logic [31:0] STICKY = {STICKY_HI[15:0], STICKY_LO[15:0]} & IMASK;
  localparam logic [31:0] LEVEL  = ~STICKY & IMASK;
  localparam logic [31:0] EMASK  = (EVT_N >= 32) ? 32'hFFFF_FFFF : ((32'd1 << EVT_N) - 32'd1);
  localparam logic [31:0] MMASK  = {MISS_HI[15:0], MISS_LO[15:0]};

  // Word offsets in the block
  localparam logic [3:0] O_ID = 4'h0, O_VER = 4'h1, O_PAR = 4'h2, O_CTRL = 4'h3,
                         O_IST = 4'h4, O_IEN = 4'h5, O_ISET = 4'h6, O_IOVF = 4'h7,
                         O_EEN = 4'h8, O_EMISS = 4'h9, O_DCTL = 4'hA, O_DSTAT = 4'hB,
                         O_OWNER = 4'hC, O_SSTAT = 4'hD;

  logic             clk = 1'b0;
  logic             rst_n;
  logic             test_mode_i;
  logic             wr_en;
  logic [9:0]       wr_addr;
  logic [31:0]      wr_data;
  logic [3:0]       wr_strb;
  logic [9:0]       rd_addr;
  logic [31:0]      rd_val;
  logic             wr_bad;
  logic             rd_bad;
  logic             reg_err_i;
  logic             dbg_freeze_i;
  logic             freeze_o;
  logic             err_en_o;
  logic [1:0]       freeze_action_o;
  logic             soft_rst_o;
  logic             soft_busy_i;
  logic             halt_req_o;
  logic             abort_o;
  logic             halted_i;
  logic             frame_err_i;
  logic [IRQ_N-1:0] irq_level_i;
  logic [IRQ_N-1:0] irq_event_i;
  logic             irq_o;
  logic [31:0]      evt_en_o;
  logic [31:0]      evt_miss_i;
  logic             dma_tx_en_o;
  logic             dma_rx_en_o;
  logic [1:0]       dma_burst_o;
  logic [11:0]      dma_tx_wm_o;
  logic [11:0]      dma_rx_wm_o;
  logic             dma_tx_ack_err_i;
  logic             dma_rx_ack_err_i;
  logic [15:0]      dma_level_i;

  // Clock starts at 30 ns, first edge at 35 ns: a gate-level netlist settles from its time-0 X
  // state first (.agents/directed_tests.md, "Write SV testbenches").
  initial begin : p_clk_start
    #30;
    forever #5 clk = ~clk;
  end

`ifdef CLAUDE_POSTSYN
  `CLAUDE_DUT u_dut (
`else
  claude_std_regs_syn #(
    .IRQ_N          (IRQ_N),
    .STICKY_LO      (STICKY_LO),
    .STICKY_HI      (STICKY_HI),
    .HAS_DMA        (HAS_DMA),
    .HAS_FREEZE_ACT (HAS_FREEZE_ACT),
    .HAS_HALT       (HAS_HALT),
    .HAS_FRAME_ERR  (HAS_FRAME_ERR),
    .EVT_N          (EVT_N),
    .MISS_LO        (MISS_LO),
    .MISS_HI        (MISS_HI)
  ) u_dut (
`endif
    .clk              (clk),
    .rst_n            (rst_n),
    .test_mode_i      (test_mode_i),
    .wr_en            (wr_en),
    .wr_addr          (wr_addr),
    .wr_data          (wr_data),
    .wr_strb          (wr_strb),
    .rd_addr          (rd_addr),
    .rd_val           (rd_val),
    .wr_bad           (wr_bad),
    .rd_bad           (rd_bad),
    .reg_err_i        (reg_err_i),
    .dbg_freeze_i     (dbg_freeze_i),
    .freeze_o         (freeze_o),
    .err_en_o         (err_en_o),
    .freeze_action_o  (freeze_action_o),
    .soft_rst_o       (soft_rst_o),
    .soft_busy_i      (soft_busy_i),
    .halt_req_o       (halt_req_o),
    .abort_o          (abort_o),
    .halted_i         (halted_i),
    .frame_err_i      (frame_err_i),
    .irq_level_i      (irq_level_i),
    .irq_event_i      (irq_event_i),
    .irq_o            (irq_o),
    .evt_en_o         (evt_en_o),
    .evt_miss_i       (evt_miss_i),
    .dma_tx_en_o      (dma_tx_en_o),
    .dma_rx_en_o      (dma_rx_en_o),
    .dma_burst_o      (dma_burst_o),
    .dma_tx_wm_o      (dma_tx_wm_o),
    .dma_rx_wm_o      (dma_rx_wm_o),
    .dma_tx_ack_err_i (dma_tx_ack_err_i),
    .dma_rx_ack_err_i (dma_rx_ack_err_i),
    .dma_level_i      (dma_level_i)
  );

  // ---------------------------------------------------------------------------
  // PRNG
  // ---------------------------------------------------------------------------
  logic [31:0] rng = 32'h9E37_79B9;

  function automatic logic [31:0] xs32(input logic [31:0] s);
    logic [31:0] x;
    x = s;
    x = x ^ (x << 13);
    x = x ^ (x >> 17);
    x = x ^ (x << 5);
    xs32 = x;
  endfunction

  task automatic rnd(output logic [31:0] v);
    rng = xs32(rng);
    v = rng;
  endtask

  // Percent chance
  task automatic chance(input int pct, output bit hit);
    logic [31:0] x;
    rnd(x);
    hit = ((x % 100) < pct);
  endtask

  // ---------------------------------------------------------------------------
  // Reference model
  // ---------------------------------------------------------------------------
  int errors = 0;
  bit check_on = 1'b0;
  bit in_reset = 1'b1;

  bit          m_frz_en, m_err_en, m_halt, m_soft_q, m_abort_q, m_irq_q, m_fe, m_re;
  logic [1:0]  m_act;
  logic [31:0] m_ien, m_stk, m_ovf, m_een, m_miss;
  logic [27:0] m_dctl;
  logic [1:0]  m_ack;

  // Coverage counters
  int n_wr, n_wr_bad, n_rd_bad, n_partial, n_setwins, n_ovf, n_swset, n_irq_rise, n_soft;
  int n_soft_tm, n_abort, n_miss, n_miss_win, n_fe, n_re, n_ack, n_outside, n_level;

  task automatic fail(input string what);
    errors++;
    if (errors <= 12) $display("FAIL [tb] %0t: %s", $time, what);
  endtask

  task automatic model_reset();
    m_frz_en = 1'b1;
    m_err_en = 1'b1;
    m_act    = 2'b00;
    m_halt   = 1'b0;
    m_soft_q = 1'b0;
    m_abort_q = 1'b0;
    m_irq_q  = 1'b0;
    m_ien    = '0;
    m_stk    = '0;
    m_ovf    = '0;
    m_een    = '0;
    m_miss   = '0;
    m_dctl   = '0;
    m_ack    = 2'b00;
    m_fe     = 1'b0;
    m_re     = 1'b0;
  endtask

  function automatic logic [31:0] mask_of(input logic [3:0] s);
    mask_of = {{8{s[3]}}, {8{s[2]}}, {8{s[1]}}, {8{s[0]}}};
  endfunction

  function automatic logic [31:0] lvl32();
    lvl32 = 32'(irq_level_i);
  endfunction

  function automatic logic [31:0] status_now();
    status_now = (m_stk & STICKY) | (lvl32() & LEVEL);
  endfunction

  // Expected read value of a word address (current state and inputs)
  function automatic logic [31:0] exp_rd(input logic [9:0] a);
    logic [31:0] v;
    v = '0;
    if (a[9:4] == 6'h3F) begin
      case (a[3:0])
        O_ID:    v = STD_ID;
        O_VER:   v = STD_VER;
        O_PAR:   v = STD_PAR;
        O_CTRL:  v = 32'(m_frz_en) | (32'(m_act) << 1) | (32'(m_err_en) << 3) |
                     (32'(m_halt) << 9);
        O_IST:   v = status_now();
        O_IEN:   v = m_ien;
        O_IOVF:  v = m_ovf;
        O_EEN:   v = m_een;
        O_EMISS: v = m_miss;
        O_DCTL:  v = (HAS_DMA != 0) ? {4'd0, m_dctl} : '0;
        O_DSTAT: v = (HAS_DMA != 0) ? {dma_level_i, 14'd0, m_ack} : '0;
        O_SSTAT: v = (32'(m_re) << 3) | (32'(m_fe) << 2) |
                     (32'((m_soft_q & ~test_mode_i) | soft_busy_i) << 1) |
                     32'((HAS_HALT != 0) & halted_i);
        default: v = '0;       // IRQ_SET (write-only), OWNER, 0xFF8, 0xFFC
      endcase
    end
    exp_rd = v;
  endfunction

  function automatic bit exp_wr_bad(input logic [9:0] a);
    exp_wr_bad = (a[9:4] == 6'h3F) && (a[3:0] <= O_PAR);
  endfunction

  // Compare every output with the model (state after the last edge, current inputs).
  task automatic check_outputs();
    logic [31:0] e;
    e = exp_rd(rd_addr);
    if (rd_val !== e) fail($sformatf("rd_val @%h = %h, model %h", rd_addr, rd_val, e));
    if (wr_bad !== exp_wr_bad(wr_addr)) fail($sformatf("wr_bad %b @%h", wr_bad, wr_addr));
    if (rd_bad !== (rd_addr == 10'h3F6)) fail($sformatf("rd_bad %b @%h", rd_bad, rd_addr));
    if (freeze_o !== (dbg_freeze_i & m_frz_en)) fail($sformatf("freeze_o %b", freeze_o));
    if (err_en_o !== m_err_en) fail($sformatf("err_en_o %b, model %b", err_en_o, m_err_en));
    if (freeze_action_o !== m_act) fail($sformatf("freeze_action_o %b, model %b",
                                                  freeze_action_o, m_act));
    if (soft_rst_o !== (m_soft_q & ~test_mode_i)) fail($sformatf("soft_rst_o %b", soft_rst_o));
    if (halt_req_o !== m_halt) fail($sformatf("halt_req_o %b, model %b", halt_req_o, m_halt));
    if (abort_o !== (m_abort_q & ~test_mode_i)) fail($sformatf("abort_o %b", abort_o));
    if (irq_o !== m_irq_q) fail($sformatf("irq_o %b, model %b", irq_o, m_irq_q));
    if (evt_en_o !== m_een) fail($sformatf("evt_en_o %h, model %h", evt_en_o, m_een));
    if (dma_tx_en_o !== ((HAS_DMA != 0) & m_dctl[0])) fail("dma_tx_en_o");
    if (dma_rx_en_o !== ((HAS_DMA != 0) & m_dctl[1])) fail("dma_rx_en_o");
    if (dma_burst_o !== ((HAS_DMA != 0) ? m_dctl[3:2] : 2'b00)) fail("dma_burst_o");
    if (dma_tx_wm_o !== ((HAS_DMA != 0) ? m_dctl[15:4] : 12'd0)) fail("dma_tx_wm_o");
    if (dma_rx_wm_o !== ((HAS_DMA != 0) ? m_dctl[27:16] : 12'd0)) fail("dma_rx_wm_o");
  endtask

  // Advance the model by one rising edge, with the inputs applied before it.
  task automatic model_edge();
    bit          sft, wsel, we;
    logic [3:0]  off;
    logic [31:0] wm, w1, hw, swset, w1c, ow1c, mset, mclr, st;
    logic [1:0]  aset, aclr;
    bit          fe_set, fe_clr, re_clr;

    sft = m_soft_q & ~test_mode_i;
    wsel = (wr_addr[9:4] == 6'h3F);
    off  = wr_addr[3:0];
    we   = (wr_en === 1'b1) && wsel && !exp_wr_bad(wr_addr);
    wm   = mask_of(wr_strb);
    w1   = wr_data & wm;
    st   = status_now();

    if (wr_en === 1'b1) begin
      n_wr++;
      if (exp_wr_bad(wr_addr)) n_wr_bad++;
      if (!wsel) n_outside++;
      if (we && wr_strb != 4'hF && wr_strb != 4'h0) n_partial++;
    end
    if (rd_addr == 10'h3F6) n_rd_bad++;
    if ((lvl32() & LEVEL & m_ien) != '0) n_level++;

    // Registered irq_o from the state before the edge
    if (((st & m_ien) != '0) && !m_irq_q) n_irq_rise++;
    m_irq_q = ((st & m_ien) != '0);

    // Interrupt causes
    hw    = 32'(irq_event_i) & STICKY;
    swset = (we && off == O_ISET) ? (w1 & STICKY) : '0;
    w1c   = (we && off == O_IST)  ? (w1 & STICKY) : '0;
    ow1c  = (we && off == O_IOVF) ? (w1 & STICKY) : '0;
    if (sft) begin
      m_stk = '0;
      m_ovf = '0;
    end else begin
      if ((hw & w1c) != '0) n_setwins++;
      if ((hw & m_stk) != '0) n_ovf++;
      if (swset != '0) n_swset++;
      m_ovf = (m_ovf & ~ow1c) | (hw & m_stk);
      m_stk = (m_stk & ~w1c) | hw | swset;
    end
    if (we && off == O_IEN) m_ien = ((m_ien & ~wm) | w1) & IMASK;

    // STD_CTRL and its pulses
    if (we && off == O_CTRL) begin
      if (wr_strb[0]) begin
        m_frz_en = wr_data[0];
        if (HAS_FREEZE_ACT != 0) m_act = wr_data[2:1];
        m_err_en = wr_data[3];
      end
      if (wr_strb[1] && HAS_HALT != 0) m_halt = wr_data[9];
    end
    m_soft_q  = we && off == O_CTRL && w1[8];
    m_abort_q = we && off == O_CTRL && w1[10] && (HAS_HALT != 0);
    if (sft) n_soft++;
    if (m_soft_q && test_mode_i === 1'b1) n_soft_tm++;
    if (m_abort_q) n_abort++;

    // Events
    if (we && off == O_EEN) m_een = ((m_een & ~wm) | w1) & EMASK;
    mset = evt_miss_i & MMASK;
    mclr = (we && off == O_EMISS) ? (w1 & MMASK) : '0;
    if (sft) begin
      m_miss = '0;
    end else begin
      if (mset != '0) n_miss++;
      if ((mset & mclr) != '0) n_miss_win++;
      m_miss = (m_miss & ~mclr) | mset;
    end

    // DMA
    if (HAS_DMA != 0) begin
      if (we && off == O_DCTL) m_dctl = (m_dctl & ~wm[27:0]) | w1[27:0];
      aset = {dma_rx_ack_err_i, dma_tx_ack_err_i};
      aclr = (we && off == O_DSTAT) ? w1[1:0] : 2'b00;
      if (sft) m_ack = 2'b00;
      else begin
        if (aset != 2'b00) n_ack++;
        m_ack = (m_ack & ~aclr) | aset;
      end
    end

    // STD_STAT sticky bits
    fe_set = (HAS_FRAME_ERR != 0) && frame_err_i;
    fe_clr = we && off == O_SSTAT && w1[2];
    re_clr = we && off == O_SSTAT && w1[3];
    if (sft) begin
      m_fe = 1'b0;
      m_re = 1'b0;
    end else begin
      if (fe_set) n_fe++;
      if (reg_err_i) n_re++;
      m_fe = fe_set | (m_fe & ~fe_clr);
      m_re = reg_err_i | (m_re & ~re_clr);
    end
  endtask

  // Monitor, at every falling edge (no same-edge race with the DUT in any simulator).
  always @(negedge clk) begin : p_monitor
    if (check_on) begin
      if (rst_n !== 1'b1) begin
        model_reset();
        in_reset = 1'b1;
      end else begin
        if (!in_reset) check_outputs();
        in_reset = 1'b0;
        model_edge();
      end
    end
  end

  // ---------------------------------------------------------------------------
  // Driver helpers (all inputs change at the rising edge, plus the drive skew)
  // ---------------------------------------------------------------------------
  task automatic step();
    @(posedge clk);
    `CLAUDE_TB_DRV;
  endtask

  // Side inputs quiet, no access
  task automatic quiet();
    wr_en            <= 1'b0;
    reg_err_i        <= 1'b0;
    dbg_freeze_i     <= 1'b0;
    soft_busy_i      <= 1'b0;
    halted_i         <= 1'b0;
    frame_err_i      <= 1'b0;
    irq_level_i      <= '0;
    irq_event_i      <= '0;
    evt_miss_i       <= '0;
    dma_tx_ack_err_i <= 1'b0;
    dma_rx_ack_err_i <= 1'b0;
    dma_level_i      <= '0;
    test_mode_i      <= 1'b0;
  endtask

  task automatic idle(input int n);
    for (int i = 0; i < n; i++) begin
      step();
      wr_en <= 1'b0;
    end
  endtask

  // One write cycle to a block offset, then wr_en low
  task automatic wr(input logic [3:0] off, input logic [31:0] d, input logic [3:0] s);
    step();
    wr_en   <= 1'b1;
    wr_addr <= {6'h3F, off};
    wr_data <= d;
    wr_strb <= s;
    step();
    wr_en   <= 1'b0;
  endtask

  // Read a block offset: rd_val in the cycle after the rd_addr change (combinational)
  task automatic rd(input logic [3:0] off, output logic [31:0] v);
    step();
    rd_addr <= {6'h3F, off};
    @(negedge clk);
    #1 v = rd_val;
  endtask

  task automatic expect_eq(input string what, input logic [31:0] got, input logic [31:0] exp);
    if (got !== exp) fail($sformatf("%s: %h, expected %h", what, got, exp));
  endtask

  task automatic do_reset(input int cycles);
    step();
    rst_n <= 1'b0;
    quiet();
    repeat (cycles) step();
    rst_n <= 1'b1;
    step();
  endtask

  // A sticky cause bit, or -1
  function automatic int first_sticky();
    first_sticky = -1;
    for (int i = 31; i >= 0; i--) if (STICKY[i]) first_sticky = i;
  endfunction

  function automatic int first_level();
    first_level = -1;
    for (int i = 31; i >= 0; i--) if (LEVEL[i]) first_level = i;
  endfunction

  // ---------------------------------------------------------------------------
  // Tests
  // ---------------------------------------------------------------------------
  task automatic t_reset_values();
    logic [31:0] v;
    do_reset(3);
    rd(O_ID, v);    expect_eq("STD_ID", v, STD_ID);
    rd(O_VER, v);   expect_eq("STD_VERSION", v, STD_VER);
    rd(O_PAR, v);   expect_eq("STD_PARAMS", v, STD_PAR);
    rd(O_CTRL, v);  expect_eq("STD_CTRL reset", v, 32'h0000_0009);
    rd(O_IST, v);   expect_eq("IRQ_STATUS reset", v, '0);
    rd(O_IEN, v);   expect_eq("IRQ_ENABLE reset", v, '0);
    rd(O_IOVF, v);  expect_eq("IRQ_OVF reset", v, '0);
    rd(O_EEN, v);   expect_eq("EVT_EN reset", v, '0);
    rd(O_EMISS, v); expect_eq("EVT_MISS reset", v, '0);
    rd(O_DCTL, v);  expect_eq("DMA_CTRL reset", v, '0);
    rd(O_DSTAT, v); expect_eq("DMA_STAT reset", v, '0);
    rd(O_SSTAT, v); expect_eq("STD_STAT reset", v, '0);
    if (irq_o !== 1'b0 || err_en_o !== 1'b1 || soft_rst_o !== 1'b0)
      fail("reset outputs");
  endtask

  logic [31:0] snap [16];   // t_decode (module level: Icarus 12 crashes on an automatic array)

  task automatic t_decode();
    logic [31:0] v;
    // Write all ones everywhere the block must ignore, or refuse
    for (int o = 0; o < 16; o++) begin
      rd(4'(o), v);
      snap[o] = v;
    end
    wr(O_ID, 32'hFFFF_FFFF, 4'hF);
    wr(O_VER, 32'hFFFF_FFFF, 4'hF);
    wr(O_PAR, 32'hFFFF_FFFF, 4'hF);
    wr(O_OWNER, 32'hFFFF_FFFF, 4'hF);
    wr(4'hE, 32'hFFFF_FFFF, 4'hF);
    wr(4'hF, 32'hFFFF_FFFF, 4'hF);
    // Outside the block: every block-offset alias with another upper address
    for (int o = 0; o < 16; o++) begin
      step();
      wr_en   <= 1'b1;
      wr_addr <= {6'(o * 3 + 1), 4'(o)};
      wr_data <= 32'hFFFF_FFFF;
      wr_strb <= 4'hF;
    end
    step();
    wr_en <= 1'b0;
    for (int o = 0; o < 16; o++) begin
      rd(4'(o), v);
      expect_eq($sformatf("offset %0h unchanged", o), v, snap[o]);
    end
    // Write-only IRQ_SET reads 0 and flags rd_bad; read-only writes flag wr_bad
    step();
    rd_addr <= 10'h3F6;
    wr_addr <= 10'h3F1;
    @(negedge clk);
    #1;
    if (rd_bad !== 1'b1 || rd_val !== '0) fail("IRQ_SET read");
    if (wr_bad !== 1'b1) fail("STD_VERSION write not flagged");
    step();
    rd_addr <= 10'h1F6;  // same offset, outside the block
    wr_addr <= 10'h0F1;
    @(negedge clk);
    #1;
    if (rd_bad !== 1'b0 || rd_val !== '0) fail("outside-block read");
    if (wr_bad !== 1'b0) fail("outside-block write flagged");
  endtask

  task automatic t_strobes();
    logic [31:0] v, exp;
    exp = '0;
    for (int b = 0; b < 4; b++) begin
      wr(O_IEN, 32'hFFFF_FFFF, 4'(1 << b));
      exp = exp | (32'hFF << (8 * b));
      rd(O_IEN, v);
      expect_eq($sformatf("IRQ_ENABLE byte %0d", b), v, exp & IMASK);
    end
    wr(O_IEN, 32'h0, 4'b0101);
    rd(O_IEN, v);
    expect_eq("IRQ_ENABLE bytes 0, 2 cleared", v, 32'hFF00_FF00 & IMASK);
    wr(O_IEN, 32'h0, 4'hF);
    if (HAS_DMA != 0) begin
      wr(O_DCTL, 32'hFFFF_FFFF, 4'b0010);
      rd(O_DCTL, v);
      expect_eq("DMA_CTRL byte 1", v, 32'h0000_FF00);
      wr(O_DCTL, 32'h0, 4'hF);
    end
    // STD_CTRL: byte 0 holds DBG_FREEZE_EN / FREEZE_ACTION / ERR_EN
    wr(O_CTRL, 32'h0000_0000, 4'b1110);
    rd(O_CTRL, v);
    expect_eq("STD_CTRL untouched by other bytes", v, 32'h0000_0009);
  endtask

  task automatic t_irq();
    logic [31:0] v;
    int s, l;
    s = first_sticky();
    l = first_level();
    wr(O_IEN, 32'hFFFF_FFFF, 4'hF);
    if (s >= 0) begin
      // Event -> IRQ_STATUS next cycle -> irq_o one cycle later
      step();
      irq_event_i <= IRQ_N'(1) << s;
      step();
      irq_event_i <= '0;
      @(negedge clk);
      #1;
      if (irq_o !== 1'b0) fail("irq_o one cycle early");
      step();
      @(negedge clk);
      #1;
      if (irq_o !== 1'b1) fail("irq_o not set two edges after the event");
      // Event again while pending -> IRQ_OVF
      step();
      irq_event_i <= IRQ_N'(1) << s;
      step();
      irq_event_i <= '0;
      rd(O_IOVF, v);
      expect_eq("IRQ_OVF", v, 32'd1 << s);
      // W1C and event in the same cycle: set wins
      step();
      irq_event_i <= IRQ_N'(1) << s;
      wr_en   <= 1'b1;
      wr_addr <= 10'h3F4;
      wr_data <= 32'd1 << s;
      wr_strb <= 4'hF;
      step();
      irq_event_i <= '0;
      wr_en <= 1'b0;
      rd(O_IST, v);
      expect_eq("set wins over W1C", v & (32'd1 << s), 32'd1 << s);
      wr(O_IST, 32'hFFFF_FFFF, 4'hF);
      wr(O_IOVF, 32'hFFFF_FFFF, 4'hF);
      rd(O_IST, v);
      expect_eq("W1C cleared", v & STICKY, '0);
      // IRQ_SET sets sticky causes only
      wr(O_ISET, 32'hFFFF_FFFF, 4'hF);
      rd(O_IST, v);
      expect_eq("IRQ_SET", v, STICKY);
      wr(O_IST, 32'hFFFF_FFFF, 4'hF);
    end
    if (l >= 0) begin
      // Level cause follows its input; W1C and IRQ_SET do nothing to it
      step();
      irq_level_i <= IRQ_N'(1) << l;
      rd(O_IST, v);
      expect_eq("level cause high", v, 32'd1 << l);
      wr(O_IST, 32'hFFFF_FFFF, 4'hF);
      rd(O_IST, v);
      expect_eq("level cause not cleared by W1C", v, 32'd1 << l);
      step();
      irq_level_i <= '0;
      rd(O_IST, v);
      expect_eq("level cause low", v, '0);
    end
    idle(3);
    if (irq_o !== 1'b0) fail("irq_o stuck");
    wr(O_IEN, 32'h0, 4'hF);
  endtask

  task automatic t_soft_reset();
    logic [31:0] v;
    wr(O_IEN, 32'hFFFF_FFFF, 4'hF);
    wr(O_ISET, 32'hFFFF_FFFF, 4'hF);
    if (HAS_DMA != 0) wr(O_DCTL, 32'h0ABC_DEF7, 4'hF);
    if (EVT_N != 0) wr(O_EEN, 32'hFFFF_FFFF, 4'hF);
    step();
    reg_err_i        <= 1'b1;
    evt_miss_i       <= 32'hFFFF_FFFF;
    frame_err_i      <= 1'b1;
    dma_tx_ack_err_i <= 1'b1;
    dma_rx_ack_err_i <= 1'b1;
    step();
    quiet();
    // Test mode blocks the pulse and its clears
    step();
    test_mode_i <= 1'b1;
    wr(O_CTRL, 32'h0000_0109, 4'hF);
    @(negedge clk);
    #1;
    if (soft_rst_o !== 1'b0) fail("soft reset pulse in test mode");
    step();
    test_mode_i <= 1'b0;
    rd(O_SSTAT, v);
    expect_eq("REG_ERR kept (test mode)", v[3], 1'b1);
    // Functional soft reset
    step();
    wr_en   <= 1'b1;
    wr_addr <= 10'h3F3;
    wr_data <= 32'h0000_0109;
    wr_strb <= 4'hF;
    step();
    wr_en   <= 1'b0;
    rd_addr <= 10'h3FD;
    @(negedge clk);
    #1;
    if (soft_rst_o !== 1'b1) fail("soft reset pulse missing");
    if (rd_val[1] !== 1'b1) fail("SOFT_RST_BUSY not shown during the pulse");
    rd(O_IST, v);   expect_eq("IRQ_STATUS cleared", v & STICKY, '0);
    rd(O_IOVF, v);  expect_eq("IRQ_OVF cleared", v, '0);
    rd(O_EMISS, v); expect_eq("EVT_MISS cleared", v, '0);
    rd(O_SSTAT, v); expect_eq("STD_STAT cleared", v, '0);
    rd(O_DSTAT, v); expect_eq("DMA_STAT cleared", v, '0);
    rd(O_IEN, v);   expect_eq("IRQ_ENABLE kept", v, IMASK);
    rd(O_CTRL, v);  expect_eq("STD_CTRL kept", v, 32'h0000_0009);
    rd(O_DCTL, v);  expect_eq("DMA_CTRL kept", v, (HAS_DMA != 0) ? 32'h0ABC_DEF7 : '0);
    rd(O_EEN, v);   expect_eq("EVT_EN kept", v, EMASK);
    wr(O_IEN, 32'h0, 4'hF);
    wr(O_EEN, 32'h0, 4'hF);
    wr(O_DCTL, 32'h0, 4'hF);
  endtask

  task automatic t_halt_abort();
    logic [31:0] v;
    wr(O_CTRL, 32'h0000_0609 | 32'h6, 4'hF);  // HALT_REQ, ABORT, FREEZE_ACTION 3
    @(negedge clk);
    #1;
    if (abort_o !== (HAS_HALT != 0)) fail("abort pulse");
    rd(O_CTRL, v);
    expect_eq("STD_CTRL halt / freeze action",
              v, 32'h9 | ((HAS_HALT != 0) ? 32'h200 : 0) | ((HAS_FREEZE_ACT != 0) ? 32'h6 : 0));
    step();
    halted_i <= 1'b1;
    rd(O_SSTAT, v);
    expect_eq("HALTED", v[0], (HAS_HALT != 0));
    step();
    halted_i <= 1'b0;
    // Freeze enable off: freeze_o stays 0
    wr(O_CTRL, 32'h0000_0008, 4'hF);
    step();
    dbg_freeze_i <= 1'b1;
    @(negedge clk);
    #1;
    if (freeze_o !== 1'b0) fail("freeze_o with DBG_FREEZE_EN = 0");
    // ERR_EN off
    if (err_en_o !== 1'b1) fail("err_en_o");
    wr(O_CTRL, 32'h0000_0001, 4'hF);
    @(negedge clk);
    #1;
    if (err_en_o !== 1'b0 || freeze_o !== 1'b1) fail("err_en_o off / freeze_o on");
    step();
    dbg_freeze_i <= 1'b0;
    wr(O_CTRL, 32'h0000_0009, 4'hF);
  endtask

  task automatic t_events();
    logic [31:0] v;
    wr(O_EEN, 32'hFFFF_FFFF, 4'hF);
    rd(O_EEN, v);
    expect_eq("EVT_EN mask", v, EMASK);
    step();
    evt_miss_i <= 32'hFFFF_FFFF;
    step();
    // W1C and a new miss in the same cycle: set wins
    wr_en   <= 1'b1;
    wr_addr <= 10'h3F9;
    wr_data <= 32'hFFFF_FFFF;
    wr_strb <= 4'hF;
    step();
    evt_miss_i <= '0;
    wr_en      <= 1'b0;
    rd(O_EMISS, v);
    expect_eq("EVT_MISS set wins", v, MMASK);
    wr(O_EMISS, 32'hFFFF_FFFF, 4'hF);
    rd(O_EMISS, v);
    expect_eq("EVT_MISS W1C", v, '0);
    wr(O_EEN, 32'h0, 4'hF);
  endtask

  task automatic t_dma();
    logic [31:0] v;
    wr(O_DCTL, 32'hFFFF_FFFF, 4'hF);
    rd(O_DCTL, v);
    expect_eq("DMA_CTRL", v, (HAS_DMA != 0) ? 32'h0FFF_FFFF : '0);
    step();
    dma_level_i      <= 16'hBEEF;
    dma_rx_ack_err_i <= 1'b1;
    step();
    dma_rx_ack_err_i <= 1'b0;
    rd(O_DSTAT, v);
    expect_eq("DMA_STAT", v, (HAS_DMA != 0) ? 32'hBEEF_0002 : '0);
    wr(O_DSTAT, 32'h2, 4'hF);
    rd(O_DSTAT, v);
    expect_eq("DMA_STAT W1C", v, (HAS_DMA != 0) ? 32'hBEEF_0000 : '0);
    wr(O_DCTL, 32'h0, 4'hF);
    step();
    dma_level_i <= '0;
  endtask

  // Random traffic: every input random every cycle, rd_addr swept.
  task automatic t_random(input int cycles, input int pw);
    logic [31:0] x, y, z;
    bit          h;
    for (int i = 0; i < cycles; i++) begin
      step();
      chance(pw, h);
      wr_en <= h;
      rnd(x);
      wr_addr <= (x[7:0] < 8'd230) ? {6'h3F, x[11:8]} : x[21:12];
      rnd(y);
      case (x[25:24])
        2'd0: wr_data <= y;
        2'd1: wr_data <= 32'hFFFF_FFFF;
        2'd2: wr_data <= 32'd1 << y[4:0];
        default: wr_data <= y & 32'h0000_0109;   // STD_CTRL: soft reset now and then
      endcase
      wr_strb <= x[27] ? 4'hF : y[31:28];
      rnd(z);
      rd_addr <= (z[7:0] < 8'd230) ? {6'h3F, z[11:8]} : z[21:12];
      rnd(x);
      rnd(y);
      irq_level_i <= x[30] ? IRQ_N'(y) : irq_level_i;
      rnd(z);
      irq_event_i <= IRQ_N'(y & z & x);
      evt_miss_i  <= x & z & {y[15:0], y[31:16]};
      rnd(x);
      reg_err_i        <= (x[3:0] == 4'd0);
      frame_err_i      <= (x[7:4] == 4'd0);
      dma_tx_ack_err_i <= (x[11:8] == 4'd0);
      dma_rx_ack_err_i <= (x[15:12] == 4'd0);
      soft_busy_i      <= (x[19:16] == 4'd0);
      halted_i         <= x[20];
      dbg_freeze_i     <= x[21];
      test_mode_i      <= (x[29:24] == 6'd0);
      rnd(y);
      dma_level_i      <= y[15:0];
    end
    step();
    quiet();
  endtask

  task automatic t_reset_mid();
    wr(O_IEN, 32'hFFFF_FFFF, 4'hF);
    wr(O_ISET, 32'hFFFF_FFFF, 4'hF);
    t_random(40, 50);
    do_reset(2);
    t_reset_values();
  endtask

  // ---------------------------------------------------------------------------
  // Main
  // ---------------------------------------------------------------------------
  initial begin : p_main
    rst_n   = 1'b0;
    wr_addr = '0;
    wr_data = '0;
    wr_strb = 4'h0;
    rd_addr = '0;
    wr_en            = 1'b0;
    reg_err_i        = 1'b0;
    dbg_freeze_i     = 1'b0;
    soft_busy_i      = 1'b0;
    halted_i         = 1'b0;
    frame_err_i      = 1'b0;
    irq_level_i      = '0;
    irq_event_i      = '0;
    evt_miss_i       = '0;
    dma_tx_ack_err_i = 1'b0;
    dma_rx_ack_err_i = 1'b0;
    dma_level_i      = '0;
    test_mode_i      = 1'b0;
    model_reset();
    check_on = 1'b1;
    t_reset_values();
    t_decode();
    t_strobes();
    t_irq();
    t_soft_reset();
    t_halt_abort();
    t_events();
    t_dma();
    t_reset_mid();
    for (int s = 0; s < 3; s++) begin
      rng = 32'h1357_9BDF + 32'(s) * 32'h0101_0101;
      t_random(2000, 30);
      t_random(2000, 80);
    end
    idle(4);

    // Every feature the parameters enable must have been exercised
    if (n_wr_bad == 0 || n_rd_bad == 0 || n_partial == 0 || n_outside == 0 || n_re == 0 ||
        n_soft == 0 || n_soft_tm == 0 || n_irq_rise == 0)
      fail("coverage: basic access / error / soft-reset cases not reached");
    if (STICKY != '0 && (n_setwins == 0 || n_ovf == 0 || n_swset == 0))
      fail("coverage: sticky interrupt cases not reached");
    if (LEVEL != '0 && n_level == 0) fail("coverage: level interrupt causes not reached");
    if (MMASK != '0 && (n_miss == 0 || n_miss_win == 0)) fail("coverage: EVT_MISS not reached");
    if (HAS_HALT != 0 && n_abort == 0) fail("coverage: ABORT not reached");
    if (HAS_FRAME_ERR != 0 && n_fe == 0) fail("coverage: FRAME_ERR not reached");
    if (HAS_DMA != 0 && n_ack == 0) fail("coverage: DMA ack errors not reached");

    if (errors == 0)
      $display("PASS tb_claude_std_regs: IRQ_N=%0d STICKY=%h DMA=%0d FA=%0d HALT=%0d FE=%0d EVT_N=%0d MISS=%h (writes %0d, set-wins %0d, ovf %0d, soft %0d)",
               IRQ_N, STICKY, HAS_DMA, HAS_FREEZE_ACT, HAS_HALT, HAS_FRAME_ERR, EVT_N, MMASK,
               n_wr, n_setwins, n_ovf, n_soft);
    else
      $display("FAIL tb_claude_std_regs: %0d errors", errors);
    $finish;
  end

  initial begin : p_watchdog
    #(64'd50_000_000);
    $display("FAIL tb_claude_std_regs: watchdog timeout");
    $finish;
  end

endmodule : tb_claude_std_regs
