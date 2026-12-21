// tb_claude_wb_mst_if.sv — Loopback testbench for claude_wb_mst_if.
//
//   initiator BFM ─ mem_* ─► claude_wb_mst_if (DUT) ─ Wishbone ─► retry injector
//                    ─► claude_wb_mem_if ─ mem_* ─► claude_mem_model
//
// The DUT is checked on both sides: its mem_* target behaviour (mst_if_tests.sv)
// and its Wishbone B4 classic master behaviour (monitor below: STB only with CYC,
// a cycle held with the same fields until ACK / ERR / RTY, the bus idle for a
// clock after every termination, SEL = mem_be on reads and writes, plus an
// end-to-end check that each accepted request appears on the bus with the same
// direction, address, selects and data, and that every retry repeats it exactly).
// The slave adapter and the memory are the signed-off claude_wb_mem_if and
// claude_mem_model.
//
// The signed-off slave adapter never answers RTY, so a retry injector sits
// between the DUT and the slave: for an attempt it has chosen, it hides STB from
// the slave and answers RTY itself one clock later. In the random pass it retries
// 20 % of the attempts, never more than MAX_RETRY in a row (every request still
// completes); test_retry forces MAX_RETRY retries (the request completes) and
// MAX_RETRY + 1 (mem_err, no write, no further bus cycle).
//
// Languages: the DUT and the slave adapter may each be the SV or the VHDL
// version (chosen by the file list of the runner, verify_mst_if.py).
//
// Parameters: DATA_W (8, 16, 32 or 64), ADDR_W (32), MAX_RETRY (0..255).

`timescale 1ns / 1ps

module tb_claude_wb_mst_if #(
  parameter int unsigned DATA_W    = 32,
  parameter int unsigned ADDR_W    = 32,
  parameter int unsigned MAX_RETRY = 4
);

  localparam int unsigned StrbW        = DATA_W / 8;
  localparam int unsigned OffW         = (StrbW > 1) ? $clog2(StrbW) : 0;
  localparam int unsigned CLK_PERIOD   = 10;
  localparam bit          SPARSE_WR_OK = 1'b1;   // SEL takes any pattern

  logic clk = 1'b0;
  logic rst_n;
  logic rst;
  // Clock starts at 30 ns, first edge at 35 ns: a gate-level netlist settles from its time-0 X
  // state first (.agents/directed_tests.md, "Write SV testbenches").
  initial begin : p_clk_start
    #30;
    forever #(CLK_PERIOD / 2) clk = ~clk;
  end
  assign rst = ~rst_n;

  // mem_* between the BFM and the DUT
  logic                mem_req, mem_gnt, mem_we, mem_rvalid, mem_err;
  logic [ADDR_W-1:0]   mem_addr;
  logic [StrbW-1:0]    mem_be;
  logic [DATA_W-1:0]   mem_wdata, mem_rdata;
  logic [2:0]          mem_prot;

  // Wishbone between the DUT and the injector / slave adapter
  logic                CYC, STB, WE, ACK, ERR, RTY;
  logic [ADDR_W-1:0]   ADR;
  logic [DATA_W-1:0]   DAT_W, DAT_R;       // master to slave, slave to master
  logic [StrbW-1:0]    SEL;
  logic                s_stb;              // STB as the slave adapter sees it

  // mem_* between the slave adapter and the memory model
  logic                t_req, t_gnt, t_we, t_rvalid, t_err;
  logic [ADDR_W-1:0]   t_addr;
  logic [StrbW-1:0]    t_be;
  logic [DATA_W-1:0]   t_wdata, t_rdata;

`ifdef MST_POSTSYN
  // Gate level (verify_mst_if.py --gls): the DUT is Design Compiler's netlist,
  // synthesized at the RTL defaults, which has no parameters.
  claude_wb_mst_if u_dut (
`else
  claude_wb_mst_if #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .MAX_RETRY(MAX_RETRY)) u_dut (
`endif
    .CLK_I       (clk),
    .RST_I       (rst),
    .CYC_O       (CYC),
    .STB_O       (STB),
    .WE_O        (WE),
    .ADR_O       (ADR),
    .DAT_O       (DAT_W),
    .SEL_O       (SEL),
    .DAT_I       (DAT_R),
    .ACK_I       (ACK),
    .ERR_I       (ERR),
    .RTY_I       (RTY),
    .mem_req_i   (mem_req),
    .mem_gnt_o   (mem_gnt),
    .mem_we_i    (mem_we),
    .mem_addr_i  (mem_addr),
    .mem_be_i    (mem_be),
    .mem_wdata_i (mem_wdata),
    .mem_prot_i  (mem_prot),
    .mem_rvalid_o(mem_rvalid),
    .mem_rdata_o (mem_rdata),
    .mem_err_o   (mem_err)
  );

  claude_wb_mem_if #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_slv (
    .CLK_I       (clk),
    .RST_I       (rst),
    .CYC_I       (CYC),
    .STB_I       (s_stb),
    .WE_I        (WE),
    .ADR_I       (ADR),
    .DAT_I       (DAT_W),
    .SEL_I       (SEL),
    .DAT_O       (DAT_R),
    .ACK_O       (ACK),
    .ERR_O       (ERR),
    .mem_req_o   (t_req),
    .mem_gnt_i   (t_gnt),
    .mem_we_o    (t_we),
    .mem_addr_o  (t_addr),
    .mem_be_o    (t_be),
    .mem_wdata_o (t_wdata),
    .mem_rvalid_i(t_rvalid),
    .mem_rdata_i (t_rdata),
    .mem_err_i   (t_err)
  );

  // 1024 words from address 0, wrapping above; the top half of the address space
  // is an error region (set in p_main).
  claude_mem_model #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .BASE(64'h0), .SIZE(1024 * StrbW),
                     .OOR_ERR(1'b0), .SEED(11)) u_tgt (
    .clk       (clk),
    .rst_n     (rst_n),
    .mem_req   (t_req),
    .mem_gnt   (t_gnt),
    .mem_we    (t_we),
    .mem_addr  (t_addr),
    .mem_be    (t_be),
    .mem_wdata (t_wdata),
    .mem_rvalid(t_rvalid),
    .mem_rdata (t_rdata),
    .mem_err   (t_err)
  );

  int unsigned bus_xfers   = 0;   // completed bus requests (ACK, ERR, or retries exhausted)
  int unsigned bus_errors  = 0;   // Wishbone rule or end-to-end violations
  int unsigned n_retries   = 0;   // attempts terminated by RTY
  int unsigned n_exhausted = 0;   // requests whose retries ran out

  // ---------------------------------------------------------------------------
  // Protocol-neutral BFM, reference memory and tests
  // ---------------------------------------------------------------------------
`include "mst_if_tests.sv"

  // ---------------------------------------------------------------------------
  // Retry injector
  // ---------------------------------------------------------------------------
  int unsigned rty_rate  = 0;     // % of attempts retried at random (at most MAX_RETRY in a row)
  int unsigned rty_force = 0;     // the next rty_force attempts are retried (directed tests)
  int unsigned rty_run   = 0;     // consecutive retried attempts so far
  logic        stb_q      = 1'b0; // STB at the previous edge
  logic        inj_q      = 1'b0; // the attempt in progress is retried
  logic        inj_next_q = 1'b0; // decision for an attempt that starts in this cycle
  logic        rty_q      = 1'b0; // RTY to the DUT (one clock after the attempt starts)
  logic        inj_cur;

  // An attempt starts when STB rises (the DUT drops STB for at least a clock after
  // every termination; the monitor checks it).
  assign inj_cur = (STB && !stb_q) ? inj_next_q : inj_q;
  assign s_stb   = STB & ~inj_cur;
  assign RTY     = rty_q;

  always @(posedge clk) begin : p_inj
    if (!rst_n) begin
      stb_q      <= 1'b0;
      inj_q      <= 1'b0;
      rty_q      <= 1'b0;
      inj_next_q <= 1'b0;
      rty_run     = 0;
      rty_force   = 0;
    end else begin
      if (STB && !stb_q) begin
        if (inj_cur) begin
          rty_run = rty_run + 1;
          if (rty_force > 0) rty_force = rty_force - 1;
        end else begin
          rty_run = 0;
        end
      end
      stb_q      <= STB;
      inj_q      <= STB & inj_cur;
      rty_q      <= STB & inj_cur & ~rty_q;
      inj_next_q <= (rty_force > 0) ||
                    (rty_run < MAX_RETRY && rty_rate > 0 && $urandom_range(99, 0) < rty_rate);
    end
  end

  // ---------------------------------------------------------------------------
  // Wishbone master-rule monitor and end-to-end check
  // ---------------------------------------------------------------------------
  logic              rst_seen_q;   // rst_n was high at the previous edge
  logic              p_stb, p_term;
  logic              p_we;
  logic [ADDR_W-1:0] p_adr;
  logic [DATA_W-1:0] p_dat;
  logic [StrbW-1:0]  p_sel;
  // The request on the bus (for retries) and its RTY count.
  logic              c_we;
  logic [ADDR_W-1:0] c_adr;
  logic [DATA_W-1:0] c_dat;
  logic [StrbW-1:0]  c_sel;
  int unsigned       c_rty     = 0;
  logic              retry_due = 1'b0;

  function automatic logic same_payload();
    return WE == p_we && ADR == p_adr && SEL == p_sel && DAT_W == p_dat;
  endfunction

  task automatic bus_fail(input string msg);
    $display("ERROR [wb mon] %s (%0t)", msg, $time);
    bus_errors++;
  endtask

  always @(posedge clk) begin : p_wb_mon
    int unsigned k;
    if (!rst_n) begin
      if (rst_prev_q && (CYC || STB)) bus_fail("CYC / STB high during reset");
      rst_seen_q <= 1'b0;
      retry_due   = 1'b0;
    end else begin
      if (STB && !CYC) bus_fail("STB without CYC");
      if (CYC != STB)  bus_fail("CYC and STB differ (classic single cycles)");
      if (rst_seen_q) begin
        // A cycle holds everything until it is terminated.
        if (p_stb && !p_term) begin
          if (!STB)           bus_fail("STB dropped before ACK / ERR / RTY");
          if (!same_payload()) bus_fail("fields changed during a cycle");
        end
        // One transfer at a time: the bus is idle for a clock after a termination.
        if (p_stb && p_term && STB) bus_fail("STB high in the clock after a termination");
      end
      // A new attempt: a retry of the current request, or the next accepted one.
      if (STB && !(rst_seen_q && p_stb)) begin
        if (retry_due) begin
          if (WE !== c_we || ADR !== c_adr || SEL !== c_sel || DAT_W !== c_dat)
            bus_fail("retry with different fields");
          retry_due = 1'b0;
        end else if (exp_rd_ptr == exp_wr_ptr) begin
          bus_fail("bus cycle without an accepted request");
        end else begin
          k = exp_rd_ptr % ExpDepth;
          if (WE !== exp_we[k] || ADR !== exp_addr[k])
            bus_fail($sformatf("cycle %s 0x%0h, expected %s 0x%0h", WE ? "WR" : "RD", ADR,
                               exp_we[k] ? "WR" : "RD", exp_addr[k]));
          if (SEL !== exp_be[k]) bus_fail($sformatf("SEL %b differs from mem_be %b", SEL, exp_be[k]));
          if (exp_we[k])
            for (int b = 0; b < StrbW; b++)
              if (exp_be[k][b] && DAT_W[8*b +: 8] !== exp_wdata[k][8*b +: 8])
                bus_fail("DAT_O differs from mem_wdata");
          exp_rd_ptr = exp_rd_ptr + 1;
          c_we = WE; c_adr = ADR; c_sel = SEL; c_dat = DAT_W;
          c_rty = 0;
        end
      end
      // Terminations seen by the DUT at this edge.
      if (STB && (ACK || ERR)) begin
        bus_xfers++;
      end else if (STB && RTY) begin
        n_retries++;
        c_rty++;
        if (c_rty > MAX_RETRY) begin
          n_exhausted++;
          bus_xfers++;
        end else begin
          retry_due = 1'b1;
        end
      end
      rst_seen_q <= 1'b1;
    end
    p_stb  <= STB;
    p_term <= STB & (ACK | ERR | RTY);
    p_we   <= WE;
    p_adr  <= ADR;
    p_dat  <= DAT_W;
    p_sel  <= SEL;
  end

  function automatic int unsigned bus_check_report();
    if (bus_xfers + n_aborted_bus + n_nobus != n_accepted) begin
      $display("ERROR [wb mon] %0d bus requests for %0d accepted requests (%0d aborted, %0d no bus)",
               bus_xfers, n_accepted, n_aborted_bus, n_nobus);
      bus_errors++;
    end
    if (exp_rd_ptr != exp_wr_ptr) begin
      $display("ERROR [wb mon] %0d accepted requests never appeared on the bus",
               exp_wr_ptr - exp_rd_ptr);
      bus_errors++;
    end
    if (retry_due) begin
      $display("ERROR [wb mon] a retried request was never issued again");
      bus_errors++;
    end
    $display("[wb mon] attempts retried %0d, requests with retries exhausted %0d",
             n_retries, n_exhausted);
    return bus_errors;
  endfunction

  // ---------------------------------------------------------------------------
  // Wishbone-specific test: RTY handling
  // ---------------------------------------------------------------------------
  task automatic test_retry();
    logic [ADDR_W-1:0] a;
    logic [DATA_W-1:0] d;
    int unsigned       ex0, rt0;
    a   = word_addr(17);
    d   = rand_data();
    rt0 = n_retries;
    // MAX_RETRY retries: the request still completes, write and read.
    rty_force = MAX_RETRY;
    do_write(a, '1, d, 3'b000, 1'b0);
    rty_force = MAX_RETRY;
    do_read(a, '1, 3'b000, 1'b0);
    if (n_retries - rt0 != 2 * MAX_RETRY) begin
      $display("FAIL [wb] %0d retries, expected %0d", n_retries - rt0, 2 * MAX_RETRY);
      n_fail++;
    end
    // One retry too many: mem_err, no write, memory unchanged.
    ex0 = n_exhausted;
    rty_force = MAX_RETRY + 1;
    do_write(a, '1, ~d, 3'b000, 1'b1);
    do_read(a, '1, 3'b000, 1'b0);              // still d (reference memory unchanged)
    rty_force = MAX_RETRY + 1;
    do_read(a, '1, 3'b000, 1'b1);
    if (n_exhausted - ex0 != 2) begin
      $display("FAIL [wb] %0d requests exhausted their retries, expected 2", n_exhausted - ex0);
      n_fail++;
    end
    $display("[wb] test_retry done (MAX_RETRY %0d)", MAX_RETRY);
  endtask

  initial begin : p_main
    for (int i = 0; i < RefWords; i++) ref_mem[i] = '0;
    bfm_idle();
    u_tgt.err_lo = {1'b1, {(ADDR_W-1){1'b0}}};
    u_tgt.err_hi = '1;
    rst_n = 1'b0;
    repeat (5) @(drv);
    rst_n = 1'b1;
    repeat (2) @(drv);

    // Zero-wait target, no idle cycles, no retries: latency and throughput of the
    // spec table.
    u_tgt.max_gnt_delay = 0;
    u_tgt.max_rsp_delay = 0;
    max_idle            = 0;
    test_latency(3, 4);
    run_all("zero wait");
    test_retry();
    for (int k = 0; k < 4; k++) test_reset_mid_transfer(k);   // reset in each phase
    // ... and with the first attempt retried: the reset hits the idle clock after
    // RTY (ST_GAP) or the repeated cycle. (MAX_RETRY = 0: the RTY ends the request.)
    for (int k = 0; k < 4; k++) begin
      rty_force = 1;
      test_reset_mid_transfer(k);
    end

    // Random grant / response delays (wait states), random idle cycles and random
    // retries (never more than MAX_RETRY in a row).
    u_tgt.max_gnt_delay = 3;
    u_tgt.max_rsp_delay = 4;
    max_idle            = 3;
    rty_rate            = 20;
    bus_junk            = 1'b1;   // don't-care values randomized (mst_if_tests.sv)
    run_all("random delays and retries");
    rty_rate            = 0;

    finish_tests("tb_claude_wb_mst_if");
  end

  initial begin : p_timeout
    #(5_000_000);
    $display("FAIL tb_claude_wb_mst_if: timeout");
    $finish;
  end

endmodule : tb_claude_wb_mst_if
