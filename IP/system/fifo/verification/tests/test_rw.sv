// test_rw.sv - Register write / read-back and register access errors (rdl access types,
// IP_SPEC_fifo.md v1.2 register map, IP_SPEC_sideband.md "Register access errors").
// Included by tb_fifo_sync_<proto> after fifo_tb_common.svh. The scoreboard checks every
// response and every value of a register that does not follow the FIFO.

// Every writable configuration register: random values, read back.
task automatic test_rw();
  logic [31:0] v;
  t_begin("rw");
  do_reset();
  gap_max = 1;
  for (int i = 0; i < 8; i++) begin
    wr32(A_THRESH, rnd());
    drv_read(A_THRESH);
    wr32(A_IRQ_ENABLE, rnd());
    drv_read(A_IRQ_ENABLE);
    wr32(A_DMA_CTRL, rnd());
    drv_read(A_DMA_CTRL);
    v = rnd() & ~32'h0000_0100;                  // no SOFT_RST here
    wr32(A_STD_CTRL, v);
    drv_read(A_STD_CTRL);
    wr32(A_STD_CTRL, 32'h9);                     // ERR_EN back on
  end
  // walking one through THRESH
  for (int b = 0; b < 32; b++) begin
    wr32(A_THRESH, 32'd1 << b);
    drv_read(A_THRESH);
  end
  // unused standard registers: writes have no effect and no error
  wr32(A_EVT_EN, 32'hFFFF_FFFF);
  wr32(A_EVT_MISS, 32'hFFFF_FFFF);
  wr32(A_OWNER, 32'hFFFF_FFFF);
  wr32('h3FE, 32'hFFFF_FFFF);
  wr32('h3FF, 32'hFFFF_FFFF);
  if (HAS_DMA == 0) begin
    wr32(A_DMA_CTRL, 32'hFFFF_FFFF);
    wr32(A_DMA_STAT, 32'hFFFF_FFFF);
  end
  for (int a = 'h3F8; a <= 'h3FF; a++) drv_read(a);
  drv_read(A_DMA_CTRL);
  wr32(A_THRESH, {16'(DEPTH), 16'd0});
  chk_settled("rw");
  t_end();
endtask

// Access errors with ERR_EN 1 and 0: unmapped words, read-only registers, IRQ_SET reads,
// DATA in a direction the bus does not own. No effect, REG_ERR sticky (W1C), error reads 0.
task automatic test_access_err();
  int unsigned ro_regs [6];
  t_begin("access_err");
  do_reset();
  ro_regs[0] = A_LEVEL; ro_regs[1] = A_PEEK; ro_regs[2] = A_CONFIG;
  ro_regs[3] = A_STD_ID; ro_regs[4] = A_STD_VER; ro_regs[5] = A_STD_PAR;
  if (BUS_PUSH) bus_push(rnd_data());          // one entry, so a refused pop would show
  for (int e = 1; e >= 0; e--) begin
    wr32(A_STD_CTRL, {28'd0, 1'(e), 3'b001});
    // unmapped: first, last and random words of 0x020-0xFBC
    drv_read('h008); drv_write('h008, rnd_data(), '1);
    drv_read('h3EF); drv_write('h3EF, rnd_data(), '1);
    for (int i = 0; i < 8; i++) begin
      int unsigned a;
      a = 'h008 + rnd() % ('h3EF - 'h008 + 1);
      drv_read(a);
      drv_write(a, rnd_data(), STRB_W'(rnd()));
    end
    foreach (ro_regs[i]) drv_write(ro_regs[i], rnd_data(), '1);
    drv_read(A_IRQ_SET);
    if (!BUS_PUSH) drv_write(A_DATA, rnd_data(), '1);   // BUS_SIDE 2: DATA is RO
    if (!BUS_POP) drv_read(A_DATA);                      // BUS_SIDE 1: DATA is WO
    drv_flush();
    chk32("an error response with ERR_EN", 32'(u_model.c_err != 0), 32'd1);
    rd_chk(A_STD_STAT, 32'h8, "REG_ERR set");
    wr32(A_STD_STAT, 32'h8);
    rd_chk(A_STD_STAT, 32'h0, "REG_ERR cleared (W1C)");
    // the configuration and the FIFO are unchanged
    rd_chk(A_THRESH, {16'(DEPTH), 16'd0}, "THRESH unchanged");
    chk_settled($sformatf("access_err ERR_EN %0d", e));
  end
  wr32(A_STD_CTRL, 32'h9);
  t_end();
endtask
