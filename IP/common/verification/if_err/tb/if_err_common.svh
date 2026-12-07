// if_err_common.svh - Shared scoreboard and tests of the claude_<proto>_if_err benches.
//
// Included inside each tb_claude_<proto>_if_err module (spec .agents/IP_SPEC_if_err.md,
// "Verification plan"). The bench drives its bus, monitors it, and calls the scoreboard; this
// file holds what is common to the four protocols: the address map, the shadow of the regfile
// model, the response / data prediction, the enable-count checks and the tests.
//
// Required in the including module:
//   parameters DATA_W, ADDR_W
//   logic clk, rst_n                      bench clock and active-low reset (drives the model)
//   logic [2*(2**ADDR_W)-1:0] map_v       address map, drives claude_regfile_model.map_i
//   logic err_en_v                        drives claude_regfile_model.err_en
//   int unsigned n_wr, n_rd               claude_regfile_model counters
//   int unsigned n_wr_bad, n_rd_bad, proto_errors
// Tasks the bench provides:
//   drv_bus_reset()      bus master outputs to idle (called with rst_n low)
//   drv_write(a, d, s)   issue a write to word a; returns when the next transfer may start
//   drv_read(a)          issue a read of word a; same
//   drv_flush()          wait until no transfer is outstanding
//   proto_reset_mid()    start an error access, assert rst_n while its error response is
//                        pending, release; leaves the bench out of reset and idle; checks the
//                        bus outputs are idle in reset
// The bench monitor calls, at each falling edge out of reset:
//   sb_cycle()                              first, once per cycle (enable-count invariant)
//   sb_check(we, a, wdata, strb, rdata, err) for each transfer completing in this cycle
//
// Drivers read gap_max (random idle cycles 0..gap_max before a transfer) and bp_max (random
// response back-pressure 0..bp_max cycles, where the protocol has it), and rnd() for both.

localparam int unsigned WORDS = 2 ** ADDR_W;
localparam int unsigned STRB_W = DATA_W / 8;

localparam logic [1:0] MAP_RW = 2'b00;
localparam logic [1:0] MAP_RO = 2'b01;
localparam logic [1:0] MAP_WO = 2'b10;
localparam logic [1:0] MAP_UN = 2'b11;

int          fails = 0;
int unsigned rng_state = 32'h1234_5678;
int unsigned gap_max = 0;
int unsigned bp_max = 0;
logic [DATA_W-1:0] shadow [WORDS];
int unsigned done_w = 0, done_r = 0;      // transfers completed since reset
bit          err_seen = 1'b0;             // an error response since reset (old / new compare off)
string       cur_test = "none";
// coverage-style counters (reported; the bench requires each to be non-zero)
int unsigned c_ok_w = 0, c_ok_r = 0, c_err_w = 0, c_err_r = 0, c_bad_off = 0, c_cmp = 0;

// xorshift32 (same generator as the VHDL benches)
function automatic int unsigned rnd();
  int unsigned x;
  x = rng_state;
  x = x ^ (x << 13);
  x = x ^ (x >> 17);
  x = x ^ (x << 5);
  rng_state = x;
  return x;
endfunction

function automatic int unsigned rnd_range(int unsigned n); // 0 .. n
  return (n == 0) ? 0 : rnd() % (n + 1);
endfunction

function automatic logic [DATA_W-1:0] rnd_data();
  // Filled in whole 32-bit words, then cut to DATA_W: a part-select that runs past
  // the vector (d[0 +: 32] with DATA_W 8 / 16) is written by VCS, but Xcelium
  // leaves the whole target X.
  logic [((DATA_W + 31) / 32) * 32 - 1:0] d;
  for (int i = 0; i < DATA_W; i += 32)
    d[i +: 32] = rnd();
  return d[DATA_W-1:0];
endfunction

function automatic logic [DATA_W-1:0] init_word(int unsigned a);
  logic [DATA_W-1:0] w;
  for (int b = 0; b < STRB_W; b++)
    w[8*b +: 8] = 8'((37 * a + 101 * b + 90) % 256);
  return w;
endfunction

function automatic logic [1:0] map_get(int unsigned a);
  return map_v[2*a +: 2];
endfunction

function automatic bit bad_wr(logic [1:0] m);
  return (m == MAP_RO) || (m == MAP_UN);
endfunction

function automatic bit bad_rd(logic [1:0] m);
  return (m == MAP_WO) || (m == MAP_UN);
endfunction

function automatic string resp_str(logic e);
  return (e === 1'b1) ? "ERROR" : (e === 1'b0) ? "OKAY" : "X";
endfunction

task automatic fail(string msg);
  fails++;
  if (fails <= 20)
    $display("FAIL [%s] %s at %0t", cur_test, msg, $time);
endtask

// ---------------------------------------------------------------------------
// Scoreboard
// ---------------------------------------------------------------------------
// Enable-count invariant, before this cycle's completions are counted: every completed
// transfer had its enable (n >= done) and at most one more transfer per direction is in
// flight (n <= done + 1).
task automatic sb_cycle();
  if (n_wr < done_w || n_wr > done_w + 1)
    fail($sformatf("wr_en count %0d for %0d completed writes", n_wr, done_w));
  if (n_rd < done_r || n_rd > done_r + 1)
    fail($sformatf("rd_en count %0d for %0d completed reads", n_rd, done_r));
endtask

task automatic sb_check(input bit we, input int unsigned a, input logic [DATA_W-1:0] wdata,
                        input logic [STRB_W-1:0] strb, input logic [DATA_W-1:0] rdata,
                        input logic err);
  logic [1:0]        m;
  bit                bad;
  logic              exp_err;
  logic [DATA_W-1:0] exp_d;
  m = map_get(a);
  if (we) begin
    done_w++;
    bad = bad_wr(m);
    exp_err = err_en_v & bad;
    if (err !== exp_err)
      fail($sformatf("write word %0d (map %b, err_en %b): response %s, expected %s", a, m,
                     err_en_v, resp_str(err), resp_str(exp_err)));
    if (!bad)
      for (int b = 0; b < STRB_W; b++)
        if (strb[b]) shadow[a][8*b +: 8] = wdata[8*b +: 8];
    if (bad && !err_en_v) c_bad_off++;
    else if (bad) c_err_w++;
    else c_ok_w++;
  end else begin
    done_r++;
    bad = bad_rd(m);
    exp_err = err_en_v & bad;
    exp_d = bad ? '0 : shadow[a];
    if (err !== exp_err)
      fail($sformatf("read word %0d (map %b, err_en %b): response %s, expected %s", a, m,
                     err_en_v, resp_str(err), resp_str(exp_err)));
    if (rdata !== exp_d)
      fail($sformatf("read word %0d (map %b): data %h, expected %h", a, m, rdata, exp_d));
    if (bad && !err_en_v) c_bad_off++;
    else if (bad) c_err_r++;
    else c_ok_r++;
  end
endtask

// ---------------------------------------------------------------------------
// Reset, map and flush helpers
// ---------------------------------------------------------------------------
task automatic sb_reset_state();
  for (int a = 0; a < WORDS; a++)
    shadow[a] = init_word(a);
  done_w   = 0;
  done_r   = 0;
  err_seen = 1'b0;
endtask

task automatic do_reset();
  @(posedge clk); #3;                  // posedge + IO_DELAY, as step()
  rst_n = 1'b0;
  drv_bus_reset();
  repeat (3) @(posedge clk);
  sb_reset_state();
  #3 rst_n = 1'b1;
  @(posedge clk); #3;
endtask

task automatic flush_check();
  drv_flush();
  repeat (2) @(posedge clk);
  #1;
  if (n_wr != done_w || n_rd != done_r)
    fail($sformatf("idle: %0d wr_en / %0d rd_en for %0d writes / %0d reads", n_wr, n_rd,
                   done_w, done_r));
endtask

task automatic map_all(logic [1:0] m);       // only when flushed
  for (int a = 0; a < WORDS; a++)
    map_v[2*a +: 2] = m;
endtask

task automatic map_random();
  for (int a = 0; a < WORDS; a++)
    map_v[2*a +: 2] = 2'(rnd());
endtask

function automatic logic [STRB_W-1:0] full_strb();
  return '1;
endfunction

// ---------------------------------------------------------------------------
// Tests (spec table)
// ---------------------------------------------------------------------------
task automatic test_okay_rw();
  cur_test = "okay_rw";
  do_reset();
  map_all(MAP_RW); err_en_v = 1'b1; gap_max = 0; bp_max = 0;
  for (int a = 0; a < WORDS; a++) drv_read(a);              // reset values
  for (int a = 0; a < WORDS; a++) drv_write(a, rnd_data(), full_strb());
  for (int a = 0; a < WORDS; a++) drv_read(a);
  // every strobe pattern on the first and last word
  for (int s = 0; s < (1 << STRB_W); s++) begin
    drv_write(0, rnd_data(), STRB_W'(s));
    drv_read(0);
    drv_write(WORDS - 1, rnd_data(), STRB_W'(s));
    drv_read(WORDS - 1);
  end
  flush_check();
endtask

// One error class on every other word (the rest RW): write, read, then make everything RW
// and read back, so the effect (or no effect) of the writes is visible.
task automatic test_err_class(string name, logic [1:0] m);
  cur_test = name;
  do_reset();
  err_en_v = 1'b1; gap_max = 1; bp_max = 1;
  map_all(MAP_RW);
  for (int a = 1; a < WORDS; a += 2) map_v[2*a +: 2] = m;
  for (int a = 0; a < WORDS; a++) drv_read(a);
  for (int a = 0; a < WORDS; a++) drv_write(a, rnd_data(), full_strb());
  for (int a = 0; a < WORDS; a++) drv_read(a);
  flush_check();
  map_all(MAP_RW);
  for (int a = 0; a < WORDS; a++) drv_read(a);
  flush_check();
endtask

task automatic test_err_en_off();
  cur_test = "err_en_off";
  do_reset();
  err_en_v = 1'b0; gap_max = 1; bp_max = 1;
  for (int a = 0; a < WORDS; a++) map_v[2*a +: 2] = 2'(a);   // RW, RO, WO, UN, ...
  for (int a = 0; a < WORDS; a++) drv_write(a, rnd_data(), full_strb());
  for (int a = 0; a < WORDS; a++) drv_read(a);
  flush_check();
  map_all(MAP_RW);
  for (int a = 0; a < WORDS; a++) drv_read(a);
  flush_check();
  err_en_v = 1'b1;
endtask

// Back to back (no idle cycle): every ordered pair of {OKAY write, error write, OKAY read,
// error read}, then again with response back-pressure. Word 0 is RW, the last word unmapped.
task automatic test_b2b();
  int unsigned w_ok, w_bad;
  cur_test = "b2b";
  do_reset();
  err_en_v = 1'b1; gap_max = 0; bp_max = 0;
  map_all(MAP_RW);
  w_ok = 0; w_bad = WORDS - 1;
  map_v[2*w_bad +: 2] = MAP_UN;
  for (int k = 0; k < 2; k++) begin          // k = 1: with back-pressure
    bp_max = k;
    for (int i = 0; i < 4; i++)
      for (int j = 0; j < 4; j++)
        for (int n = 0; n < 2; n++) begin
          automatic int kind = (n == 0) ? i : j;
          case (kind)
            0: drv_write(w_ok, rnd_data(), full_strb());
            1: drv_write(w_bad, rnd_data(), full_strb());
            2: drv_read(w_ok);
            default: drv_read(w_bad);
          endcase
        end
  end
  flush_check();
endtask

task automatic test_random(int unsigned seed, int unsigned n);
  cur_test = $sformatf("random seed %0d", seed);
  rng_state = 32'h9E37_79B9 ^ (seed * 32'h0101_0101);
  do_reset();
  err_en_v = (seed % 3) != 0;
  gap_max = seed % 4; bp_max = (seed + 1) % 4;
  map_random();
  for (int i = 0; i < n; i++) begin
    int unsigned a;
    a = rnd() % WORDS;
    if (rnd() % 2) drv_write(a, rnd_data(), STRB_W'(rnd()));
    else drv_read(a);
    if (i % 100 == 99) begin               // new map now and then
      flush_check();
      map_random();
    end
  end
  flush_check();
  err_en_v = 1'b1;
endtask

task automatic test_reset_mid();
  cur_test = "reset_mid";
  do_reset();
  err_en_v = 1'b1; gap_max = 0; bp_max = 2;
  map_all(MAP_UN);
  proto_reset_mid();
  sb_reset_state();
  // the bridge works normally after the reset
  map_all(MAP_RW);
  drv_write(0, rnd_data(), full_strb());
  drv_read(0);
  map_all(MAP_UN);
  drv_read(0);
  flush_check();
endtask

task automatic run_all_tests();
  int unsigned n_rand;
  sb_reset_state();
  n_rand = (WORDS > 64) ? 600 : 300;
  test_okay_rw();
  test_err_class("err_unmapped", MAP_UN);
  test_err_class("err_ro", MAP_RO);
  test_err_class("err_wo", MAP_WO);
  test_err_en_off();
  test_b2b();
  for (int s = 1; s <= 4; s++) test_random(s, n_rand);
  test_reset_mid();
  if (proto_errors != 0)
    fail($sformatf("%0d regfile access-bus violations reported by claude_regfile_model",
                   proto_errors));
  if (c_ok_w == 0 || c_ok_r == 0 || c_err_w == 0 || c_err_r == 0 || c_bad_off == 0 ||
      c_cmp == 0)
    fail($sformatf("coverage hole: ok_w %0d ok_r %0d err_w %0d err_r %0d bad_off %0d cmp %0d",
                   c_ok_w, c_ok_r, c_err_w, c_err_r, c_bad_off, c_cmp));
  $display("INFO ok_w %0d ok_r %0d err_w %0d err_r %0d bad_off %0d compared cycles %0d",
           c_ok_w, c_ok_r, c_err_w, c_err_r, c_bad_off, c_cmp);
endtask
