// test_timer_ops.sv — Timer IP directed functional tests.
//
// Exercises timer-specific functionality (side-band retrofit 2026-12-16: the interrupt
// is cause 0 UNDERFLOW of the standard block, the trigger is the event evt_underflow_o):
//   Test 1: Repeat mode — LOAD=8, prescale=0, irq_o from IRQ_STATUS & IRQ_ENABLE, W1C
//   Test 2: One-shot mode — the timer stops after one underflow (STATUS.ACTIVE low)
//   Test 3: Event output — EVT_EN[0]=1: evt_underflow_o one-cycle pulses; IRQ_STATUS
//           set with IRQ_ENABLE=0 and irq_o low; EVT_EN[0]=0: no pulse
//   Test 4: Prescaler — PRESCALE=3 (divide-by-4), verify the tick rate
//   Test 5: SNAPSHOT — CAPTURE holds the count latched by CTRL.SNAPSHOT
//   Test 6: RESTART — COUNT reloads from LOAD without toggling EN
//
// Register layout (byte addresses):
//   CTRL       @ 0x000  EN[0], MODE[1], PRESCALE[11:4], RESTART[12], SNAPSHOT[14]
//   STATUS     @ 0x004  ACTIVE[1] RO
//   LOAD       @ 0x008  VALUE[31:0]
//   COUNT      @ 0x00C  VALUE[31:0] RO
//   CAPTURE    @ 0x010  VALUE[31:0] RO
//   IRQ_STATUS @ 0xFD0  UNDERFLOW[0] W1C;  IRQ_ENABLE @ 0xFD4;  IRQ_OVF @ 0xFDC
//   EVT_EN     @ 0xFE0  UNDERFLOW[0]
//
// Depends on: write_reg, read_reg (BFM), irq_o / evt_underflow_o,
//             check_eq / test_start / test_done (ip_test_pkg.sv)

task automatic test_timer_ops;
  logic [31:0] rdata;
  logic [31:0] c1, c2;
  int          timeout;
  int          pulses;
  logic        prev;
  begin
    test_start("test_timer_ops");

    // =======================================================================
    // Test 1 — Repeat mode, prescale=0, LOAD=8
    // =======================================================================
    $display("  -- Test 1: repeat mode interrupt --");

    write_reg(12'hFD4, 32'h0000_0001, 4'hF); // IRQ_ENABLE.UNDERFLOW
    write_reg(12'h008, 32'h0000_0008, 4'hF); // LOAD = 8
    write_reg(12'h000, 32'h0000_0001, 4'hF); // EN=1, repeat

    timeout = 0;
    while (!irq_o && timeout < 200) begin
      @(posedge clk);
      timeout = timeout + 1;
    end
    if (timeout >= 200) begin
      $display("FAIL test_timer_ops: Test1 timeout waiting for irq_o (repeat mode)");
      $finish(1);
    end
    $display("  irq_o asserted after %0d cycles", timeout);

    read_reg(12'hFD0, rdata);
    check_eq(rdata, 32'h0000_0001, "T1: IRQ_STATUS.UNDERFLOW set");
    read_reg(12'h004, rdata);
    check_eq(rdata & 32'h0000_0002, 32'h0000_0002, "T1: STATUS.ACTIVE set (repeat)");

    // Disable before clearing to avoid a race with the next underflow
    write_reg(12'h000, 32'h0000_0000, 4'hF);
    @(posedge clk); @(posedge clk);

    write_reg(12'hFD0, 32'h0000_0001, 4'hF); // W1C IRQ_STATUS
    write_reg(12'hFDC, 32'h0000_0001, 4'hF); // W1C IRQ_OVF
    @(posedge clk); @(posedge clk);
    read_reg(12'hFD0, rdata);
    check_eq(rdata, 32'h0000_0000, "T1: IRQ_STATUS cleared");
    check_eq(32'(irq_o), 32'd0, "T1: irq_o low after W1C");

    // =======================================================================
    // Test 2 — One-shot mode, LOAD=4
    // =======================================================================
    $display("  -- Test 2: one-shot mode --");

    write_reg(12'h008, 32'h0000_0004, 4'hF); // LOAD = 4
    write_reg(12'h000, 32'h0000_0003, 4'hF); // EN=1, MODE=1

    timeout = 0;
    while (!irq_o && timeout < 100) begin
      @(posedge clk);
      timeout = timeout + 1;
    end
    if (timeout >= 100) begin
      $display("FAIL test_timer_ops: Test2 timeout waiting for irq_o (one-shot)");
      $finish(1);
    end
    $display("  one-shot irq_o after %0d cycles", timeout);

    @(posedge clk); @(posedge clk);
    read_reg(12'h004, rdata);
    check_eq(rdata & 32'h0000_0002, 32'h0000_0000, "T2: STATUS.ACTIVE low after one-shot");
    read_reg(12'hFDC, rdata);
    check_eq(rdata, 32'h0000_0000, "T2: no IRQ_OVF in one-shot");

    write_reg(12'hFD0, 32'h0000_0001, 4'hF);
    write_reg(12'h000, 32'h0000_0000, 4'hF);
    @(posedge clk); @(posedge clk);

    // =======================================================================
    // Test 3 — Event output, LOAD=3, EVT_EN[0]=1, IRQ_ENABLE=0
    // =======================================================================
    $display("  -- Test 3: event output --");

    write_reg(12'hFD4, 32'h0000_0000, 4'hF); // IRQ_ENABLE = 0
    write_reg(12'hFE0, 32'h0000_0001, 4'hF); // EVT_EN.UNDERFLOW
    write_reg(12'h008, 32'h0000_0003, 4'hF); // LOAD = 3
    write_reg(12'h000, 32'h0000_0001, 4'hF); // EN=1, repeat

    // 40 cycles: LOAD=3 gives an underflow every 4 ticks; count one-cycle pulses
    pulses = 0;
    prev   = 1'b0;
    for (timeout = 0; timeout < 40; timeout++) begin
      @(posedge clk);
      if (evt_underflow_o && prev) begin
        $display("FAIL test_timer_ops: evt_underflow_o high two cycles in a row");
        $finish(1);
      end
      if (evt_underflow_o) pulses = pulses + 1;
      if (irq_o) begin
        $display("FAIL test_timer_ops: irq_o high with IRQ_ENABLE = 0");
        $finish(1);
      end
      prev = evt_underflow_o;
    end
    $display("  evt_underflow_o: %0d one-cycle pulses in 40 cycles", pulses);
    if (pulses < 8 || pulses > 11) begin
      $display("FAIL test_timer_ops: %0d event pulses, expected 8-11", pulses);
      $finish(1);
    end
    read_reg(12'hFD0, rdata);
    check_eq(rdata, 32'h0000_0001, "T3: IRQ_STATUS set while disabled");

    write_reg(12'hFE0, 32'h0000_0000, 4'hF); // EVT_EN = 0
    @(posedge clk); @(posedge clk);
    for (timeout = 0; timeout < 20; timeout++) begin
      @(posedge clk);
      if (evt_underflow_o) begin
        $display("FAIL test_timer_ops: evt_underflow_o with EVT_EN = 0");
        $finish(1);
      end
    end
    $display("  evt_underflow_o: no pulse with EVT_EN = 0");

    write_reg(12'h000, 32'h0000_0000, 4'hF);
    write_reg(12'hFD0, 32'h0000_0001, 4'hF);
    write_reg(12'hFDC, 32'h0000_0001, 4'hF);
    @(posedge clk); @(posedge clk);

    // =======================================================================
    // Test 4 — Prescaler divide-by-4, PRESCALE=3, LOAD=1
    // =======================================================================
    $display("  -- Test 4: prescaler divide-by-4 --");

    write_reg(12'hFD4, 32'h0000_0001, 4'hF); // IRQ_ENABLE.UNDERFLOW
    write_reg(12'h008, 32'h0000_0001, 4'hF); // LOAD = 1
    write_reg(12'h000, 32'h0000_0031, 4'hF); // PRESCALE=3, EN=1

    timeout = 0;
    while (!irq_o && timeout < 200) begin
      @(posedge clk);
      timeout = timeout + 1;
    end
    if (timeout >= 200) begin
      $display("FAIL test_timer_ops: Test4 timeout waiting for irq_o (prescale=3)");
      $finish(1);
    end
    $display("  prescale=3 irq_o after %0d cycles", timeout);

    if (timeout < 4) begin
      $display("FAIL test_timer_ops: prescale=3 irq_o too early (%0d < 4)", timeout);
      $finish(1);
    end
    $display("  prescale timing: %0d cycles >= 4 minimum", timeout);

    write_reg(12'h000, 32'h0000_0000, 4'hF);
    write_reg(12'hFD0, 32'h0000_0001, 4'hF);
    write_reg(12'hFDC, 32'h0000_0001, 4'hF);
    write_reg(12'hFD4, 32'h0000_0000, 4'hF);
    @(posedge clk); @(posedge clk);

    // =======================================================================
    // Test 5 — SNAPSHOT: CAPTURE latches the running count
    // =======================================================================
    $display("  -- Test 5: snapshot --");

    write_reg(12'h008, 32'h0000_1000, 4'hF); // LOAD = 4096
    write_reg(12'h000, 32'h0000_0001, 4'hF); // EN=1
    repeat (20) @(posedge clk);
    write_reg(12'h000, 32'h0000_4001, 4'hF); // SNAPSHOT (EN stays 1)
    read_reg(12'h010, c1);
    repeat (20) @(posedge clk);
    read_reg(12'h010, c2);
    check_eq(c2, c1, "T5: CAPTURE holds between snapshots");
    if (c1 == 32'd0 || c1 >= 32'h1000) begin
      $display("FAIL test_timer_ops: CAPTURE 0x%08h outside (0, LOAD)", c1);
      $finish(1);
    end
    read_reg(12'h00C, rdata);
    if (rdata >= c1) begin
      $display("FAIL test_timer_ops: COUNT 0x%08h not below CAPTURE 0x%08h", rdata, c1);
      $finish(1);
    end
    read_reg(12'h000, rdata);
    check_eq(rdata, 32'h0000_0001, "T5: SNAPSHOT reads 0");

    // =======================================================================
    // Test 6 — RESTART: COUNT reloads from LOAD while running
    // =======================================================================
    $display("  -- Test 6: restart --");

    read_reg(12'h00C, c1);
    write_reg(12'h000, 32'h0000_1001, 4'hF); // RESTART (EN stays 1)
    repeat (3) @(posedge clk);               // pulse, reload, COUNT copy
    read_reg(12'h00C, c2);
    if (!(c2 > c1 && c2 <= 32'h1000)) begin
      $display("FAIL test_timer_ops: COUNT 0x%08h after RESTART (before 0x%08h)", c2, c1);
      $finish(1);
    end
    $display("  RESTART: COUNT 0x%08h -> 0x%08h", c1, c2);
    read_reg(12'h000, rdata);
    check_eq(rdata, 32'h0000_0001, "T6: RESTART reads 0");

    write_reg(12'h000, 32'h0000_0000, 4'hF);
    write_reg(12'h008, 32'h0000_0000, 4'hF);
    @(posedge clk); @(posedge clk);

    test_done("test_timer_ops");
    $display("test_timer_ops: PASS");
  end
endtask
