// test_sideband.sv — Register port and side-band (side-band retrofit 2026-12-16;
// doc/spec.md "Side-band retrofit", .agents/IP_SPEC_sideband.md, IP_SPEC_event.md).
//
//   S1: identity and reset values on every instance: STD_ID 0x0002_0000, STD_VERSION
//       2.0.0, STD_PARAMS 0x0004_0100, STD_CTRL 0x9, CTRL / STATUS / IRQ_ENABLE /
//       BIST_FAIL_ADDR 0, IRQ_STATUS 0 (CLR_DONE on ECC instances: reset clear pass),
//       PWR_ACK = pwr_mode_ack_o; unused standard
//       registers read 0 and take writes without an error
//   S2: register access errors (s32 on clk_a, s8 on clk_b): unmapped read / write, writes
//       to STATUS / PWR_ACK / BIST_FAIL_ADDR / STD_ID / STD_VERSION / STD_PARAMS, read of
//       IRQ_SET answer ERROR, read 0, set STD_STAT.REG_ERR (W1C); with STD_CTRL.ERR_EN = 0
//       they answer OKAY and still set REG_ERR
//   S3: interrupt causes, each sticky, with irq_o: BUS_ERR (s16 partial write; a second
//       one while pending sets IRQ_OVF), ECC_CORR
//       and ECC_UNCORR (s32e, CTRL.ECC_INJ1 / INJ2; STATUS.ECC_ARMED while armed),
//       CLR_DONE (s32, CTRL.CLR; STATUS.BUSY during the pass), BIST_DONE (s64,
//       CTRL.BIST_START); IRQ_ENABLE = 0 keeps irq_o low; W1C clears; IRQ_SET sets
//   S4: BIST result registers (s64): a stuck-at fault sets STATUS.BIST_FAIL and
//       BIST_FAIL_ADDR = bist_fail_addr_o; the bist_start_i pin still starts the test
//   S5: PWR_ACK follows pwr_mode_ack_o per domain (s24b, four domains in four modes)
//   S6: events: EVT_EN gates each evt_*_o (s16 bus error, s32 clear done)
//   S7: soft reset: IRQ_STATUS and REG_ERR cleared, IRQ_ENABLE / EVT_EN / STD_CTRL kept,
//       array contents and power modes kept; no effect in test mode
//   S8: idle_o: every instance idle when quiet; high when quiet, low during a clear pass and a register access, low in
//       test mode
//   S9: dbg_freeze_i has no effect (accesses, commands and interrupts work)
//   S10: DFT bypass (s32): in test mode the array read data is the bypass register, and
//       that register is the macro write data XOR a fixed function of the controls
//   S11: register sweep: every word read, all-ones / zeros written (coverage of the
//       register port, sram_regfile and claude_std_regs), reset state restored
//   S12: every instance: CTRL with byte strobes low, commands of absent features (no
//       effect), irq_o through IRQ_SET / W1C, ERR_EN = 0, SOFT_RST, IRQ_ENABLE / EVT_EN
//       read back, dbg_freeze_i, test_mode_i (idle_o low), bist_start_i without BIST

// Register byte addresses (sram.rdl; sram_regs.h)
localparam logic [11:0] R_CTRL      = 12'h000;
localparam logic [11:0] R_STATUS    = 12'h004;
localparam logic [11:0] R_PWR_ACK   = 12'h008;
localparam logic [11:0] R_FAIL_ADDR = 12'h00C;
localparam logic [11:0] R_STD_ID    = 12'hFC0;
localparam logic [11:0] R_STD_VER   = 12'hFC4;
localparam logic [11:0] R_STD_PAR   = 12'hFC8;
localparam logic [11:0] R_STD_CTRL  = 12'hFCC;
localparam logic [11:0] R_IRQ_STAT  = 12'hFD0;
localparam logic [11:0] R_IRQ_EN    = 12'hFD4;
localparam logic [11:0] R_IRQ_SET   = 12'hFD8;
localparam logic [11:0] R_IRQ_OVF   = 12'hFDC;
localparam logic [11:0] R_EVT_EN    = 12'hFE0;
localparam logic [11:0] R_STD_STAT  = 12'hFF4;
localparam logic [31:0] REG_ERR     = 32'h8;    // STD_STAT.REG_ERR

// Register read, compared.
task automatic reg_chk(input int sb, input logic [11:0] a, input logic [31:0] exp,
                       input string what);
  logic [31:0] rd;
  reg_rd(sb, a, rd);
  chk(rd === exp, $sformatf("%s: %s 0x%03h = 0x%08h, expected 0x%08h", slv[a_slave[sb]].name,
                            what, a, rd, exp));
endtask

// Register access expected to answer ERROR (err_exp = 1) or OKAY, read data 0.
task automatic reg_bad(input int sb, input logic we, input logic [11:0] a, input bit err_exp,
                       input string what);
  logic [31:0] rd;
  logic        e;
  reg_xfer(sb, we, a, 32'hFFFF_FFFF, rd, e);
  chk(e === err_exp, $sformatf("%s: %s 0x%03h answered %b, expected %b",
                               slv[a_slave[sb]].name, what, a, e, err_exp));
  if (!we) chk(rd === 32'd0, $sformatf("%s: %s 0x%03h read 0x%08h, expected 0",
                                       slv[a_slave[sb]].name, what, a, rd));
endtask

// Wait (instance clock) for irq_o to reach v.
task automatic wait_irq(input int sb, input logic v, input string what);
  int unsigned c;
  c = 0;
  while (irq[sb] !== v) begin
    sb_cyc(sb, 1);
    if (++c > 20) fail($sformatf("%s: %s: irq_o not %b", slv[a_slave[sb]].name, what, v));
  end
endtask

// Wait for an event counter (0 n_clr_done, 1 n_bist_done) to move past c0.
task automatic wait_cnt(input int sb, input int which, input int unsigned c0,
                        input string what);
  int unsigned c;
  c = 0;
  while ((which == 0 ? n_clr_done[sb] : n_bist_done[sb]) == c0) begin
    sb_cyc(sb, 1);
    if (++c > 400000) fail($sformatf("%s: no %s", slv[a_slave[sb]].name, what));
  end
endtask

// Cause cause_i set, alone, in IRQ_STATUS; irq_o high (IRQ_ENABLE = 0x1F); W1C clears.
task automatic irq_cause(input int sb, input int cause, input string what);
  reg_chk(sb, R_IRQ_STAT, 32'(1) << cause, what);
  wait_irq(sb, 1'b1, what);
  reg_wr(sb, R_IRQ_STAT, 32'(1) << cause);
  reg_chk(sb, R_IRQ_STAT, 32'd0, {what, " after W1C"});
  wait_irq(sb, 1'b0, {what, " after W1C"});
endtask

// Wait until idle_o reaches v (instance clock).
task automatic wait_idle_o(input int sb, input logic v, input int unsigned max,
                           input string what);
  int unsigned c;
  c = 0;
  while (idle[sb] !== v) begin
    sb_cyc(sb, 1);
    if (++c > max) fail($sformatf("%s: %s: idle_o not %b after %0d cycles",
                                  slv[a_slave[sb]].name, what, v, max));
  end
endtask

task automatic test_sideband();
  int          s, sb;
  int unsigned c, c0;
  logic [31:0] rd;
  logic [63:0] d;
  logic        e;
  bit          seen_lo, done;

  test_start("test_sideband");
  reset_all();   // clean status: earlier tests leave causes and REG_ERR behind

  // ==== S1: identity and reset values ====
  for (int i = 0; i < NSB; i++) begin
    reg_chk(i, R_STD_ID,    32'h0002_0000, "STD_ID");
    reg_chk(i, R_STD_VER,   32'h0002_0000, "STD_VERSION");
    reg_chk(i, R_STD_PAR,   32'h0004_0100, "STD_PARAMS");
    reg_chk(i, R_STD_CTRL,  32'h0000_0009, "STD_CTRL");
    reg_chk(i, R_CTRL,      32'd0,         "CTRL");
    reg_chk(i, R_STATUS,    32'd0,         "STATUS");
    reg_chk(i, R_FAIL_ADDR, 32'd0,         "BIST_FAIL_ADDR");
    // ECC instances clear the array after reset: that pass sets CLR_DONE
    reg_chk(i, R_IRQ_STAT,  slv[a_slave[i]].ecc ? 32'h8 : 32'd0, "IRQ_STATUS");
    reg_wr(i, R_IRQ_STAT, 32'h1F);
    reg_chk(i, R_IRQ_STAT,  32'd0,         "IRQ_STATUS after W1C");
    reg_chk(i, R_IRQ_EN,    32'd0,         "IRQ_ENABLE");
    reg_chk(i, R_EVT_EN,    32'h0000_000F, "EVT_EN (bench sets 0xF)");
    reg_chk(i, R_PWR_ACK,   32'(pwr_ack[i]) & ((32'd1 << (2 * slv[a_slave[i]].npd)) - 1),
            "PWR_ACK");
    reg_chk(i, R_STD_STAT,  32'd0,         "STD_STAT");
    reg_chk(i, R_IRQ_OVF,   32'd0,         "IRQ_OVF");
    for (int a = int'(R_IRQ_OVF); a <= 'hFFC; a += 4) begin
      if (a == int'(R_EVT_EN) || a == int'(R_STD_STAT) || a == int'(R_IRQ_OVF)) continue;
      reg_bad(i, 1'b1, 12'(a), 1'b0, "unused standard register write");
      reg_bad(i, 1'b0, 12'(a), 1'b0, "unused standard register read");
    end
    reg_chk(i, R_STD_STAT,  32'd0,         "STD_STAT after unused registers");
  end
  row("all    STD_ID / VERSION / PARAMS / STD_CTRL / reset values; unused std regs read 0");

  // ==== S2: register access errors ====
  for (int n = 0; n < 2; n++) begin
    sb = (n == 0) ? SB_S32 : SB_S8;
    reg_bad(sb, 1'b0, 12'h010, 1'b1, "unmapped read");
    reg_chk(sb, R_STD_STAT, REG_ERR, "REG_ERR after unmapped read");
    reg_wr(sb, R_STD_STAT, REG_ERR);
    reg_chk(sb, R_STD_STAT, 32'd0, "REG_ERR after W1C");
    reg_bad(sb, 1'b1, 12'hFBC, 1'b1, "unmapped write");
    reg_bad(sb, 1'b0, 12'h800, 1'b1, "unmapped read");
    reg_bad(sb, 1'b1, R_STATUS, 1'b1, "STATUS write");
    reg_bad(sb, 1'b1, R_PWR_ACK, 1'b1, "PWR_ACK write");
    reg_bad(sb, 1'b1, R_FAIL_ADDR, 1'b1, "BIST_FAIL_ADDR write");
    reg_bad(sb, 1'b1, R_STD_ID, 1'b1, "STD_ID write");
    reg_bad(sb, 1'b1, R_STD_VER, 1'b1, "STD_VERSION write");
    reg_bad(sb, 1'b1, R_STD_PAR, 1'b1, "STD_PARAMS write");
    reg_bad(sb, 1'b0, R_IRQ_SET, 1'b1, "IRQ_SET read");
    reg_chk(sb, R_STD_ID, 32'h0002_0000, "STD_ID after the write");
    reg_chk(sb, R_PWR_ACK, 32'd0, "PWR_ACK after the write");
    reg_chk(sb, R_STD_STAT, REG_ERR, "REG_ERR");
    reg_wr(sb, R_STD_STAT, REG_ERR);
    // ERR_EN = 0: OKAY, REG_ERR still set
    reg_wr(sb, R_STD_CTRL, 32'h1);
    reg_bad(sb, 1'b0, 12'h010, 1'b0, "unmapped read, ERR_EN = 0");
    reg_bad(sb, 1'b1, R_STATUS, 1'b0, "STATUS write, ERR_EN = 0");
    reg_chk(sb, R_STD_STAT, REG_ERR, "REG_ERR with ERR_EN = 0");
    reg_wr(sb, R_STD_CTRL, 32'h9);
    reg_wr(sb, R_STD_STAT, REG_ERR);
    reg_chk(sb, R_STD_STAT, 32'd0, "REG_ERR cleared");
    row($sformatf("%-6s access errors: ERROR / read 0 / REG_ERR; ERR_EN = 0 answers OKAY",
                  slv[a_slave[sb]].name));
  end

  // ==== S3: interrupt causes ====
  for (int i = 0; i < NSB; i++) reg_wr(i, R_IRQ_EN, 32'h1F);
  // BUS_ERR: s16 (BYTE_EN = 0, PARTIAL_WR_ERR = 1) partial write
  s  = SL_S16;
  sb = slv[s].sb;
  c0 = n_irq[sb];
  wr(s, 5, rnd(s), 8'h01, 0, "partial");
  sb_cyc(sb, 3);
  chk(n_irq[sb] == c0 + 1, "s16: evt_bus_err_o once for the error response");
  irq_cause(sb, 0, "BUS_ERR");
  // IRQ_OVF: a second error while BUS_ERR is pending
  wr(s, 5, rnd(s), 8'h01, 0, "partial");
  sb_cyc(sb, 3);
  reg_chk(sb, R_IRQ_OVF, 32'h0, "IRQ_OVF after the first error");
  wr(s, 6, rnd(s), 8'h02, 0, "partial");
  sb_cyc(sb, 3);
  reg_chk(sb, R_IRQ_OVF, 32'h1, "IRQ_OVF after a second error while pending");
  reg_wr(sb, R_IRQ_OVF, 32'h1);
  reg_wr(sb, R_IRQ_STAT, 32'h1);
  reg_chk(sb, R_IRQ_OVF, 32'h0, "IRQ_OVF after W1C");
  wait_irq(sb, 1'b0, "BUS_ERR and IRQ_OVF cleared");
  row("s16    BUS_ERR: error response sets cause 0 and irq_o; W1C clears; IRQ_OVF");
  // ECC_CORR / ECC_UNCORR: s32e injection
  s  = SL_S32E;
  sb = slv[s].sb;
  inject(sb, 2'b01);
  reg_chk(sb, R_STATUS, 32'h4, "STATUS.ECC_ARMED = 1-bit");
  wr(s, 7, rnd(s));
  reg_chk(sb, R_STATUS, 32'h0, "STATUS.ECC_ARMED used up");
  c0 = n_corr[sb];
  rd_chk(s, 7, 0, "1-bit");
  sb_cyc(sb, 3);
  chk(n_corr[sb] == c0 + 1, "s32e: evt_ecc_corr_o once");
  irq_cause(sb, 1, "ECC_CORR");
  inject(sb, 2'b10);
  reg_chk(sb, R_STATUS, 32'h8, "STATUS.ECC_ARMED = 2-bit");
  wr(s, 7, rnd(s));
  c0 = n_uncorr[sb];
  rd_chk(s, 7, 1, "2-bit");
  sb_cyc(sb, 3);
  chk(n_uncorr[sb] == c0 + 1, "s32e: evt_ecc_uncorr_o once");
  // The ERROR response is a bus error too
  reg_chk(sb, R_IRQ_STAT, 32'h5, "IRQ_STATUS ECC_UNCORR + BUS_ERR");
  reg_wr(sb, R_IRQ_STAT, 32'h1);
  irq_cause(sb, 2, "ECC_UNCORR");
  wr(s, 7, rnd(s));
  rd_chk(s, 7, 0, "healed");
  row("s32e   ECC_CORR / ECC_UNCORR: STATUS.ECC_ARMED, events, causes 1 / 2, irq_o");
  // CLR_DONE: s32 CTRL.CLR, STATUS.BUSY during the pass
  s  = SL_S32;
  sb = slv[s].sb;
  c0 = n_clr_done[sb];
  sb_clear(sb);
  reg_chk(sb, R_STATUS, 32'h1, "STATUS.BUSY during the clear");
  chk(irq[sb] === 1'b0, "s32: irq_o low during the clear");
  wait_cnt(sb, 0, c0, "evt_clr_done_o");
  sh_fill(sb, 0, st_bytes(sb), 8'h00);
  sb_cyc(sb, 3);
  reg_chk(sb, R_STATUS, 32'h0, "STATUS.BUSY after the clear");
  irq_cause(sb, 3, "CLR_DONE");
  rd_chk(s, 9, 0, "cleared");
  row("s32    CLR_DONE: CTRL.CLR clears, STATUS.BUSY, cause 3 and irq_o");
  // BIST_DONE: s64 CTRL.BIST_START
  s  = SL_S64;
  sb = slv[s].sb;
  c0 = n_bist_done[sb];
  reg_cmd(sb, 32'h2);
  reg_chk(sb, R_STATUS, 32'h1, "STATUS.BUSY during BIST");
  wait_cnt(sb, 1, c0, "bist_done_o");
  sh_fill(sb, 0, st_bytes(sb), 8'h00);
  sb_cyc(sb, 3);
  reg_chk(sb, R_STATUS, 32'h0, "STATUS after a passing BIST");
  irq_cause(sb, 4, "BIST_DONE");
  rd_chk(s, 11, 0, "after BIST");
  row("s64    BIST_DONE: CTRL.BIST_START runs March C-, cause 4 and irq_o");
  // IRQ_ENABLE = 0 keeps irq_o low; IRQ_SET sets causes
  s  = SL_S16;
  sb = slv[s].sb;
  reg_wr(sb, R_IRQ_EN, 32'h0);
  wr(s, 5, rnd(s), 8'h02, 0, "partial");
  sb_cyc(sb, 4);
  chk(irq[sb] === 1'b0, "s16: irq_o low with IRQ_ENABLE = 0");
  reg_chk(sb, R_IRQ_STAT, 32'h1, "IRQ_STATUS with IRQ_ENABLE = 0");
  reg_wr(sb, R_IRQ_STAT, 32'h1);
  reg_wr(sb, R_IRQ_SET, 32'h1A);
  reg_chk(sb, R_IRQ_STAT, 32'h1A, "IRQ_STATUS after IRQ_SET");
  chk(irq[sb] === 1'b0, "s16: irq_o low after IRQ_SET with IRQ_ENABLE = 0");
  reg_wr(sb, R_IRQ_EN, 32'h10);
  wait_irq(sb, 1'b1, "IRQ_ENABLE[4] with cause 4 set");
  reg_wr(sb, R_IRQ_STAT, 32'h10);
  wait_irq(sb, 1'b0, "cause 4 cleared, causes 1 / 3 not enabled");
  reg_wr(sb, R_IRQ_STAT, 32'h1F);
  reg_chk(sb, R_IRQ_STAT, 32'h0, "IRQ_STATUS all cleared");
  reg_wr(sb, R_IRQ_EN, 32'h1F);
  row("s16    IRQ_ENABLE masks irq_o, not IRQ_STATUS; IRQ_SET sets causes");

  // ==== S4: BIST result registers ====
  s  = SL_S64;
  sb = slv[s].sb;
  if (!BF_OK) begin
    row("s64    BIST fail status / address registers SKIPPED (no forces into the DUT here)");
  end else begin
    bf_addr[sb] = 32'h155;
    bf_bit[sb]  = 3;
    bf_val[sb]  = 1'b0;
    bf_on[sb]   = 1'b1;
    c0 = n_bist_done[sb];
    reg_cmd(sb, 32'h2);
    wait_cnt(sb, 1, c0, "bist_done_o");
    bf_on[sb] = 1'b0;
    sb_cyc(sb, 3);
    chk(bist_fail[sb] === 1'b1, "s64: stuck-at fault detected");
    reg_chk(sb, R_STATUS, 32'h2, "STATUS.BIST_FAIL");
    reg_chk(sb, R_FAIL_ADDR, 32'(bist_fail_addr[sb][8:0]), "BIST_FAIL_ADDR = pin");
    reg_chk(sb, R_FAIL_ADDR, 32'h155, "BIST_FAIL_ADDR");
    reg_wr(sb, R_IRQ_STAT, 32'h10);
    row("s64    stuck-at fault: STATUS bit 1, fail-address register = bist_fail_addr_o");
  end
  // bist_start_i pin
  c0 = n_bist_done[sb];
  sb_cyc(sb, 1);
  `TB_DRV; bist_start[sb] <= 1'b1;
  sb_cyc(sb, 1);
  `TB_DRV; bist_start[sb] <= 1'b0;
  wait_cnt(sb, 1, c0, "bist_done_o (pin)");
  sh_fill(sb, 0, st_bytes(sb), 8'h00);
  sb_cyc(sb, 3);
  reg_chk(sb, R_STATUS, 32'h0, "STATUS after the pin-started BIST");
  reg_chk(sb, R_IRQ_STAT, 32'h10, "BIST_DONE from the pin");
  reg_wr(sb, R_IRQ_STAT, 32'h10);
  row("s64    bist_start_i pin still starts BIST; BIST_DONE cause");

  // ==== S5: PWR_ACK ====
  s  = SL_S24B;
  sb = slv[s].sb;
  set_mode(sb, 1, SD);
  set_mode(sb, 2, DS);
  set_mode(sb, 3, LS);
  wait_mode(sb, 1, SD, c);
  wait_mode(sb, 2, DS, c);
  wait_mode(sb, 3, LS, c);
  sb_cyc(sb, 2);
  reg_chk(sb, R_PWR_ACK, {24'd0, LS, DS, SD, RUN}, "PWR_ACK four modes");
  set_mode_all(sb, RUN);
  sb_cyc(sb, 2);
  reg_chk(sb, R_PWR_ACK, 32'd0, "PWR_ACK all RUN");
  // Domain 1 (SD) lost its contents; nothing reads it here.
  row("s24b   PWR_ACK mirrors pwr_mode_ack_o (RUN / SD / DS / LS)");

  // ==== S6: EVT_EN gating ====
  s  = SL_S16;
  sb = slv[s].sb;
  reg_wr(sb, R_EVT_EN, 32'hE);   // bus error event off
  c0 = n_irq[sb];
  wr(s, 5, rnd(s), 8'h01, 0, "partial");
  sb_cyc(sb, 4);
  chk(n_irq[sb] == c0, "s16: evt_bus_err_o stays low with EVT_EN[0] = 0");
  reg_chk(sb, R_IRQ_STAT, 32'h1, "BUS_ERR cause still set");
  reg_wr(sb, R_IRQ_STAT, 32'h1);
  reg_wr(sb, R_EVT_EN, 32'hF);
  s  = SL_S32;
  sb = slv[s].sb;
  reg_wr(sb, R_EVT_EN, 32'h7);   // clear-done event off
  c0 = n_clr_done[sb];
  sb_clear(sb);
  wait_idle(sb);
  sh_fill(sb, 0, st_bytes(sb), 8'h00);
  sb_cyc(sb, 4);
  chk(n_clr_done[sb] == c0, "s32: evt_clr_done_o stays low with EVT_EN[3] = 0");
  reg_chk(sb, R_IRQ_STAT, 32'h8, "CLR_DONE cause still set");
  reg_wr(sb, R_IRQ_STAT, 32'h8);
  reg_wr(sb, R_EVT_EN, 32'hF);
  row("s16/32 EVT_EN gates evt_bus_err_o / evt_clr_done_o; causes still set");

  // ==== S7: soft reset ====
  s  = SL_S32E;
  sb = slv[s].sb;
  for (int i = 0; i < 4; i++) wr(s, i, rnd(s));
  set_mode(sb, 1, LS);
  wait_mode(sb, 1, LS, c);
  reg_wr(sb, R_IRQ_SET, 32'h1F);
  reg_bad(sb, 1'b0, 12'h010, 1'b1, "unmapped read");
  reg_wr(sb, R_EVT_EN, 32'h5);
  reg_wr(sb, R_STD_CTRL, 32'h109);   // SOFT_RST, ERR_EN and DBG_FREEZE_EN kept
  sb_cyc(sb, 2);
  reg_chk(sb, R_IRQ_STAT, 32'h0, "IRQ_STATUS after SOFT_RST");
  reg_chk(sb, R_STD_STAT, 32'h0, "STD_STAT after SOFT_RST");
  reg_chk(sb, R_IRQ_EN, 32'h1F, "IRQ_ENABLE kept");
  reg_chk(sb, R_EVT_EN, 32'h5, "EVT_EN kept");
  reg_chk(sb, R_STD_CTRL, 32'h9, "STD_CTRL kept, SOFT_RST reads 0");
  wait_irq(sb, 1'b0, "after SOFT_RST");
  chk(ack(sb, 1) === LS, "s32e: domain 1 stays in LS across SOFT_RST");
  set_mode(sb, 1, RUN);
  wait_mode(sb, 1, RUN, c);
  for (int i = 0; i < 4; i++) rd_chk(s, i, 0, "kept across SOFT_RST");
  // Test mode: SOFT_RST gated
  reg_wr(sb, R_IRQ_SET, 32'h3);
  `TB_DRV; test_mode[sb] <= 1'b1;
  reg_wr(sb, R_STD_CTRL, 32'h109);
  sb_cyc(sb, 2);
  reg_chk(sb, R_IRQ_STAT, 32'h3, "IRQ_STATUS kept: SOFT_RST gated in test mode");
  `TB_DRV; test_mode[sb] <= 1'b0;
  reg_wr(sb, R_IRQ_STAT, 32'h3);
  reg_wr(sb, R_EVT_EN, 32'hF);
  wait_irq(sb, 1'b0, "causes cleared");
  row("s32e   SOFT_RST clears status only; contents / modes / config kept; gated in test");

  // ==== S8: idle_o ====
  // Every instance (single- and dual-port, common and separate clocks) goes idle when quiet
  for (int k = 0; k < NSB; k++) wait_idle_o(k, 1'b1, 40, $sformatf("sb%0d quiet", k));
  s  = SL_S32;
  sb = slv[s].sb;
  wait_idle_o(sb, 1'b1, 20, "quiet");
  // A clear pass: low within a few cycles of the command, high again after it
  seen_lo = 1'b0;
  done = 1'b0;
  fork
    begin
      reg_rd(sb, R_STATUS, rd);
      sb_cyc(sb, 2);
      done = 1'b1;
    end
    while (!done) begin
      sb_cyc(sb, 1);
      if (idle[sb] === 1'b0) seen_lo = 1'b1;
    end
  join
  chk(seen_lo, "s32: idle_o low during a register access");
  wait_idle_o(sb, 1'b1, 20, "after the register read");
  reg_wr(sb, R_CTRL, 32'h1);
  sb_cyc(sb, 2);
  chk(idle[sb] === 1'b0 && busy[sb] === 1'b1, "s32: idle_o low during the clear pass");
  wait_idle(sb);
  sh_fill(sb, 0, st_bytes(sb), 8'h00);
  wait_idle_o(sb, 1'b1, 20, "after the clear");
  reg_wr(sb, R_IRQ_STAT, 32'h8);
  wait_idle_o(sb, 1'b1, 20, "after the register write");
  // A data-port access
  seen_lo = 1'b0;
  done = 1'b0;
  fork
    begin
      rd_raw(s, 9, d, e);
      sb_cyc(sb, 2);
      done = 1'b1;
    end
    while (!done) begin
      sb_cyc(sb, 1);
      if (idle[sb] === 1'b0) seen_lo = 1'b1;
    end
  join
  chk(seen_lo, "s32: idle_o low during a data-port read");
  wait_idle_o(sb, 1'b1, 20, "after the read");
  // Pending power request (req != ack)
  s  = SL_S24B;
  sb = slv[s].sb;
  wait_idle_o(sb, 1'b1, 20, "s24b quiet");
  set_mode(sb, 2, DS);
  seen_lo = 1'b0;
  for (int i = 0; i < 4; i++) begin
    sb_cyc(sb, 1);
    if (idle[sb] === 1'b0) seen_lo = 1'b1;
  end
  chk(seen_lo, "s24b: idle_o low when pwr_mode_req_i changes");
  wait_mode(sb, 2, DS, c);
  wait_idle_o(sb, 1'b1, 20, "s24b after the mode change");
  set_mode(sb, 2, RUN);
  wait_mode(sb, 2, RUN, c);
  // Test mode
  s  = SL_S32;
  sb = slv[s].sb;
  wait_idle_o(sb, 1'b1, 20, "quiet");
  `TB_DRV; test_mode[sb] <= 1'b1;
  wait_idle_o(sb, 1'b0, 2, "test mode");
  sb_cyc(sb, 5);
  chk(idle[sb] === 1'b0, "s32: idle_o stays low in test mode");
  `TB_DRV; test_mode[sb] <= 1'b0;
  wait_idle_o(sb, 1'b1, 20, "after test mode");
  row("s32    idle_o: high when quiet; low on register / data access, clear, test mode");

  // ==== S9: debug freeze has no effect ====
  s  = SL_S32;
  sb = slv[s].sb;
  `TB_DRV; dbg_freeze[sb] <= 1'b1;
  wr(s, 20, rnd(s));
  rd_chk(s, 20, 0, "frozen");
  c0 = n_clr_done[sb];
  sb_clear(sb);
  wait_cnt(sb, 0, c0, "evt_clr_done_o while frozen");
  sh_fill(sb, 0, st_bytes(sb), 8'h00);
  rd_chk(s, 20, 0, "cleared while frozen");
  irq_cause(sb, 3, "CLR_DONE while frozen");
  wait_idle_o(sb, 1'b1, 20, "frozen");
  `TB_DRV; dbg_freeze[sb] <= 1'b0;
  row("s32    dbg_freeze_i: accesses, CTRL.CLR, interrupts, idle_o unaffected");

  // ==== S10: DFT bypass register (s32, port A) ====
  bypass_check();
  row("s32    test mode: rdata = bypass reg = macro wdata ^ f(cs, we, idx, lane_we)");

  // ==== S11: register-port sweep (s32) ====
  reg_sweep(slv[SL_S32].sb);
  row("s32    register sweep: every word read, all-ones / zeros written, state restored");

  // ==== S12: every instance: strobes, commands of absent features, irq_o, ERR_EN = 0,
  // SOFT_RST, dbg_freeze_i / test_mode_i / bist_start_i ====
  for (int i = 0; i < NSB; i++) inst_pokes(i);
  row("all    CTRL strobes / absent-feature commands, irq_o, ERR_EN = 0, SOFT_RST, pins");

  for (int i = 0; i < NSB; i++) reg_wr(i, R_IRQ_EN, 32'h0);
  test_done("test_sideband");
endtask

// Per-instance register and pin sequence (S12; code coverage decision 2026-12-17: every
// instance's register port, sram_regfile and top-level pins, not only s32's). Commands
// that change the array (CLR, BIST_START with BIST, ECC_INJ with ECC) are not written;
// the all-ones writes of the read/write registers are read back. Leaves the reset state.
task automatic inst_pokes(input int sb);
  logic [31:0] rd;
  logic        e;
  bit          ecc, bist;
  ecc  = slv[a_slave[sb]].ecc;
  bist = slv[a_slave[sb]].bist;
  for (int n = 0; n < 2; n++) begin
    logic [11:0] a;
    a = (n == 0) ? R_IRQ_EN : R_EVT_EN;
    reg_wr(sb, a, 32'hFFFF_FFFF);
    reg_rd(sb, a, rd);
    reg_wr(sb, a, (n == 0) ? 32'h0 : 32'hF);
  end
  reg_rd(sb, R_STD_ID, rd);
  reg_rd(sb, R_STD_VER, rd);
  reg_rd(sb, R_STD_PAR, rd);
  reg_rd(sb, R_PWR_ACK, rd);
  reg_rd(sb, R_FAIL_ADDR, rd);
  // CTRL: every bit with its byte strobe low (no command), then zero
  reg_xfer_strb(sb, 1'b1, R_CTRL, 32'hFFFF_FFFF, 4'h0, rd, e);
  chk(e === 1'b0, "CTRL write with strobes low answered ERROR");
  reg_wr(sb, R_CTRL, 32'h0);
  if (!bist) reg_wr(sb, R_CTRL, 32'h2);   // BIST_START: no effect without BIST
  if (!ecc)  reg_wr(sb, R_CTRL, 32'h30);  // ECC_INJ1 / INJ2: no effect without ECC
  sb_cyc(sb, 3);
  reg_chk(sb, R_STATUS, 32'h0, "STATUS after absent-feature commands");
  // irq_o through IRQ_SET, lowered by W1C
  reg_wr(sb, R_IRQ_EN, 32'h1F);
  reg_wr(sb, R_IRQ_SET, 32'h1);
  wait_irq(sb, 1'b1, "IRQ_SET");
  reg_wr(sb, R_IRQ_STAT, 32'h1F);
  wait_irq(sb, 1'b0, "IRQ_STATUS W1C");
  reg_wr(sb, R_IRQ_EN, 32'h0);
  // ERR_EN = 0: reserved read and write answer OKAY
  reg_wr(sb, R_STD_CTRL, 32'h1);
  reg_bad(sb, 1'b0, 12'h010, 1'b0, "reserved read, ERR_EN = 0");
  reg_bad(sb, 1'b1, 12'h010, 1'b0, "reserved write, ERR_EN = 0");
  reg_wr(sb, R_STD_CTRL, 32'h109);        // SOFT_RST; ERR_EN / DBG_FREEZE_EN back
  reg_chk(sb, R_STD_STAT, 32'h0, "STD_STAT after SOFT_RST");
  reg_chk(sb, R_STD_CTRL, 32'h9, "STD_CTRL after SOFT_RST");
  // Pins: dbg_freeze_i (no effect), test_mode_i (idle_o low), bist_start_i (no BIST)
  `TB_DRV; dbg_freeze[sb] <= 1'b1;
  sb_cyc(sb, 2);
  `TB_DRV; dbg_freeze[sb] <= 1'b0;
  wait_idle_o(sb, 1'b1, 40, "quiet before test mode");
  `TB_DRV; test_mode[sb] <= 1'b1;
  wait_idle_o(sb, 1'b0, 4, "test mode");
  `TB_DRV; test_mode[sb] <= 1'b0;
  wait_idle_o(sb, 1'b1, 40, "after test mode");
  if (!bist) begin
    `TB_DRV; bist_start[sb] <= 1'b1;
    sb_cyc(sb, 1);
    `TB_DRV; bist_start[sb] <= 1'b0;
    sb_cyc(sb, 2);
  end
endtask

// Every word of the 4 KiB window read, then all-ones and zeros written to every word but
// CTRL (commands) and STD_CTRL (written without SOFT_RST, bit 8); reserved words may
// answer ERROR. Then the reset state of the writable registers is restored and checked.
task automatic reg_sweep(input int sb);
  logic [31:0] rd;
  logic        e;
  for (int unsigned w = 0; w < 1024; w++) reg_xfer(sb, 1'b0, 12'(w * 4), '0, rd, e);
  for (int unsigned w = 1; w < 1024; w++) begin
    if (12'(w * 4) != R_STD_CTRL) begin
      reg_xfer(sb, 1'b1, 12'(w * 4), 32'hFFFF_FFFF, rd, e);
      reg_xfer(sb, 1'b1, 12'(w * 4), 32'h0000_0000, rd, e);
    end
  end
  reg_wr(sb, R_STD_CTRL, 32'hFFFF_FEFF);
  reg_wr(sb, R_STD_CTRL, 32'h0000_0000);
  reg_xfer(sb, 1'b1, 12'h010, 32'h0, rd, e);      // reserved, ERR_EN = 0: OKAY
  chk(e === 1'b0, "reserved write with ERR_EN = 0 answered ERROR");
  reg_wr(sb, R_STD_CTRL, 32'h0000_0009);
  reg_wr(sb, R_IRQ_EN, 32'h0);
  reg_wr(sb, R_IRQ_STAT, 32'hFFFF_FFFF);
  reg_wr(sb, R_IRQ_OVF, 32'hFFFF_FFFF);
  reg_wr(sb, R_STD_STAT, 32'hFFFF_FFFF);
  reg_wr(sb, R_EVT_EN, 32'hF);
  reg_chk(sb, R_STD_CTRL, 32'h9, "STD_CTRL after the sweep");
  reg_chk(sb, R_IRQ_STAT, 32'h0, "IRQ_STATUS after the sweep");
  reg_chk(sb, R_IRQ_OVF, 32'h0, "IRQ_OVF after the sweep");
  reg_chk(sb, R_STD_STAT, 32'h0, "STD_STAT after the sweep");
  reg_chk(sb, R_EVT_EN, 32'hF, "EVT_EN after the sweep");
endtask

// Bypass register of s32's array, port A, sampled on the falling edge (inputs stable,
// register settled). For each cycle: rdata_o = a_byp_q (test mode mux); a_byp_q after
// the edge = wdata_i ^ f(controls) before it, with f fixed per control value (checked
// by consistency: the same controls always give the same wdata ^ a_byp_q), and two
// different write data under the same controls show the data reaches the register.
task automatic bypass_check();
  string       key, key_p;
  logic [63:0] wd, wd_p, byp, rdo;
  logic [63:0] f_of  [string];  // wdata ^ byp per control value
  logic [63:0] wd_of [string];  // first write data seen per control value
  bit          have_p, done;
  int unsigned n, n_ctl;
  int          s;
  s = SL_S32;
  `TB_DRV; test_mode[SB_S32] <= 1'b1;
  cyc_a(2);
  have_p = 1'b0;
  done   = 1'b0;
  n      = 0;
  n_ctl  = 0;
  fork
    begin
      for (int i = 0; i < 12; i++) wr(s, i % 3, rnd(s));
      cyc_a(2);
      done = 1'b1;
    end
    while (!done) begin
      @(negedge clk_a);
      byp = 64'(u_s32.u_core.u_array.a_byp_q);
      rdo = 64'(u_s32.u_core.u_array.rdata_o);
      chk(rdo === byp, $sformatf("s32: test-mode rdata_o %h != bypass %h", rdo, byp));
      if (have_p) begin
        if (f_of.exists(key_p)) begin
          chk((wd_p ^ byp) === f_of[key_p],
              $sformatf("s32: bypass %h for wdata %h, controls %s: f %h, before %h",
                        byp, wd_p, key_p, wd_p ^ byp, f_of[key_p]));
          if (wd_p !== wd_of[key_p]) n_ctl++;
        end else begin
          f_of[key_p]  = wd_p ^ byp;
          wd_of[key_p] = wd_p;
        end
        n++;
      end
      key_p  = $sformatf("%b_%b_%h_%h", u_s32.u_core.u_array.cs_i,
                         u_s32.u_core.u_array.we_i, u_s32.u_core.u_array.idx_i,
                         u_s32.u_core.u_array.lane_we_i);
      wd_p   = 64'(u_s32.u_core.u_array.wdata_i);
      have_p = 1'b1;
    end
  join
  `TB_DRV; test_mode[SB_S32] <= 1'b0;
  cyc_a(2);
  chk(n > 20 && n_ctl > 0, $sformatf("s32: bypass samples %0d, data-controlled %0d", n, n_ctl));
  for (int i = 0; i < 3; i++) rd_chk(s, i, 0, "written in test mode");
endtask
