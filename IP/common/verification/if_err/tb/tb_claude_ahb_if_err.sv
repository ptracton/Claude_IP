// tb_claude_ahb_if_err.sv - Bench of claude_ahb_if_err (spec .agents/IP_SPEC_if_err.md).
//
//   driver (below) -- AHB-Lite --+--> claude_ahb_if_err (DUT) --> claude_regfile_model
//                                +--> claude_ahb_if (old bridge, same bus; rd_data from the model)
//
// Pipelined master: the next address phase is presented during the current data phase
// (back to back when gap_max = 0); on an ERROR response the master continues with its next
// transfer (allowed by AHB-Lite). Idle cycles drive HSEL = 0 or HTRANS = IDLE at random.
// Checks: response and read data per transfer against the map (if_err_common.svh); one
// wr_en / rd_en per transfer; data-phase length per the spec table (OKAY write 1, OKAY read 2,
// error write 2, error read 3); ERROR is exactly HRESP = 1 with HREADY = 0, then HRESP = 1
// with HREADY = 1; HRESP = 0 and HREADY = 1 outside a data phase; the read data of an error
// read (in its first ERROR cycle, when rd_data is valid) is 0; HREADY / HRESP never X; the old
// bridge's outputs equal the DUT's every cycle until the first error response since reset.
//
// Parameters: DATA_W (8 / 16 / 32 / 64), ADDR_W (1..10).

`timescale 1ns / 1ps

module tb_claude_ahb_if_err #(
  parameter int unsigned DATA_W = 32,
  parameter int unsigned ADDR_W = 4
);

  localparam int unsigned SW = DATA_W / 8;
  localparam logic [1:0] IDLE = 2'b00, NONSEQ = 2'b10;

  logic clk = 1'b0;
  logic rst_n = 1'b0;
  // Clock starts at 30 ns, first edge at 35 ns: a gate-level netlist settles from its time-0 X
  // state first (.agents/directed_tests.md, "Write SV testbenches").
  initial begin : p_clk_start
    #30;
    forever #5 clk = ~clk;
  end

  // AHB-Lite (driver -> both bridges)
  logic              HSEL = 1'b0, HWRITE = 1'b0;
  logic [1:0]        HTRANS = IDLE;
  logic [11:0]       HADDR = '0;
  logic [DATA_W-1:0] HWDATA = '0;
  logic [SW-1:0]     HWSTRB = '0;
  // DUT
  logic [DATA_W-1:0] HRDATA;
  logic              HREADY, HRESP;
  logic              wr_en, rd_en, wr_err, rd_err;
  logic [ADDR_W-1:0] wr_addr, rd_addr;
  logic [DATA_W-1:0] wr_data, rd_data;
  logic [SW-1:0]     wr_strb;
  // old bridge
  logic [DATA_W-1:0] o_HRDATA;
  logic              o_HREADY, o_HRESP;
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
  // claude_ahb_if_err_syn (DATA_W / ADDR_W as synthesized), ports clk / rst_n
  `CLAUDE_DUT u_dut (
    .clk(clk), .rst_n(rst_n),
`else
  claude_ahb_if_err #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_dut (
    .HCLK(clk), .HRESETn(rst_n),
`endif
    .HSEL(HSEL), .HADDR(HADDR), .HTRANS(HTRANS),
    .HWRITE(HWRITE), .HWDATA(HWDATA), .HWSTRB(HWSTRB), .HRDATA(HRDATA), .HREADY(HREADY),
    .HRESP(HRESP), .wr_en(wr_en), .wr_addr(wr_addr), .wr_data(wr_data), .wr_strb(wr_strb),
    .rd_en(rd_en), .rd_addr(rd_addr), .rd_data(rd_data), .wr_err(wr_err), .rd_err(rd_err));

  claude_ahb_if #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_old (
    .HCLK(clk), .HRESETn(rst_n), .HSEL(HSEL), .HADDR(HADDR), .HTRANS(HTRANS),
    .HWRITE(HWRITE), .HWDATA(HWDATA), .HWSTRB(HWSTRB), .HRDATA(o_HRDATA),
    .HREADY(o_HREADY), .HRESP(o_HRESP), .wr_en(o_wr_en), .wr_addr(o_wr_addr),
    .wr_data(o_wr_data), .wr_strb(o_wr_strb), .rd_en(o_rd_en), .rd_addr(o_rd_addr),
    .rd_data(rd_data));

  claude_regfile_model #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_rf (
    .clk(clk), .rst_n(rst_n), .wr_en(wr_en), .wr_addr(wr_addr), .wr_data(wr_data),
    .wr_strb(wr_strb), .wr_err(wr_err), .rd_en(rd_en), .rd_addr(rd_addr), .rd_data(rd_data),
    .rd_err(rd_err), .map_i(map_v), .err_en(err_en_v), .reg_err_clr(1'b0), .reg_err(reg_err),
    .n_wr(n_wr), .n_rd(n_rd), .n_wr_bad(n_wr_bad), .n_rd_bad(n_rd_bad),
    .proto_errors(proto_errors));

  `include "if_err_common.svh"

  // Data phase tracked by the monitor: valid in the current cycle (set at the falling edge
  // before it).
  logic              dp_valid = 1'b0;
  logic              dp_write = 1'b0;
  int unsigned       dp_addr = 0;
  int unsigned       dp_len = 0;      // cycles of the current data phase so far
  logic              dp_err1 = 1'b0;  // previous cycle was the first ERROR cycle
  logic [DATA_W-1:0] dp_rdata;        // read data in the second data-phase cycle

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
    HSEL = 1'b0; HTRANS = IDLE; HWRITE = 1'b0; HADDR = '0; HWDATA = '0; HWSTRB = '0;
  endtask

  task automatic drv_idle_cycle();
    // no transfer: HSEL = 0 (with a NONSEQ for another slave) or HTRANS = IDLE
    if (rnd() % 2) begin HSEL = 1'b0; HTRANS = NONSEQ; end
    else begin HSEL = 1'b1; HTRANS = IDLE; end
    HWRITE = 1'(rnd()); HADDR = 12'(rnd());
  endtask

  task automatic drv_gap();
    int unsigned n;
    n = rnd_range(gap_max);
    repeat (n) begin
      drv_idle_cycle();
      step();
    end
  endtask

  // Address phase until accepted (HREADY high at the edge, sampled mid-cycle); then the
  // data phase: HWDATA / HWSTRB of this transfer, bus idle unless the next call presents its
  // address phase in the same time step.
  task automatic ahb_xfer(bit we, int unsigned a, logic [DATA_W-1:0] d, logic [SW-1:0] s);
    logic rdy;
    drv_gap();
    HSEL = 1'b1; HTRANS = NONSEQ; HWRITE = we; HADDR = byte_addr(a);
    do begin
      @(negedge clk); rdy = HREADY;
      step();
    end while (rdy !== 1'b1);
    HWDATA = we ? d : 'x;
    HWSTRB = we ? s : '0;
    HSEL = 1'b0; HTRANS = IDLE;
  endtask

  task automatic drv_write(int unsigned a, logic [DATA_W-1:0] d, logic [SW-1:0] s);
    ahb_xfer(1'b1, a, d, s);
  endtask

  task automatic drv_read(int unsigned a);
    ahb_xfer(1'b0, a, '0, '0);
  endtask

  task automatic drv_flush();
    while (dp_valid) step();
  endtask

  // Error read; reset asserted in its first ERROR cycle (HRESP = 1, HREADY = 0).
  task automatic proto_reset_mid();
    int unsigned n;
    ahb_xfer(1'b0, 0, '0, '0);
    n = 0;
    while (!(HRESP === 1'b1 && HREADY === 1'b0) && n < 10) begin
      step(); n++;
    end
    if (n == 10) fail("reset_mid: no first ERROR cycle");
    rst_n = 1'b0;
    step();
    drv_bus_reset();
    repeat (2) step();
    if (HRESP !== 1'b0 || HREADY !== 1'b1 || wr_en !== 1'b0 || rd_en !== 1'b0)
      fail("reset_mid: bus not idle in reset");
    rst_n = 1'b1;
    step();
  endtask

  // -------------------------------------------------------------------------
  // Monitor (falling edge)
  // -------------------------------------------------------------------------
  always @(negedge clk) begin : p_mon
    int unsigned exp_len;
    if (rst_n !== 1'b1) begin
      dp_valid = 1'b0;
      dp_len   = 0;
      dp_err1  = 1'b0;
    end else begin
      sb_cycle();
      if ($isunknown(HREADY) || $isunknown(HRESP))
        fail($sformatf("HREADY / HRESP unknown (%b / %b)", HREADY, HRESP));
      if (HRESP !== 1'b0)
        err_seen = 1'b1;
      if (!err_seen) begin
        c_cmp++;
        if (o_HREADY !== HREADY || o_HRESP !== HRESP || o_wr_en !== wr_en ||
            o_rd_en !== rd_en || o_HRDATA !== HRDATA || o_wr_addr !== wr_addr ||
            o_rd_addr !== rd_addr || o_wr_data !== wr_data || o_wr_strb !== wr_strb)
          fail("old / new bridge outputs differ with no error response");
      end
      // ERROR shape
      if (dp_err1 && !(HRESP === 1'b1 && HREADY === 1'b1))
        fail("ERROR response: first cycle (HREADY = 0) not followed by HRESP = 1, HREADY = 1");
      if (!dp_err1 && HRESP === 1'b1 && HREADY === 1'b1)
        fail("ERROR response: HRESP = 1 with HREADY = 1 without the HREADY = 0 cycle");
      dp_err1 = (HRESP === 1'b1 && HREADY === 1'b0);
      if (!dp_valid) begin
        if (HRESP !== 1'b0 || HREADY !== 1'b1)
          fail("HRESP / HREADY not OKAY / 1 outside a data phase");
      end else begin
        dp_len++;
        if (!dp_write && dp_len == 2) begin
          dp_rdata = HRDATA;
          if (HRESP === 1'b1 && HRDATA !== '0)
            fail($sformatf("error read: data %h in the first ERROR cycle, expected 0", HRDATA));
        end
        if (HREADY === 1'b1) begin
          exp_len = (dp_write ? 1 : 2) + (HRESP ? 1 : 0);
          if (dp_len != exp_len)
            fail($sformatf("%s data phase %0d cycles, expected %0d", HRESP ? "error" : "OKAY",
                           dp_len, exp_len));
          sb_check(dp_write, dp_addr, HWDATA, HWSTRB, dp_write ? 'x : dp_rdata, HRESP);
        end
      end
      // address phase accepted at the coming edge: data phase of the next cycle
      if (HREADY === 1'b1) begin
        dp_valid = HSEL && (HTRANS == NONSEQ);
        dp_write = HWRITE;
        dp_addr  = HADDR[ADDR_W+1:2];
        dp_len   = 0;
      end
    end
  end

  initial begin : p_main
    drv_bus_reset();
    run_all_tests();
    if (fails == 0) $display("PASS tb_claude_ahb_if_err");
    else $display("FAIL tb_claude_ahb_if_err: %0d errors", fails);
    $finish;
  end

  initial begin : p_timeout
    #50ms;
    $display("FAIL tb_claude_ahb_if_err: timeout");
    $finish;
  end

endmodule : tb_claude_ahb_if_err
