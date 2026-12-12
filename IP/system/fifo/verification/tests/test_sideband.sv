// test_sideband.sv - Side-band of the bus versions (IP_SPEC_sideband.md, IP_SPEC_fifo.md
// v1.2 notes): every interrupt cause reaching irq_o, idle_o, DMA requests / acks with a
// DMA master, and the per-cycle rules of fifo_tb_common.svh (unused outputs 0, idle_o 0
// with a native port or in test mode). Included by tb_fifo_sync_<proto> after
// fifo_tb_common.svh.

// Each cause alone with its enable: level causes from the fill level, sticky causes from
// the events and IRQ_SET; W1C, IRQ_OVF.
task automatic test_irq();
  t_begin("irq");
  do_reset();
  native_hold();
  wr32(A_THRESH, {16'(DEPTH), 16'd0});
  for (int c = 0; c < 7; c++) begin
    wr32(A_IRQ_ENABLE, 32'd1 << c);
    chk_settled($sformatf("cause %0d enabled, empty", c));
    push_one(rnd_data());
    chk_settled($sformatf("cause %0d, one entry", c));
    while (u_model.m_n() != 0) pop_one();
  end
  wr32(A_IRQ_ENABLE, 32'h78);
  push_one(rnd_data());
  while (u_model.m_n() < DEPTH) push_one(rnd_data());
  push_one(rnd_data());                          // overflow
  push_one(rnd_data());                          // overflow again: IRQ_OVF
  while (u_model.m_n() != 0) pop_one();
  pop_one();                                     // underflow
  wr32(A_IRQ_SET, 32'h7F);                       // sticky causes only
  chk_settled("sticky causes");
  wr32(A_IRQ_STATUS, 32'h7F);                    // W1C
  wr32(A_IRQ_OVF, 32'h7F);
  chk_settled("cleared");
  t_end();
endtask

// idle_o (BUS_SIDE 0): checked every cycle by sb_cycle (high exactly 8 quiet cycles after
// the last access, DMA request / ack or flush; 0 in test mode; 0 with BUS_SIDE 1 / 2). This
// test makes the cases happen: idle empty, idle holding data, accesses, test mode.
task automatic test_idle();
  t_begin("idle");
  do_reset();
  native_hold();
  steps(SETTLE);
  chk32("idle_o empty", 32'(idle_o), 32'(BUS_SIDE == 0));
  push_one(rnd_data());
  steps(SETTLE);
  chk32("idle_o with data", 32'(idle_o), 32'(BUS_SIDE == 0));
  for (int g = 0; g < 12; g++) begin             // accesses with every gap length
    rd_chk(A_LEVEL, 32'(u_model.m_n()), "LEVEL");
    steps(g);
  end
`ifndef CLAUDE_POSTSYN
  // RTL only: test mode is not functional in a clock-gated netlist (test_clear_soft).
  test_mode_i = 1'b1;
  steps(3);
  chk32("idle_o in test mode", 32'(idle_o), 32'd0);
  test_mode_i = 1'b0;
  steps(SETTLE);
  chk32("idle_o after test mode", 32'(idle_o), 32'(BUS_SIDE == 0));
`endif
  while (u_model.m_n() != 0) pop_one();
  chk_settled("idle");
  t_end();
endtask

// DMA (HAS_DMA 1): requests against level, BURST and watermarks in the settled state; a
// DMA master moving data a unit per request (rx: bus pops of entries the request counts,
// which must all be accepted); acks with no request set DMA_STAT (W1C).
task automatic test_dma();
  int unsigned unit, moved;
  t_begin("dma");
  do_reset();
  native_hold();
  // acks with no request outstanding (none raised since reset): DMA_STAT, W1C
  dma_tx_ack_i = 1'b1; step(); dma_tx_ack_i = 1'b0;
  dma_rx_ack_i = 1'b1; step(); dma_rx_ack_i = 1'b0;
  if (HAS_DMA != 0) u_model.m_dma_stat = 2'b11;
  chk_settled("ack errors");
  wr32(A_DMA_STAT, 32'h3);
  chk_settled("ack errors cleared");
  for (int b = 0; b < 4; b++) begin
    unit = 1 << b;
    // odd bursts: watermarks below the unit (the unit is the threshold); even: above
    if (b % 2 != 0) wr32(A_DMA_CTRL, {4'd0, 12'd1, 12'd0, 2'(b), 2'b11});
    else wr32(A_DMA_CTRL, {4'd0, 12'(DEPTH / 2), 12'(DEPTH / 3), 2'(b), 2'b11});
    while (u_model.m_n() > 0) pop_one();
    for (int lv = 0; lv <= DEPTH; lv++) begin
      if (DEPTH > 20 && !(lv <= 9 || lv + 9 >= DEPTH || lv == DEPTH / 2)) begin
        push_one(rnd_data());
        continue;
      end
      chk_settled($sformatf("dma burst %0d level %0d", unit, lv));
      if (lv < DEPTH) push_one(rnd_data());
    end
  end
  // DMA master: serve requests for a while
  wr32(A_DMA_CTRL, {4'd0, 12'd0, 12'd0, 2'd1, 2'b11});
  while (u_model.m_n() > 0) pop_one();
  unit = 2;
  moved = 0;
  if (BUS_SIDE == 2) native_run(60, 1'b1);
  if (BUS_SIDE == 1) native_run(60, 1'b1);
  for (int t = 0; t < 400 && moved < 4 * DEPTH + 16; t++) begin
    @(smp_ev);
    if (dma_rx_req_o === 1'b1) begin             // a unit to read
      step();
      u_model.dma_pop = 1'b1;
      for (int i = 0; i < unit; i++) drv_read(A_DATA);
      drv_flush();
      u_model.dma_pop = 1'b0;
      dma_rx_ack_i = 1'b1; step(); dma_rx_ack_i = 1'b0;
      moved += unit;
      steps(2);                                  // request drops two cycles after the access
    end else if (dma_tx_req_o === 1'b1) begin    // room for a unit
      step();
      for (int i = 0; i < unit; i++) bus_push(rnd_data());
      drv_flush();
      dma_tx_ack_i = 1'b1; step(); dma_tx_ack_i = 1'b0;
      moved += unit;
      steps(2);
    end else begin
      step();
    end
  end
  chk32("DMA master moved data", 32'(moved != 0), 32'd1);
  native_hold();
  while (u_model.m_n() > 0) pop_one();
  t_end();
endtask
