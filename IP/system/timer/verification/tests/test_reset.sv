// test_reset.sv — Timer IP directed test: reset state verification.
//
// Verifies the timer registers and the standard block (IP_SPEC_sideband.md) read their
// documented reset values, and the side-band outputs are low.
//
// Register reset values:
//   CTRL 0x000, STATUS 0x004, LOAD 0x008, COUNT 0x00C, CAPTURE 0x010 : 0x00000000
//   STD_ID      0xFC0 : 0x00010000 (type code 0x0001 timer, no options)
//   STD_VERSION 0xFC4 : 0x00000100 (0.1.0)
//   STD_PARAMS  0xFC8 : 0x00010100 (1 event output, IRQ_W 1)
//   STD_CTRL    0xFCC : 0x00000009 (DBG_FREEZE_EN, ERR_EN)
//   IRQ_STATUS, IRQ_ENABLE, IRQ_OVF, EVT_EN, STD_STAT : 0x00000000
//
// Depends on: read_reg (BFM), irq_o / evt_underflow_o, check_eq / test_start /
//             test_done (ip_test_pkg.sv)

task automatic test_reset;
  logic [31:0] rdata;
  begin
    test_start("test_reset");

    read_reg(12'h000, rdata); check_eq(rdata, 32'h0000_0000, "CTRL reset value");
    read_reg(12'h004, rdata); check_eq(rdata, 32'h0000_0000, "STATUS reset value");
    read_reg(12'h008, rdata); check_eq(rdata, 32'h0000_0000, "LOAD reset value");
    read_reg(12'h00C, rdata); check_eq(rdata, 32'h0000_0000, "COUNT reset value");
    read_reg(12'h010, rdata); check_eq(rdata, 32'h0000_0000, "CAPTURE reset value");

    read_reg(12'hFC0, rdata); check_eq(rdata, 32'h0001_0000, "STD_ID");
    read_reg(12'hFC4, rdata); check_eq(rdata, 32'h0000_0100, "STD_VERSION");
    read_reg(12'hFC8, rdata); check_eq(rdata, 32'h0001_0100, "STD_PARAMS");
    read_reg(12'hFCC, rdata); check_eq(rdata, 32'h0000_0009, "STD_CTRL reset value");
    read_reg(12'hFD0, rdata); check_eq(rdata, 32'h0000_0000, "IRQ_STATUS reset value");
    read_reg(12'hFD4, rdata); check_eq(rdata, 32'h0000_0000, "IRQ_ENABLE reset value");
    read_reg(12'hFDC, rdata); check_eq(rdata, 32'h0000_0000, "IRQ_OVF reset value");
    read_reg(12'hFE0, rdata); check_eq(rdata, 32'h0000_0000, "EVT_EN reset value");
    read_reg(12'hFF4, rdata); check_eq(rdata, 32'h0000_0000, "STD_STAT reset value");

    check_eq(32'(irq_o),           32'd0, "irq_o low after reset");
    check_eq(32'(evt_underflow_o), 32'd0, "evt_underflow_o low after reset");

    test_done("test_reset");
    $display("test_reset: PASS");
  end
endtask
