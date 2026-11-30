// sys_tests.sv — Protocol-neutral part of the master-adapter system test.
//
// `include-d inside tb_sys_<proto> after its declarations:
//
//   BFM M0 ─ mem_* ─► claude_<proto>_mst_if ─┐                    ┌─ S0 claude_<proto>_mem_if ─► claude_mem_model (boot ROM region)
//                                            ├─► bus_matrix_<proto> ┼─ S1 ...                     ─► claude_mem_model (SRAM, 128 KiB)
//   BFM M1 ─ mem_* ─► claude_<proto>_mst_if ─┘  (default config)   ├─ S2 ...                     ─► claude_mem_model (error range)
//                                                                   └─ S3 ...                     ─► claude_mem_model
//
// Spec: .agents/IP_SPEC_mem_bus.md, "Initiator side", verification plan ("System test").
// The bus_matrix runs in its signed-off default configuration (bus_matrix_pkg: 2 masters,
// 4 slaves); the address map below is that configuration.
//
// The including module provides: clk, rst_n, CLK_PERIOD, the per-master mem_* arrays
//   mem_req[NM], mem_gnt[NM], mem_we[NM], mem_addr[NM], mem_be[NM], mem_wdata[NM],
//   mem_prot[NM], mem_rvalid[NM], mem_rdata[NM], mem_err[NM],
// and the four memory models g_s[j].u_mem (claude_mem_model, BASE / SIZE as below).
//
// Tests (each master, then both at once; zero-wait memories, then random delays):
//   test_rw_lanes(m)     words / halfwords / bytes on every lane, every write-strobe pattern,
//                        back to back, SRAM base and last word; checked through the bus and
//                        through the model's backdoor
//   test_both_sram       both masters on the SRAM at once (M0 even words, M1 odd words)
//   test_both_split      each master on a different slave at the same time
//   test_errors          unmapped addresses (bus_matrix decode error) and the S2 error range
//                        reach mem_err on the right master only; the next transfer is OKAY
//   test_random          constrained-random traffic from both masters across all four slaves
//                        (sizes, lanes, sparse strobes, 5 % error addresses), against the
//                        reference memory; minimum count and a size x lane x master x slave
//                        coverage report, every bin required
//
// Simulation only; no classes, queues or associative arrays.
// Every fork branch is a named block (begin : g_fork_<n>): Vivado xsim 2023.2 (xelab --O0)
// crashes its kernel in iki_vlog_create_fork_invocation on unnamed branches here (2026-11-29).

  localparam int unsigned NM    = 2;
  localparam int unsigned NS    = 4;
  localparam int unsigned StrbW = 4;           // DATA_W = 32 (bus_matrix default)

  // Default bus_matrix map (bus_matrix_pkg) and the size of each slave's model. Functions,
  // not unpacked-array localparams with '{...} (Icarus-safe benches, directed_tests.md).
  function automatic logic [31:0] S_BASE(input int j);
    case (j)
      0: S_BASE = 32'h0000_0000;  1: S_BASE = 32'h2000_0000;
      2: S_BASE = 32'h4000_0000;  default: S_BASE = 32'h6000_0000;
    endcase
  endfunction
  function automatic logic [31:0] S_MASK(input int j);
    case (j)
      0: S_MASK = 32'hFFFF_0000;  1: S_MASK = 32'hFFFE_0000;
      2: S_MASK = 32'hFFFF_0000;  default: S_MASK = 32'hF000_0000;
    endcase
  endfunction
  function automatic int unsigned S_SIZE(input int j);
    S_SIZE = (j == 1) ? 128 * 1024 : 64 * 1024;
  endfunction
  localparam int unsigned RefWords    = 32 * 1024;                  // largest model, in words
  localparam logic [31:0] S2_ERR_LO   = 32'h4000_8000;              // S2 error range (upper half)
  localparam logic [31:0] S2_ERR_HI   = 32'h4000_FFFF;
  // Unmapped addresses (bus_matrix decode error).
  localparam int unsigned NUnmapped = 4;
  function automatic logic [31:0] UNMAPPED(input int unsigned u);
    case (u)
      0: UNMAPPED = 32'h1000_0000;  1: UNMAPPED = 32'h2002_0000;
      2: UNMAPPED = 32'h4001_0000;  default: UNMAPPED = 32'h7000_0000;
    endcase
  endfunction

  // Drive point: IN_DELAY after the rising edge (the adapters' input delay, as mst_if_tests.sv).
  localparam real IN_DELAY = 0.3 * CLK_PERIOD;   // ns (timescale 1ns / 1ps)
  event drv;
  always @(posedge clk) begin : p_drv
    #(IN_DELAY);
    -> drv;
  end

  logic [31:0] ref_mem [NS][RefWords];         // reference memory per slave
  int unsigned n_fail     = 0;
  int unsigned n_xfers [NM];                   // completed requests per master
  int unsigned n_errs  [NM];                   // mem_err responses per master
  int unsigned n_viol     = 0;                 // mem_* target-rule violations
  int unsigned max_idle   = 0;
  int unsigned cov [NM][NS][7];                // master x slave x (size, lane) bin
  int unsigned cov_sparse [NM][NS];            // sparse write patterns
  int unsigned overlap_same  = 0;              // cycles with both masters waiting on one slave
  int unsigned overlap_split = 0;              // ... on two different slaves
  int          cur_slave [NM];                 // slave of each master's outstanding request (-1: none)

  // ---------------------------------------------------------------------------
  // Address map helpers
  // ---------------------------------------------------------------------------
  function automatic int slave_of(logic [31:0] a);
    for (int j = 0; j < NS; j++)
      if ((a & S_MASK(j)) == S_BASE(j)) return j;
    return -1;
  endfunction

  function automatic logic err_expected(logic [31:0] a);
    int j;
    j = slave_of(a);
    if (j < 0) return 1'b1;                                  // decode error
    if (a - S_BASE(j) >= S_SIZE(j)) return 1'b1;             // outside the model
    if (j == 2 && a >= S2_ERR_LO && a <= S2_ERR_HI) return 1'b1;
    return 1'b0;
  endfunction

  function automatic int unsigned ref_idx(logic [31:0] a);
    return ((a - S_BASE(slave_of(a))) >> 2) % RefWords;
  endfunction

  // (size, lane) bin: 0-3 bytes, 4-5 halfwords, 6 word.
  function automatic int unsigned lane_bin(logic [StrbW-1:0] be);
    case (be)
      4'b0001: return 0;  4'b0010: return 1;  4'b0100: return 2;  4'b1000: return 3;
      4'b0011: return 4;  4'b1100: return 5;
      default: return 6;
    endcase
  endfunction

  function automatic logic be_aligned(logic [StrbW-1:0] be);
    return be == 4'b0001 || be == 4'b0010 || be == 4'b0100 || be == 4'b1000 ||
           be == 4'b0011 || be == 4'b1100 || be == 4'b1111;
  endfunction

  function automatic logic [31:0] lane_addr(logic [31:0] word, logic [StrbW-1:0] be);
    for (int b = 0; b < StrbW; b++) if (be[b]) return word + b;   // rule 6: lowest lane
    return word;
  endfunction

  // ---------------------------------------------------------------------------
  // mem_* target rules on each master adapter (as mst_if_tests.sv, per master)
  // ---------------------------------------------------------------------------
  logic pending [NM];
  always @(posedge clk) begin : p_rules
    if (!rst_n) begin
      for (int m = 0; m < NM; m++) pending[m] <= 1'b0;
    end else begin
      for (int m = 0; m < NM; m++) begin
        if (mem_rvalid[m] && !pending[m]) begin
          $display("ERROR [sys] M%0d: mem_rvalid without an outstanding request (%0t)", m, $time);
          n_viol++;
        end
        if (mem_req[m] && mem_gnt[m] && pending[m] && !mem_rvalid[m]) begin
          $display("ERROR [sys] M%0d: request accepted while one is outstanding (%0t)", m, $time);
          n_viol++;
        end
        if (mem_req[m] && mem_gnt[m]) pending[m] <= 1'b1;
        else if (mem_rvalid[m])       pending[m] <= 1'b0;
      end
      if (pending[0] && pending[1] && cur_slave[0] >= 0) begin
        if (cur_slave[0] == cur_slave[1]) overlap_same++;
        else if (cur_slave[1] >= 0)       overlap_split++;
      end
    end
  end

  // ---------------------------------------------------------------------------
  // BFM: one transfer on master m (drives at `drv`, samples on the rising edge)
  // ---------------------------------------------------------------------------
  task automatic bfm_idle(input int m);
    mem_req[m]   = 1'b0;
    mem_we[m]    = 1'b0;
    mem_addr[m]  = '0;
    mem_be[m]    = '0;
    mem_wdata[m] = '0;
    mem_prot[m]  = 3'b000;
  endtask

  task automatic xfer(input int m, input logic we, input logic [31:0] addr,
                      input logic [StrbW-1:0] be, input logic [31:0] wdata,
                      output logic [31:0] rdata, output logic err);
    int unsigned n;
    repeat ($urandom_range(max_idle, 0)) @(drv);
    @(drv);
    mem_req[m]   = 1'b1;
    mem_we[m]    = we;
    mem_addr[m]  = addr;
    mem_be[m]    = be;
    mem_wdata[m] = wdata;
    cur_slave[m] = slave_of(addr);
    n = 0;
    do begin
      @(posedge clk);
      n++;
    end while (!mem_gnt[m] && n < 1000);
    @(drv);
    bfm_idle(m);
    n = 0;
    while (!mem_rvalid[m] && n < 1000) begin
      @(posedge clk);
      n++;
    end
    if (!mem_rvalid[m]) begin
      $display("FAIL [sys] M%0d: no response to %s 0x%08h", m, we ? "WR" : "RD", addr);
      n_fail++;
      err   = 1'b1;
      rdata = 'x;
    end else begin
      err   = mem_err[m];
      rdata = mem_rdata[m];
    end
    cur_slave[m] = -1;
    n_xfers[m]++;
    if (err) n_errs[m]++;
  endtask

  // Write / read with the expected error and the reference memory.
  task automatic do_write(input int m, input logic [31:0] word, input logic [StrbW-1:0] be,
                          input logic [31:0] data);
    logic [31:0] rd;
    logic        err, exp;
    logic [31:0] a;
    a   = lane_addr(word, be);
    exp = err_expected(word);
    xfer(m, 1'b1, a, be, data, rd, err);
    if (err !== exp) begin
      $display("FAIL [sys] M%0d: write 0x%08h be %b: err %b, expected %b", m, a, be, err, exp);
      n_fail++;
    end
    if (!exp) begin
      for (int b = 0; b < StrbW; b++)
        if (be[b]) ref_mem[slave_of(word)][ref_idx(word)][8*b +: 8] = data[8*b +: 8];
      if (be_aligned(be)) cov[m][slave_of(word)][lane_bin(be)]++;
      else                cov_sparse[m][slave_of(word)]++;
    end
  endtask

  task automatic do_read(input int m, input logic [31:0] word, input logic [StrbW-1:0] be);
    logic [31:0] rd;
    logic        err, exp;
    logic [31:0] a, e;
    a   = lane_addr(word, be);
    exp = err_expected(word);
    xfer(m, 1'b0, a, be, '0, rd, err);
    if (err !== exp) begin
      $display("FAIL [sys] M%0d: read 0x%08h be %b: err %b, expected %b", m, a, be, err, exp);
      n_fail++;
    end
    if (!exp) begin
      e = ref_mem[slave_of(word)][ref_idx(word)];
      for (int b = 0; b < StrbW; b++)
        if (be[b] && rd[8*b +: 8] !== e[8*b +: 8]) begin
          $display("FAIL [sys] M%0d: read 0x%08h lane %0d: 0x%02h, expected 0x%02h", m, a, b,
                   rd[8*b +: 8], e[8*b +: 8]);
          n_fail++;
        end
      cov[m][slave_of(word)][lane_bin(be)]++;
    end
  endtask

  // Backdoor check of one reference word against the slave's model.
  task automatic check_backdoor(input logic [31:0] word);
    logic [31:0] got;
    int j;
    j = slave_of(word);
    case (j)
      0: got = g_s[0].u_mem.peek(word);
      1: got = g_s[1].u_mem.peek(word);
      2: got = g_s[2].u_mem.peek(word);
      default: got = g_s[3].u_mem.peek(word);
    endcase
    if (got !== ref_mem[j][ref_idx(word)]) begin
      $display("FAIL [sys] backdoor 0x%08h: 0x%08h, expected 0x%08h", word, got,
               ref_mem[j][ref_idx(word)]);
      n_fail++;
    end
  endtask

  function automatic logic [StrbW-1:0] be_of(int unsigned k);   // bins 0..6 as byte enables
    case (k)
      0: return 4'b0001; 1: return 4'b0010; 2: return 4'b0100; 3: return 4'b1000;
      4: return 4'b0011; 5: return 4'b1100; default: return 4'b1111;
    endcase
  endfunction

  // Word index of master m in a slave (M0 even words, M1 odd words: no shared word).
  function automatic logic [31:0] word_of(int m, int j, int unsigned i);
    int unsigned words;
    words = S_SIZE(j) / StrbW;
    if (j == 2) words = words / 2;                          // S2: below its error range
    return S_BASE(j) + (((2 * i + m) % words) << 2);
  endfunction

  // ---------------------------------------------------------------------------
  // Tests
  // ---------------------------------------------------------------------------
  task automatic test_rw_lanes(input int m);
    logic [31:0] w;
    int unsigned i0;
    i0 = 8;
    // Full words at the SRAM's first and last word of this master, back to back.
    do_write(m, word_of(m, 1, 0), 4'b1111, $urandom());
    do_write(m, word_of(m, 1, S_SIZE(1) / 8 - 1), 4'b1111, $urandom());
    do_read (m, word_of(m, 1, 0), 4'b1111);
    do_read (m, word_of(m, 1, S_SIZE(1) / 8 - 1), 4'b1111);
    // Every size and lane, then every strobe pattern, read back as a whole word.
    for (int k = 0; k < 7; k++) begin
      w = word_of(m, 1, i0 + k);
      do_write(m, w, 4'b1111, $urandom());
      do_write(m, w, be_of(k), $urandom());
      do_read (m, w, be_of(k));
      do_read (m, w, 4'b1111);
      check_backdoor(w);
    end
    for (int p = 1; p < 16; p++) begin
      w = word_of(m, 1, i0 + 16 + p);
      do_write(m, w, 4'(p), $urandom());
      do_read (m, w, 4'b1111);
      check_backdoor(w);
    end
    $display("[sys] test_rw_lanes M%0d done", m);
  endtask

  task automatic test_both_sram();
    int unsigned s0;
    s0 = overlap_same;
    fork
      begin : g_fork_0
        for (int i = 0; i < 64; i++) do_write(0, word_of(0, 1, 100 + i), 4'b1111, $urandom());
      end
      begin : g_fork_1
        for (int i = 0; i < 64; i++) do_write(1, word_of(1, 1, 100 + i), 4'b1111, $urandom());
      end
    join
    fork
      begin : g_fork_2
        for (int i = 0; i < 64; i++) do_read(0, word_of(0, 1, 100 + i), 4'b1111);
      end
      begin : g_fork_3
        for (int i = 0; i < 64; i++) do_read(1, word_of(1, 1, 100 + i), 4'b1111);
      end
    join
    for (int i = 0; i < 64; i++) begin
      check_backdoor(word_of(0, 1, 100 + i));
      check_backdoor(word_of(1, 1, 100 + i));
    end
    if (overlap_same == s0) begin
      $display("FAIL [sys] test_both_sram: the masters never waited on the SRAM together");
      n_fail++;
    end
    $display("[sys] test_both_sram done (%0d cycles both on the SRAM)", overlap_same - s0);
  endtask

  task automatic test_both_split();
    int unsigned s0;
    s0 = overlap_split;
    fork
      begin : g_fork_4
        for (int i = 0; i < 48; i++) begin
          do_write(0, word_of(0, 0, 200 + i), 4'b1111, $urandom());
          do_read (0, word_of(0, 0, 200 + i), 4'b1111);
        end
      end
      begin : g_fork_5
        for (int i = 0; i < 48; i++) begin
          do_write(1, word_of(1, 3, 200 + i), 4'b1111, $urandom());
          do_read (1, word_of(1, 3, 200 + i), 4'b1111);
        end
      end
    join
    if (overlap_split == s0) begin
      $display("FAIL [sys] test_both_split: the masters were never on two slaves at once");
      n_fail++;
    end
    $display("[sys] test_both_split done (%0d cycles on two slaves at once)", overlap_split - s0);
  endtask

  task automatic test_errors();
    int unsigned e0 [NM];
    for (int m = 0; m < NM; m++) e0[m] = n_errs[m];
    // M0: every unmapped address, read and write; M1 meanwhile only legal traffic.
    fork
      begin : g_fork_6
        for (int u = 0; u < NUnmapped; u++) begin
          do_write(0, UNMAPPED(u), 4'b1111, $urandom());
          do_read (0, UNMAPPED(u), 4'b1111);
          do_read (0, word_of(0, 1, 300 + u), 4'b1111);            // next transfer OKAY
        end
      end
      begin : g_fork_7
        for (int i = 0; i < 24; i++) do_read(1, word_of(1, 1, 300 + i), 4'b1111);
      end
    join
    if (n_errs[0] - e0[0] != 2 * NUnmapped || n_errs[1] != e0[1]) begin
      $display("FAIL [sys] test_errors: decode errors M0 %0d (expected %0d), M1 %0d (expected 0)",
               n_errs[0] - e0[0], 2 * NUnmapped, n_errs[1] - e0[1]);
      n_fail++;
    end
    // M1: the S2 error range; M0 meanwhile only legal traffic.
    for (int m = 0; m < NM; m++) e0[m] = n_errs[m];
    fork
      begin : g_fork_8
        for (int i = 0; i < 4; i++) begin
          do_write(1, S2_ERR_LO + 4 * i, 4'b1111, $urandom());
          do_read (1, S2_ERR_HI - 3 - 4 * i, 4'b1111);
          do_read (1, word_of(1, 2, 10 + i), 4'b1111);             // next transfer OKAY
        end
      end
      begin : g_fork_9
        for (int i = 0; i < 24; i++) do_read(0, word_of(0, 2, 10 + i), 4'b1111);
      end
    join
    if (n_errs[1] - e0[1] != 8 || n_errs[0] != e0[0]) begin
      $display("FAIL [sys] test_errors: S2 errors M1 %0d (expected 8), M0 %0d (expected 0)",
               n_errs[1] - e0[1], n_errs[0] - e0[0]);
      n_fail++;
    end
    $display("[sys] test_errors done");
  endtask

  // One master's random traffic.
  task automatic random_traffic(input int m, input int unsigned n);
    logic [31:0] w;
    logic [StrbW-1:0] be;
    int unsigned r, j;
    for (int unsigned i = 0; i < n; i++) begin
      r = $urandom_range(99, 0);
      if (r < 3) begin
        w = UNMAPPED($urandom_range(NUnmapped - 1, 0));
      end else if (r < 5) begin
        w = S2_ERR_LO + ($urandom_range(255, 0) << 2);
      end else begin
        j = $urandom_range(NS - 1, 0);
        w = word_of(m, j, $urandom_range(2047, 0));
      end
      if ($urandom_range(1, 0)) begin
        if ($urandom_range(3, 0) == 0) be = 4'($urandom_range(15, 1));   // any pattern
        else                           be = be_of($urandom_range(6, 0));
        do_write(m, w, be, $urandom());
      end else begin
        do_read(m, w, be_of($urandom_range(6, 0)));
      end
    end
  endtask

  task automatic test_random(input int unsigned n);
    int unsigned missing;
    fork
      begin : g_fork_10
        random_traffic(0, n);
      end
      begin : g_fork_11
        random_traffic(1, n);
      end
    join
    missing = 0;
    for (int m = 0; m < NM; m++)
      for (int j = 0; j < NS; j++) begin
        for (int k = 0; k < 7; k++) if (cov[m][j][k] == 0) missing++;
        if (cov_sparse[m][j] == 0) missing++;
      end
    $display("[sys] coverage (size/lane bins per master and slave; sparse writes last):");
    for (int m = 0; m < NM; m++)
      for (int j = 0; j < NS; j++)
        $display("[sys]   M%0d S%0d: %4d %4d %4d %4d | %4d %4d | %4d | sparse %4d", m, j,
                 cov[m][j][0], cov[m][j][1], cov[m][j][2], cov[m][j][3],
                 cov[m][j][4], cov[m][j][5], cov[m][j][6], cov_sparse[m][j]);
    if (missing != 0) begin
      $display("FAIL [sys] test_random: %0d coverage bins never hit", missing);
      n_fail++;
    end
    $display("[sys] test_random done (%0d transfers per master)", n);
  endtask

  // Fill the boot ROM region (backdoor and reference) with a pattern.
  task automatic preload_rom();
    for (int unsigned i = 0; i < S_SIZE(0) / StrbW; i++) begin
      g_s[0].u_mem.poke(S_BASE(0) + 4 * i, 32'hB007_0000 + i, 4'b1111);
      ref_mem[0][i % RefWords] = 32'hB007_0000 + i;
    end
  endtask

  task automatic set_delays(input int unsigned gnt, input int unsigned rsp);
    g_s[0].u_mem.max_gnt_delay = gnt; g_s[0].u_mem.max_rsp_delay = rsp;
    g_s[1].u_mem.max_gnt_delay = gnt; g_s[1].u_mem.max_rsp_delay = rsp;
    g_s[2].u_mem.max_gnt_delay = gnt; g_s[2].u_mem.max_rsp_delay = rsp;
    g_s[3].u_mem.max_gnt_delay = gnt; g_s[3].u_mem.max_rsp_delay = rsp;
  endtask

  task automatic run_system(input string top, input int unsigned n_random);
    for (int j = 0; j < NS; j++)
      for (int i = 0; i < RefWords; i++) ref_mem[j][i] = '0;
    for (int m = 0; m < NM; m++) begin
      bfm_idle(m);
      n_xfers[m]   = 0;
      n_errs[m]    = 0;
      cur_slave[m] = -1;
      for (int j = 0; j < NS; j++) begin
        for (int k = 0; k < 7; k++) cov[m][j][k] = 0;
        cov_sparse[m][j] = 0;
      end
    end
    rst_n = 1'b0;
    // After time 0: each model clears its memory to INIT in an initial block of its own,
    // which a simulator may run after this one (VCS does), undoing a time-0 preload.
    @(drv);
    g_s[2].u_mem.err_lo = S2_ERR_LO;
    g_s[2].u_mem.err_hi = S2_ERR_HI;
    preload_rom();
    repeat (5) @(drv);
    rst_n = 1'b1;
    repeat (2) @(drv);

    // Zero-wait memories, no idle cycles.
    set_delays(0, 0);
    max_idle = 0;
    test_rw_lanes(0);
    test_rw_lanes(1);
    test_both_sram();
    test_both_split();
    test_errors();
    // ROM region contents through both masters.
    for (int i = 0; i < 16; i++) begin
      do_read(0, S_BASE(0) + 8 * i, 4'b1111);
      do_read(1, S_BASE(0) + 8 * i + 4, 4'b1111);
    end

    // Random grant / response delays and idle cycles.
    set_delays(3, 4);
    max_idle = 3;
    test_both_sram();
    test_errors();
    test_random(n_random);

    repeat (10) @(posedge clk);
    $display("[sys] transfers M0 %0d, M1 %0d; errors M0 %0d, M1 %0d; overlap same %0d, split %0d",
             n_xfers[0], n_xfers[1], n_errs[0], n_errs[1], overlap_same, overlap_split);
    if (n_fail == 0 && n_viol == 0)
      $display("PASS %s", top);
    else
      $display("FAIL %s: %0d test failures, %0d mem_* violations", top, n_fail, n_viol);
    $finish;
  endtask
