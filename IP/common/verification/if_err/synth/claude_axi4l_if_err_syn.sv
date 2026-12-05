// claude_axi4l_if_err_syn.sv - Synthesis wrapper of claude_axi4l_if_err (verify_if_err.py --dc / --sta /
// --gls). Generated from the bridge's port list; do not edit by hand.
//
// Pass-through: the bridge's ports, with its clock and reset renamed clk / rst_n (the names
// the shared Design Compiler / PrimeTime scripts constrain).
// No logic of its own, so the netlist has the bridge's timing; the
// bench instantiates the netlist with the same port names (CLAUDE_POSTSYN).

module claude_axi4l_if_err_syn #(
  parameter int unsigned DATA_W = 32,
  parameter int unsigned ADDR_W = 4
) (
  input  logic                  clk,
  input  logic                  rst_n,
  input  logic                  AWVALID,
  output logic                  AWREADY,
  input  logic [11:0]           AWADDR,
  input  logic                  WVALID,
  output logic                  WREADY,
  input  logic [DATA_W-1:0]     WDATA,
  input  logic [DATA_W/8-1:0]   WSTRB,
  output logic                  BVALID,
  input  logic                  BREADY,
  output logic [1:0]            BRESP,
  input  logic                  ARVALID,
  output logic                  ARREADY,
  input  logic [11:0]           ARADDR,
  output logic                  RVALID,
  input  logic                  RREADY,
  output logic [DATA_W-1:0]     RDATA,
  output logic [1:0]            RRESP,
  output logic                  wr_en,
  output logic [ADDR_W-1:0]     wr_addr,
  output logic [DATA_W-1:0]     wr_data,
  output logic [DATA_W/8-1:0]   wr_strb,
  output logic                  rd_en,
  output logic [ADDR_W-1:0]     rd_addr,
  input  logic [DATA_W-1:0]     rd_data,
  input  logic                  wr_err,
  input  logic                  rd_err
);

  claude_axi4l_if_err #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_bridge (
    .ACLK    (clk),
    .ARESETn (rst_n),
    .AWVALID (AWVALID),
    .AWREADY (AWREADY),
    .AWADDR  (AWADDR),
    .WVALID  (WVALID),
    .WREADY  (WREADY),
    .WDATA   (WDATA),
    .WSTRB   (WSTRB),
    .BVALID  (BVALID),
    .BREADY  (BREADY),
    .BRESP   (BRESP),
    .ARVALID (ARVALID),
    .ARREADY (ARREADY),
    .ARADDR  (ARADDR),
    .RVALID  (RVALID),
    .RREADY  (RREADY),
    .RDATA   (RDATA),
    .RRESP   (RRESP),
    .wr_en   (wr_en),
    .wr_addr (wr_addr),
    .wr_data (wr_data),
    .wr_strb (wr_strb),
    .rd_en   (rd_en),
    .rd_addr (rd_addr),
    .rd_data (rd_data),
    .wr_err  (wr_err),
    .rd_err  (rd_err)
  );

endmodule : claude_axi4l_if_err_syn
