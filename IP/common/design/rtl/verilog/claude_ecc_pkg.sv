// claude_ecc_pkg.sv - SECDED (extended Hamming) sizing functions (shared component).
//
// Spec: .agents/IP_SPEC_ecc.md. Used by claude_ecc_enc / claude_ecc_dec and by
// every block that sizes a protected word (claude_fifo_sync with ECC_EN = 1).
//
//   ecc_hamming_bits(k) : r, the smallest value with 2**r >= k + r + 1
//   ecc_check_bits(k)   : r + 1 (Hamming check bits plus the overall parity bit)
//
// Elaboration-time functions of parameters only (rtl.md 4g: result assigned to
// the function name, no return, fixed loop bound). k up to 4096 needs r = 13;
// the loop covers r = 1..16.

package claude_ecc_pkg;

  function automatic int unsigned ecc_hamming_bits(int unsigned k);
    int unsigned r;
    r = 0;
    for (int unsigned i = 1; i <= 16; i++) begin  // the smallest i that fits
      if ((r == 0) && ((2 ** i) >= (k + i + 1))) r = i;
    end
    ecc_hamming_bits = r;
  endfunction

  function automatic int unsigned ecc_check_bits(int unsigned k);
    ecc_check_bits = ecc_hamming_bits(k) + 1;
  endfunction

endpackage : claude_ecc_pkg
