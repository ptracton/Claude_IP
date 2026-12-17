// test_sideband.sv — idle_o and the DFT ports (side-band retrofit 2026-12-17).
//
// The testbench provides idle_o (DUT output), test_mode (drives test_mode_i),
// idle_seen_busy (set on every clock with idle_o = 0, cleared by the test) and
// idle_viol (counts clocks with idle_o = 1 while any slave port is requested;
// counted over the whole simulation, so every earlier test is checked too).
//
//   S1  idle_o = 1 with no traffic
//   S2  one write and one read from each master to every slave: idle_o drops,
//       and returns within IDLE_LAT clocks of the last response
//   S3  decode error (no slave involved): idle_o drops and returns
//   S4  both masters at once on one slave, then on different slaves
//   S5  test_mode_i = 1 forces idle_o to 0; it returns when test mode ends
//   S6  no clock with idle_o = 1 and a slave port requested (whole run)

localparam int IDLE_LAT = 4; // clocks from the last response to idle_o = 1

// Wait up to IDLE_LAT clocks for idle_o = 1; check that it came.
task automatic expect_idle(input string what);
  int n;
  begin
    n = 0;
    while (idle_o !== 1'b1 && n < IDLE_LAT) begin
      @(posedge clk);
      n++;
    end
    #1;
    check_eq(32'(idle_o), 32'h1, {what, ": idle_o back to 1"});
  end
endtask

task automatic test_sideband;
  logic [31:0] rdata, r0, r1;
  int          j;
  begin
    test_start("test_sideband");

    // S1
    repeat (2) @(posedge clk);
    #1;
    check_eq(32'(idle_o), 32'h1, "S1 idle_o with no traffic");

    // S2
    for (j = 0; j < bus_matrix_pkg::BM_NUM_SLAVES; j++) begin
      idle_seen_busy = 1'b0;
      u_m0.write_reg(slv_addr(j, 12'h800), 32'h5100_0000 | j, 4'hF);
      check_eq(32'(idle_seen_busy), 32'h1, $sformatf("S2 M0 write S%0d: idle_o dropped", j));
      expect_idle($sformatf("S2 M0 write S%0d", j));
      idle_seen_busy = 1'b0;
      u_m1.read_reg(slv_addr(j, 12'h800), rdata);
      check_eq(rdata, 32'h5100_0000 | j, $sformatf("S2 M1 read S%0d", j));
      check_eq(32'(idle_seen_busy), 32'h1, $sformatf("S2 M1 read S%0d: idle_o dropped", j));
      expect_idle($sformatf("S2 M1 read S%0d", j));
    end

    // S3
    idle_seen_busy = 1'b0;
    u_m0.read_reg(unmapped_addr(0), rdata);
    check_eq(32'(idle_seen_busy), 32'h1, "S3 decode error: idle_o dropped");
    expect_idle("S3 decode error");

    // S4
    idle_seen_busy = 1'b0;
    fork
      u_m0.write_reg(slv_addr(1, 12'h810), 32'h5400_0000, 4'hF);
      u_m1.write_reg(slv_addr(1, 12'h814), 32'h5400_0001, 4'hF);
    join
    check_eq(32'(idle_seen_busy), 32'h1, "S4 same slave: idle_o dropped");
    expect_idle("S4 same slave");
    fork
      u_m0.read_reg(slv_addr(1, 12'h814), r0);
      u_m1.read_reg(slv_addr(2, 12'h800), r1);
    join
    check_eq(r0, 32'h5400_0001, "S4 M0 reads M1's word");
    check_eq(r1, 32'h5100_0002, "S4 M1 reads S2");
    expect_idle("S4 different slaves");

    // S5
    test_mode = 1'b1;
    repeat (2) @(posedge clk);
    #1;
    check_eq(32'(idle_o), 32'h0, "S5 test_mode_i forces idle_o to 0");
    test_mode = 1'b0;
    expect_idle("S5 after test mode");

    // S6
    check_eq(32'(idle_viol), 32'h0, "S6 clocks with idle_o = 1 and a slave requested");

    test_done("test_sideband");
  end
endtask
