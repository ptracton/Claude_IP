// test_sideband.sv — Timer IP directed test: side-band and standard block
// (.agents/IP_SPEC_sideband.md, IP_SPEC_event.md; retrofit 2026-12-16).
//
//   S1: IRQ_SET raises irq_o (registered, one cycle later); IRQ_SET reads as an error;
//       W1C clears IRQ_STATUS and irq_o
//   S2: IRQ_OVF: underflows while the cause is pending set IRQ_OVF; W1C
//   S3: register access errors: unmapped read / write, writes to read-only and
//       standard-block constant registers; STD_STAT.REG_ERR; STD_CTRL.ERR_EN = 0 answers
//       OKAY (reads 0) but still sets REG_ERR
//   S4: debug freeze: COUNT holds while dbg_freeze_i = 1 (DBG_FREEZE_EN = 1) and resumes;
//       with DBG_FREEZE_EN = 0 the counter keeps running
//   S5: soft reset: IRQ_STATUS cleared, counter reloaded (EN kept), configuration kept
//   S6: idle_o: high when stopped and quiet, low while counting, low in test mode
//
// Depends on: write_reg, read_reg, bfm_err (BFM), irq_o / idle_o / dbg_freeze_i /
//             test_mode_i, check_eq / test_start / test_done (ip_test_pkg.sv)

task automatic test_sideband;
  logic [31:0] rdata;
  logic [31:0] c1, c2, c3;
  int          i;
  begin
    test_start("test_sideband");

    write_reg(12'hFF4, 32'h0000_0008, 4'hF); // clear REG_ERR left by earlier tests

    // =======================================================================
    // S1 — IRQ_SET / IRQ_STATUS / irq_o
    // =======================================================================
    write_reg(12'hFD4, 32'h0000_0001, 4'hF); // IRQ_ENABLE
    write_reg(12'hFD8, 32'h0000_0001, 4'hF); // IRQ_SET
    @(posedge clk); @(posedge clk);
    check_eq(32'(irq_o), 32'd1, "S1: irq_o after IRQ_SET");
    read_reg(12'hFD0, rdata);
    check_eq(rdata, 32'h0000_0001, "S1: IRQ_STATUS after IRQ_SET");
    read_reg(12'hFD8, rdata);
    check_eq(32'(bfm_err), 32'd1, "S1: IRQ_SET read is an error");
    check_eq(rdata, 32'h0000_0000, "S1: IRQ_SET reads 0");
    write_reg(12'hFD0, 32'h0000_0001, 4'hF); // W1C
    @(posedge clk); @(posedge clk);
    check_eq(32'(irq_o), 32'd0, "S1: irq_o after W1C");
    write_reg(12'hFD4, 32'h0000_0000, 4'hF);
    write_reg(12'hFF4, 32'h0000_0008, 4'hF); // REG_ERR from the IRQ_SET read

    // =======================================================================
    // S2 — IRQ_OVF: underflows while IRQ_STATUS is pending
    // =======================================================================
    write_reg(12'h008, 32'h0000_0002, 4'hF); // LOAD = 2
    write_reg(12'h000, 32'h0000_0001, 4'hF); // EN=1, repeat
    repeat (30) @(posedge clk);
    write_reg(12'h000, 32'h0000_0000, 4'hF);
    @(posedge clk); @(posedge clk);
    read_reg(12'hFD0, rdata);
    check_eq(rdata, 32'h0000_0001, "S2: IRQ_STATUS set");
    read_reg(12'hFDC, rdata);
    check_eq(rdata, 32'h0000_0001, "S2: IRQ_OVF set");
    write_reg(12'hFDC, 32'h0000_0001, 4'hF);
    write_reg(12'hFD0, 32'h0000_0001, 4'hF);
    read_reg(12'hFDC, rdata);
    check_eq(rdata, 32'h0000_0000, "S2: IRQ_OVF cleared");
    read_reg(12'hFD0, rdata);
    check_eq(rdata, 32'h0000_0000, "S2: IRQ_STATUS cleared");

    // =======================================================================
    // S3 — Register access errors
    // =======================================================================
    read_reg(12'h014, rdata);
    check_eq(32'(bfm_err), 32'd1, "S3: unmapped read 0x014 error");
    check_eq(rdata, 32'h0000_0000, "S3: unmapped read returns 0");
    read_reg(12'h800, rdata);
    check_eq(32'(bfm_err), 32'd1, "S3: unmapped read 0x800 error");
    write_reg(12'hFBC, 32'hFFFF_FFFF, 4'hF);
    check_eq(32'(bfm_err), 32'd1, "S3: unmapped write 0xFBC error");
    write_reg(12'hFC0, 32'hFFFF_FFFF, 4'hF);
    check_eq(32'(bfm_err), 32'd1, "S3: STD_ID write error");
    read_reg(12'hFC0, rdata);
    check_eq(rdata, 32'h0001_0000, "S3: STD_ID unchanged");
    read_reg(12'hFF8, rdata);
    check_eq(32'(bfm_err), 32'd0, "S3: reserved 0xFF8 reads OKAY");
    check_eq(rdata, 32'h0000_0000, "S3: reserved 0xFF8 reads 0");
    read_reg(12'hFF4, rdata);
    check_eq(rdata, 32'h0000_0008, "S3: STD_STAT.REG_ERR set");
    write_reg(12'hFF4, 32'h0000_0008, 4'hF);

    write_reg(12'hFCC, 32'h0000_0001, 4'hF); // STD_CTRL: ERR_EN = 0
    read_reg(12'h014, rdata);
    check_eq(32'(bfm_err), 32'd0, "S3: ERR_EN=0: unmapped read OKAY");
    check_eq(rdata, 32'h0000_0000, "S3: ERR_EN=0: unmapped read 0");
    write_reg(12'h00C, 32'hFFFF_FFFF, 4'hF);
    check_eq(32'(bfm_err), 32'd0, "S3: ERR_EN=0: COUNT write OKAY");
    read_reg(12'hFF4, rdata);
    check_eq(rdata, 32'h0000_0008, "S3: ERR_EN=0: REG_ERR still set");
    write_reg(12'hFCC, 32'h0000_0009, 4'hF); // STD_CTRL reset value
    write_reg(12'hFF4, 32'h0000_0008, 4'hF);
    read_reg(12'hFF4, rdata);
    check_eq(rdata, 32'h0000_0000, "S3: REG_ERR cleared");

    // =======================================================================
    // S4 — Debug freeze
    // =======================================================================
    write_reg(12'h008, 32'h0000_1000, 4'hF); // LOAD = 4096
    write_reg(12'h000, 32'h0000_0001, 4'hF); // EN=1
    repeat (10) @(posedge clk);
    dbg_freeze_i = 1'b1;
    repeat (3) @(posedge clk);
    read_reg(12'h00C, c1);
    repeat (40) @(posedge clk);
    read_reg(12'h00C, c2);
    check_eq(c2, c1, "S4: COUNT holds while frozen");
    dbg_freeze_i = 1'b0;
    repeat (10) @(posedge clk);
    read_reg(12'h00C, c3);
    if (!(c3 < c2)) begin
      $display("FAIL test_sideband: COUNT 0x%08h did not resume (frozen 0x%08h)", c3, c2);
      $finish(1);
    end
    $display("  freeze: COUNT 0x%08h held, then 0x%08h", c2, c3);

    write_reg(12'hFCC, 32'h0000_0008, 4'hF); // DBG_FREEZE_EN = 0
    dbg_freeze_i = 1'b1;
    read_reg(12'h00C, c1);
    repeat (10) @(posedge clk);
    read_reg(12'h00C, c2);
    if (!(c2 < c1)) begin
      $display("FAIL test_sideband: COUNT froze with DBG_FREEZE_EN = 0");
      $finish(1);
    end
    dbg_freeze_i = 1'b0;
    write_reg(12'hFCC, 32'h0000_0009, 4'hF);

    // =======================================================================
    // S5 — Soft reset
    // =======================================================================
    write_reg(12'hFD4, 32'h0000_0001, 4'hF); // IRQ_ENABLE
    write_reg(12'hFE0, 32'h0000_0001, 4'hF); // EVT_EN
    write_reg(12'hFD8, 32'h0000_0001, 4'hF); // IRQ_SET
    repeat (100) @(posedge clk);
    read_reg(12'h00C, c1);
    write_reg(12'hFCC, 32'h0000_0109, 4'hF); // SOFT_RST
    repeat (3) @(posedge clk);               // soft_rst pulse, IRQ_STATUS, irq_o
    check_eq(32'(irq_o), 32'd0, "S5: irq_o low after soft reset");
    read_reg(12'hFD0, rdata);
    check_eq(rdata, 32'h0000_0000, "S5: IRQ_STATUS cleared");
    read_reg(12'h00C, c2);
    if (!(c2 > c1 && c2 <= 32'h1000)) begin
      $display("FAIL test_sideband: COUNT 0x%08h not reloaded by soft reset (0x%08h)", c2, c1);
      $finish(1);
    end
    read_reg(12'h000, rdata);
    check_eq(rdata, 32'h0000_0001, "S5: CTRL kept");
    read_reg(12'h008, rdata);
    check_eq(rdata, 32'h0000_1000, "S5: LOAD kept");
    read_reg(12'hFD4, rdata);
    check_eq(rdata, 32'h0000_0001, "S5: IRQ_ENABLE kept");
    read_reg(12'hFE0, rdata);
    check_eq(rdata, 32'h0000_0001, "S5: EVT_EN kept");
    read_reg(12'hFCC, rdata);
    check_eq(rdata, 32'h0000_0009, "S5: SOFT_RST reads 0");

    // =======================================================================
    // S6 — idle_o
    // =======================================================================
    for (i = 0; i < 10; i++) begin
      @(posedge clk);
      if (idle_o) begin
        $display("FAIL test_sideband: idle_o high while counting");
        $finish(1);
      end
    end
    write_reg(12'h000, 32'h0000_0000, 4'hF); // stop
    write_reg(12'hFD4, 32'h0000_0000, 4'hF);
    write_reg(12'hFE0, 32'h0000_0000, 4'hF);
    repeat (8) @(posedge clk);
    check_eq(32'(idle_o), 32'd1, "S6: idle_o when stopped");
    test_mode_i = 1'b1;
    @(posedge clk); @(posedge clk);
    check_eq(32'(idle_o), 32'd0, "S6: idle_o low in test mode");
    test_mode_i = 1'b0;
    repeat (8) @(posedge clk);
    check_eq(32'(idle_o), 32'd1, "S6: idle_o after test mode");

    // one-shot that finishes: idle again once the interrupt has settled
    write_reg(12'h008, 32'h0000_0004, 4'hF);
    write_reg(12'h000, 32'h0000_0003, 4'hF); // EN=1, one-shot
    repeat (20) @(posedge clk);
    check_eq(32'(idle_o), 32'd1, "S6: idle_o after one-shot");
    write_reg(12'h000, 32'h0000_0000, 4'hF);
    write_reg(12'h008, 32'h0000_0000, 4'hF);
    write_reg(12'hFD0, 32'h0000_0001, 4'hF);
    write_reg(12'hFDC, 32'h0000_0001, 4'hF);
    @(posedge clk); @(posedge clk);

    test_done("test_sideband");
    $display("test_sideband: PASS");
  end
endtask
