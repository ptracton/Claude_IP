// tb_ecc_uvm.sv - UVM testbench top for claude_ecc_enc / claude_ecc_dec (ecc_uvm_pkg).
//
// Clock (10 ns), the DUT pair (encoder -> codeword XOR mask -> decoder) with K from this
// top's parameter (set per run with -generic_top / -pvalue); the DUT may be SV or VHDL
// (the runner's file list picks it). ecc_uvm_if is MAX_K / MAX_N wide; the DUT uses the
// low bits and the unused high bits of the outputs read 0 (interface: ecc_uvm_if.sv).

`timescale 1ns / 1ps


module tb_ecc_uvm #(
  parameter int unsigned K = 32
);

  import uvm_pkg::*;
  import ecc_uvm_pkg::*;

  // Hamming bits R (smallest r with 2**r >= K + r + 1) as a closed form, so this SV file
  // does not need claude_ecc_pkg: with a VHDL DUT only the VHDL package is compiled (one
  // library namespace in ModelSim / VCS).
  localparam int unsigned N = K + 1 + ((K <= 1) ? 2 : (K <= 4) ? 3 : (K <= 11) ? 4 : (K <= 26) ? 5 : (K <= 57) ? 6 : (K <= 120) ? 7 : (K <= 247) ? 8 : (K <= 502) ? 9 : (K <= 1013) ? 10 : (K <= 2036) ? 11 : (K <= 4083) ? 12 : 13);

  logic clk = 1'b0;
  always #5 clk = ~clk;

  ecc_uvm_if vif (.clk(clk));

  logic [N-1:0] code;
  logic [K-1:0] dec_data;

  // DUT inputs through wires of the DUT's width: VCS sizes a part-select of an interface
  // signal by the whole signal (MAX_K / MAX_N) when the port belongs to a VHDL entity
  // (COMPINST-PSIZE-NMATCH for every K but the default).
  logic [K-1:0] enc_in;
  logic [N-1:0] dec_in;
  assign enc_in = vif.data[K-1:0];
  assign dec_in = code ^ vif.err[N-1:0];

  claude_ecc_enc #(.K(K)) u_enc (
    .data_i (enc_in),
    .code_o (code)
  );

  claude_ecc_dec #(.K(K)) u_dec (
    .code_i   (dec_in),
    .data_o   (dec_data),
    .single_o (vif.single),
    .double_o (vif.dbl)
  );

  assign vif.code     = code;      // zero-extended
  assign vif.dec_data = dec_data;

  initial begin
    vif.data = '0;
    vif.err  = '0;
    uvm_config_db #(virtual ecc_uvm_if)::set(null, "*", "vif", vif);
    uvm_config_db #(int unsigned)::set(null, "*", "K", K);
    run_test();
  end

endmodule : tb_ecc_uvm
