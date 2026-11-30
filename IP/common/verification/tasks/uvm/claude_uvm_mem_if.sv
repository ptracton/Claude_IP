// claude_uvm_mem_if.sv — Signal bundle for one Claude memory-bus (mem_*) port (UVM only).
//
// Shared UVM agent (claude_uvm_mem_pkg): the initiator side of mem_* as an adapter sees it.
// Fixed maximum widths (data 64, address 64); a bench connects the low DATA_W / ADDR_W
// bits. Spec: .agents/IP_SPEC_mem_bus.md (rules 1-9).

interface claude_uvm_mem_if (
  input logic clk,
  input logic rst_n
);

  localparam int unsigned MAX_DW = 64;
  localparam int unsigned MAX_AW = 64;

  logic                req;
  logic                gnt;
  logic                we;
  logic [MAX_AW-1:0]   addr;
  logic [MAX_DW/8-1:0] be;
  logic [MAX_DW-1:0]   wdata;
  logic [2:0]          prot;
  logic                rvalid;
  logic [MAX_DW-1:0]   rdata;
  logic                err;

endinterface : claude_uvm_mem_if
