// test_rw.sv — Timer IP directed test: register read/write verification.
//
// Writes each RW register (CTRL, LOAD, IRQ_ENABLE, EVT_EN), reads back and checks the
// value with its field mask. COUNT, STATUS and CAPTURE are read-only: a write is a
// register access error (bfm_err with STD_CTRL.ERR_EN = 1, the reset value) and changes
// nothing.
//
// CTRL stored bits: EN[0], MODE[1], PRESCALE[11:4] (mask 0x0FF3); RESTART[12] and
// SNAPSHOT[14] are self-clearing commands and read 0.
//
// Depends on: read_reg, write_reg, bfm_err (BFM), check_eq / test_start / test_done

task automatic test_rw;
  logic [31:0] rdata;
  logic [31:0] saved_count;
  begin
    test_start("test_rw");

    // --- CTRL (0x00): EN, MODE, PRESCALE stored; MODE=1 so the timer stops ---
    write_reg(12'h000, 32'h0000_0F02, 4'hF);
    read_reg (12'h000, rdata);
    check_eq(rdata, 32'h0000_0F02, "CTRL read-back");
    write_reg(12'h000, 32'hFFFF_AFFE, 4'hF);
    read_reg (12'h000, rdata);
    check_eq(rdata, 32'h0000_0FF2, "CTRL reserved bits read 0");
    write_reg(12'h000, 32'h0000_0000, 4'hF);
    read_reg (12'h000, rdata);
    check_eq(rdata, 32'h0000_0000, "CTRL clear");

    // --- LOAD (0x08) — fully RW ---
    write_reg(12'h008, 32'hDEAD_BEEF, 4'hF);
    read_reg (12'h008, rdata);
    check_eq(rdata, 32'hDEAD_BEEF, "LOAD read-back");
    write_reg(12'h008, 32'h0000_0010, 4'hF);
    read_reg (12'h008, rdata);
    check_eq(rdata, 32'h0000_0010, "LOAD second write");

    // --- IRQ_ENABLE (0xFD4) and EVT_EN (0xFE0): bit 0 only ---
    write_reg(12'hFD4, 32'hFFFF_FFFF, 4'hF);
    read_reg (12'hFD4, rdata);
    check_eq(rdata, 32'h0000_0001, "IRQ_ENABLE read-back");
    write_reg(12'hFD4, 32'h0000_0000, 4'hF);
    write_reg(12'hFE0, 32'hFFFF_FFFF, 4'hF);
    read_reg (12'hFE0, rdata);
    check_eq(rdata, 32'h0000_0001, "EVT_EN read-back");
    write_reg(12'hFE0, 32'h0000_0000, 4'hF);

    // --- COUNT (0x0C), STATUS (0x04), CAPTURE (0x10): RO, a write is an error ---
    read_reg (12'h00C, saved_count);
    write_reg(12'h00C, 32'hFFFF_FFFF, 4'hF);
    check_eq(32'(bfm_err), 32'd1, "COUNT write: error response");
    read_reg (12'h00C, rdata);
    check_eq(32'(bfm_err), 32'd0, "COUNT read: OKAY");
    check_eq(rdata, saved_count, "COUNT is read-only");
    write_reg(12'h004, 32'hFFFF_FFFF, 4'hF);
    check_eq(32'(bfm_err), 32'd1, "STATUS write: error response");
    write_reg(12'h010, 32'hFFFF_FFFF, 4'hF);
    check_eq(32'(bfm_err), 32'd1, "CAPTURE write: error response");
    read_reg (12'h010, rdata);
    check_eq(rdata, 32'h0000_0000, "CAPTURE unchanged");

    // the errors above set STD_STAT.REG_ERR (W1C)
    read_reg (12'hFF4, rdata);
    check_eq(rdata, 32'h0000_0008, "STD_STAT.REG_ERR set");
    write_reg(12'hFF4, 32'h0000_0008, 4'hF);
    read_reg (12'hFF4, rdata);
    check_eq(rdata, 32'h0000_0000, "STD_STAT.REG_ERR cleared");

    write_reg(12'h008, 32'h0000_0000, 4'hF);
    test_done("test_rw");
    $display("test_rw: PASS");
  end
endtask
