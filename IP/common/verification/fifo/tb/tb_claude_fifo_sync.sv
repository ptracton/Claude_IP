// tb_claude_fifo_sync.sv - SV bench for claude_fifo_sync (.agents/IP_SPEC_fifo.md), RTL and
// gate level (+define+CLAUDE_POSTSYN +define+CLAUDE_DUT=<netlist module>).
//
// Structure:
//   driver   the tests drive every input with non-blocking assignments at the rising edge
//            (the clock starts at 0, first rising edge a full period in: gate-level timing)
//   monitor  at every rising edge, before the inputs change: compare every output with
//            the reference model, then advance the model by that edge with the inputs
//            that were applied (exactly the RTL's registered behaviour):
//              count, full, empty (FWFT 0: count == 0; FWFT 1: rd_data valid, bounded
//              prefetch latency), almost_full / almost_empty (threshold of the previous
//              cycle), overflow / underflow (sticky), rd_data (FWFT 0: the entry popped
//              RL edges earlier, held; 0 after reset / clr; FWFT 1: the head while not
//              empty, 0 while empty), ecc_corr / ecc_uncorr (one pulse per delivered entry
//              with an injected error: FWFT 0 with the entry's first cycle on rd_data,
//              FWFT 1 in the cycle after the pop), and that ignored inputs are ignored
//              (ecc_inj with ECC_EN = 0, test_mode_i, scan_en_i get random bits)
//   tests    fill_drain, overflow_underflow, simul_full, simul_empty, full_rate (one pop
//            per clock in steady state where the spec promises it), thresholds, latency
//            (write -> not empty, pop -> data, spec "Timing"), ecc (1-bit and 2-bit
//            injection), clr_mid, reset_mid, random (3 seeds x 3 traffic mixes)
// Prints "PASS tb_claude_fifo_sync: ..." or "FAIL ...".
// Own xorshift32 PRNG (Icarus and xsim cannot share $urandom seeding).

`timescale 1ns/1ps

// Drive skew: under Verilator a non-blocking drive from a process resumed at a clock edge
// reaches that edge's flops (reference: the shared BFMs' CLAUDE_BFM_DRV); 1 ns there,
// nothing elsewhere.
`ifdef VERILATOR
`define CLAUDE_TB_DRV #1
`else
`define CLAUDE_TB_DRV
`endif


module tb_claude_fifo_sync;

  parameter int unsigned W         = 16;
  parameter int unsigned DEPTH     = 16;
  parameter int unsigned FWFT      = 0;
  parameter int unsigned MEM_STYLE = 0;
  parameter int unsigned TECH      = 0;
  parameter int unsigned ECC_EN    = 0;

  localparam int unsigned CW     = $clog2(DEPTH + 1);
  localparam int unsigned RL     = 1 + ECC_EN;
  localparam bit          DIRECT = (MEM_STYLE == 0) && (ECC_EN == 0);
  localparam bit          PREF   = (FWFT != 0) && !DIRECT;
  // Spec "Timing": a write into an empty FIFO at edge n is first sampled as not empty at
  // edge n + WLAT (direct paths 1; FWFT prefetch 2 + RL).
  localparam int unsigned WLAT   = PREF ? 2 + RL : 1;
  // Spec "Implementation notes": full rate needs DEPTH >= RL + 3 with the FWFT prefetch,
  // DEPTH >= 2 otherwise.
  localparam bit          FULL_RATE_OK = PREF ? (DEPTH >= RL + 3) : (DEPTH >= 2);

  logic          clk = 1'b0;
  logic          rst_n;
  logic          clr;
  logic          wr_en;
  logic [W-1:0]  wr_data;
  logic          full;
  logic          rd_en;
  logic [W-1:0]  rd_data;
  logic          empty;
  logic [CW-1:0] count;
  logic [CW-1:0] af_thresh;
  logic [CW-1:0] ae_thresh;
  logic          almost_full;
  logic          almost_empty;
  logic          overflow;
  logic          underflow;
  logic [1:0]    ecc_inj;
  logic          ecc_corr;
  logic          ecc_uncorr;
  logic          test_mode_i;
  logic          scan_en_i;

  // Clock starts at 30 ns, first edge at 35 ns: a gate-level netlist settles from its time-0 X
  // state first (.agents/directed_tests.md, "Write SV testbenches").
  initial begin : p_clk_start
    #30;
    forever #5 clk = ~clk;
  end

`ifdef CLAUDE_POSTSYN
  `CLAUDE_DUT u_dut (
`else
  claude_fifo_sync #(
    .W         (W),
    .DEPTH     (DEPTH),
    .FWFT      (FWFT),
    .MEM_STYLE (MEM_STYLE),
    .TECH      (TECH),
    .ECC_EN    (ECC_EN)
  ) u_dut (
`endif
    .clk          (clk),
    .rst_n        (rst_n),
    .clr          (clr),
    .wr_en        (wr_en),
    .wr_data      (wr_data),
    .full         (full),
    .rd_en        (rd_en),
    .rd_data      (rd_data),
    .empty        (empty),
    .count        (count),
    .af_thresh    (af_thresh),
    .ae_thresh    (ae_thresh),
    .almost_full  (almost_full),
    .almost_empty (almost_empty),
    .overflow     (overflow),
    .underflow    (underflow),
    .ecc_inj      (ecc_inj),
    .ecc_corr     (ecc_corr),
    .ecc_uncorr   (ecc_uncorr),
    .test_mode_i  (test_mode_i),
    .scan_en_i    (scan_en_i)
  );

  // ---------------------------------------------------------------------------
  // PRNG
  // ---------------------------------------------------------------------------
  logic [31:0] rng = 32'h9E37_79B9;

  function automatic logic [31:0] xs32(input logic [31:0] s);
    logic [31:0] x;
    x = s;
    x = x ^ (x << 13);
    x = x ^ (x >> 17);
    x = x ^ (x << 5);
    xs32 = x;
  endfunction

  task automatic rnd(output logic [31:0] v);
    rng = xs32(rng);
    v = rng;
  endtask

  task automatic rnd_word(output logic [W-1:0] d);
    logic [31:0] x;
    for (int b = 0; b < W; b += 32) begin
      rnd(x);
      for (int i = 0; i < 32; i++) if (b + i < W) d[b + i] = x[i];
    end
  endtask

  // ---------------------------------------------------------------------------
  // Reference model
  // ---------------------------------------------------------------------------
  int          errors = 0;
  int          n_push = 0;
  int          n_pop  = 0;
  int          n_corr = 0;
  int          n_unc  = 0;
  int          tests  = 0;

  // Queue of entries in the FIFO: data as it will be delivered, and its ECC class
  // (0 none, 1 corrected single, 2 uncorrectable double).
  logic [W-1:0] q_data [$];
  int           q_ecc  [$];
  int           m_size;
  bit           m_ovf, m_unf;
  bit           m_afull, m_aempty;
  logic [1:0]   m_arm;              // armed injection
  // FWFT 0: delivery line; slot 0 is delivered at the current edge.
  logic [W-1:0] dl_data [4];
  int           dl_ecc  [4];
  bit           dl_v    [4];
  logic [W-1:0] m_rd;               // FWFT 0: rd_data expected
  int           m_pulse;            // ECC class expected on ecc_corr / ecc_uncorr now
  int           empty_wait;         // FWFT 1: cycles the model has entries but empty = 1
  bit           in_reset = 1'b1;
  bit           check_on = 1'b0;

  task automatic fail(input string what);
    errors++;
    if (errors <= 12) $display("FAIL [tb] %0t: %s", $time, what);
  endtask

  task automatic model_reset();
    q_data.delete();
    q_ecc.delete();
    m_size  = 0;
    m_ovf   = 1'b0;
    m_unf   = 1'b0;
    m_arm   = 2'b00;
    m_rd    = '0;
    m_pulse = 0;
    for (int i = 0; i < 4; i++) dl_v[i] = 1'b0;
    empty_wait = 0;
  endtask

  // Compare the outputs (state after the previous edge) with the model.
  task automatic check_outputs();
    if (count !== m_size[CW-1:0]) fail($sformatf("count %0d, model %0d", count, m_size));
    if (full !== (m_size == DEPTH)) fail($sformatf("full %b at size %0d", full, m_size));
    if (almost_full !== m_afull) fail($sformatf("almost_full %b, model %b", almost_full, m_afull));
    if (almost_empty !== m_aempty) fail($sformatf("almost_empty %b, model %b", almost_empty,
                                                  m_aempty));
    if (overflow !== m_ovf) fail($sformatf("overflow %b, model %b", overflow, m_ovf));
    if (underflow !== m_unf) fail($sformatf("underflow %b, model %b", underflow, m_unf));
    if (FWFT == 0) begin
      if (empty !== (m_size == 0)) fail($sformatf("empty %b at size %0d", empty, m_size));
      if (rd_data !== m_rd) fail($sformatf("rd_data %h, model %h", rd_data, m_rd));
    end else begin
      if (empty === 1'b0) begin
        if (m_size == 0) fail("not empty, but the model holds nothing");
        else if (rd_data !== q_data[0]) fail($sformatf("head %h, model %h", rd_data, q_data[0]));
      end else if (rd_data !== '0) begin
        fail($sformatf("rd_data %h while empty (must be 0)", rd_data));
      end
      if (empty === 1'b1 && m_size > 0) begin
        empty_wait++;
        if (empty_wait > WLAT) fail($sformatf("entry not visible after %0d cycles", empty_wait));
      end else begin
        empty_wait = 0;
      end
    end
    if (ecc_corr !== (m_pulse == 1)) fail($sformatf("ecc_corr %b, expected %0d", ecc_corr,
                                                     m_pulse == 1));
    if (ecc_uncorr !== (m_pulse == 2)) fail($sformatf("ecc_uncorr %b, expected %0d", ecc_uncorr,
                                                       m_pulse == 2));
    if (ecc_corr === 1'b1) n_corr++;
    if (ecc_uncorr === 1'b1) n_unc++;
  endtask

  // Advance the model by one edge, with the inputs applied before it.
  task automatic model_edge();
    bit           wr_acc, rd_acc;
    logic [W-1:0] wd;
    int           cls;
    m_pulse = 0;
    if (clr === 1'b1) begin
      model_reset();               // in-flight reads dropped, rd_data 0, flags cleared
    end else begin
      wr_acc = (wr_en === 1'b1) && (m_size != DEPTH);
      rd_acc = (rd_en === 1'b1) && (empty === 1'b0);
      if (rd_acc && m_size == 0) begin
        fail("pop accepted while the model holds nothing");
        rd_acc = 1'b0;
      end
      if (wr_en === 1'b1 && full === 1'b1) m_ovf = 1'b1;
      if (rd_en === 1'b1 && empty === 1'b1) m_unf = 1'b1;
      if (rd_acc) begin
        n_pop++;
        if (FWFT == 0) begin
          dl_data[RL - 1] = q_data[0];
          dl_ecc[RL - 1]  = q_ecc[0];
          dl_v[RL - 1]    = 1'b1;
        end else if (ECC_EN != 0) begin
          m_pulse = q_ecc[0];      // FWFT: pulse in the cycle after the pop
        end
        void'(q_data.pop_front());
        void'(q_ecc.pop_front());
        m_size--;
      end
      // FWFT 0 delivery: an entry popped at edge n is on rd_data right after edge
      // n + RL - 1 (slot 0 now), with its ECC pulse in that first cycle.
      if (FWFT == 0) begin
        if (dl_v[0]) begin
          m_rd    = dl_data[0];
          m_pulse = (ECC_EN != 0) ? dl_ecc[0] : 0;
        end
        for (int i = 0; i < 3; i++) begin
          dl_data[i] = dl_data[i + 1];
          dl_ecc[i]  = dl_ecc[i + 1];
          dl_v[i]    = dl_v[i + 1];
        end
        dl_v[3] = 1'b0;
      end
      if (wr_acc) begin
        n_push++;
        wd  = wr_data;
        cls = 0;
        if (ECC_EN != 0) begin
          if (m_arm[1]) begin
            cls = 2;
            wd  = wd ^ ((W >= 2) ? 3 : 1);   // codeword bits 0 and 1 flipped, not corrected
          end else if (m_arm[0]) begin
            cls = 1;                         // codeword bit 0 flipped, corrected
          end
          m_arm = 2'b00;
        end
        q_data.push_back(wd);
        q_ecc.push_back(cls);
        m_size++;
      end
      if (ECC_EN != 0) m_arm = m_arm | ecc_inj;
    end
    m_afull  = (m_size >= af_thresh);
    m_aempty = (m_size <= ae_thresh);
  endtask

  // Monitor, at every falling edge: the outputs show the state after the last rising edge,
  // the inputs what the next rising edge will take. Check, then advance the model by that
  // next edge (no same-edge race with the DUT in any simulator).
  always @(negedge clk) begin : p_monitor
    if (check_on) begin
      if (rst_n !== 1'b1) begin
        model_reset();
        m_afull  = (af_thresh == '0);
        m_aempty = 1'b1;
        in_reset = 1'b1;
      end else begin
        if (!in_reset) check_outputs();
        in_reset = 1'b0;
        model_edge();
      end
    end
  end

  // ---------------------------------------------------------------------------
  // Driver helpers (all inputs change at the rising edge, plus the drive skew)
  // ---------------------------------------------------------------------------
  task automatic step();
    @(posedge clk);
    `CLAUDE_TB_DRV;
  endtask

  // Ends 1 ns after the last edge (after the drive skew), so the caller reads settled
  // outputs and a model that already includes that edge.
  task automatic idle(input int n);
    for (int i = 0; i < n; i++) begin
      step();
      wr_en <= 1'b0;
      rd_en <= 1'b0;
      clr   <= 1'b0;
    end
    #1;
  endtask

  // One cycle of traffic: push / pop with the given probabilities (percent).
  task automatic traffic(input int pw, input int pr);
    logic [31:0] x;
    logic [W-1:0] d;
    step();
    rnd(x);
    wr_en <= (x % 100) < pw;
    rnd(x);
    rd_en <= (x % 100) < pr;
    rnd_word(d);
    wr_data <= d;
    clr <= 1'b0;
    rnd(x);
    // Ignored inputs get random bits (spec: test ports unused; ecc_inj ignored without ECC).
    test_mode_i <= x[0];
    scan_en_i   <= x[1];
    if (ECC_EN == 0) ecc_inj <= x[3:2];
    else ecc_inj <= (x[11:4] == 0) ? 2'b01 : (x[11:4] == 1) ? 2'b10 : 2'b00;
  endtask

  task automatic drain();
    int guard;
    guard = 0;
    do begin
      step();
      wr_en <= 1'b0;
      rd_en <= 1'b1;
      guard++;
      #1;                          // after the monitor has counted this edge
    end while ((m_size != 0 || empty !== 1'b1) && guard < 4 * DEPTH + 20);
    idle(RL + 2);
    if (m_size != 0) fail($sformatf("drain did not empty the FIFO (test %0d, size %0d, empty %b, guard %0d)", tests, m_size, empty, guard));
  endtask

  task automatic do_reset(input int cycles);
    step();
    rst_n <= 1'b0;
    wr_en <= 1'b0;
    rd_en <= 1'b0;
    clr   <= 1'b0;
    repeat (cycles) step();
    rst_n <= 1'b1;
    // Reset values: checked at the falling edge (the DUT is still in reset until the next
    // rising edge).
    @(negedge clk);
    if (count !== '0 || full !== 1'b0 || empty !== 1'b1 || overflow !== 1'b0 ||
        underflow !== 1'b0 || rd_data !== '0 || almost_empty !== 1'b1 ||
        ecc_corr !== 1'b0 || ecc_uncorr !== 1'b0)
      fail("outputs not at their reset values");
  endtask

  // ---------------------------------------------------------------------------
  // Tests
  // ---------------------------------------------------------------------------
  task automatic t_fill_drain();
    tests++;
    for (int i = 0; i < DEPTH + 3; i++) begin
      logic [W-1:0] d;
      step();
      rnd_word(d);
      wr_en   <= 1'b1;
      wr_data <= d;
      rd_en   <= 1'b0;
    end
    idle(2);
    if (m_size != DEPTH || full !== 1'b1) fail("fill_drain: not full after DEPTH + 3 pushes");
    drain();
  endtask

  task automatic t_overflow_underflow();
    tests++;
    step();
    rd_en <= 1'b1;                 // read while empty
    idle(2);
    if (underflow !== 1'b1) fail("underflow not set");
    step();
    clr <= 1'b1;
    idle(2);
    if (underflow !== 1'b0) fail("clr did not clear underflow");
    for (int i = 0; i < DEPTH + 1; i++) begin
      step();
      wr_en   <= 1'b1;
      wr_data <= W'(i);
    end
    idle(2);
    if (overflow !== 1'b1) fail("overflow not set");
    drain();
    step();
    clr <= 1'b1;
    idle(1);
  endtask

  task automatic t_simul_full();
    tests++;
    for (int i = 0; i < DEPTH; i++) begin
      step();
      wr_en   <= 1'b1;
      wr_data <= W'(i + 7);
    end
    idle(RL + 2);
    step();                // full: write and read together -> only the read
    wr_en   <= 1'b1;
    rd_en   <= 1'b1;
    wr_data <= '1;
    idle(1);
    drain();
    step();
    clr <= 1'b1;
    idle(1);
  endtask

  task automatic t_simul_empty();
    tests++;
    step();                // empty: write and read together -> only the write
    wr_en   <= 1'b1;
    rd_en   <= 1'b1;
    wr_data <= W'(5);
    idle(RL + 2);
    if (m_size != 1) fail("simul_empty: the write was not taken alone");
    drain();
    step();
    clr <= 1'b1;
    idle(1);
  endtask

  task automatic t_full_rate();
    int p0;
    tests++;
    // Fill to DEPTH - 1, then push and pop every cycle.
    for (int i = 0; i < DEPTH - 1; i++) begin
      step();
      wr_en   <= 1'b1;
      rd_en   <= 1'b0;
      wr_data <= W'(i);
    end
    idle(RL + 3);
    // Push and pop at every edge E0..E199 (inputs driven there); the pops counted at
    // E21..E200 (read 1 ns after E20 and E200, after the monitor) must be 180.
    for (int i = 0; i < 200; i++) begin
      logic [W-1:0] d;
      step();
      rnd_word(d);
      wr_en   <= 1'b1;
      rd_en   <= 1'b1;
      wr_data <= d;
      if (i == 20) begin
        #1;
        p0 = n_pop;
      end
    end
    step();
    wr_en <= 1'b0;
    rd_en <= 1'b0;
    #1;
    if (FULL_RATE_OK && n_pop - p0 != 180)
      fail($sformatf("full_rate: %0d pops in 180 cycles", n_pop - p0));
    drain();
  endtask

  task automatic t_thresholds();
    tests++;
    for (int t = 0; t <= DEPTH && t < 40; t++) begin
      step();
      af_thresh <= CW'(t);
      ae_thresh <= CW'(DEPTH - t);
      wr_en     <= 1'b1;
      rd_en     <= 1'b0;
      wr_data   <= W'(t);
    end
    idle(2);
    drain();
    step();
    af_thresh <= CW'(DEPTH - 1);
    ae_thresh <= CW'(1);
    idle(2);
  endtask

  task automatic t_latency();
    int n;
    tests++;
    step();
    clr <= 1'b1;
    idle(RL + 2);
    step();
    wr_en   <= 1'b1;
    wr_data <= W'(32'hA5A5_A5A5);
    step();                // the write was taken at the edge just passed (n)
    wr_en <= 1'b0;
    n = 0;
    @(negedge clk);        // state after edge n
    while (empty === 1'b1 && n < 10) begin
      @(negedge clk);
      n++;
    end
    n = n + 1;             // empty first sampled low at edge (write edge) + n
    // n = edges after the write edge at which empty is first sampled low.
    if (n != WLAT) fail($sformatf("latency: empty sampled low %0d edges after the write, spec %0d",
                                  n, WLAT));
    drain();
  endtask

  task automatic t_ecc();
    tests++;
    if (ECC_EN != 0) begin
      for (int k = 0; k < 6; k++) begin
        step();
        ecc_inj <= (k % 2) ? 2'b10 : 2'b01;
        wr_en   <= 1'b0;
        step();
        ecc_inj <= 2'b00;
        wr_en   <= 1'b1;
        wr_data <= W'(32'h1234_5678 + k);
        step();
        wr_en   <= 1'b0;
      end
      drain();
    end
  endtask

  task automatic t_clr_mid();
    tests++;
    for (int i = 0; i < DEPTH / 2 + 1; i++) traffic(90, 10);
    step();
    clr <= 1'b1;
    wr_en <= 1'b1;                 // ignored during clr
    rd_en <= 1'b1;
    idle(RL + 3);
    if (m_size != 0 || empty !== 1'b1) fail("clr_mid: not empty after clr");
  endtask

  task automatic t_reset_mid();
    tests++;
    for (int i = 0; i < DEPTH; i++) traffic(90, 20);
    do_reset(3);
  endtask

  task automatic t_random(input int cycles, input int pw, input int pr);
    tests++;
    for (int i = 0; i < cycles; i++) begin
      traffic(pw, pr);
      if (i % 397 == 396) begin
        logic [31:0] x;
        rnd(x);
        af_thresh <= CW'(x % (DEPTH + 1));
        ae_thresh <= CW'((x >> 8) % (DEPTH + 1));
      end
    end
    idle(1);
    drain();
  endtask

  initial begin : p_main
    rst_n       = 1'b0;
    clr         = 1'b0;
    wr_en       = 1'b0;
    rd_en       = 1'b0;
    wr_data     = '0;
    af_thresh   = CW'(DEPTH - 1);
    ae_thresh   = CW'(1);
    ecc_inj     = 2'b00;
    test_mode_i = 1'b0;
    scan_en_i   = 1'b0;
    model_reset();
    check_on = 1'b1;
    do_reset(4);
    t_fill_drain();
    t_overflow_underflow();
    t_simul_full();
    t_simul_empty();
    t_full_rate();
    t_thresholds();
    t_latency();
    t_ecc();
    t_clr_mid();
    t_reset_mid();
    for (int s = 0; s < 3; s++) begin
      rng = 32'h1357_9BDF + 32'(s) * 32'h0101_0101;
      t_random(1500, 50, 50);
      t_random(1500, 80, 30);
      t_random(1500, 30, 80);
    end
    idle(4);
    $display("[fifo] W=%0d DEPTH=%0d FWFT=%0d MEM_STYLE=%0d ECC_EN=%0d: %0d pushes, %0d pops, %0d tests, ecc corr %0d uncorr %0d",
             W, DEPTH, FWFT, MEM_STYLE, ECC_EN, n_push, n_pop, tests, n_corr, n_unc);
    if (ECC_EN != 0 && (n_corr == 0 || n_unc == 0)) fail("ECC events not exercised");
    if (errors == 0)
      $display("PASS tb_claude_fifo_sync: W=%0d DEPTH=%0d FWFT=%0d MEM_STYLE=%0d ECC_EN=%0d",
               W, DEPTH, FWFT, MEM_STYLE, ECC_EN);
    else
      $display("FAIL tb_claude_fifo_sync: %0d errors", errors);
    $finish;
  end

  // Watchdog.
  initial begin : p_watchdog
    #(64'd200_000_000);
    $display("FAIL tb_claude_fifo_sync: watchdog timeout");
    $finish;
  end

endmodule : tb_claude_fifo_sync
