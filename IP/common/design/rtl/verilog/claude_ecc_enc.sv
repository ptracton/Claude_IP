// claude_ecc_enc.sv - SECDED (extended Hamming) encoder (shared component).
//
// Spec: .agents/IP_SPEC_ecc.md. Combinational: no clock, no reset, no flops.
//
// Codeword layout: code_o = {overall parity, check[R-1:0], data[K-1:0]}.
//   Data bit j sits at Hamming position p(j), the (j+1)-th integer >= 3 that is
//   not a power of two. check[i] is the XOR of the data bits whose position has
//   bit i set; the overall parity covers data and check bits (SECDED).
//   All-zero data encodes to the all-zero codeword.
// Bit-identical to sram_ecc_enc (IP/system/sram) for every K the sram uses.
//
// Parameters:
//   K : data bits, 1..4096 (default 32)

module claude_ecc_enc #(  // package functions are called qualified: Yosys rejects a header import
  parameter int unsigned K = 32                    // data bits (1..4096)
) (
  input  logic [K-1:0]                   data_i,   // data to protect
  output logic [K+claude_ecc_pkg::ecc_check_bits(K)-1:0] code_o    // codeword
);

  // -------------------------------------------------------------------------
  // Parameter check (rtl.md 4f)
  // -------------------------------------------------------------------------
  localparam bit KOk = (K >= 1) && (K <= 4096);
  generate
    if (!KOk) begin : g_chk_k
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_k ();        // Quartus has no elaboration $error
`else
      $error("claude_ecc_enc: K = %0d out of range [1, 4096]", K);
`endif
    end
  endgenerate
`ifdef __ICARUS__
  // Icarus 12 ignores elaboration-time $error in generate blocks: check at time 0.
  initial begin : p_chk_icarus
    if (!KOk) $fatal(1, "claude_ecc_enc: K = %0d out of range [1, 4096]", K);
  end
`endif

  localparam int unsigned R = claude_ecc_pkg::ecc_hamming_bits(K);  // Hamming check bits

  // COVER[i*K +: K] = the data bits whose Hamming position has bit i set,
  // computed at elaboration in O(K * R), so no tool runs a search at run time.
  function automatic logic [R*K-1:0] cover_masks();
    logic [R*K-1:0] m;
    int unsigned    pos;
    pos = 2;
    for (int unsigned j = 0; j < K; j++) begin
      pos++;                                    // next position ...
      if ((pos & (pos - 1)) == 0) pos++;        // ... that is not a power of two
      for (int unsigned i = 0; i < R; i++) m[i*K + j] = ((pos >> i) & 1) != 0;
    end
    cover_masks = m;
  endfunction

  localparam logic [R*K-1:0] COVER = cover_masks();  // COVER[i*K +: K]

  genvar i;  // declared apart from the loops: Quartus Lite rejects for (genvar ...)

  logic [R-1:0] check;    // Hamming check bits
  logic         overall;  // overall parity

  // Hamming check bits and overall parity.
  generate
    for (i = 0; i < R; i = i + 1) begin : g_check
      assign check[i] = ^(data_i & COVER[i*K +: K]);
    end
  endgenerate
  assign overall = (^data_i) ^ (^check);

  assign code_o = {overall, check, data_i};

endmodule : claude_ecc_enc
