// test_strobe.sv - Byte strobes: every strobe pattern on THRESH, IRQ_ENABLE and DMA_CTRL
// (the scoreboard applies the strobes to its model and checks the read-back); DATA pushes
// ignore the strobes (implementation notes v1.2); CTRL.CLEAR and the STATUS W1C need their
// byte strobe.
// Included by tb_fifo_sync_<proto> after fifo_tb_common.svh.

task automatic test_strobe();
  t_begin("strobe");
  do_reset();
  for (int s = 0; s < (1 << STRB_W); s++) begin
    drv_write(A_THRESH, rnd_data(), STRB_W'(s));
    drv_read(A_THRESH);
    drv_write(A_IRQ_ENABLE, rnd_data(), STRB_W'(s));
    drv_read(A_IRQ_ENABLE);
    drv_write(A_DMA_CTRL, rnd_data(), STRB_W'(s));
    drv_read(A_DMA_CTRL);
  end
  wr32(A_THRESH, {16'(DEPTH), 16'd0});
  wr32(A_IRQ_ENABLE, 32'd0);
  wr32(A_DMA_CTRL, 32'd0);
  // STATUS W1C of the sticky bits [11:8] needs the strobe of byte 1
  if (BUS_POP) begin
    drv_read(A_DATA);                            // refused pop (empty): UNDERFLOW
    drv_flush();
  end else begin
    native_pop();                                // refused native pop: UNDERFLOW
  end
  drv_write(A_STATUS, DATA_W'(32'h0000_0F00), ~STRB_W'(2));
  chk_settled("strobe: STATUS W1C without strobe");
  drv_write(A_STATUS, DATA_W'(32'h0000_0F00), STRB_W'(2));
  if (BUS_PUSH) begin
    // pushes with partial and no strobes still store every bit
    drv_write(A_DATA, rnd_data(), '0);
    if (DEPTH > 1) drv_write(A_DATA, rnd_data(), STRB_W'(1));
    // CLEAR with its strobe off: no flush
    drv_write(A_CTRL, DATA_W'(1), STRB_W'('1 << 1));
    chk_settled("strobe: CLEAR without strobe");
    while (u_model.m_n() != 0) begin
      if (BUS_POP) bus_pop();
      else begin
        native_run(100, 1'b1);
        while (u_model.m_n() != 0) step();
        native_hold();
      end
    end
  end
  chk_settled("strobe");
  t_end();
endtask
