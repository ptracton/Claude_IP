// claude_wb_if_err.sv - Wishbone B4 bus-to-regfile bridge with register access errors
// (shared Claude IP component).
//
// Spec: .agents/IP_SPEC_if_err.md. Identical to claude_wb_if (same ports, timing and
// regfile access bus) plus the regfile's error inputs (decision D-E3):
//   wr_err : valid in the cycle wr_en is high (the regfile's decode of wr_addr)
//   rd_err : valid in the cycle rd_data is valid (registered with it by the regfile)
// mapped to ERR_O instead of ACK_O, in the same cycle ACK_O would come (one cycle after
// STB_I). ACK_O and ERR_O are never high together. The regfile decides what is an error
// and applies STD_CTRL.ERR_EN (D-E1); it drives rd_data = 0 on an error read (D-E5).
// With wr_err = rd_err = 0 the bridge is cycle-identical to claude_wb_if.
//
// Wishbone B4, registered feedback (as claude_wb_if): a transfer is CYC_I & STB_I;
// wr_en / rd_en in the cycle STB_I is first seen; ACK_O / ERR_O the next cycle; no RTY_O.
// For reads ACK_O / ERR_O depend on rd_err, a regfile flop: no bus input reaches them.
//
// Parameters:
//   DATA_W : data width, 8 / 16 / 32 / 64 (default 32)
//   ADDR_W : regfile word-address width, 1..10 (default 4); address = ADR_I[ADDR_W+1:2]

module claude_wb_if_err #(
  parameter int unsigned DATA_W = 32, // data bus width
  parameter int unsigned ADDR_W = 4   // regfile word-address width
) (
  // Wishbone B4 signals
  input  logic                  CLK_I,         // Wishbone clock
  input  logic                  RST_I,         // Wishbone synchronous active-high reset

  input  logic                  CYC_I,         // bus cycle valid
  input  logic                  STB_I,         // strobe
  input  logic                  WE_I,          // 1=write
  // ADR_I[11:0] per Wishbone B4 spec; only [ADDR_W+1:2] used (4 registers = 16 B).
  /* verilator lint_off UNUSEDSIGNAL */
  input  logic [11:0]           ADR_I,         // byte address
  /* verilator lint_on UNUSEDSIGNAL */
  input  logic [DATA_W-1:0]     DAT_I,         // write data
  input  logic [DATA_W/8-1:0]   SEL_I,         // byte selects
  output logic [DATA_W-1:0]     DAT_O,         // read data
  output logic                  ACK_O,         // acknowledge
  output logic                  ERR_O,         // error (instead of ACK_O)

  // Register-file write channel
  output logic                  wr_en,         // write enable
  output logic [ADDR_W-1:0]     wr_addr,       // word address
  output logic [DATA_W-1:0]     wr_data,       // write data
  output logic [DATA_W/8-1:0]   wr_strb,       // byte write enables

  // Register-file read channel
  output logic                  rd_en,         // read enable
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
      $error("claude_wb_if_err: DATA_W = %0d out of range (8, 16, 32, 64)", DATA_W);
`endif
    end
  endgenerate
  generate
    if (!AddrOk) begin : g_chk_addr
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_addr ();     // Quartus has no elaboration $error
`else
      $error("claude_wb_if_err: ADDR_W = %0d out of range [1, 10]", ADDR_W);
`endif
    end
  endgenerate
`ifdef __ICARUS__
  // Icarus 12 ignores elaboration-time $error in generate blocks: check at time 0.
  initial begin : p_chk_icarus
    if (!DataOk || !AddrOk)
      $fatal(1, "claude_wb_if_err: DATA_W / ADDR_W = %0d / %0d out of range", DATA_W, ADDR_W);
  end
`endif

  // -------------------------------------------------------------------------
  // Capture STB to generate one-cycle ACK and rd_en/wr_en pulses.
  // The termination (ACK_O or ERR_O) is registered, one cycle after a valid STB_I.
  // -------------------------------------------------------------------------
  logic stb_prev_q; // STB sampled previous cycle

  always_ff @(posedge CLK_I) begin : p_ack
    if (RST_I) begin
      stb_prev_q <= 1'b0;
    end else begin
      stb_prev_q <= CYC_I & STB_I & ~stb_prev_q; // single-cycle pulse tracking
    end
  end

  // wr_en / rd_en fire in the cycle when STB_I is first seen
  assign wr_en   = CYC_I & STB_I & WE_I  & ~stb_prev_q;
  assign rd_en   = CYC_I & STB_I & ~WE_I & ~stb_prev_q;
  assign wr_addr = ADR_I[ADDR_W+1:2];
  assign rd_addr = ADR_I[ADDR_W+1:2];
  assign wr_data = DAT_I;
  assign wr_strb = SEL_I;

  // -------------------------------------------------------------------------
  // Termination, registered one cycle after wr_en / rd_en (claude_wb_if's ACK_O), with
  // the direction and a write's error; a read's error is rd_err in that same cycle.
  // -------------------------------------------------------------------------
  logic term_q;   // transfer terminates this cycle (old ACK_O)
  logic we_q;     // ... it is a write
  logic werr_q;   // ... a write the regfile reported as an error

  always_ff @(posedge CLK_I) begin : p_ack_out
    if (RST_I) begin
      term_q <= 1'b0;
      we_q   <= 1'b0;
      werr_q <= 1'b0;
    end else begin
      term_q <= CYC_I & STB_I & ~stb_prev_q;
      we_q   <= WE_I;
      werr_q <= wr_en & wr_err;
    end
  end

  logic err;      // the terminating transfer is an error
  assign err   = we_q ? werr_q : rd_err;
  assign ACK_O = term_q & ~err;
  assign ERR_O = term_q & err;
  assign DAT_O = rd_data;

endmodule : claude_wb_if_err
