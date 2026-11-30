// claude_uvm_stream_if.sv — Signal bundle for one claude stream port (UVM only).
//
// Shared UVM agent (IP/common/verification/tasks/uvm/, claude_uvm_stream_pkg). Fixed maximum
// widths: a bench connects the low DW / UW / IW / DW/8 bits to its DUT and leaves the rest;
// the agent masks with the widths from its claude_uvm_stream_cfg. Spec:
// .agents/IP_SPEC_stream.md. SV interfaces are allowed under tasks/uvm/ only (uvm.md).

interface claude_uvm_stream_if (
  input logic clk,
  input logic rst_n
);

  localparam int unsigned MAX_DW = 256;
  localparam int unsigned MAX_UW = 64;
  localparam int unsigned MAX_IW = 16;
  localparam int unsigned MAX_KW = MAX_DW / 8;

  logic              tvalid;
  logic              tready;
  logic [MAX_DW-1:0] tdata;
  logic              tlast;
  logic [MAX_UW-1:0] tuser;
  logic [MAX_IW-1:0] tid;
  logic [MAX_KW-1:0] tkeep;

endinterface : claude_uvm_stream_if
