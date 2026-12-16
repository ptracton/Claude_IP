// timer_axi4l.sv — AXI4-Lite top-level of the timer IP.
//
// Instantiates claude_axi4l_if_err (IP/common), timer_regfile and timer_core. Contains
// no logic: port declarations, wiring and the parameter check.
// Side-band (.agents/IP_SPEC_sideband.md, retrofit 2026-12-16): irq_o, dbg_freeze_i,
// idle_o, the underflow event evt_underflow_o (IP_SPEC_event.md) and the DFT ports;
// standard register block at 0xFC0 of the 4 KiB window; register access errors.
//
// Parameters:
//   DATA_W  : data bus width, 32 only (checked below)
//   RST_POL : reset polarity, 0 = active-low (default; carried by the bus reset pin)

module timer_axi4l #(
  parameter int unsigned DATA_W  = 32, // data width
  /* verilator lint_off UNUSEDPARAM */
  parameter int unsigned RST_POL = 0   // 0 = active-low reset; polarity carried by the bus reset pin
  /* verilator lint_on UNUSEDPARAM */
) (
  // AXI4-Lite global signals
  input  logic                  ACLK,          // AXI clock
  input  logic                  ARESETn,        // AXI active-low reset

  // Write address channel
  input  logic                  AWVALID,        // master write address valid
  output logic                  AWREADY,        // slave ready
  input  logic [11:0]           AWADDR,         // write byte address

  // Write data channel
  input  logic                  WVALID,         // master write data valid
  output logic                  WREADY,         // slave ready
  input  logic [DATA_W-1:0]     WDATA,          // write data
  input  logic [DATA_W/8-1:0]   WSTRB,          // byte write enables

  // Write response channel
  output logic                  BVALID,         // slave response valid
  input  logic                  BREADY,         // master ready
  output logic [1:0]            BRESP,          // response

  // Read address channel
  input  logic                  ARVALID,        // master read address valid
  output logic                  ARREADY,        // slave ready
  input  logic [11:0]           ARADDR,         // read byte address

  // Read data channel
  output logic                  RVALID,         // slave data valid
  input  logic                  RREADY,         // master ready
  output logic [DATA_W-1:0]     RDATA,          // read data
  output logic [1:0]            RRESP,          // response

  // Side-band (IP_SPEC_sideband.md)
  output logic                  irq_o,           // interrupt, level (IRQ_STATUS & IRQ_ENABLE)
  input  logic                  dbg_freeze_i,    // debug freeze: prescaler and counter hold
  output logic                  idle_o,          // no clock edges needed (registered)

  // Events (IP_SPEC_event.md)
  output logic                  evt_underflow_o, // one-cycle pulse per underflow (EVT_EN[0])

  // DFT
  input  logic                  test_mode_i,     // scan test mode (0 in functional use)
  input  logic                  scan_en_i        // scan shift enable (0 in functional use)
);

  // -------------------------------------------------------------------------
  // Parameter checks (rtl.md 4f, IP_SPEC_sideband.md rule 6): the timer register
  // file is 32 bits wide (doc/spec.md, timer.ip.yaml).
  // -------------------------------------------------------------------------
  generate
    if (DATA_W != 32) begin : g_chk_data_w
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_data_w ();
`else
      $error("timer_axi4l: DATA_W = %0d out of range {32}", DATA_W);
`endif
    end
  endgenerate
`ifdef __ICARUS__
  initial begin : p_chk_icarus
    if (DATA_W != 32) $fatal(1, "timer_axi4l: DATA_W = %0d out of range", DATA_W);
  end
`endif

  localparam int unsigned AddrW = 10;  // regfile word address: the whole 4 KiB window

  // -------------------------------------------------------------------------
  // Internal wires between submodules
  // -------------------------------------------------------------------------
  logic                  if_wr_en;      // regbus write enable
  logic [AddrW-1:0]      if_wr_addr;    // regbus write word address
  logic [DATA_W-1:0]     if_wr_data;    // regbus write data
  logic [DATA_W/8-1:0]   if_wr_strb;    // regbus byte strobes
  logic                  if_rd_en;      // regbus read enable
  logic [AddrW-1:0]      if_rd_addr;    // regbus read word address
  logic [DATA_W-1:0]     if_rd_data;    // regbus read data
  logic                  if_wr_err;     // regbus write error
  logic                  if_rd_err;     // regbus read error

  logic                  ctrl_en;       // CTRL.EN
  logic                  ctrl_mode;     // CTRL.MODE
  logic [7:0]            ctrl_prescale; // CTRL.PRESCALE
  logic                  ctrl_restart;  // CTRL.RESTART pulse
  logic [DATA_W-1:0]     load_val;      // LOAD
  logic                  freeze;        // debug freeze with DBG_FREEZE_EN
  logic                  soft_rst;      // soft reset pulse
  logic                  evt_en;        // EVT_EN[0]
  logic                  bus_act;       // register access this cycle

  logic [DATA_W-1:0]     hw_count_val;  // counter value
  logic                  hw_active;     // counter running
  logic                  ev_underflow;  // underflow pulse

  // -------------------------------------------------------------------------
  // Bus bridge (error-capable, IP_SPEC_if_err.md)
  // -------------------------------------------------------------------------
  claude_axi4l_if_err #(
    .DATA_W (DATA_W),
    .ADDR_W (AddrW)
  ) u_axi4l_if (
    .ACLK    (ACLK),
    .ARESETn (ARESETn),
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
    .wr_en   (if_wr_en),
    .wr_addr (if_wr_addr),
    .wr_data (if_wr_data),
    .wr_strb (if_wr_strb),
    .rd_en   (if_rd_en),
    .rd_addr (if_rd_addr),
    .rd_data (if_rd_data),
    .wr_err  (if_wr_err),
    .rd_err  (if_rd_err)
  );

  // -------------------------------------------------------------------------
  // Register file (standard block inside)
  // -------------------------------------------------------------------------
  timer_regfile u_regfile (
    .clk           (ACLK),
    .rst_n         (ARESETn),
    .wr_en         (if_wr_en),
    .wr_addr       (if_wr_addr),
    .wr_data       (if_wr_data),
    .wr_strb       (if_wr_strb),
    .rd_en         (if_rd_en),
    .rd_addr       (if_rd_addr),
    .rd_data       (if_rd_data),
    .wr_err        (if_wr_err),
    .rd_err        (if_rd_err),
    .ctrl_en       (ctrl_en),
    .ctrl_mode     (ctrl_mode),
    .ctrl_prescale (ctrl_prescale),
    .ctrl_restart  (ctrl_restart),
    .load_val      (load_val),
    .freeze        (freeze),
    .soft_rst      (soft_rst),
    .evt_en        (evt_en),
    .bus_act       (bus_act),
    .hw_count_val  (hw_count_val),
    .hw_active     (hw_active),
    .ev_underflow  (ev_underflow),
    .irq_o         (irq_o),
    .dbg_freeze_i  (dbg_freeze_i),
    .test_mode_i   (test_mode_i)
  );

  // -------------------------------------------------------------------------
  // Core logic
  // -------------------------------------------------------------------------
  timer_core #(
    .DATA_W (DATA_W)
  ) u_core (
    .clk             (ACLK),
    .rst_n           (ARESETn),
    .ctrl_en         (ctrl_en),
    .ctrl_mode       (ctrl_mode),
    .ctrl_prescale   (ctrl_prescale),
    .ctrl_restart    (ctrl_restart),
    .load_val        (load_val),
    .freeze          (freeze),
    .soft_rst        (soft_rst),
    .evt_en          (evt_en),
    .bus_act         (bus_act),
    .hw_count_val    (hw_count_val),
    .hw_active       (hw_active),
    .ev_underflow    (ev_underflow),
    .evt_underflow_o (evt_underflow_o),
    .idle_o          (idle_o),
    .test_mode_i     (test_mode_i)
  );

  //spyglass disable_block W528
  logic unused_dft;  // scan_en_i: used by the scan insertion flow, not by the RTL
  assign unused_dft = scan_en_i;
  //spyglass enable_block W528

endmodule : timer_axi4l
