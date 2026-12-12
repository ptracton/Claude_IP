// test_back2back.sv - Transfers with no idle cycle between them: register writes and
// reads in every order, DATA pushes and pops back to back (full rate where the core
// gives it: an entry is popped only once it has reached the read port, POP_AGE).
// Included by tb_fifo_sync_<proto> after fifo_tb_common.svh.

task automatic test_back2back();
  int unsigned n;
  t_begin("back2back");
  do_reset();
  gap_max = 0;
  bp_max = 0;
  // every ordered pair of {write, read, error write, error read}
  for (int i = 0; i < 4; i++)
    for (int j = 0; j < 4; j++)
      for (int k = 0; k < 2; k++) begin
        int kind;
        kind = (k == 0) ? i : j;
        case (kind)
          0: drv_write(A_THRESH, rnd_data(), '1);
          1: drv_read(A_THRESH);
          2: drv_write(A_CONFIG, rnd_data(), '1);
          default: drv_read('h100);
        endcase
      end
  wr32(A_THRESH, {16'(DEPTH), 16'd0});
  wr32(A_STD_STAT, 32'h8);
  if (BUS_PUSH) begin
    // fill back to back (one more push than DEPTH: overflow), then drain back to back
    n = (DEPTH < 40) ? DEPTH + 1 : 40;
    if (BUS_SIDE == 1) native_hold();
    for (int i = 0; i < n; i++) drv_write(A_DATA, rnd_data(), '1);
    chk_settled("back2back: filled");
    if (BUS_POP) begin
      while (u_model.m_n() != 0) drv_read(A_DATA);
      drv_read(A_DATA);                          // refused pop
    end else begin
      native_run(100, 1'b1);
      while (u_model.m_n() != 0) step();
      native_hold();
    end
  end else begin
    // BUS_SIDE 2: native writer fills, the bus drains back to back
    native_run(100, 1'b0);                     // also pushes while full: overflow
    n = 0;
    while (n < DEPTH + 20) begin step(); n++; end
    native_hold();
    steps(POP_AGE);
    while (u_model.m_n() != 0) drv_read(A_DATA);
    drv_read(A_DATA);                            // refused pop
  end
  chk_settled("back2back: drained");
  t_end();
endtask
