// claude_wb_if_err_syn.sv - Synthesis wrapper of claude_wb_if_err (verify_if_err.py --dc / --sta /
// --gls). Generated from the bridge's port list; do not edit by hand.
//
// Pass-through: the bridge's ports, with its clock and reset renamed clk / rst_n (the names
// the shared Design Compiler / PrimeTime scripts constrain, reset inverted to RST_I).
// No logic of its own other than the reset inverter, so the netlist has the bridge's timing; the
// bench instantiates the netlist with the same port names (CLAUDE_POSTSYN).

module claude_wb_if_err_syn #(
  parameter int unsigned DATA_W = 32,
  parameter int unsigned ADDR_W = 4
) (
  input  logic                  clk,
  input  logic                  rst_n,
  input  logic                  CYC_I,
  input  logic                  STB_I,
  input  logic                  WE_I,
  input  logic [11:0]           ADR_I,
  input  logic [DATA_W-1:0]     DAT_I,
  input  logic [DATA_W/8-1:0]   SEL_I,
  output logic [DATA_W-1:0]     DAT_O,
  output logic                  ACK_O,
  output logic                  ERR_O,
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

  claude_wb_if_err #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_bridge (
    .CLK_I   (clk),
    .RST_I   (~rst_n),
    .CYC_I   (CYC_I),
    .STB_I   (STB_I),
    .WE_I    (WE_I),
    .ADR_I   (ADR_I),
    .DAT_I   (DAT_I),
    .SEL_I   (SEL_I),
    .DAT_O   (DAT_O),
    .ACK_O   (ACK_O),
    .ERR_O   (ERR_O),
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

endmodule : claude_wb_if_err_syn
