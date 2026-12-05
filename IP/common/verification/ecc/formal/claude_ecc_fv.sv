// claude_ecc_fv.sv - formal harness for claude_ecc_enc / claude_ecc_dec, bound into the
// registered wrapper claude_ecc_pipe (SV module or VHDL entity). Spec .agents/IP_SPEC_ecc.md
// "Verification / Formal".
//
// Every port is an input (bind-friendly). The harness keeps its own two-stage copy of the
// inputs, so after two edges out of reset the outputs belong to (d2, e2):
//   assume  err_i has at most two bits set (the code's design range)
//   a_code    code_o = sram_ecc_enc(d2) and code_o has the layout {parity, check, data}
//   a_clean   weight 0: data_o = d2, single_o = 0, double_o = 0
//   a_single  weight 1: data_o = d2, single_o = 1, double_o = 0  (every single flip corrected)
//   a_double  weight 2: data_o = d2 ^ e2[K-1:0], single_o = 0, double_o = 1
//   a_sram    data_o / single_o / double_o = sram_ecc_dec(code ^ e2)  (equivalence)
//   covers    each weight, a corrected data bit, a corrected check bit, a double
// Parameters come from the bind (claude_ecc_fv_cfg.svh): a bind cannot see VHDL generics.

module claude_ecc_fv #(
  parameter int unsigned K = 32,
  // Codeword width (derived; closed form of K + ecc_check_bits(K), so the harness does not
  // need claude_ecc_pkg when it is bound into the VHDL entity).
  parameter int unsigned N = K + 1 + ((K <= 1) ? 2 : (K <= 4) ? 3 : (K <= 11) ? 4 : (K <= 26) ? 5 : (K <= 57) ? 6 : (K <= 120) ? 7 : (K <= 247) ? 8 : (K <= 502) ? 9 : (K <= 1013) ? 10 : (K <= 2036) ? 11 : (K <= 4083) ? 12 : 13)
) (
  input  logic                                           clk,
  input  logic                                           rst_n,
  input  logic [K-1:0]                                   data_i,
  input  logic [N-1:0]                                   err_i,
  input  logic [N-1:0]                                   code_o,
  input  logic [K-1:0]                                   data_o,
  input  logic                                           single_o,
  input  logic                                           double_o
);

  logic [K-1:0] d1, d2;
  logic [N-1:0] e1, e2;
  logic [1:0]   age;     // edges since reset, saturating at 2

  // Two-stage copy of the inputs (matches the wrapper's latency).
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      d1  <= '0;
      d2  <= '0;
      e1  <= '0;
      e2  <= '0;
      age <= 2'd0;
    end else begin
      d1  <= data_i;
      e1  <= err_i;
      d2  <= d1;
      e2  <= e1;
      age <= (age == 2'd2) ? 2'd2 : age + 2'd1;
    end
  end

  // Reference: the sram's cells.
  logic [N-1:0] ref_code;
  logic [K-1:0] ref_data;
  logic         ref_single;
  logic         ref_double;

  sram_ecc_enc #(.K(K)) u_ref_enc (
    .data_i (d2),
    .code_o (ref_code)
  );

  sram_ecc_dec #(.K(K)) u_ref_dec (
    .code_i   (ref_code ^ e2),
    .data_o   (ref_data),
    .single_o (ref_single),
    .double_o (ref_double)
  );

  wire valid = rst_n && (age == 2'd2);
  wire [31:0] w2 = $countones(e2);

  m_err_weight : assume property (@(posedge clk) $countones(err_i) <= 2);

  a_code   : assert property (@(posedge clk) valid |-> code_o == ref_code && code_o[K-1:0] == d2);
  a_clean  : assert property (@(posedge clk) valid && w2 == 0 |->
                              data_o == d2 && !single_o && !double_o);
  a_single : assert property (@(posedge clk) valid && w2 == 1 |->
                              data_o == d2 && single_o && !double_o);
  a_double : assert property (@(posedge clk) valid && w2 == 2 |->
                              data_o == (d2 ^ e2[K-1:0]) && !single_o && double_o);
  a_sram   : assert property (@(posedge clk) valid |->
                              data_o == ref_data && single_o == ref_single &&
                              double_o == ref_double);

  c_clean      : cover property (@(posedge clk) valid && w2 == 0);
  c_data_fix   : cover property (@(posedge clk) valid && w2 == 1 && e2[K-1:0] != '0);
  c_check_fix  : cover property (@(posedge clk) valid && w2 == 1 && e2[K-1:0] == '0);
  c_double     : cover property (@(posedge clk) valid && w2 == 2);

endmodule : claude_ecc_fv
