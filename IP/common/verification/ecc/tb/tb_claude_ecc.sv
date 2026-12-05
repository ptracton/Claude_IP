// tb_claude_ecc.sv - SV bench for claude_ecc_enc / claude_ecc_dec (.agents/IP_SPEC_ecc.md).
//
// DUT: encoder -> codeword XOR error mask -> decoder (both cells, SV or VHDL).
// Tests (spec "Verification"):
//   clean       corner data (0, all ones, 0101.., 1010.., one-hot) and random words, no
//               error: data back, no flag
//   single      every codeword bit flipped (data, check, parity), 4 words: data
//               corrected, single only
//   double      every pair of bits (K <= 32) or 600 random pairs: data unchanged, double only
//   zero        all-zero data encodes to the all-zero codeword
//   sram_equiv  K <= 128: every check above also compares encoder / decoder outputs with
//               sram_ecc_enc / sram_ecc_dec (IP/system/sram), bit-exact
//   golden      +GOLDEN=<file> (claude_ecc.py): every line's codeword, decoded data and
//               flags match the Python model
// Prints "PASS tb_claude_ecc: K=<k> ..." or "FAIL ...".
//
// Own xorshift32 PRNG (Icarus and xsim cannot share $urandom seeding).

`timescale 1ns/1ps

module tb_claude_ecc;

  parameter int unsigned K = 32;  // data bits

  // Hamming bits R (smallest r with 2**r >= K + r + 1) as a closed form, so this SV file
  // does not need claude_ecc_pkg: with a VHDL DUT only the VHDL package is compiled (one
  // library namespace in ModelSim / VCS).
  localparam int unsigned CB      = 1 + ((K <= 1) ? 2 : (K <= 4) ? 3 : (K <= 11) ? 4 : (K <= 26) ? 5 : (K <= 57) ? 6 : (K <= 120) ? 7 : (K <= 247) ? 8 : (K <= 502) ? 9 : (K <= 1013) ? 10 : (K <= 2036) ? 11 : (K <= 4083) ? 12 : 13);
  localparam int unsigned N       = K + CB;                // codeword bits
  localparam bit          SRAM_EQ = (K <= 128);            // compare with the sram cells

  logic [K-1:0] data;
  logic [N-1:0] err;
  logic [N-1:0] code;
  logic [N-1:0] code_bad;
  logic [K-1:0] dec_data;
  logic         dec_single;
  logic         dec_double;

  assign code_bad = code ^ err;

  claude_ecc_enc #(.K(K)) u_enc (
    .data_i (data),
    .code_o (code)
  );

  claude_ecc_dec #(.K(K)) u_dec (
    .code_i   (code_bad),
    .data_o   (dec_data),
    .single_o (dec_single),
    .double_o (dec_double)
  );

  // Reference: the sram's cells, same stimulus.
  logic [N-1:0] ref_code;
  logic [K-1:0] ref_data;
  logic         ref_single;
  logic         ref_double;

  generate
    if (SRAM_EQ) begin : g_sram
      sram_ecc_enc #(.K(K)) u_ref_enc (
        .data_i (data),
        .code_o (ref_code)
      );
      sram_ecc_dec #(.K(K)) u_ref_dec (
        .code_i   (code_bad),
        .data_o   (ref_data),
        .single_o (ref_single),
        .double_o (ref_double)
      );
    end else begin : g_no_sram
      assign ref_code   = code;
      assign ref_data   = dec_data;
      assign ref_single = dec_single;
      assign ref_double = dec_double;
    end
  endgenerate

  int          errors;
  int          checks;
  int          tests;
  logic [31:0] rng;

  function automatic logic [31:0] xs32(input logic [31:0] s);
    logic [31:0] x;
    x = s;
    x = x ^ (x << 13);
    x = x ^ (x >> 17);
    x = x ^ (x << 5);
    xs32 = x;
  endfunction

  task automatic rand_data(output logic [K-1:0] d);
    for (int b = 0; b < K; b += 32) begin
      rng = xs32(rng);
      for (int i = 0; i < 32; i++) if (b + i < K) d[b + i] = rng[i];
    end
  endtask

  task automatic rand_bit(output int p);
    rng = xs32(rng);
    p = int'(rng % N);
  endtask

  task automatic fail(input string what);
    errors++;
    if (errors <= 10) $display("FAIL [tb] %s (data %h err %h)", what, data, err);
  endtask

  // Expected weight: 0 = clean, 1 = single, 2 = double.
  task automatic check(input int weight);
    #1;
    checks++;
    case (weight)
      0: if (dec_data !== data || dec_single || dec_double) fail("clean decode");
      1: if (dec_data !== data || !dec_single || dec_double) fail("single not corrected");
      default:
        if (dec_data !== (data ^ err[K-1:0]) || dec_single || !dec_double)
          fail("double not flagged / data changed");
    endcase
    if (SRAM_EQ && (code !== ref_code || dec_data !== ref_data ||
                    dec_single !== ref_single || dec_double !== ref_double))
      fail("differs from sram_ecc_enc / sram_ecc_dec");
  endtask

  task automatic t_clean();
    tests++;
    err = '0;
    data = '0;  check(0);
    data = '1;  check(0);
    for (int i = 0; i < K; i++) data[i] = i[0];   check(0);
    for (int i = 0; i < K; i++) data[i] = !i[0];  check(0);
    for (int j = 0; j < K; j++) begin
      data = '0;
      data[j] = 1'b1;
      check(0);
      data = '1;
      data[j] = 1'b0;
      check(0);
    end
    for (int r = 0; r < 200; r++) begin
      rand_data(data);
      check(0);
    end
  endtask

  task automatic t_single();
    tests++;
    for (int w = 0; w < 4; w++) begin
      if (w == 0) data = '0; else rand_data(data);
      for (int i = 0; i < N; i++) begin
        err = '0;
        err[i] = 1'b1;
        check(1);
      end
    end
  endtask

  task automatic t_double();
    int a;
    int b;
    tests++;
    rand_data(data);
    if (K <= 32) begin
      for (int i = 0; i < N; i++) begin
        for (int j = i + 1; j < N; j++) begin
          err = '0;
          err[i] = 1'b1;
          err[j] = 1'b1;
          check(2);
        end
      end
    end else begin
      for (int r = 0; r < 600; r++) begin
        if (r % 50 == 0) rand_data(data);
        rand_bit(a);
        rand_bit(b);
        if (a == b) b = (a + 1) % N;
        err = '0;
        err[a] = 1'b1;
        err[b] = 1'b1;
        check(2);
      end
    end
  endtask

  task automatic t_zero();
    tests++;
    data = '0;
    err  = '0;
    #1;
    if (code !== '0) fail("all-zero data does not give the all-zero codeword");
  endtask

  // Golden pass: every line of the claude_ecc.py vector file. No continue / return and
  // no $fgets into a string (Icarus 12): lines go through a reg buffer (8192
  // characters: K = 4096 needs about 4120).
  task automatic t_golden(input string path);
    int                fd;
    int                n;
    int                lines;
    string             line;
    logic [8*8192-1:0] line_r;
    logic [N-1:0]      g_code;
    logic [K-1:0]      g_data;
    int                g_s;
    int                g_d;
    tests++;
    lines = 0;
    fd = $fopen(path, "r");
    if (fd == 0) begin
      fail({"cannot open golden file ", path});
    end else begin
      while ($fgets(line_r, fd) > 0) begin
        line = string'(line_r);
        if (line.len() > 2 && line[0] != "#") begin
          n = $sscanf(line, "%h %h %h %h %d %d", data, err, g_code, g_data, g_s, g_d);
          if (n != 6) begin
            fail({"golden line not understood: ", line});
          end else begin
            lines++;
            #1;
            if (code !== g_code) fail("golden: codeword differs from claude_ecc.py");
            if (dec_data !== g_data || dec_single !== g_s[0] || dec_double !== g_d[0])
              fail("golden: decode differs from claude_ecc.py");
          end
        end
      end
      $fclose(fd);
    end
    $display("[ecc] golden lines %0d", lines);
    if (lines == 0) fail("golden: no vectors read");
  endtask

  string golden;

  initial begin : p_main
    errors = 0;
    checks = 0;
    tests  = 0;
    rng    = 32'h1234_5678 ^ K;
    data   = '0;
    err    = '0;
    t_zero();
    t_clean();
    t_single();
    t_double();
    if ($value$plusargs("GOLDEN=%s", golden)) t_golden(golden);
    $display("[ecc] K=%0d check bits %0d, %0d checks, %0d tests, sram compare %0d",
             K, CB, checks, tests, SRAM_EQ);
    if (errors == 0)
      $display("PASS tb_claude_ecc: K=%0d", K);
    else
      $display("FAIL tb_claude_ecc: %0d errors", errors);
    $finish;
  end

endmodule : tb_claude_ecc
