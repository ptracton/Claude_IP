// ecc_uvm_if.sv - signal bundle of the claude_ecc UVM bench (tb_ecc_uvm.sv, ecc_uvm_pkg.sv).
// Widths are the maxima (K 4096, N 4110: ecc_uvm_pkg MAX_K / MAX_N); compiled before the
// package, so the widths are literals here.

`timescale 1ns / 1ps

interface ecc_uvm_if (input logic clk);
  logic              valid;     // an item is applied
  logic [4095:0]     data;      // data word (low K bits used)
  logic [4109:0]     err;       // error mask over the codeword (low N bits used)
  logic [4109:0]     code;      // encoder output, zero-extended
  logic [4095:0]     dec_data;  // decoder output, zero-extended
  logic              single;    // decoder: corrected
  logic              dbl;       // decoder: uncorrectable
endinterface : ecc_uvm_if
