// claude_uvm_ctl_if.sv — Bench control from UVM tests (UVM only).
//
// rst_req: the bench ORs it into its reset, so a test can reset the DUT mid-traffic.
// Memory-model knobs (benches with a claude_mem_model): the bench copies them into the
// model's run-time variables every clock and copies the model's rule-violation count back.
// Backdoor: the bench returns the model word at peek_addr in peek_data at every rising edge
// (set peek_addr, then read peek_data after the next rising edge).

interface claude_uvm_ctl_if (
  input logic clk
);

  logic        rst_req       = 1'b0;
  int unsigned gnt_min       = 0;
  int unsigned gnt_max       = 0;
  int unsigned rsp_min       = 0;
  int unsigned rsp_max       = 0;
  logic [63:0] err_lo        = '1;   // empty error range (lo > hi)
  logic [63:0] err_hi        = '0;
  int unsigned tgt_proto_err = 0;    // claude_mem_model proto_errors (bench drives it)
  logic [63:0] peek_addr     = '0;
  logic [63:0] peek_data;            // bench drives it

endinterface : claude_uvm_ctl_if
