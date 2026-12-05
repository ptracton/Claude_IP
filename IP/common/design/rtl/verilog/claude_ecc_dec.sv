// claude_ecc_dec.sv - SECDED (extended Hamming) decoder (shared component).
//
// Spec: .agents/IP_SPEC_ecc.md. Combinational: no clock, no reset, no flops.
//
// Input layout as produced by claude_ecc_enc: {overall, check[R-1:0], data[K-1:0]}.
//   syndrome = recomputed check XOR stored check
//   parity   = XOR of every codeword bit (0 for a valid codeword)
//   parity = 0, syndrome = 0   no error
//   parity = 1                 single error, corrected (the data bit whose
//                              position equals the syndrome is flipped back; a
//                              flipped check or parity bit leaves data intact)
//   parity = 0, syndrome != 0  double error: uncorrectable, data passed unchanged
// Bit-identical to sram_ecc_dec (IP/system/sram) for every K the sram uses.
//
// Parameters:
//   K : data bits, 1..4096 (default 32)

module claude_ecc_dec #(  // package functions are called qualified: Yosys rejects a header import
  parameter int unsigned K = 32                    // data bits (1..4096)
) (
  input  logic [K+claude_ecc_pkg::ecc_check_bits(K)-1:0] code_i,   // stored codeword
  output logic [K-1:0]                   data_o,   // corrected data
  output logic                           single_o, // a single error was corrected
  output logic                           double_o  // uncorrectable (double) error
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
      $error("claude_ecc_dec: K = %0d out of range [1, 4096]", K);
`endif
    end
  endgenerate
`ifdef __ICARUS__
  // Icarus 12 ignores elaboration-time $error in generate blocks: check at time 0.
  initial begin : p_chk_icarus
    if (!KOk) $fatal(1, "claude_ecc_dec: K = %0d out of range [1, 4096]", K);
  end
`endif

  localparam int unsigned R = claude_ecc_pkg::ecc_hamming_bits(K);  // Hamming check bits

  // POS[j*R +: R] = Hamming position of data bit j, computed at elaboration.
  function automatic logic [K*R-1:0] data_positions();
    logic [K*R-1:0] p;
    int unsigned    pos;
    pos = 2;
    for (int unsigned j = 0; j < K; j++) begin
      pos++;                                    // next position ...
      if ((pos & (pos - 1)) == 0) pos++;        // ... that is not a power of two
      for (int unsigned i = 0; i < R; i++) p[j*R + i] = ((pos >> i) & 1) != 0;
    end
    data_positions = p;
  endfunction

  // COVER[i*K +: K] = data bits whose position has bit i set. Recomputed rather
  // than read from POS: some tools reject a localparam indexed by a loop
  // variable inside a constant function.
  function automatic logic [R*K-1:0] cover_masks();
    logic [R*K-1:0] m;
    int unsigned    pos;
    pos = 2;
    for (int unsigned j = 0; j < K; j++) begin
      pos++;
      if ((pos & (pos - 1)) == 0) pos++;
      for (int unsigned i = 0; i < R; i++) m[i*K + j] = ((pos >> i) & 1) != 0;
    end
    cover_masks = m;
  endfunction

  localparam logic [K*R-1:0] POS   = data_positions();  // POS[j*R +: R]
  localparam logic [R*K-1:0] COVER = cover_masks();     // COVER[i*K +: K]

  genvar i, j;  // declared apart from the loops: Quartus Lite rejects for (genvar ...)

  logic [K-1:0] data;          // stored data bits
  logic [R-1:0] stored_check;  // stored check bits
  logic [R-1:0] syndrome;      // recomputed XOR stored check bits
  logic         parity;        // XOR of the whole codeword

  assign data         = code_i[K-1:0];
  assign stored_check = code_i[K+R-1:K];

  // Syndrome and overall parity.
  generate
    for (i = 0; i < R; i = i + 1) begin : g_syn
      assign syndrome[i] = stored_check[i] ^ (^(data & COVER[i*K +: K]));
    end
  endgenerate
  assign parity = ^code_i;

  // Single-bit correction: flip the data bit whose position equals the syndrome.
  generate
    for (j = 0; j < K; j = j + 1) begin : g_fix
      assign data_o[j] = data[j] ^ (parity && (syndrome == POS[j*R +: R]));
    end
  endgenerate

  assign single_o = parity;
  assign double_o = !parity && (syndrome != '0);

endmodule : claude_ecc_dec
