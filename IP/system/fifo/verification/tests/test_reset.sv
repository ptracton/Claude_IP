// test_reset.sv - Reset values of every register and output (rdl reset values,
// IP_SPEC_fifo.md v1.2). Included by tb_fifo_sync_<proto> after fifo_tb_common.svh.

task automatic test_reset();
  t_begin("reset");
  do_reset();
  // outputs out of reset
  chk32("fifo_empty", 32'(fifo_empty), 32'd1);
  chk32("fifo_full", 32'(fifo_full), 32'(DEPTH == 0));
  chk32("irq_o", 32'(irq_o), 32'd0);
  chk32("dma_tx_req_o", 32'(dma_tx_req_o), 32'd0);
  chk32("dma_rx_req_o", 32'(dma_rx_req_o), 32'd0);
  chk32("idle_o right after reset", 32'(idle_o), 32'd0);
  // every register of the map
  rd_chk(A_STATUS, 32'h0000_0005, "STATUS reset");
  rd_chk(A_LEVEL, 32'd0, "LEVEL reset");
  rd_chk(A_CTRL, 32'd0, "CTRL reset");
  rd_chk(A_THRESH, {16'(DEPTH), 16'd0}, "THRESH reset");
  rd_chk(A_PEEK, 32'd0, "PEEK reset");
  rd_chk(A_CONFIG, EXP_CONFIG, "CONFIG");
  rd_chk(A_ECC_CNT, 32'd0, "ECC_CNT reset");
  rd_chk(A_STD_ID, EXP_STD_ID, "STD_ID");
  rd_chk(A_STD_VER, EXP_STD_VER, "STD_VERSION");
  rd_chk(A_STD_PAR, EXP_STD_PAR, "STD_PARAMS");
  rd_chk(A_STD_CTRL, 32'h0000_0009, "STD_CTRL reset (DBG_FREEZE_EN, ERR_EN)");
  rd_chk(A_IRQ_STATUS, 32'h0000_0004, "IRQ_STATUS reset (ALMOST_EMPTY)");
  rd_chk(A_IRQ_ENABLE, 32'd0, "IRQ_ENABLE reset");
  rd_chk(A_IRQ_OVF, 32'd0, "IRQ_OVF reset");
  rd_chk(A_EVT_EN, 32'd0, "EVT_EN (unused)");
  rd_chk(A_EVT_MISS, 32'd0, "EVT_MISS (unused)");
  rd_chk(A_DMA_CTRL, 32'd0, "DMA_CTRL reset");
  rd_chk(A_DMA_STAT, 32'd0, "DMA_STAT reset");
  rd_chk(A_OWNER, 32'd0, "OWNER (not implemented)");
  rd_chk(A_STD_STAT, 32'd0, "STD_STAT reset");
  rd_chk('h3FE, 32'd0, "0xFF8 (unused)");
  rd_chk('h3FF, 32'd0, "0xFFC (unused)");
  // idle (BUS_SIDE 0) after 8 quiet cycles; the reads above were accesses
  steps(SETTLE);
  chk32("idle_o after quiet cycles", 32'(idle_o), 32'(BUS_SIDE == 0));
  chk_settled("reset");
  t_end();
endtask
