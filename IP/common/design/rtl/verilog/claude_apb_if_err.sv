// claude_apb_if_err.sv - APB4 bus-to-regfile bridge with register access errors
// (shared Claude IP component).
//
// Spec: .agents/IP_SPEC_if_err.md. Identical to claude_apb_if (same ports, timing and
// regfile access bus) plus the regfile's error inputs (decision D-E3):
//   wr_err : valid in the cycle wr_en is high (the regfile's decode of wr_addr)
//   rd_err : valid in the cycle rd_data is valid (registered with it by the regfile)
// mapped to PSLVERR in the completing ACCESS cycle. The regfile decides what is an error
// and applies STD_CTRL.ERR_EN (D-E1); it drives rd_data = 0 on an error read (D-E5).
// With wr_err = rd_err = 0 the bridge is cycle-identical to claude_apb_if.
//
// APB4 protocol: SETUP (PSEL, !PENABLE), ACCESS (PSEL, PENABLE); zero wait states.
//   write: wr_en in ACCESS;  PSLVERR = wr_err in that cycle
//   read : rd_en in SETUP;   PRDATA = rd_data and PSLVERR = rd_err in ACCESS
// The bridge is combinational (no flops); PCLK / PRESETn are routed to the regfile above.
//
// Parameters:
//   DATA_W : data width, 8 / 16 / 32 / 64 (default 32)
//   ADDR_W : regfile word-address width, 1..10 (default 4); address = PADDR[ADDR_W+1:2]

module claude_apb_if_err #(
  parameter int unsigned DATA_W = 32, // data bus width
  parameter int unsigned ADDR_W = 4   // regfile word-address width
) (
  // APB4 bus signals. PCLK / PRESETn are APB4-required ports; this module is purely
  // combinational and has no registered state (the regfile above is clocked).
  /* verilator lint_off UNUSEDSIGNAL */
  //spyglass disable_block W240
  input  logic                  PCLK,          // APB clock (routed to regfile/core above)
  input  logic                  PRESETn,       // APB reset (routed to regfile/core above)
  //spyglass enable_block W240
  /* verilator lint_on UNUSEDSIGNAL */

  input  logic                  PSEL,          // slave select
  input  logic                  PENABLE,       // enable (ACCESS phase)
  // PADDR[11:0] per APB4; only [ADDR_W+1:2] are used (word address in the 4 KiB window).
  /* verilator lint_off UNUSEDSIGNAL */
  input  logic [11:0]           PADDR,         // byte address
  /* verilator lint_on UNUSEDSIGNAL */
  input  logic                  PWRITE,        // 1 = write
  input  logic [DATA_W-1:0]     PWDATA,        // write data
  input  logic [DATA_W/8-1:0]   PSTRB,         // byte write enables
  output logic [DATA_W-1:0]     PRDATA,        // read data
  output logic                  PREADY,        // always ready (zero wait states)
  output logic                  PSLVERR,       // slave error (wr_err / rd_err)

  // Register-file write channel
  output logic                  wr_en,         // write enable (ACCESS phase write)
  output logic [ADDR_W-1:0]     wr_addr,       // word address
  output logic [DATA_W-1:0]     wr_data,       // write data
  output logic [DATA_W/8-1:0]   wr_strb,       // byte write enables

  // Register-file read channel
  output logic                  rd_en,         // read enable (SETUP phase read)
  output logic [ADDR_W-1:0]     rd_addr,       // word address
  input  logic [DATA_W-1:0]     rd_data,       // read data (registered in regfile)

  // Register-file error inputs (IP_SPEC_if_err.md)
  input  logic                  wr_err,        // write is an error (valid with wr_en)
  input  logic                  rd_err         // read is an error (valid with rd_data)
);

  // -------------------------------------------------------------------------
  // Parameter checks (rtl.md 4f)
  // -------------------------------------------------------------------------
  localparam bit DataOk = (DATA_W == 8) || (DATA_W == 16) || (DATA_W == 32) || (DATA_W == 64);
  localparam bit AddrOk = (ADDR_W >= 1) && (ADDR_W <= 10);
  generate
    if (!DataOk) begin : g_chk_data
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_data ();     // Quartus has no elaboration $error
`else
      $error("claude_apb_if_err: DATA_W = %0d out of range (8, 16, 32, 64)", DATA_W);
`endif
    end
  endgenerate
  generate
    if (!AddrOk) begin : g_chk_addr
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_addr ();     // Quartus has no elaboration $error
`else
      $error("claude_apb_if_err: ADDR_W = %0d out of range [1, 10]", ADDR_W);
`endif
    end
  endgenerate
`ifdef __ICARUS__
  // Icarus 12 ignores elaboration-time $error in generate blocks: check at time 0.
  initial begin : p_chk_icarus
    if (!DataOk || !AddrOk)
      $fatal(1, "claude_apb_if_err: DATA_W / ADDR_W = %0d / %0d out of range", DATA_W, ADDR_W);
  end
`endif

  // -------------------------------------------------------------------------
  // Regfile access bus (as claude_apb_if)
  // -------------------------------------------------------------------------

  // Write path: ACCESS phase, write direction.
  assign wr_en   = PSEL & PENABLE & PWRITE;
  assign wr_addr = PADDR[ADDR_W+1:2];
  assign wr_data = PWDATA;
  assign wr_strb = PSTRB;

  // Read path: rd_en in SETUP so the regfile's registered read data (and rd_err) are
  // valid in ACCESS.
  assign rd_en   = PSEL & ~PENABLE & ~PWRITE;
  assign rd_addr = PADDR[ADDR_W+1:2];
  assign PRDATA  = rd_data;

  // -------------------------------------------------------------------------
  // Handshake: zero wait states; PSLVERR only in the completing ACCESS cycle
  // -------------------------------------------------------------------------
  assign PREADY  = 1'b1;
  assign PSLVERR = PSEL & PENABLE & (PWRITE ? wr_err : rd_err);

endmodule : claude_apb_if_err
