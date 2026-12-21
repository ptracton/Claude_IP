// tb_claude_wb_if_err.sv - Bench of claude_wb_if_err (spec .agents/IP_SPEC_if_err.md).
//
//   driver (below) -- Wishbone B4 --+--> claude_wb_if_err (DUT) --> claude_regfile_model
//                                   +--> claude_wb_if (old bridge, same bus; rd_data from the model)
//
// Master: classic single cycles; CYC_I / STB_I held until ACK_O or ERR_O; back to back keeps
// STB_I high into the next transfer; idle cycles drive CYC_I low, or CYC_I high with STB_I
// low, at random.
// Checks: response (ACK_O / ERR_O) and read data per transfer against the map
// (if_err_common.svh); one wr_en / rd_en per transfer; ACK_O and ERR_O never together, never
// outside CYC_I & STB_I, never X; the old bridge's outputs equal the DUT's every cycle until
// the first error response since reset (the DUT's ACK_O | ERR_O equals the old ACK_O).
//
// Parameters: DATA_W (8 / 16 / 32 / 64), ADDR_W (1..10).

`timescale 1ns / 1ps

module tb_claude_wb_if_err #(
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

  // Wishbone master signals
  logic              CYC = 1'b0, STB = 1'b0, WE = 1'b0;
  logic [11:0]       ADR = '0;
  logic [DATA_W-1:0] DAT_W = '0;
  logic [SW-1:0]     SEL = '0;
  // DUT
  logic [DATA_W-1:0] DAT_O;
  logic              ACK_O, ERR_O;
  logic              wr_en, rd_en, wr_err, rd_err;
  logic [ADDR_W-1:0] wr_addr, rd_addr;
  logic [DATA_W-1:0] wr_data, rd_data;
  logic [SW-1:0]     wr_strb;
  // old bridge
  logic [DATA_W-1:0] o_DAT_O;
  logic              o_ACK_O;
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
  // claude_wb_if_err_syn (DATA_W / ADDR_W as synthesized), ports clk / rst_n
  `CLAUDE_DUT u_dut (
    .clk(clk), .rst_n(rst_n),
`else
  claude_wb_if_err #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_dut (
    .CLK_I(clk), .RST_I(~rst_n),
`endif
    .CYC_I(CYC), .STB_I(STB), .WE_I(WE), .ADR_I(ADR),
    .DAT_I(DAT_W), .SEL_I(SEL), .DAT_O(DAT_O), .ACK_O(ACK_O), .ERR_O(ERR_O),
    .wr_en(wr_en), .wr_addr(wr_addr), .wr_data(wr_data), .wr_strb(wr_strb),
    .rd_en(rd_en), .rd_addr(rd_addr), .rd_data(rd_data), .wr_err(wr_err), .rd_err(rd_err));

  claude_wb_if #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_old (
    .CLK_I(clk), .RST_I(~rst_n), .CYC_I(CYC), .STB_I(STB), .WE_I(WE), .ADR_I(ADR),
    .DAT_I(DAT_W), .SEL_I(SEL), .DAT_O(o_DAT_O), .ACK_O(o_ACK_O),
    .wr_en(o_wr_en), .wr_addr(o_wr_addr), .wr_data(o_wr_data), .wr_strb(o_wr_strb),
    .rd_en(o_rd_en), .rd_addr(o_rd_addr), .rd_data(rd_data));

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
    CYC = 1'b0; STB = 1'b0; WE = 1'b0; ADR = '0; DAT_W = '0; SEL = '0;
  endtask

  task automatic drv_gap();
    int unsigned n;
    n = rnd_range(gap_max);
    repeat (n) begin
      CYC = 1'(rnd()); STB = 1'b0; WE = 1'(rnd()); ADR = 12'(rnd());
      step();
    end
  endtask

  task automatic wb_xfer(bit we, int unsigned a, logic [DATA_W-1:0] d, logic [SW-1:0] s);
    logic term;
    int unsigned c;
    drv_gap();
    CYC = 1'b1; STB = 1'b1; WE = we; ADR = byte_addr(a);
    DAT_W = we ? d : 'x; SEL = we ? s : 'x;
    c = 0;
    do begin
      @(negedge clk); term = ACK_O | ERR_O;
      step();
      c++;
      if (c > 1000) begin fail("no ACK_O / ERR_O"); term = 1'b1; end
    end while (term !== 1'b1);
    CYC = 1'b0; STB = 1'b0;
  endtask

  task automatic drv_write(int unsigned a, logic [DATA_W-1:0] d, logic [SW-1:0] s);
    wb_xfer(1'b1, a, d, s);
  endtask

  task automatic drv_read(int unsigned a);
    wb_xfer(1'b0, a, '0, '0);
  endtask

  task automatic drv_flush();
    // transfers complete inside wb_xfer
  endtask

  // Error write; reset asserted in its wr_en cycle (ERR_O pending for the next cycle).
  task automatic proto_reset_mid();
    CYC = 1'b1; STB = 1'b1; WE = 1'b1; ADR = byte_addr(0); DAT_W = '1; SEL = '1;
    #1;
    if (wr_en !== 1'b1 || wr_err !== 1'b1) fail("reset_mid: no error write in progress");
    rst_n = 1'b0;
    step();
    drv_bus_reset();
    repeat (2) step();
    if (ACK_O !== 1'b0 || ERR_O !== 1'b0 || wr_en !== 1'b0 || rd_en !== 1'b0)
      fail("reset_mid: bus not idle in reset");
    rst_n = 1'b1;
    step();
  endtask

  // -------------------------------------------------------------------------
  // Monitor (falling edge)
  // -------------------------------------------------------------------------
  always @(negedge clk) begin : p_mon
    if (rst_n === 1'b1) begin
      sb_cycle();
      if ($isunknown(ACK_O) || $isunknown(ERR_O))
        fail($sformatf("ACK_O / ERR_O unknown (%b / %b)", ACK_O, ERR_O));
      if (ACK_O === 1'b1 && ERR_O === 1'b1)
        fail("ACK_O and ERR_O together");
      if ((ACK_O === 1'b1 || ERR_O === 1'b1) && !(CYC && STB))
        fail("ACK_O / ERR_O outside CYC_I & STB_I");
      if (ERR_O !== 1'b0)
        err_seen = 1'b1;
      if (!err_seen) begin
        c_cmp++;
        if (o_ACK_O !== ACK_O || ERR_O !== 1'b0 || o_wr_en !== wr_en || o_rd_en !== rd_en ||
            o_DAT_O !== DAT_O || o_wr_addr !== wr_addr || o_rd_addr !== rd_addr ||
            o_wr_data !== wr_data || o_wr_strb !== wr_strb)
          fail("old / new bridge outputs differ with no error response");
      end
      if (CYC && STB && (ACK_O === 1'b1 || ERR_O === 1'b1)) begin
        if (!WE && $isunknown(DAT_O))
          fail($sformatf("DAT_O unknown: %h", DAT_O));
        sb_check(WE, ADR[ADDR_W+1:2], DAT_W, SEL, DAT_O, ERR_O);
      end
    end
  end

  initial begin : p_main
    drv_bus_reset();
    run_all_tests();
    if (fails == 0) $display("PASS tb_claude_wb_if_err");
    else $display("FAIL tb_claude_wb_if_err: %0d errors", fails);
    $finish;
  end

  initial begin : p_timeout
    #50ms;
    $display("FAIL tb_claude_wb_if_err: timeout");
    $finish;
  end

endmodule : tb_claude_wb_if_err
