// claude_apb_if_err_syn.sv - Synthesis wrapper of claude_apb_if_err (verify_if_err.py --dc / --sta /
// --gls). Generated from the bridge's port list; do not edit by hand.
//
// Pass-through: the bridge's ports, with its clock and reset renamed clk / rst_n (the names
// the shared Design Compiler / PrimeTime scripts constrain).
// No logic of its own, so the netlist has the bridge's timing; the
// bench instantiates the netlist with the same port names (CLAUDE_POSTSYN).

module claude_apb_if_err_syn #(
  parameter int unsigned DATA_W = 32,
  parameter int unsigned ADDR_W = 4
) (
  input  logic                  clk,
  input  logic                  rst_n,
  input  logic                  PSEL,
  input  logic                  PENABLE,
  input  logic [11:0]           PADDR,
  input  logic                  PWRITE,
  input  logic [DATA_W-1:0]     PWDATA,
  input  logic [DATA_W/8-1:0]   PSTRB,
  output logic [DATA_W-1:0]     PRDATA,
  output logic                  PREADY,
  output logic                  PSLVERR,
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

  claude_apb_if_err #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_bridge (
    .PCLK    (clk),
    .PRESETn (rst_n),
    .PSEL    (PSEL),
    .PENABLE (PENABLE),
    .PADDR   (PADDR),
    .PWRITE  (PWRITE),
    .PWDATA  (PWDATA),
    .PSTRB   (PSTRB),
    .PRDATA  (PRDATA),
    .PREADY  (PREADY),
    .PSLVERR (PSLVERR),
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

endmodule : claude_apb_if_err_syn
