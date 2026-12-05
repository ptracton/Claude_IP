// claude_ahb_if_err.sv - AHB-Lite bus-to-regfile bridge with register access errors
// (shared Claude IP component).
//
// Spec: .agents/IP_SPEC_if_err.md. Identical to claude_ahb_if (same ports, OKAY timing and
// regfile access bus) plus the regfile's error inputs (decision D-E3):
//   wr_err : valid in the cycle wr_en is high (the regfile's decode of wr_addr)
//   rd_err : valid in the cycle rd_data is valid (registered with it by the regfile)
// mapped to the AHB-Lite two-cycle ERROR response (HRESP = 1 with HREADY = 0, then
// HRESP = 1 with HREADY = 1). The regfile decides what is an error and applies
// STD_CTRL.ERR_EN (D-E1); it drives rd_data = 0 on an error read (D-E5).
// With wr_err = rd_err = 0 the bridge is cycle-identical to claude_ahb_if.
//
// Timing (cycles of the data phase):
//   OKAY write : 1 cycle  - wr_en, HREADY = 1
//   error write: 2 cycles - wr_en + wr_err: HREADY = 0, HRESP = 1; then HREADY = 1, HRESP = 1
//   OKAY read  : 2 cycles - rd_en, HREADY = 0; then HRDATA = rd_data, HREADY = 1
//   error read : 3 cycles - rd_en, HREADY = 0; rd_err: HREADY = 0, HRESP = 1; then
//                HREADY = 1, HRESP = 1
// wr_en and rd_en are single-cycle pulses. Only HTRANS = NONSEQ starts a transfer (as
// claude_ahb_if); HSEL qualifies every transfer. The address phase presented during the
// first ERROR cycle is not accepted (HREADY = 0); it is sampled in the second.
//
// Parameters:
//   DATA_W : data width, 8 / 16 / 32 / 64 (default 32)
//   ADDR_W : regfile word-address width, 1..10 (default 4); address = HADDR[ADDR_W+1:2]

module claude_ahb_if_err #(
  parameter int unsigned DATA_W = 32, // data bus width
  parameter int unsigned ADDR_W = 4   // regfile word-address width
) (
  // AHB-Lite bus signals
  input  logic                  HCLK,          // AHB clock
  input  logic                  HRESETn,       // AHB active-low reset

  input  logic                  HSEL,          // slave select
  // HADDR[11:0] per AHB-Lite; only [ADDR_W+1:2] are used.
  /* verilator lint_off UNUSEDSIGNAL */
  input  logic [11:0]           HADDR,         // byte address
  /* verilator lint_on UNUSEDSIGNAL */
  input  logic [1:0]            HTRANS,        // transfer type
  input  logic                  HWRITE,        // 1 = write
  input  logic [DATA_W-1:0]     HWDATA,        // write data (data phase)
  input  logic [DATA_W/8-1:0]   HWSTRB,        // byte strobes (data phase)
  output logic [DATA_W-1:0]     HRDATA,        // read data
  output logic                  HREADY,        // ready (wait state on reads, ERROR cycle 1)
  output logic                  HRESP,         // response: 1 = ERROR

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
      $error("claude_ahb_if_err: DATA_W = %0d out of range (8, 16, 32, 64)", DATA_W);
`endif
    end
  endgenerate
  generate
    if (!AddrOk) begin : g_chk_addr
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_addr ();     // Quartus has no elaboration $error
`else
      $error("claude_ahb_if_err: ADDR_W = %0d out of range [1, 10]", ADDR_W);
`endif
    end
  endgenerate
`ifdef __ICARUS__
  // Icarus 12 ignores elaboration-time $error in generate blocks: check at time 0.
  initial begin : p_chk_icarus
    if (!DataOk || !AddrOk)
      $fatal(1, "claude_ahb_if_err: DATA_W / ADDR_W = %0d / %0d out of range", DATA_W, ADDR_W);
  end
`endif

  // AHB HTRANS encoding
  localparam logic [1:0] AHB_TRANS_NONSEQ = 2'b10;

  // -------------------------------------------------------------------------
  // Address-phase pipeline (as claude_ahb_if)
  // -------------------------------------------------------------------------
  logic                dphase_valid_q; // data phase active
  logic                dphase_write_q; // 1 = write, 0 = read
  logic [ADDR_W-1:0]   dphase_addr_q;  // word address latched in the address phase
  logic                rd_wait_q;      // first data-phase cycle of a read (rd_en)
  logic                rd_data_q;      // second data-phase cycle of a read (rd_data valid)
  logic                err2_q;         // second cycle of an ERROR response
  logic                wr_err_now;     // first ERROR cycle of a write
  logic                rd_err_now;     // first ERROR cycle of a read

  // Address phase: sampled only when HREADY is high (a stalled data phase keeps its
  // address-phase information; the master holds the next address phase until HREADY rises).
  always_ff @(posedge HCLK) begin : p_addr_phase
    if (!HRESETn) begin
      dphase_valid_q <= 1'b0;
      dphase_write_q <= 1'b0;
      dphase_addr_q  <= {ADDR_W{1'b0}};
      rd_wait_q      <= 1'b0;
    end else begin
      if (HREADY) begin
        dphase_valid_q <= HSEL && (HTRANS == AHB_TRANS_NONSEQ);
        dphase_write_q <= HWRITE;
        dphase_addr_q  <= HADDR[ADDR_W+1:2]; // byte -> word address
      end
      // Read wait state: set on an accepted read address phase, cleared after one cycle.
      rd_wait_q <= HREADY && HSEL && (HTRANS == AHB_TRANS_NONSEQ) && !HWRITE;
    end
  end

  // Error-response state: the read-data cycle, and the second ERROR cycle.
  always_ff @(posedge HCLK) begin : p_err
    if (!HRESETn) begin
      rd_data_q <= 1'b0;
      err2_q    <= 1'b0;
    end else begin
      rd_data_q <= rd_wait_q;
      err2_q    <= wr_err_now | rd_err_now;
    end
  end

  // -------------------------------------------------------------------------
  // Regfile access bus
  // -------------------------------------------------------------------------
  // Write: in the data phase; not again in the second ERROR cycle (still a write data
  // phase, but the write already happened).
  assign wr_en   = dphase_valid_q & dphase_write_q & ~err2_q;
  assign wr_addr = dphase_addr_q;
  assign wr_data = HWDATA;
  assign wr_strb = HWSTRB;

  // Read: rd_en in the first (wait) cycle of the read data phase; rd_data and rd_err are
  // valid in the second.
  assign rd_en   = rd_wait_q;
  assign rd_addr = dphase_addr_q;
  assign HRDATA  = rd_data;

  // -------------------------------------------------------------------------
  // Handshake: one wait state on reads; two-cycle ERROR response on an error
  // -------------------------------------------------------------------------
  assign wr_err_now = wr_en & wr_err;
  assign rd_err_now = rd_data_q & rd_err;
  assign HREADY = ~rd_wait_q & ~wr_err_now & ~rd_err_now;
  assign HRESP  = wr_err_now | rd_err_now | err2_q;

endmodule : claude_ahb_if_err
