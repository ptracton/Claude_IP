// tb_claude_apb_if_err.sv - Bench of claude_apb_if_err (spec .agents/IP_SPEC_if_err.md).
//
//   driver (below) -- APB4 --+--> claude_apb_if_err (DUT) --> claude_regfile_model
//                            +--> claude_apb_if (old bridge, same bus; rd_data from the model)
//
// Checks: every transfer's response and read data against the address map (scoreboard and
// tests in if_err_common.svh); one wr_en / rd_en per transfer; PREADY always 1; PSLVERR only
// in the completing ACCESS cycle; bus outputs never X out of reset; the old bridge's outputs
// (bus and regfile side) equal the DUT's every cycle until the first error response since
// reset (D-E3: cycle-identical with wr_err = rd_err = 0).
//
// Gate level: +define+CLAUDE_POSTSYN +define+CLAUDE_DUT=<netlist module> (verify_if_err.py --gls).
// Languages: DUT and old bridge are the SV or the VHDL versions (file list of the runner,
// verify_if_err.py). Parameters: DATA_W (8 / 16 / 32 / 64), ADDR_W (1..10).

`timescale 1ns / 1ps

module tb_claude_apb_if_err #(
  parameter int unsigned DATA_W = 32,
  parameter int unsigned ADDR_W = 4
);

  localparam int unsigned SW = DATA_W / 8;

  logic clk = 1'b0;
  logic rst_n = 1'b0;
  // Clock starts at 30 ns, first edge at 35 ns: a gate-level netlist settles from its time-0 X
  // state first (.agents/directed_tests.md, "Write SV testbenches").
  initial begin : p_clk_start
    #30;
    forever #5 clk = ~clk;
  end

  // APB4 (driver -> both bridges)
  logic              PSEL = 1'b0, PENABLE = 1'b0, PWRITE = 1'b0;
  logic [11:0]       PADDR = '0;
  logic [DATA_W-1:0] PWDATA = '0;
  logic [SW-1:0]     PSTRB = '0;
  // DUT
  logic [DATA_W-1:0] PRDATA;
  logic              PREADY, PSLVERR;
  logic              wr_en, rd_en, wr_err, rd_err;
  logic [ADDR_W-1:0] wr_addr, rd_addr;
  logic [DATA_W-1:0] wr_data, rd_data;
  logic [SW-1:0]     wr_strb;
  // old bridge
  logic [DATA_W-1:0] o_PRDATA;
  logic              o_PREADY, o_PSLVERR;
  logic              o_wr_en, o_rd_en;
  logic [ADDR_W-1:0] o_wr_addr, o_rd_addr;
  logic [DATA_W-1:0] o_wr_data;
  logic [SW-1:0]     o_wr_strb;
  // regfile model
  logic [2*(2**ADDR_W)-1:0] map_v = '0;
  logic              err_en_v = 1'b1;
  logic              reg_err;
  int unsigned       n_wr, n_rd, n_wr_bad, n_rd_bad, proto_errors;

`ifdef CLAUDE_POSTSYN
  // gate level (verify_if_err.py --gls): Design Compiler's netlist of
  // claude_apb_if_err_syn (DATA_W / ADDR_W as synthesized), ports clk / rst_n
  `CLAUDE_DUT u_dut (
    .clk(clk), .rst_n(rst_n),
`else
  claude_apb_if_err #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_dut (
    .PCLK(clk), .PRESETn(rst_n),
`endif
    .PSEL(PSEL), .PENABLE(PENABLE), .PADDR(PADDR),
    .PWRITE(PWRITE), .PWDATA(PWDATA), .PSTRB(PSTRB), .PRDATA(PRDATA), .PREADY(PREADY),
    .PSLVERR(PSLVERR), .wr_en(wr_en), .wr_addr(wr_addr), .wr_data(wr_data),
    .wr_strb(wr_strb), .rd_en(rd_en), .rd_addr(rd_addr), .rd_data(rd_data),
    .wr_err(wr_err), .rd_err(rd_err));

  claude_apb_if #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_old (
    .PCLK(clk), .PRESETn(rst_n), .PSEL(PSEL), .PENABLE(PENABLE), .PADDR(PADDR),
    .PWRITE(PWRITE), .PWDATA(PWDATA), .PSTRB(PSTRB), .PRDATA(o_PRDATA), .PREADY(o_PREADY),
    .PSLVERR(o_PSLVERR), .wr_en(o_wr_en), .wr_addr(o_wr_addr), .wr_data(o_wr_data),
    .wr_strb(o_wr_strb), .rd_en(o_rd_en), .rd_addr(o_rd_addr), .rd_data(rd_data));

  claude_regfile_model #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_rf (
    .clk(clk), .rst_n(rst_n), .wr_en(wr_en), .wr_addr(wr_addr), .wr_data(wr_data),
    .wr_strb(wr_strb), .wr_err(wr_err), .rd_en(rd_en), .rd_addr(rd_addr), .rd_data(rd_data),
    .rd_err(rd_err), .map_i(map_v), .err_en(err_en_v), .reg_err_clr(1'b0), .reg_err(reg_err),
    .n_wr(n_wr), .n_rd(n_rd), .n_wr_bad(n_wr_bad), .n_rd_bad(n_rd_bad),
    .proto_errors(proto_errors));

  `include "if_err_common.svh"

  // -------------------------------------------------------------------------
  // Driver: all changes at posedge + 1 ns; tasks start and end there.
  // -------------------------------------------------------------------------
  function automatic logic [11:0] byte_addr(int unsigned a);
    return 12'(a << 2);
  endfunction

  // Drive / sample at posedge + 3 ns = the synthesis IO_DELAY (0.3 x 10 ns): the gate-level
  // runs with SDF see the inputs where DC / PrimeTime assume them, and the outputs settled.
  task automatic step();
    @(posedge clk); #3;
  endtask

  task automatic drv_bus_reset();
    PSEL = 1'b0; PENABLE = 1'b0; PWRITE = 1'b0; PADDR = '0; PWDATA = '0; PSTRB = '0;
  endtask

  task automatic drv_gap();
    int unsigned n;
    n = rnd_range(gap_max);
    if (n != 0) begin
      // Idle: PSEL low, address / direction are don't-care and driven with junk (as
      // the AHB / AXI4-Lite benches), so the bridge's PADDR inputs toggle in every bit.
      PSEL = 1'b0; PENABLE = 1'b0; PWRITE = 1'(rnd()); PADDR = 12'(rnd());
      repeat (n) step();
    end
  endtask

  // SETUP, then ACCESS until PREADY (sampled mid-cycle); returns idle unless the next call
  // starts its SETUP in the same time step (back to back).
  task automatic apb_xfer(bit we, int unsigned a, logic [DATA_W-1:0] d, logic [SW-1:0] s);
    logic rdy;
    drv_gap();
    PSEL = 1'b1; PENABLE = 1'b0; PWRITE = we; PADDR = byte_addr(a);
    PWDATA = we ? d : 'x; PSTRB = we ? s : '0;
    step();
    PENABLE = 1'b1;
    do begin
      @(negedge clk); rdy = PREADY;
      step();
    end while (rdy !== 1'b1);
    PSEL = 1'b0; PENABLE = 1'b0; PWRITE = 1'b0; PSTRB = '0;
  endtask

  task automatic drv_write(int unsigned a, logic [DATA_W-1:0] d, logic [SW-1:0] s);
    apb_xfer(1'b1, a, d, s);
  endtask

  task automatic drv_read(int unsigned a);
    apb_xfer(1'b0, a, '0, '0);
  endtask

  task automatic drv_flush();
    // APB transfers complete inside apb_xfer
  endtask

  // Error write; reset asserted in its ACCESS cycle (PSLVERR high), bus outputs idle in reset.
  task automatic proto_reset_mid();
    PSEL = 1'b1; PENABLE = 1'b0; PWRITE = 1'b1; PADDR = byte_addr(0); PWDATA = '1; PSTRB = '1;
    // ACCESS driven at posedge + 1, not step's + 3: the reset must land after PSLVERR has
    // settled (about 2 ns through SAED90 gates) and before the negedge the monitor samples
    // at (+ 5); + 3 + 2 hit that edge (race, VCS VHDL bench 2026-12-06).
    @(posedge clk); #1;
    PENABLE = 1'b1;
    #2;
    if (PSLVERR !== 1'b1) fail("reset_mid: no PSLVERR in ACCESS before the reset");
    rst_n = 1'b0;
    step();
    drv_bus_reset();
    repeat (2) step();
    if (PSLVERR !== 1'b0 || PREADY !== 1'b1 || wr_en !== 1'b0 || rd_en !== 1'b0)
      fail("reset_mid: bus not idle in reset");
    rst_n = 1'b1;
    step();
  endtask

  // -------------------------------------------------------------------------
  // Monitor (falling edge): scoreboard, protocol checks, old / new comparison
  // -------------------------------------------------------------------------
  always @(negedge clk) begin : p_mon
    if (rst_n === 1'b1) begin
      sb_cycle();
      if ($isunknown(PREADY) || $isunknown(PSLVERR))
        fail($sformatf("PREADY / PSLVERR unknown (%b / %b)", PREADY, PSLVERR));
      if (PREADY !== 1'b1)
        fail("PREADY low (zero wait states expected)");
      if (PSLVERR === 1'b1 && !(PSEL && PENABLE))
        fail("PSLVERR outside ACCESS");
      if (PSLVERR !== 1'b0)
        err_seen = 1'b1;
      if (!err_seen) begin
        c_cmp++;
        if ({o_PREADY, o_PSLVERR, o_wr_en, o_rd_en} !== {PREADY, PSLVERR, wr_en, rd_en} ||
            o_PRDATA !== PRDATA || o_wr_addr !== wr_addr || o_rd_addr !== rd_addr ||
            o_wr_data !== wr_data || o_wr_strb !== wr_strb)
          fail("old / new bridge outputs differ with no error response");
      end
      if (PSEL && PENABLE && PREADY) begin
        if (!PWRITE && $isunknown(PRDATA))
          fail($sformatf("PRDATA unknown: %h", PRDATA));
        sb_check(PWRITE, PADDR[ADDR_W+1:2], PWDATA, PSTRB, PRDATA, PSLVERR);
      end
    end
  end

  initial begin : p_main
    drv_bus_reset();
    run_all_tests();
    if (fails == 0) $display("PASS tb_claude_apb_if_err");
    else $display("FAIL tb_claude_apb_if_err: %0d errors", fails);
    $finish;
  end

  initial begin : p_timeout
    #50ms;
    $display("FAIL tb_claude_apb_if_err: timeout");
    $finish;
  end

endmodule : tb_claude_apb_if_err
