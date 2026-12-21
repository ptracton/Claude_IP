// tb_claude_skid_buffer.sv - test bench for claude_skid_buffer.
//
//   stream source BFM -> claude_skid_buffer (DUT) -> stream sink BFM
//
// The BFMs (IP/common/verification/tasks/tasks_stream.sv) check every beat in
// order on every field, and the stream handshake rules on the DUT output. The
// monitor below checks the DUT's own contract (.agents/IP_SPEC_skid_buffer.md)
// at every clock edge, black-box, from the number of beats it holds (accepted
// minus delivered at earlier edges):
//   REG = 1: s_data_tready = (held < 2), m_data_tvalid = (held > 0), held <= 2;
//            in reset (from its second edge) m_data_tvalid = 0 and
//            s_data_tready = 0; s_data_tready rises at the first edge after
//            reset (that edge is not checked).
//   REG = 0: the outputs equal the inputs (wires), latency 0.
// Together these fix the latency (1), the throughput (1 beat per clock when the
// sink is ready), the capacity (2) and the back-pressure timing exactly.
//
// Tests (spec verification plan): full_rate, fill_drain, ready_toggle,
// valid_gaps, random (three seeds), sideband (walking patterns on every field),
// reset_mid (reset while holding 0, 1 and 2 beats). With +VEC_IN=<file> the
// bench instead sends that vector file (random gaps and stalls) and, with
// +VEC_OUT=<file>, writes what the DUT delivered (compared in Python by
// verify_stream.py).
//
// Languages: the DUT may be the SV or the VHDL version (file list of the
// runner, verify_stream.py). Gate level: +define+STR_POSTSYN with
// +define+STR_DUT=<netlist module> (the netlist has no parameters).
//
// Parameters: DW, UW, IW, HAS_KEEP, REG (as the DUT), SEED, N (beats per random
// pass).

`timescale 1ns / 1ps

`ifndef STR_DUT
`define STR_DUT claude_skid_buffer
`endif

module tb_claude_skid_buffer #(
  parameter int unsigned DW       = 16,
  parameter int unsigned UW       = 2,
  parameter int unsigned IW       = 0,
  parameter int unsigned HAS_KEEP = 0,
  parameter int unsigned REG      = 1,
  parameter int unsigned SEED     = 1,
  parameter int unsigned N        = 2000
);

  localparam int unsigned CLK_PERIOD = 10;
  localparam int unsigned CAP        = (REG != 0) ? 2 : 0;  // beats the DUT can hold

  // The first rising edge is a full period after time 0, and rst_n changes at a
  // rising edge like every other input: the netlist (--gls) is constrained for
  // inputs 3 ns after the edge, and SAED90's reset fan-out needs ~7 ns (a
  // falling-edge reset left only 5 ns, 2026-11-29).
  // The clock starts at 0 (an X -> 1 at time 0 would count as a rising edge) and
  // rises first at 35 ns: a gate-level netlist settles from its time-0 X state first
  // (.agents/directed_tests.md, "Write SV testbenches").
  logic clk = 1'b0;
  logic rst_n;
  initial begin : p_clk
    #30;
    forever #(CLK_PERIOD / 2) clk = ~clk;
  end

`include "tasks_stream.sv"

  // src_* (source BFM -> DUT input) and snk_* (DUT output -> sink BFM) are
  // declared by tasks_stream.sv.

`ifdef STR_POSTSYN
  `STR_DUT u_dut (
`else
  claude_skid_buffer #(
    .DW      (DW),
    .UW      (UW),
    .IW      (IW),
    .HAS_KEEP(HAS_KEEP),
    .REG     (REG)
  ) u_dut (
`endif
    .clk          (clk),
    .rst_n        (rst_n),
    .s_data_tvalid(src_tvalid),
    .s_data_tready(src_tready),
    .s_data_tdata (src_tdata),
    .s_data_tlast (src_tlast),
    .s_data_tuser (src_tuser),
    .s_data_tid   (src_tid),
    .s_data_tkeep (src_tkeep),
    .m_data_tvalid(snk_tvalid),
    .m_data_tready(snk_tready),
    .m_data_tdata (snk_tdata),
    .m_data_tlast (snk_tlast),
    .m_data_tuser (snk_tuser),
    .m_data_tid   (snk_tid),
    .m_data_tkeep (snk_tkeep)
  );

  // -------------------------------------------------------------------------
  // Contract monitor
  // -------------------------------------------------------------------------
  int unsigned mon_acc;      // beats accepted at earlier edges
  int unsigned mon_del;      // beats delivered at earlier edges
  int unsigned mon_errors;   // contract violations
  int unsigned mon_cyc;      // clock edges
  int unsigned mon_total;    // beats delivered over the whole run (across resets)
  int unsigned mon_first_acc, mon_first_del, mon_last_del;  // edge numbers (timing test)
  logic        mon_track;    // record mon_first_* / mon_last_del
  logic        mon_rst_q;    // rst_n at the previous edge

  always @(posedge clk) begin : p_monitor
    int unsigned held;
    held = mon_acc - mon_del;
    if (!rst_n) begin
      if (!mon_rst_q && REG != 0 && (snk_tvalid !== 1'b0 || src_tready !== 1'b0)) begin
        $display("FAIL [monitor] t=%0t: in reset m_data_tvalid = %b, s_data_tready = %b",
                 $time, snk_tvalid, src_tready);
        mon_errors = mon_errors + 1;
      end
      mon_acc = 0;
      mon_del = 0;
    end else begin
      if (REG != 0 && mon_rst_q) begin
        if (src_tready !== (held < 2) || snk_tvalid !== (held > 0)) begin
          $display("FAIL [monitor] t=%0t: %0d beats held, s_data_tready = %b, m_data_tvalid = %b",
                   $time, held, src_tready, snk_tvalid);
          mon_errors = mon_errors + 1;
        end
      end
      if (REG == 0 && (src_tready !== snk_tready || snk_tvalid !== src_tvalid ||
                       snk_tdata !== src_tdata || snk_tlast !== src_tlast ||
                       snk_tuser !== ((UW > 0) ? src_tuser : '0) ||
                       snk_tid !== ((IW > 0) ? src_tid : '0) ||
                       snk_tkeep !== ((HAS_KEEP != 0) ? src_tkeep : '0))) begin
        $display("FAIL [monitor] t=%0t: REG = 0 output differs from the input", $time);
        mon_errors = mon_errors + 1;
      end
      if (src_tvalid === 1'b1 && src_tready === 1'b1) begin
        if (mon_track && mon_first_acc == 0) mon_first_acc = mon_cyc;
        mon_acc = mon_acc + 1;
      end
      if (snk_tvalid === 1'b1 && snk_tready === 1'b1) begin
        if (mon_track && mon_first_del == 0) mon_first_del = mon_cyc;
        if (mon_track) mon_last_del = mon_cyc;
        mon_del   = mon_del + 1;
        mon_total = mon_total + 1;
      end
      if (mon_acc - mon_del > CAP || mon_del > mon_acc) begin
        $display("FAIL [monitor] t=%0t: %0d accepted, %0d delivered (capacity %0d)",
                 $time, mon_acc, mon_del, CAP);
        mon_errors = mon_errors + 1;
      end
    end
    mon_rst_q <= rst_n;
    mon_cyc = mon_cyc + 1;
  end

  // -------------------------------------------------------------------------
  // Tests
  // -------------------------------------------------------------------------
  int unsigned base;        // next free beat number after a reset
  int unsigned tests_run;

  task automatic check(input logic cond, input string what);
    if (!cond) begin
      $display("FAIL [tb] t=%0t: %s", $time, what);
      mon_errors = mon_errors + 1;
    end
  endtask

  task automatic set_bfm(input int unsigned gap, input int unsigned stall, input int unsigned mode);
    @(negedge clk);
    src_gap_pct   = gap;
    snk_stall_pct = stall;
    snk_mode      = mode;
  endtask

  task automatic do_reset(input int unsigned cycles);
    @(posedge clk);
    rst_n <= 1'b0;
    repeat (cycles) @(posedge clk);
    @(negedge clk);
    // The beats the DUT held are lost; number the next ones from a fresh base.
    base = src_total + 1000;
    stream_restart(base);
    @(posedge clk);
    rst_n <= 1'b1;
  endtask

  // Sink always ready, no source gaps: one beat per clock, latency REG.
  task automatic test_full_rate();
    int unsigned n;
    n = 200;
    set_bfm(0, 0, 0);
    stream_wait(2);
    @(negedge clk);
    mon_first_acc = 0;
    mon_first_del = 0;
    mon_last_del  = 0;
    mon_track     = 1'b1;
    stream_run(n, 10 * n);
    @(negedge clk);
    mon_track = 1'b0;
    check(mon_last_del - mon_first_del == n - 1, "full_rate: not one beat per clock");
    check(mon_first_del - mon_first_acc == REG, "full_rate: latency is not REG cycles");
    tests_run = tests_run + 1;
  endtask

  // Sink stalls for good: the DUT fills to its capacity, then drains in order.
  task automatic test_fill_drain();
    set_bfm(0, 100, 0);
    src_total = src_total + 10;
    stream_wait(12);
    @(negedge clk);
    check(src_sent - snk_recv == CAP, "fill_drain: DUT did not fill to its capacity");
    check(src_tready === 1'b0, "fill_drain: s_data_tready high while full");
    set_bfm(0, 0, 0);
    stream_run(0, 200);
    tests_run = tests_run + 1;
  endtask

  // m_data_tready toggling every cycle with a continuous source.
  task automatic test_ready_toggle();
    set_bfm(0, 0, 1);
    stream_run(200, 2000);
    tests_run = tests_run + 1;
  endtask

  // Random source gaps, sink always ready.
  task automatic test_valid_gaps();
    set_bfm(50, 0, 0);
    stream_run(300, 3000);
    tests_run = tests_run + 1;
  endtask

  // Random gaps and back-pressure, three seeds.
  task automatic test_random(input int unsigned n);
    int unsigned s;
    for (s = 0; s < 3; s++) begin
      set_bfm(30, 30, 0);
      str_seed = (SEED * 32'h0001_0003 + s * 32'h2545_f491) | 32'h1;
      stream_run(n, 20 * n);
    end
    tests_run = tests_run + 1;
  endtask

  // Walking ones / zeros on every field, mixed gaps and stalls.
  task automatic test_sideband();
    int unsigned w;
    w = DW;
    if (UW > w) w = UW;
    if (IW > w) w = IW;
    set_bfm(20, 20, 0);
    src_mode = 1;
    stream_run(4 * w + 64, 400 * w + 6400);
    src_mode = 0;
    tests_run = tests_run + 1;
  endtask

  // Reset while the DUT holds 0, 1 and 2 beats; then normal traffic.
  task automatic test_reset_mid();
    int unsigned k;
    for (k = 0; k <= 2; k++) begin
      set_bfm(0, 100, 0);
      src_total = src_total + k;
      stream_wait(6);
      @(negedge clk);
      check(src_sent - snk_recv == ((k < CAP) ? k : CAP), "reset_mid: unexpected fill");
      do_reset(3);
      set_bfm(0, 0, 0);
      stream_run(20, 400);
    end
    tests_run = tests_run + 1;
  endtask

  // Vector-file pass: send VEC_IN with random gaps / stalls, write VEC_OUT.
  task automatic test_vectors(input string vin);
    string vout;
    stream_load_vectors(vin);
    if ($value$plusargs("VEC_OUT=%s", vout)) stream_open_out(vout);
    src_mode = 2;
    set_bfm(30, 30, 0);
    stream_run(str_vec_n, 20 * str_vec_n + 100);
    stream_close_out();
    tests_run = tests_run + 1;
  endtask

  initial begin : p_main
    string vin;
    stream_init(SEED);
    mon_acc    = 0;
    mon_del    = 0;
    mon_errors = 0;
    mon_cyc    = 0;
    mon_total  = 0;
    mon_track  = 1'b0;
    mon_rst_q  = 1'b1;  // no edge yet: the first edge in reset is not checked
    tests_run  = 0;
    rst_n      = 1'b0;
    repeat (4) @(posedge clk);
    rst_n <= 1'b1;

    if ($value$plusargs("VEC_IN=%s", vin)) begin
      test_vectors(vin);
    end else begin
      test_full_rate();
      test_fill_drain();
      test_ready_toggle();
      test_valid_gaps();
      test_random(N);
      test_sideband();
      test_reset_mid();
    end
    stream_wait(4);

    $display("[stream] beats %0d, tests %0d, errors %0d", mon_total, tests_run,
             str_errors + mon_errors);
    if (str_errors == 0 && mon_errors == 0) begin
      $display("PASS tb_claude_skid_buffer: DW=%0d UW=%0d IW=%0d HAS_KEEP=%0d REG=%0d",
               DW, UW, IW, HAS_KEEP, REG);
    end else begin
      $display("FAIL tb_claude_skid_buffer: %0d errors", str_errors + mon_errors);
    end
    $finish;
  end

  // Watchdog.
  initial begin : p_watchdog
    #(64'd20_000_000);
    $display("FAIL tb_claude_skid_buffer: watchdog timeout");
    $finish;
  end

endmodule : tb_claude_skid_buffer
