// test_fifo_ops.sv - FIFO operations of the bus versions (IP_SPEC_fifo.md v1.2):
// fill / drain with the flags at every level, thresholds, CLEAR, SOFT_RST, PEEK, debug
// freeze, ECC injection and counters, the native side, random traffic, reset mid-run.
// Included by tb_fifo_sync_<proto> after fifo_tb_common.svh.

// One entry in, from whichever side pushes (refused when full).
task automatic push_one(logic [DATA_W-1:0] d);
  if (BUS_PUSH) begin
    bus_push(d);
    drv_flush();
  end else begin
    nat_hold = 1'b1;
    native_push(d);
  end
endtask

// One entry out, from whichever side pops (refused when empty).
task automatic pop_one();
  int unsigned n;
  if (BUS_POP) begin
    bus_pop();
    drv_flush();
  end else begin
    native_hold();
    n = 0;
    while (u_model.m_n() != 0 && fifo_empty === 1'b1 && n < 20) begin step(); n++; end
    native_pop();
    steps(RL + 1);
  end
endtask

// Fill to full and one more (overflow), drain to empty and one more (underflow); the
// settled state at every level for small FIFOs, at a few levels otherwise.
task automatic test_fill_drain();
  int unsigned n;
  t_begin("fill_drain");
  do_reset();
  native_hold();
  wr32(A_THRESH, {16'(DEPTH - DEPTH / 4), 16'(DEPTH / 4)});
  n = (DEPTH > 40) ? 40 : DEPTH;
  for (int i = 0; i <= DEPTH; i++) begin
    if (i <= n || i >= DEPTH - 2) begin
      if (DEPTH <= 20 || i % 7 == 0 || i >= DEPTH - 2) chk_settled($sformatf("fill %0d", i));
      push_one(rnd_data());
    end else begin
      // deep FIFOs: the middle part quickly
      if (BUS_PUSH) bus_push(rnd_data());
      else push_one(rnd_data());
    end
  end
  push_one(rnd_data());                          // refused: overflow
  chk_settled("full + overflow");
  for (int i = DEPTH; i >= 0; i--) begin
    if (DEPTH <= 20 || i % 7 == 0 || i <= 2) chk_settled($sformatf("drain %0d", i));
    pop_one();
  end
  pop_one();                                     // refused: underflow
  chk_settled("empty + underflow");
  wr32(A_STATUS, 32'h0000_0F00);                 // W1C
  chk_settled("STATUS cleared");
  t_end();
endtask

// AE / AF at every threshold edge, thresholds changed with entries in the FIFO, values
// above DEPTH (act as DEPTH).
task automatic test_thresholds();
  int unsigned lv [3];
  t_begin("thresholds");
  do_reset();
  native_hold();
  lv[0] = 0; lv[1] = DEPTH / 2; lv[2] = DEPTH;
  foreach (lv[k]) begin
    while (u_model.m_n() < lv[k]) push_one(rnd_data());
    for (int t = 0; t <= DEPTH + 1; t++) begin
      if (DEPTH > 20 && !(t <= 2 || t + 2 >= DEPTH || (t >= lv[k] - 1 && t <= lv[k] + 1)))
        continue;
      wr32(A_THRESH, {16'(t), 16'(t)});
      chk_settled($sformatf("level %0d threshold %0d", lv[k], t));
    end
  end
  wr32(A_THRESH, 32'hFFFF_FFFF);
  chk_settled("thresholds 0xFFFF");
  wr32(A_CTRL, 32'h1);
  chk_settled("cleared");
  t_end();
endtask

// CLEAR flushes and keeps STATUS sticky bits; SOFT_RST flushes, clears every status
// register and keeps the configuration; in test mode both do nothing (DFT rule 2).
task automatic test_clear_soft();
  t_begin("clear_soft");
  do_reset();
  native_hold();
  wr32(A_THRESH, 32'h0002_0001);
  wr32(A_IRQ_ENABLE, 32'h7F);
  wr32(A_STD_CTRL, 32'h9);
  if (HAS_DMA != 0) wr32(A_DMA_CTRL, 32'h0010_0011);
  for (int i = 0; i < 3 && i < DEPTH; i++) push_one(rnd_data());
  pop_one(); pop_one(); pop_one(); pop_one();    // the last is refused: underflow
  if (DEPTH >= 2) begin push_one(rnd_data()); push_one(rnd_data()); end
  else push_one(rnd_data());
  wr32(A_IRQ_SET, 32'h78);
  chk_settled("before CLEAR");
`ifndef CLAUDE_POSTSYN
  // test mode: no flush, no soft reset. RTL only: in a netlist the clock gates' test enable
  // (scan_en_i | test_mode_i, .agents/synthesis.md) holds every gated flop's clock on in test
  // mode, and DC has removed the hold path of those flops, so they load their next state each
  // cycle. Test mode is a scan / ATPG mode there (synthesis/known_issues.md).
  test_mode_i = 1'b1;
  wr32(A_CTRL, 32'h1);
  wr32(A_STD_CTRL, 32'h109);
  chk_settled("CLEAR / SOFT_RST in test mode");
  test_mode_i = 1'b0;
  steps(2);
`endif
  wr32(A_CTRL, 32'h1);
  chk_settled("after CLEAR");
  push_one(rnd_data());
  wr32(A_STD_CTRL, 32'h109);
  rd_chk(A_STD_CTRL, 32'h9, "STD_CTRL kept, SOFT_RST self-clearing");
  rd_chk(A_THRESH, 32'h0002_0001, "THRESH kept by SOFT_RST");
  rd_chk(A_IRQ_ENABLE, 32'h7F, "IRQ_ENABLE kept by SOFT_RST");
  chk_settled("after SOFT_RST");
  t_end();
endtask

// PEEK and debug freeze: DATA reads return the head without popping while
// dbg_freeze_i and DBG_FREEZE_EN; writes still push; DBG_FREEZE_EN 0 ignores the input.
task automatic test_peek_freeze();
  t_begin("peek_freeze");
  do_reset();
  native_hold();
  drv_read(A_PEEK);                              // empty: 0
  for (int i = 0; i < 2 && i < DEPTH; i++) push_one(rnd_data());
  steps(POP_AGE);
  drv_read(A_PEEK);
  drv_read(A_PEEK);
  dbg_freeze_i = 1'b1;
  steps(2);
  if (BUS_POP) begin
    drv_read(A_DATA);
    drv_read(A_DATA);                            // still the same head
  end
  if (BUS_PUSH && DEPTH > 2) push_one(rnd_data());   // writes still push
  chk_settled("frozen");
  wr32(A_STD_CTRL, 32'h8);                       // DBG_FREEZE_EN 0: the input is ignored
  if (BUS_POP) pop_one();
  wr32(A_STD_CTRL, 32'h9);
  dbg_freeze_i = 1'b0;
  steps(2);
  if (BUS_SIDE == 1) begin
    // the native side keeps running during a freeze
    dbg_freeze_i = 1'b1;
    native_run(100, 1'b1);
    while (u_model.m_n() != 0) step();
    native_hold();
    dbg_freeze_i = 1'b0;
  end
  while (u_model.m_n() != 0) pop_one();
  drv_read(A_PEEK);
  chk_settled("peek_freeze");
  t_end();
endtask

// ECC (ECC_EN 1): 1-bit errors corrected (STATUS / IRQ / ECC_CNT), 2-bit errors delivered
// as stored with ECC_UNCORR (D-F8: no bus error); ECC_CNT cleared bitwise; injection with
// both bits set arms a 2-bit error.
task automatic test_ecc();
  t_begin("ecc");
  do_reset();
  native_hold();
  wr32(A_IRQ_ENABLE, 32'h60);
  for (int k = 0; k < 6; k++) begin
    wr32(A_CTRL, (k % 3 == 0) ? 32'h10 : (k % 3 == 1) ? 32'h20 : 32'h30);
    drv_flush();
    steps(3);
    push_one(rnd_data());
    if (DEPTH > 1) push_one(rnd_data());         // no injection on the second
    chk_settled($sformatf("ecc %0d stored", k));
    while (u_model.m_n() != 0) pop_one();
    chk_settled($sformatf("ecc %0d delivered", k));
  end
  wr32(A_ECC_CNT, 32'h0001_0001);                // clear bit 0 of each count
  chk_settled("ECC_CNT bit 0 cleared");
  wr32(A_ECC_CNT, 32'hFFFF_FFFF);
  wr32(A_STATUS, 32'h0000_0C00);
  wr32(A_IRQ_STATUS, 32'h60);
  chk_settled("ecc cleared");
  t_end();
endtask

// Native side (BUS_SIDE 1 / 2) against the bus side, at full rate and with refused
// native accesses (native overflow / underflow).
task automatic test_native();
  t_begin("native");
  do_reset();
  if (BUS_SIDE == 2) begin
    native_run(100, 1'b1);
    for (int i = 0; i < 3 * DEPTH + 20; i++) begin
      if (rnd() % 3 == 0) bus_pop();
      else step();
    end
    native_run(100, 1'b0);                     // refused pushes while full
    steps(DEPTH + 10);
    chk_settled("native writer, overflow");
    native_hold();
    while (u_model.m_n() != 0) bus_pop();
  end else if (BUS_SIDE == 1) begin
    native_hold();
    for (int i = 0; i < DEPTH; i++) bus_push(rnd_data());
    native_run(100, 1'b1);
    for (int i = 0; i < 3 * DEPTH + 20; i++) bus_push(rnd_data());
    drv_flush();
    native_run(50, 1'b0);                      // refused pops while empty
    while (u_model.m_n() != 0) step();
    steps(10);
    chk_settled("native reader, underflow");
  end
  chk_settled("native");
  t_end();
endtask

// Random traffic: pushes, pops, register writes / reads, W1C, thresholds, CLEAR, ECC
// injection, native side at random rates; settled checks every 50 operations.
task automatic test_random(int unsigned seed, int unsigned n_ops);
  t_begin($sformatf("random seed %0d", seed));
  rng_state = 32'h9E37_79B9 ^ (seed * 32'h0101_0101);
  nrng_state = 32'h7F4A_7C15 ^ seed;
  do_reset();
  gap_max = seed % 3;
  bp_max = (seed + 1) % 3;
  wr32(A_IRQ_ENABLE, rnd());
  if (BUS_SIDE != 0) native_run(20 + rnd() % 80, 1'(rnd()));
  for (int i = 0; i < n_ops; i++) begin
    int unsigned op;
    op = rnd() % 100;
    if (op < 35) begin
      if (BUS_PUSH) bus_push(rnd_data());
      else if (BUS_POP) bus_pop();
    end else if (op < 65) begin
      if (BUS_POP) bus_pop();
      else bus_push(rnd_data());
    end else if (op < 72) begin
      drv_read(1 + rnd() % 7);                   // STATUS .. ECC_CNT (dynamic or static)
    end else if (op < 77) begin
      wr32(A_THRESH, {16'(rnd() % (DEPTH + 2)), 16'(rnd() % (DEPTH + 2))});
    end else if (op < 81) begin
      wr32(A_STATUS, rnd());
    end else if (op < 84) begin
      wr32(A_IRQ_STATUS, rnd());
    end else if (op < 86) begin
      wr32(A_IRQ_SET, rnd());
    end else if (op < 88) begin
      drv_read(A_PEEK);
    end else if (op < 90) begin
      drv_read(A_DATA + 'h100 + rnd() % 'h100);  // unmapped
    end else if (op < 92) begin
      native_hold();                             // CLEAR: nothing in flight
      wr32(A_CTRL, 32'h1);
      drv_flush();
      steps(2);
      if (BUS_SIDE != 0) native_run(20 + rnd() % 80, 1'(rnd()));
    end else if (op < 94 && ECC_EN != 0) begin
      native_hold();                             // the next push gets the error
      wr32(A_CTRL, (rnd() % 2) ? 32'h10 : 32'h20);
      drv_flush();
      steps(3);
      if (BUS_SIDE != 0) native_run(20 + rnd() % 80, 1'(rnd()));
    end else if (op < 97 && BUS_SIDE != 0) begin
      native_run(rnd() % 101, 1'(rnd()));
    end else begin
      steps(rnd() % 4);
    end
    if (i % 50 == 49) begin
      chk_settled($sformatf("random op %0d", i));
      if (BUS_SIDE != 0) native_run(20 + rnd() % 80, 1'(rnd()));
    end
  end
  chk_settled("random end");
  gap_max = 0;
  bp_max = 0;
  t_end();
endtask

// Reset in the middle of traffic: everything back to the reset values.
task automatic test_reset_mid();
  t_begin("reset_mid");
  do_reset();
  wr32(A_THRESH, 32'h0003_0002);
  wr32(A_IRQ_ENABLE, 32'h7F);
  if (BUS_SIDE != 0) native_run(70, 1'b0);
  for (int i = 0; i < DEPTH && i < 10; i++) begin
    if (BUS_PUSH) drv_write(A_DATA, rnd_data(), '1);
    else steps(2);
  end
  drv_flush();
  step();
  rst_n = 1'b0;
  nat_hold = 1'b1;
  drv_bus_reset();
  steps(3);
  u_model.m_reset();
  rst_n = 1'b1;
  u_model.clr_act();
  u_model.mark_act(cyc - 1);
  step();
  rd_chk(A_THRESH, {16'(DEPTH), 16'd0}, "THRESH after reset");
  rd_chk(A_IRQ_ENABLE, 32'd0, "IRQ_ENABLE after reset");
  chk_settled("reset_mid");
  t_end();
endtask
