// if_err_uvm_ctl_if.sv — Bench control of the claude_<proto>_if_err UVM benches (if_err_uvm_pkg).
//
// The test drives the regfile model's configuration (address map, err_en, reg_err_clr) and a
// reset request; the bench copies the model's status and counters back every clock. Change
// map / err_en only with the bus idle (the scoreboard predicts from the values at the beat).
// map holds 2 bits per word for up to 1024 words (ADDR_W 10); the bench uses the low
// 2 * 2**ADDR_W bits. Encoding as claude_regfile_model: 00 RW, 01 RO, 10 WO, 11 unmapped.

interface if_err_uvm_ctl_if (
  input logic clk
);

  logic          rst_req      = 1'b0;
  logic [2047:0] map          = '0;     // all RW
  logic          err_en       = 1'b1;
  logic          reg_err_clr  = 1'b0;
  // driven by the bench (model status)
  logic          reg_err;
  int unsigned   n_wr;
  int unsigned   n_rd;
  int unsigned   n_wr_bad;
  int unsigned   n_rd_bad;
  int unsigned   proto_errors;

endinterface : if_err_uvm_ctl_if
