// fifo_tb_common.svh - Shared native-side driver, helpers and test sequence of the
// tb_fifo_sync_<proto> benches (spec .agents/IP_SPEC_fifo.md v1.3, "Verification plan",
// bus versions).
//
// Included inside each tb_fifo_sync_<proto> module, after its DUT and its model instance,
// before its bus driver. The bench drives its bus and monitors it; the reference model of the
// FIFO register IP (register map, FIFO contents, native side, per-cycle checks) is the
// behavioral model design/behavioral/fifo_model.sv, instance u_model (its header: interface
// and model timing). This file holds what is common to the four protocols: the native-side
// driver, the helpers the tests use (verification/tests/) and the test sequence.
//
// Required in the including module:
//   parameters DATA_W, DEPTH, BUS_SIDE, FWFT, MEM_STYLE, ECC_EN, HAS_DMA
//   logic clk, rst_n; the DUT's native, side-band, DMA and DFT signals by their port names
//   (fifo_wr_en ... scan_en_i), the inputs driven by this file; fifo_model u_model
// Tasks the bench provides:
//   drv_bus_reset()      bus master outputs to idle
//   drv_write(a, d, s)   issue a write to word address a; returns when the next transfer
//                        may start
//   drv_read(a)          issue a read of word a; same
//   drv_flush()          wait until no transfer is outstanding
// The bench monitor calls, at each sample point (smp_ev) out of reset, in this order:
//   u_model.sb_wr(acc_cyc, a, d, s, err)  for a write completing in this cycle
//   u_model.sb_rd(acc_cyc, a, d, err)     for a read completing in this cycle
//   u_model.sb_cycle()                    last, once per cycle (native side, checks)
// with acc_cyc the cycle (value of cyc) in which the bridge raised the regfile's wr_en /
// rd_en for that transfer (idle_o checks). A bench whose read response can come later than
// the cycle after rd_en (AXI4-Lite with RREADY back-pressure) calls u_model.sb_rd_snap() in
// the rd_en cycle.
// Register values that change with the FIFO (STATUS, LEVEL, IRQ_STATUS, ...) are checked
// in the settled state (chk_settled(): native side held, SETTLE quiet cycles).

`include "fifo_model_defs.svh"

// ---------------------------------------------------------------------------
// Bench state
// ---------------------------------------------------------------------------
int          fails = 0;
int unsigned rng_state = 32'h1234_5678;
int unsigned nrng_state = 32'h0BAD_5EED;                       // native driver's generator
string       cur_test = "none";
int unsigned cyc = 0;                                          // rising edges since start
int unsigned gap_max = 0;                                      // bus idle cycles 0..gap_max
int unsigned bp_max = 0;                                       // response back-pressure

int unsigned acc_cyc = 0;                                      // set by the bench monitor

// Native-side driver
bit          nat_hold = 1'b1;                                  // driver stops
int unsigned nat_rate = 0;                                     // % of cycles with an access
bit          nat_respect = 1'b1;                               // only access when allowed
bit          nat_force_wr = 1'b0;                              // one native push now
bit          nat_force_rd = 1'b0;                              // one native pop now
logic [DATA_W-1:0] nat_force_data = '0;

// ---------------------------------------------------------------------------
// Utilities
// ---------------------------------------------------------------------------
function automatic int unsigned xorshift(int unsigned x);
  x = x ^ (x << 13);
  x = x ^ (x >> 17);
  x = x ^ (x << 5);
  return x;
endfunction

function automatic int unsigned rnd();
  rng_state = xorshift(rng_state);
  return rng_state;
endfunction

function automatic int unsigned rnd_range(int unsigned n);       // 0 .. n
  return (n == 0) ? 0 : rnd() % (n + 1);
endfunction

function automatic logic [DATA_W-1:0] rnd_data();
  logic [63:0] d;
  d = {rnd(), rnd()};
  return d[DATA_W-1:0];
endfunction

function automatic int unsigned nrnd();
  nrng_state = xorshift(nrng_state);
  return nrng_state;
endfunction

task automatic fail(string msg);
  fails++;
  if (fails <= 20)
    $display("FAIL [%s] %s at %0t", cur_test, msg, $time);
endtask

int fails_at_start = 0;

// Mismatches of the bench and of the model together
function automatic int n_fails();
  return fails + u_model.fails;
endfunction

task automatic t_begin(string name);
  cur_test = name;
  u_model.cur_test = name;
  fails_at_start = n_fails();
  $display("=== %s ===", name);
endtask

task automatic t_end();
  if (n_fails() == fails_at_start) $display("--- %s: ok", cur_test);
  else $display("--- %s: %0d errors", cur_test, n_fails() - fails_at_start);
endtask

task automatic chk32(string what, logic [31:0] got, logic [31:0] exp);
  if (got !== exp)
    fail($sformatf("%s: got %h, expected %h", what, got, exp));
endtask

task automatic chkd(string what, logic [DATA_W-1:0] got, logic [DATA_W-1:0] exp);
  if (got !== exp)
    fail($sformatf("%s: got %h, expected %h", what, got, exp));
endtask

// Drive / sample at posedge + 3 ns (the synthesis IO_DELAY, as the if_err benches)
// Output sample point, 6 ns after the rising edge: the SDC lets outputs settle until
// period - IO_DELAY (40 % output budget, synthesis/designcompiler/synth.tcl), and the
// drivers change inputs 3 ns after the edge (step). The falling edge (5 ns) sampled too
// early for the SDF gate-level runs (SAED90 HRESP at 5.4 ns, 2026-12-10).
event smp_ev;
always @(posedge clk) begin #6; -> smp_ev; end

task automatic step();
  @(posedge clk); #3;
endtask

task automatic steps(int unsigned n);
  repeat (n) step();
endtask

always @(posedge clk) cyc <= cyc + 1;

// Native driver: at posedge + 3 ns, random accesses at nat_rate %, never while held;
// with nat_respect only when the flag allows it (else also refused accesses).
initial begin : p_native
  fifo_wr_en = 1'b0; fifo_wr_data = '0; fifo_rd_en = 1'b0;
  forever begin
    step();
    if (nat_force_wr || nat_force_rd) begin       // one access requested by a test
      fifo_wr_en   = nat_force_wr;
      fifo_wr_data = nat_force_data;
      fifo_rd_en   = nat_force_rd;
      nat_force_wr = 1'b0;
      nat_force_rd = 1'b0;
    end else if (rst_n !== 1'b1 || nat_hold || (nrnd() % 100) >= nat_rate) begin
      fifo_wr_en = 1'b0;
      fifo_rd_en = 1'b0;
      if (BUS_SIDE != 2) fifo_wr_data = DATA_W'({nrnd(), nrnd()});  // ignored input
    end else begin
      if (BUS_SIDE == 2) begin
        fifo_wr_en   = !nat_respect || (fifo_full !== 1'b1);
        fifo_wr_data = DATA_W'({nrnd(), nrnd()});
      end else begin
        fifo_wr_en   = 1'(nrnd());                                   // ignored input
        fifo_wr_data = DATA_W'({nrnd(), nrnd()});
      end
      if (BUS_SIDE == 1) fifo_rd_en = !nat_respect || (fifo_empty !== 1'b1);
      else fifo_rd_en = 1'(nrnd());                                    // ignored input
    end
  end
end

// Hold the native side and let accesses in flight complete.
task automatic native_hold();
  nat_hold = 1'b1;
  steps(2 + RL);                                 // incl. the delivery of the last pop
endtask

task automatic native_run(int unsigned rate, bit respect);
  nat_rate    = rate;
  nat_respect = respect;
  nat_hold    = 1'b0;
endtask

// ---------------------------------------------------------------------------
// Helpers for the tests
// ---------------------------------------------------------------------------
task automatic do_reset();
  step();
  rst_n = 1'b0;
  drv_bus_reset();
  steps(3);
  u_model.m_reset();
  rst_n = 1'b1;
  u_model.clr_act();
  u_model.mark_act(cyc - 1);                             // this cycle is the first quiet one
  step();
endtask

task automatic wr32(int unsigned a, logic [31:0] v);
  drv_write(a, DATA_W'(v), '1);
endtask

task automatic rd_now(int unsigned a, output logic [DATA_W-1:0] d);
  drv_read(a);
  drv_flush();
  d = u_model.last_rd;
endtask

// Read a register and compare [31:0] (the scoreboard has checked the response).
task automatic rd_chk(int unsigned a, logic [31:0] exp, string what);
  drv_read(a);
  drv_flush();
  chk32(what, u_model.last_rd[31:0], exp);
endtask

// Push from the bus (BUS_SIDE 0 / 1); holds the native reader when the outcome would
// depend on the cycle of a native pop.
task automatic bus_push(logic [DATA_W-1:0] d);
  if (BUS_SIDE == 1 && !nat_hold && u_model.m_n() + 2 >= DEPTH) begin
    native_hold();
    drv_write(A_DATA, d, '1);
    drv_flush();
    nat_hold = 1'b0;
  end else begin
    drv_write(A_DATA, d, '1);
  end
endtask

// Pop from the bus (BUS_SIDE 0 / 2): waits until the head is old enough; with an empty
// model, holds the native writer first (a refused pop).
task automatic bus_pop();
  int unsigned n;
  drv_flush();
  if (u_model.m_n() == 0 && BUS_SIDE == 2 && !nat_hold) begin
    native_hold();
    if (u_model.m_n() == 0) begin
      drv_read(A_DATA);                          // refused
      drv_flush();
      nat_hold = 1'b0;
      return;
    end
    nat_hold = 1'b0;
  end
  n = 0;
  while (u_model.m_n() != 0 && !u_model.head_ready() && n < 20) begin
    step();
    n++;
  end
  drv_read(A_DATA);
endtask

// One native access, whatever the flags say (refused when full / empty).
task automatic native_push(logic [DATA_W-1:0] d);
  nat_force_data = d;
  nat_force_wr = 1'b1;
  wait (nat_force_wr == 1'b0);
  step();
endtask

task automatic native_pop();
  nat_force_rd = 1'b1;
  wait (nat_force_rd == 1'b0);
  step();
endtask

// Settled state: native side held, quiet cycles, then every register and pin that
// follows the FIFO against the model.
task automatic chk_settled(string what);
  logic [DATA_W-1:0] d;
  bit was_held;
  was_held = nat_hold;
  drv_flush();
  native_hold();
  steps(SETTLE);
  chk32({what, ": fifo_full"}, 32'(fifo_full), 32'(u_model.m_n() == DEPTH));
  chk32({what, ": fifo_empty"}, 32'(fifo_empty), 32'(u_model.m_n() == 0));
  chk32({what, ": irq_o"}, 32'(irq_o), 32'(|(u_model.m_irq_status() & u_model.m_irq_en)));
  chk32({what, ": dma_tx_req_o"}, 32'(dma_tx_req_o), 32'(u_model.m_tx_req()));
  chk32({what, ": dma_rx_req_o"}, 32'(dma_rx_req_o), 32'(u_model.m_rx_req()));
  rd_chk(A_STATUS, u_model.m_status(), {what, ": STATUS"});
  rd_chk(A_LEVEL, 32'(u_model.m_n()), {what, ": LEVEL"});
  rd_chk(A_IRQ_STATUS, {25'd0, u_model.m_irq_status()}, {what, ": IRQ_STATUS"});
  rd_chk(A_IRQ_OVF, {25'd0, u_model.m_irq_ovf}, {what, ": IRQ_OVF"});
  rd_chk(A_ECC_CNT, {u_model.m_uncorr, u_model.m_corr}, {what, ": ECC_CNT"});
  rd_chk(A_STD_STAT, {28'd0, u_model.m_reg_err, 3'b000}, {what, ": STD_STAT"});
  rd_chk(A_DMA_STAT, (HAS_DMA != 0) ? {16'(u_model.m_n()), 14'd0, u_model.m_dma_stat} : 32'd0,
         {what, ": DMA_STAT"});
  rd_now(A_PEEK, d);           // checked by the scoreboard
  if (!was_held) nat_hold = 1'b0;
endtask

task automatic report_counters();
  u_model.report_counters();
endtask


// ---------------------------------------------------------------------------
// Test sequence (tests in verification/tests/, included by the bench)
// ---------------------------------------------------------------------------
task automatic run_all_tests();
  u_model.m_reset();
  test_reset();
  test_rw();
  test_access_err();
  test_strobe();
  test_back2back();
  test_fill_drain();
  test_thresholds();
  test_clear_soft();
  test_peek_freeze();
  if (ECC_EN != 0) test_ecc();
  test_native();
  test_irq();
  test_idle();
  if (HAS_DMA != 0) test_dma();
  for (int s = 1; s <= 3; s++) test_random(s, 400);
  test_reset_mid();
  report_counters();
endtask
