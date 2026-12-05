// claude_axi4l_if_err.sv - AXI4-Lite bus-to-regfile bridge with register access errors
// (shared Claude IP component).
//
// Spec: .agents/IP_SPEC_if_err.md. Identical to claude_axi4l_if (same ports, timing and
// regfile access bus) plus the regfile's error inputs (decision D-E3):
//   wr_err : valid in the cycle wr_en is high (the regfile's decode of wr_addr)
//   rd_err : valid in the cycle rd_data is valid (registered with it by the regfile)
// mapped to BRESP / RRESP = SLVERR (2'b10), registered with BVALID / RDATA and held while
// the master stalls. The regfile decides what is an error and applies STD_CTRL.ERR_EN
// (D-E1); it drives rd_data = 0 on an error read (D-E5). With wr_err = rd_err = 0 the
// bridge is cycle-identical to claude_axi4l_if.
//
// Implementation (as claude_axi4l_if): one transaction per channel; AWREADY / WREADY /
// ARREADY always high; wr_en when AW and W are both captured, BVALID the next cycle;
// rd_en after AR, RVALID / RDATA the cycle after rd_data.
//
// Parameters:
//   DATA_W : data width, 8 / 16 / 32 / 64 (default 32)
//   ADDR_W : regfile word-address width, 1..10 (default 4); address = A*ADDR[ADDR_W+1:2]

module claude_axi4l_if_err #(
  parameter int unsigned DATA_W = 32, // data bus width
  parameter int unsigned ADDR_W = 4   // regfile word-address width
) (
  // AXI4-Lite global signals
  input  logic                  ACLK,          // AXI clock
  input  logic                  ARESETn,        // AXI active-low reset

  // Write address channel
  input  logic                  AWVALID,        // master write address valid
  output logic                  AWREADY,        // slave ready for write address
  // AWADDR/ARADDR[11:0] per AXI4-Lite spec; only [ADDR_W+1:2] used (4 regs = 16 B).
  /* verilator lint_off UNUSEDSIGNAL */
  input  logic [11:0]           AWADDR,         // write byte address

  // Write data channel
  input  logic                  WVALID,         // master write data valid
  output logic                  WREADY,         // slave ready for write data
  input  logic [DATA_W-1:0]     WDATA,          // write data
  input  logic [DATA_W/8-1:0]   WSTRB,          // byte write enables

  // Write response channel
  output logic                  BVALID,         // slave write response valid
  input  logic                  BREADY,         // master ready for response
  output logic [1:0]            BRESP,          // write response (OKAY / SLVERR)

  // Read address channel
  input  logic                  ARVALID,        // master read address valid
  output logic                  ARREADY,        // slave ready for read address
  input  logic [11:0]           ARADDR,         // read byte address
  /* verilator lint_on UNUSEDSIGNAL */

  // Read data channel
  output logic                  RVALID,         // slave read data valid
  input  logic                  RREADY,         // master ready for read data
  output logic [DATA_W-1:0]     RDATA,          // read data
  output logic [1:0]            RRESP,          // read response (OKAY / SLVERR)

  // Register-file write channel
  output logic                  wr_en,          // write enable
  output logic [ADDR_W-1:0]     wr_addr,        // word address
  output logic [DATA_W-1:0]     wr_data,        // write data
  output logic [DATA_W/8-1:0]   wr_strb,        // byte write enables

  // Register-file read channel
  output logic                  rd_en,          // read enable
  output logic [ADDR_W-1:0]     rd_addr,        // word address
  input  logic [DATA_W-1:0]     rd_data,        // read data (registered in regfile)

  // Register-file error inputs (IP_SPEC_if_err.md)
  input  logic                  wr_err,         // write is an error (valid with wr_en)
  input  logic                  rd_err          // read is an error (valid with rd_data)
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
      $error("claude_axi4l_if_err: DATA_W = %0d out of range (8, 16, 32, 64)", DATA_W);
`endif
    end
  endgenerate
  generate
    if (!AddrOk) begin : g_chk_addr
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_addr ();     // Quartus has no elaboration $error
`else
      $error("claude_axi4l_if_err: ADDR_W = %0d out of range [1, 10]", ADDR_W);
`endif
    end
  endgenerate
`ifdef __ICARUS__
  // Icarus 12 ignores elaboration-time $error in generate blocks: check at time 0.
  initial begin : p_chk_icarus
    if (!DataOk || !AddrOk)
      $fatal(1, "claude_axi4l_if_err: DATA_W / ADDR_W = %0d / %0d out of range", DATA_W, ADDR_W);
  end
`endif

  // -------------------------------------------------------------------------
  // Internal state
  // -------------------------------------------------------------------------

  // Write path: capture AW and W simultaneously when both are valid
  logic                aw_captured_q; // write address captured
  logic [ADDR_W-1:0]   aw_addr_q;     // captured write word address
  logic                w_captured_q;  // write data captured
  logic [DATA_W-1:0]   w_data_q;      // captured write data
  logic [DATA_W/8-1:0] w_strb_q;      // captured write strobes

  logic                bvalid_q;      // BVALID register
  logic                bslverr_q;     // write response is SLVERR (held with BVALID)

  // Read path: two-stage pipeline to match regfile registered-read latency
  //   Stage 1 (ar_captured_q): AR captured → rd_en asserted this cycle
  //   Stage 2 (ar_rd_pending_q): rd_data valid next cycle → latch into rdata_q
  logic                ar_captured_q;   // read address captured (rd_en pulse)
  logic [ADDR_W-1:0]   ar_addr_q;       // captured read word address
  logic                ar_rd_pending_q; // one-cycle delay; rd_data valid on this cycle
  logic                rvalid_q;        // RVALID register
  logic [DATA_W-1:0]   rdata_q;         // captured read data
  logic                rslverr_q;       // read response is SLVERR (held with RVALID)

  // -------------------------------------------------------------------------
  // Write address / data capture and wr_en generation
  // -------------------------------------------------------------------------
  always_ff @(posedge ACLK) begin : p_write
    if (!ARESETn) begin
      aw_captured_q <= 1'b0;
      aw_addr_q     <= {ADDR_W{1'b0}};
      w_captured_q  <= 1'b0;
      w_data_q      <= {DATA_W{1'b0}};
      w_strb_q      <= {(DATA_W/8){1'b0}};
      bvalid_q      <= 1'b0;
      bslverr_q     <= 1'b0;
    end else begin
      // Capture write address when presented (AWVALID, no outstanding aw)
      if (AWVALID && AWREADY) begin
        aw_captured_q <= 1'b1;
        aw_addr_q     <= AWADDR[ADDR_W+1:2];
      end else if (aw_captured_q && w_captured_q) begin
        aw_captured_q <= 1'b0; // consumed
      end

      // Capture write data when presented
      if (WVALID && WREADY) begin
        w_captured_q <= 1'b1;
        w_data_q     <= WDATA;
        w_strb_q     <= WSTRB;
      end else if (aw_captured_q && w_captured_q) begin
        w_captured_q <= 1'b0; // consumed
      end

      // Issue BVALID one cycle after both AW and W are captured (with the response)
      if (aw_captured_q && w_captured_q) begin
        bvalid_q <= 1'b1;
        bslverr_q <= wr_err;
      end else if (BREADY) begin
        bvalid_q <= 1'b0;
      end
    end
  end

  // wr_en is a single-cycle pulse when both halves are ready
  assign wr_en   = aw_captured_q & w_captured_q;
  assign wr_addr = aw_addr_q;
  assign wr_data = w_data_q;
  assign wr_strb = w_strb_q;

  // AW and W channels always ready (back-pressure not supported)
  assign AWREADY = 1'b1;
  assign WREADY  = 1'b1;

  assign BVALID = bvalid_q;
  assign BRESP  = {bslverr_q, 1'b0};  // OKAY (00) or SLVERR (10)

  // -------------------------------------------------------------------------
  // Read address capture and rd_en / RVALID generation
  // -------------------------------------------------------------------------
  always_ff @(posedge ACLK) begin : p_read
    if (!ARESETn) begin
      ar_captured_q   <= 1'b0;
      ar_addr_q       <= {ADDR_W{1'b0}};
      ar_rd_pending_q <= 1'b0;
      rvalid_q        <= 1'b0;
      rdata_q         <= {DATA_W{1'b0}};
      rslverr_q       <= 1'b0;
    end else begin
      // Stage 1: capture AR address; assert rd_en (combinational below)
      if (ARVALID && ARREADY) begin
        ar_captured_q <= 1'b1;
        ar_addr_q     <= ARADDR[ADDR_W+1:2];
      end else begin
        ar_captured_q <= 1'b0;
      end

      // Stage 2: rd_en was high last cycle; regfile has now registered rd_data
      ar_rd_pending_q <= ar_captured_q;
      if (ar_rd_pending_q) begin
        rdata_q   <= rd_data; // rd_data is valid this cycle (one cycle after rd_en)
        rslverr_q <= rd_err;  // ... and so is rd_err
        rvalid_q <= 1'b1;
      end else if (RREADY && rvalid_q) begin
        rvalid_q <= 1'b0;
      end
    end
  end

  assign rd_en   = ar_captured_q;
  assign rd_addr = ar_addr_q;

  assign ARREADY = 1'b1; // always ready for read address
  assign RVALID  = rvalid_q;
  assign RDATA   = rdata_q;
  assign RRESP   = {rslverr_q, 1'b0};  // OKAY (00) or SLVERR (10)

endmodule : claude_axi4l_if_err
