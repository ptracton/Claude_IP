// tb_claude_axi4l_if_err.sv - Bench of claude_axi4l_if_err (spec .agents/IP_SPEC_if_err.md).
//
//   driver (below) -- AXI4-Lite --+--> claude_axi4l_if_err (DUT) --> claude_regfile_model
//                                 +--> claude_axi4l_if (old bridge, same bus; rd_data from the model)
//
// Master: one transfer at a time (as the bridge supports); a write drives AWVALID and WVALID
// each after a random delay 0..bp_max (either order, or together), holds each until its
// READY; BREADY / RREADY are low for random cycles when bp_max > 0 (back-pressure on the
// response, which the bridge must hold).
// Checks: response (BRESP / RRESP OKAY or SLVERR) and read data per transfer against the map
// (if_err_common.svh); one wr_en / rd_en per transfer; BRESP / RRESP only 00 or 10; BVALID /
// RVALID held and BRESP / RRESP / RDATA stable until the handshake; no response without a
// request; handshake outputs never X; the old bridge's outputs equal the DUT's every cycle
// until the first error response since reset.
//
// Parameters: DATA_W (8 / 16 / 32 / 64), ADDR_W (1..10).

`timescale 1ns / 1ps

module tb_claude_axi4l_if_err #(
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

  // AXI4-Lite master signals
  logic              AWVALID = 1'b0, WVALID = 1'b0, BREADY = 1'b0, ARVALID = 1'b0, RREADY = 1'b0;
  logic [11:0]       AWADDR = '0, ARADDR = '0;
  logic [DATA_W-1:0] WDATA = '0;
  logic [SW-1:0]     WSTRB = '0;
  // DUT
  logic              AWREADY, WREADY, BVALID, ARREADY, RVALID;
  logic [1:0]        BRESP, RRESP;
  logic [DATA_W-1:0] RDATA;
  logic              wr_en, rd_en, wr_err, rd_err;
  logic [ADDR_W-1:0] wr_addr, rd_addr;
  logic [DATA_W-1:0] wr_data, rd_data;
  logic [SW-1:0]     wr_strb;
  // old bridge
  logic              o_AWREADY, o_WREADY, o_BVALID, o_ARREADY, o_RVALID;
  logic [1:0]        o_BRESP, o_RRESP;
  logic [DATA_W-1:0] o_RDATA;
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
  // claude_axi4l_if_err_syn (DATA_W / ADDR_W as synthesized), ports clk / rst_n
  `CLAUDE_DUT u_dut (
    .clk(clk), .rst_n(rst_n),
`else
  claude_axi4l_if_err #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_dut (
    .ACLK(clk), .ARESETn(rst_n),
`endif
    .AWVALID(AWVALID), .AWREADY(AWREADY), .AWADDR(AWADDR),
    .WVALID(WVALID), .WREADY(WREADY), .WDATA(WDATA), .WSTRB(WSTRB),
    .BVALID(BVALID), .BREADY(BREADY), .BRESP(BRESP),
    .ARVALID(ARVALID), .ARREADY(ARREADY), .ARADDR(ARADDR),
    .RVALID(RVALID), .RREADY(RREADY), .RDATA(RDATA), .RRESP(RRESP),
    .wr_en(wr_en), .wr_addr(wr_addr), .wr_data(wr_data), .wr_strb(wr_strb),
    .rd_en(rd_en), .rd_addr(rd_addr), .rd_data(rd_data), .wr_err(wr_err), .rd_err(rd_err));

  claude_axi4l_if #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_old (
    .ACLK(clk), .ARESETn(rst_n),
    .AWVALID(AWVALID), .AWREADY(o_AWREADY), .AWADDR(AWADDR),
    .WVALID(WVALID), .WREADY(o_WREADY), .WDATA(WDATA), .WSTRB(WSTRB),
    .BVALID(o_BVALID), .BREADY(BREADY), .BRESP(o_BRESP),
    .ARVALID(ARVALID), .ARREADY(o_ARREADY), .ARADDR(ARADDR),
    .RVALID(o_RVALID), .RREADY(RREADY), .RDATA(o_RDATA), .RRESP(o_RRESP),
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

  function automatic logic rnd_ready();
    return (bp_max == 0) ? 1'b1 : (rnd() % 2 == 0);
  endfunction

  task automatic drv_bus_reset();
    AWVALID = 1'b0; WVALID = 1'b0; BREADY = 1'b0; ARVALID = 1'b0; RREADY = 1'b0;
    AWADDR = '0; ARADDR = '0; WDATA = '0; WSTRB = '0;
  endtask

  task automatic drv_gap();
    int unsigned n;
    n = rnd_range(gap_max);
    repeat (n) begin
      BREADY = rnd_ready(); RREADY = rnd_ready();
      step();
    end
  endtask

  task automatic drv_write(int unsigned a, logic [DATA_W-1:0] d, logic [SW-1:0] s);
    int unsigned aw_dly, w_dly, c;
    bit aw_done, w_done, b_done;
    logic aw_hs, w_hs, b_hs;
    drv_gap();
    aw_dly = rnd_range(bp_max); w_dly = rnd_range(bp_max);
    aw_done = 0; w_done = 0; b_done = 0; c = 0;
    while (!b_done) begin
      AWVALID = !aw_done && (c >= aw_dly);
      AWADDR  = AWVALID ? byte_addr(a) : 12'(rnd());
      WVALID  = !w_done && (c >= w_dly);
      WDATA   = WVALID ? d : 'x;
      WSTRB   = WVALID ? s : 'x;
      BREADY  = rnd_ready();
      @(negedge clk);
      aw_hs = AWVALID && AWREADY; w_hs = WVALID && WREADY; b_hs = BVALID && BREADY;
      step();
      if (aw_hs) aw_done = 1;
      if (w_hs) w_done = 1;
      if (b_hs) b_done = 1;
      c++;
      if (c > 1000) begin fail("write: no response"); b_done = 1; end
    end
    AWVALID = 1'b0; WVALID = 1'b0;
  endtask

  task automatic drv_read(int unsigned a);
    int unsigned ar_dly, c;
    bit ar_done, r_done;
    logic ar_hs, r_hs;
    drv_gap();
    ar_dly = rnd_range(bp_max);
    ar_done = 0; r_done = 0; c = 0;
    while (!r_done) begin
      ARVALID = !ar_done && (c >= ar_dly);
      ARADDR  = ARVALID ? byte_addr(a) : 12'(rnd());
      RREADY  = rnd_ready();
      @(negedge clk);
      ar_hs = ARVALID && ARREADY; r_hs = RVALID && RREADY;
      step();
      if (ar_hs) ar_done = 1;
      if (r_hs) r_done = 1;
      c++;
      if (c > 1000) begin fail("read: no response"); r_done = 1; end
    end
    ARVALID = 1'b0;
  endtask

  task automatic drv_flush();
    // transfers complete inside drv_write / drv_read
  endtask

  // Error write; BREADY held low; reset asserted while BVALID (SLVERR) waits.
  task automatic proto_reset_mid();
    int unsigned n;
    AWVALID = 1'b1; AWADDR = byte_addr(0); WVALID = 1'b1; WDATA = '1; WSTRB = '1;
    BREADY = 1'b0;
    step();
    AWVALID = 1'b0; WVALID = 1'b0;     // AWREADY / WREADY are always 1
    n = 0;
    while (BVALID !== 1'b1 && n < 10) begin step(); n++; end
    if (n == 10 || BRESP !== 2'b10) fail("reset_mid: no SLVERR write response pending");
    step();
    rst_n = 1'b0;
    step();
    drv_bus_reset();
    repeat (2) step();
    if (BVALID !== 1'b0 || RVALID !== 1'b0 || wr_en !== 1'b0 || rd_en !== 1'b0)
      fail("reset_mid: bus not idle in reset");
    rst_n = 1'b1;
    step();
  endtask

  // -------------------------------------------------------------------------
  // Monitor (falling edge)
  // -------------------------------------------------------------------------
  int unsigned       m_aw_addr, m_ar_addr;
  bit                m_aw = 0, m_w = 0, m_ar = 0;   // request seen, response not yet
  logic [DATA_W-1:0] m_wdata;
  logic [SW-1:0]     m_wstrb;
  logic              p_bvalid = 1'b0, p_bready = 1'b0, p_rvalid = 1'b0, p_rready = 1'b0;
  logic [1:0]        p_bresp, p_rresp;
  logic [DATA_W-1:0] p_rdata;

  always @(negedge clk) begin : p_mon
    if (rst_n !== 1'b1) begin
      m_aw = 0; m_w = 0; m_ar = 0;
      p_bvalid = 1'b0; p_rvalid = 1'b0;
    end else begin
      sb_cycle();
      if ($isunknown(AWREADY) || $isunknown(WREADY) || $isunknown(BVALID) ||
          $isunknown(ARREADY) || $isunknown(RVALID))
        fail("handshake output unknown");
      if (BVALID === 1'b1 && BRESP !== 2'b00 && BRESP !== 2'b10)
        fail($sformatf("BRESP %b (only OKAY / SLVERR)", BRESP));
      if (RVALID === 1'b1 && RRESP !== 2'b00 && RRESP !== 2'b10)
        fail($sformatf("RRESP %b (only OKAY / SLVERR)", RRESP));
      if (RVALID === 1'b1 && $isunknown(RDATA))
        fail($sformatf("RDATA unknown: %h", RDATA));
      // held / stable until the handshake
      if (p_bvalid && !p_bready && (BVALID !== 1'b1 || BRESP !== p_bresp))
        fail("BVALID dropped or BRESP changed before BREADY");
      if (p_rvalid && !p_rready && (RVALID !== 1'b1 || RRESP !== p_rresp || RDATA !== p_rdata))
        fail("RVALID dropped or RRESP / RDATA changed before RREADY");
      if ((BVALID === 1'b1 && BRESP[1] !== 1'b0) || (RVALID === 1'b1 && RRESP[1] !== 1'b0))
        err_seen = 1'b1;
      if (!err_seen) begin
        c_cmp++;
        if ({o_AWREADY, o_WREADY, o_BVALID, o_ARREADY, o_RVALID, o_wr_en, o_rd_en} !==
              {AWREADY, WREADY, BVALID, ARREADY, RVALID, wr_en, rd_en} ||
            o_BRESP !== BRESP || o_RRESP !== RRESP || o_RDATA !== RDATA ||
            o_wr_addr !== wr_addr || o_rd_addr !== rd_addr || o_wr_data !== wr_data ||
            o_wr_strb !== wr_strb)
          fail("old / new bridge outputs differ with no error response");
      end
      // requests
      if (AWVALID && AWREADY) begin
        if (m_aw) fail("second write address before the response");
        m_aw = 1; m_aw_addr = AWADDR[ADDR_W+1:2];
      end
      if (WVALID && WREADY) begin
        if (m_w) fail("second write data before the response");
        m_w = 1; m_wdata = WDATA; m_wstrb = WSTRB;
      end
      if (ARVALID && ARREADY) begin
        if (m_ar) fail("second read address before the response");
        m_ar = 1; m_ar_addr = ARADDR[ADDR_W+1:2];
      end
      // responses
      if (BVALID === 1'b1 && !p_bvalid && !(m_aw && m_w))
        fail("write response without a complete write request");
      if (RVALID === 1'b1 && !p_rvalid && !m_ar)
        fail("read response without a read request");
      if (BVALID === 1'b1 && BREADY) begin
        sb_check(1'b1, m_aw_addr, m_wdata, m_wstrb, 'x, BRESP[1]);
        m_aw = 0; m_w = 0;
      end
      if (RVALID === 1'b1 && RREADY) begin
        sb_check(1'b0, m_ar_addr, 'x, 'x, RDATA, RRESP[1]);
        m_ar = 0;
      end
      p_bvalid = BVALID; p_bready = BREADY; p_bresp = BRESP;
      p_rvalid = RVALID; p_rready = RREADY; p_rresp = RRESP; p_rdata = RDATA;
    end
  end

  initial begin : p_main
    drv_bus_reset();
    run_all_tests();
    if (fails == 0) $display("PASS tb_claude_axi4l_if_err");
    else $display("FAIL tb_claude_axi4l_if_err: %0d errors", fails);
    $finish;
  end

  initial begin : p_timeout
    #50ms;
    $display("FAIL tb_claude_axi4l_if_err: timeout");
    $finish;
  end

endmodule : tb_claude_axi4l_if_err
