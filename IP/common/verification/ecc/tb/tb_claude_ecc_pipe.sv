// tb_claude_ecc_pipe.sv - SV bench for claude_ecc_pipe (registered enc / dec wrapper), RTL
// and gate-level (+define+CLAUDE_POSTSYN +define+CLAUDE_DUT=<netlist module>).
//
// Every cycle a new word with an error of weight 0, 1 or 2 (random positions) goes in;
// two cycles later the outputs are compared with this bench's own SECDED model (written
// from .agents/IP_SPEC_ecc.md "Code", independent of the RTL): codeword, decoded data,
// single, double. Also: reset clears the outputs, and every codeword bit is flipped once.
// Inputs, reset included, change at the rising edge; the clock starts at 0 and its first
// rising edge is a full period in (gate-level timing, as the stream benches).
// Prints "PASS tb_claude_ecc_pipe: K=<k>" or "FAIL ...".

`timescale 1ns/1ps

// Drive skew: under Verilator a non-blocking drive from a process resumed at a clock edge
// reaches that edge's flops (reference: the shared BFMs' CLAUDE_BFM_DRV); 1 ns there,
// nothing elsewhere.
`ifdef VERILATOR
`define CLAUDE_TB_DRV #1
`else
`define CLAUDE_TB_DRV
`endif


module tb_claude_ecc_pipe;

  parameter int unsigned K = 32;  // data bits

  // Hamming bits R (smallest r with 2**r >= K + r + 1) as a closed form, so this SV file
  // does not need claude_ecc_pkg: with a VHDL DUT only the VHDL package is compiled (one
  // library namespace in ModelSim / VCS).
  localparam int unsigned R = ((K <= 1) ? 2 : (K <= 4) ? 3 : (K <= 11) ? 4 : (K <= 26) ? 5 : (K <= 57) ? 6 : (K <= 120) ? 7 : (K <= 247) ? 8 : (K <= 502) ? 9 : (K <= 1013) ? 10 : (K <= 2036) ? 11 : (K <= 4083) ? 12 : 13);
  localparam int unsigned N = K + R + 1;
  localparam int unsigned CYCLES = 3000;

  logic         clk = 1'b0;
  logic         rst_n;
  logic [K-1:0] data_i;
  logic [N-1:0] err_i;
  logic [N-1:0] code_o;
  logic [K-1:0] data_o;
  logic         single_o;
  logic         double_o;

  // Clock starts at 30 ns, first edge at 35 ns: a gate-level netlist settles from its time-0 X
  // state first (.agents/directed_tests.md, "Write SV testbenches").
  initial begin : p_clk_start
    #30;
    forever #5 clk = ~clk;
  end

`ifdef CLAUDE_POSTSYN
  `CLAUDE_DUT u_dut (
`else
  claude_ecc_pipe #(.K(K)) u_dut (
`endif
    .clk      (clk),
    .rst_n    (rst_n),
    .data_i   (data_i),
    .err_i    (err_i),
    .code_o   (code_o),
    .data_o   (data_o),
    .single_o (single_o),
    .double_o (double_o)
  );

  // ---------------------------------------------------------------------------
  // Reference SECDED model (spec "Code")
  // ---------------------------------------------------------------------------
  function automatic int unsigned pos_of(input int unsigned j);
    int unsigned p;
    p = 2;
    for (int unsigned i = 0; i <= j; i++) begin
      p++;
      if ((p & (p - 1)) == 0) p++;
    end
    pos_of = p;
  endfunction

  function automatic logic [N-1:0] ref_enc(input logic [K-1:0] d);
    logic [R-1:0] c;
    c = '0;
    for (int unsigned j = 0; j < K; j++)
      if (d[j]) c = c ^ R'(pos_of(j));  // bench only: R-bit position
    ref_enc = {(^d) ^ (^c), c, d};
  endfunction

  // {data, single, double}
  function automatic logic [K+1:0] ref_dec(input logic [N-1:0] cw);
    logic [K-1:0] d;
    logic [R-1:0] syn;
    logic         par;
    logic [N-1:0] re;
    d   = cw[K-1:0];
    re  = ref_enc(d);
    syn = cw[K+R-1:K] ^ re[K+R-1:K];
    par = ^cw;
    if (par) begin
      for (int unsigned j = 0; j < K; j++)
        if (pos_of(j) == syn) d[j] = ~d[j];
      ref_dec = {d, 1'b1, 1'b0};
    end else begin
      ref_dec = {d, 1'b0, (syn != '0)};
    end
  endfunction

  // ---------------------------------------------------------------------------
  // Stimulus and checking
  // ---------------------------------------------------------------------------
  logic [31:0]  rng = 32'hC0FF_EE00 ^ K;
  // Words driven at the last three rising edges ([2] is checked at this falling edge).
  logic [K-1:0] d_pipe [3];
  logic [N-1:0] e_pipe [3];
  logic         v_pipe [3];
  int           errors = 0;
  int           checked = 0;
  int           n_single = 0;
  int           n_double = 0;

  function automatic logic [31:0] xs32(input logic [31:0] s);
    logic [31:0] x;
    x = s;
    x = x ^ (x << 13);
    x = x ^ (x >> 17);
    x = x ^ (x << 5);
    xs32 = x;
  endfunction

  task automatic fail(input string what);
    errors++;
    if (errors <= 10) $display("FAIL [tb] %s at %0t", what, $time);
  endtask

  initial begin : p_main
    logic [K-1:0] d;
    logic [N-1:0] e;
    logic [N-1:0] exp_code;
    logic [K+1:0] exp_dec;
    int           kind;
    int           a;
    int           b;
    rst_n  = 1'b0;
    data_i = '0;
    err_i  = '0;
    v_pipe[0] = 1'b0;
    v_pipe[1] = 1'b0;
    v_pipe[2] = 1'b0;
    repeat (3) @(posedge clk);
    @(negedge clk);
    if (code_o !== '0 || data_o !== '0 || single_o !== 1'b0 || double_o !== 1'b0)
      fail("outputs not 0 in reset");
    @(posedge clk);
    `CLAUDE_TB_DRV;
    rst_n <= 1'b1;
    // Inputs change at the rising edge, outputs are checked at the falling edge (no
    // same-edge race: Verilator updates the flops before a bench process woken by the
    // same edge). A word driven at edge k is registered at k + 1, on the outputs after
    // k + 2: checked at the falling edge after k + 2, i.e. two iterations later.
    for (int cyc = 0; cyc < CYCLES + 2; cyc++) begin
      @(posedge clk);
      `CLAUDE_TB_DRV;
      // Next word: the first N cycles flip every codeword bit once, then random weight.
      for (int bb = 0; bb < K; bb += 32) begin
        rng = xs32(rng);
        for (int i = 0; i < 32; i++) if (bb + i < K) d[bb + i] = rng[i];
      end
      e = '0;
      if (cyc < N) begin
        e[cyc] = 1'b1;
      end else begin
        rng  = xs32(rng);
        kind = int'(rng % 3);
        rng  = xs32(rng);
        a    = int'(rng % N);
        rng  = xs32(rng);
        b    = int'(rng % N);
        if (b == a) b = (a + 1) % N;
        if (kind >= 1) e[a] = 1'b1;
        if (kind == 2) e[b] = 1'b1;
      end
      d_pipe[2] = d_pipe[1];
      e_pipe[2] = e_pipe[1];
      v_pipe[2] = v_pipe[1];
      d_pipe[1] = d_pipe[0];
      e_pipe[1] = e_pipe[0];
      v_pipe[1] = v_pipe[0];
      d_pipe[0] = d;
      e_pipe[0] = e;
      v_pipe[0] = (cyc < CYCLES);
      data_i <= d;
      err_i  <= e;
      @(negedge clk);
      if (v_pipe[2]) begin
        exp_code = ref_enc(d_pipe[2]);
        exp_dec  = ref_dec(exp_code ^ e_pipe[2]);
        checked++;
        if (code_o !== exp_code) fail($sformatf("codeword %h exp %h (data %h)", code_o, exp_code, d_pipe[2]));
        if ({data_o, single_o, double_o} !== exp_dec) fail("decode");
        if (single_o === 1'b1) n_single++;
        if (double_o === 1'b1) n_double++;
      end
    end
    $display("[ecc] pipe K=%0d checked %0d words (%0d single, %0d double)", K, checked,
             n_single, n_double);
    if (n_single == 0 || n_double == 0) fail("error classes not exercised");
    if (errors == 0)
      $display("PASS tb_claude_ecc_pipe: K=%0d", K);
    else
      $display("FAIL tb_claude_ecc_pipe: %0d errors", errors);
    $finish;
  end

endmodule : tb_claude_ecc_pipe
