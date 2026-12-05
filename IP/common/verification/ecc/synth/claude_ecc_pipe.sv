// claude_ecc_pipe.sv - registered wrapper of claude_ecc_enc / claude_ecc_dec for synthesis,
// STA and gate-level simulation (.agents/IP_SPEC_ecc.md "Verification": the cells are
// combinational, so they are timed between a register stage before and after).
//
//   data_i, err_i -> input registers -> encoder -> codeword XOR error -> decoder
//                 -> output registers -> code_o, data_o, single_o, double_o
// Latency 2 cycles. err_i lets the gate-level bench inject single and double errors.
// Verification only: not part of the component's interface.
//
// Parameters:
//   K : data bits (as the cells)

module claude_ecc_pipe #(  // package functions are called qualified: Yosys rejects a header import
  parameter int unsigned K = 32                    // data bits
) (
  input  logic                           clk,       // clock
  input  logic                           rst_n,     // sync active-low reset
  input  logic [K-1:0]                   data_i,    // data to encode
  input  logic [K+claude_ecc_pkg::ecc_check_bits(K)-1:0] err_i,     // error mask applied to the codeword
  output logic [K+claude_ecc_pkg::ecc_check_bits(K)-1:0] code_o,    // codeword (registered)
  output logic [K-1:0]                   data_o,    // decoded data (registered)
  output logic                           single_o,  // corrected (registered)
  output logic                           double_o   // uncorrectable (registered)
);

  localparam int unsigned N = K + claude_ecc_pkg::ecc_check_bits(K);

  logic [K-1:0] data_q;
  logic [N-1:0] err_q;
  logic [N-1:0] code;
  logic [K-1:0] dec_data;
  logic         dec_single;
  logic         dec_double;

  claude_ecc_enc #(.K(K)) u_enc (
    .data_i (data_q),
    .code_o (code)
  );

  claude_ecc_dec #(.K(K)) u_dec (
    .code_i   (code ^ err_q),
    .data_o   (dec_data),
    .single_o (dec_single),
    .double_o (dec_double)
  );

  // Input registers.
  always_ff @(posedge clk) begin : p_in
    if (!rst_n) begin
      data_q <= '0;
      err_q  <= '0;
    end else begin
      data_q <= data_i;
      err_q  <= err_i;
    end
  end

  // Output registers.
  always_ff @(posedge clk) begin : p_out
    if (!rst_n) begin
      code_o   <= '0;
      data_o   <= '0;
      single_o <= 1'b0;
      double_o <= 1'b0;
    end else begin
      code_o   <= code;
      data_o   <= dec_data;
      single_o <= dec_single;
      double_o <= dec_double;
    end
  end

endmodule : claude_ecc_pipe
