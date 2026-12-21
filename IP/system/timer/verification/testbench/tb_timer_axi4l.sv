// tb_timer_axi4l.sv — AXI4-Lite testbench for timer IP.
//
// Instantiates timer_axi4l and drives the AXI4-Lite bus to run all directed tests.
// No compile-time defines are used to select the DUT — this file always
// instantiates timer_axi4l explicitly.

`timescale 1ns / 1ps

module tb_timer_axi4l;

  // -------------------------------------------------------------------------
  // Clock and reset
  // -------------------------------------------------------------------------
  logic clk;
  logic rst_n;

  // First edge at 35 ns, not 5 ns (2026-12-19): with SDF delays a gate-level netlist's nets
  // are X from time 0 until they settle (SAED90: past 5 ns). A flop that captures X at the
  // first edge can stay X under reset, because SAED90's MUX21X1 model outputs X on an X
  // select even when both inputs are equal (count bits mux on their own Q). See
  // synthesis/known_issues.md.
  initial begin
    clk = 1'b0;
    #30;
    forever #5 clk = ~clk;
  end

  // -------------------------------------------------------------------------
  // AXI4-Lite bus signals
  // -------------------------------------------------------------------------
  logic        AWVALID;
  logic        AWREADY;
  logic [11:0] AWADDR;

  logic        WVALID;
  logic        WREADY;
  logic [31:0] WDATA;
  logic [3:0]  WSTRB;

  logic        BVALID;
  logic        BREADY;
  logic [1:0]  BRESP;

  logic        ARVALID;
  logic        ARREADY;
  logic [11:0] ARADDR;

  logic        RVALID;
  logic        RREADY;
  logic [31:0] RDATA;
  logic [1:0]  RRESP;

  // -------------------------------------------------------------------------
  // IP outputs
  // -------------------------------------------------------------------------
  logic irq_o;                   // interrupt (IRQ_STATUS & IRQ_ENABLE)
  logic idle_o;                  // idle (clock may be gated)
  logic evt_underflow_o;         // underflow event (EVT_EN[0])
  logic dbg_freeze_i = 1'b0;     // debug freeze (test_sideband drives it)
  logic test_mode_i  = 1'b0;     // DFT test mode (test_sideband drives it)
  logic scan_en_i    = 1'b0;     // DFT scan enable (tied off)

  // -------------------------------------------------------------------------
  // DUT instantiation — timer_axi4l (explicit)
  // -------------------------------------------------------------------------
  timer_axi4l #(
    .DATA_W  (32),
    .RST_POL (0)
  ) u_dut (
    .ACLK       (clk),
    .ARESETn    (rst_n),
    .AWVALID    (AWVALID),
    .AWREADY    (AWREADY),
    .AWADDR     (AWADDR),
    .WVALID     (WVALID),
    .WREADY     (WREADY),
    .WDATA      (WDATA),
    .WSTRB      (WSTRB),
    .BVALID     (BVALID),
    .BREADY     (BREADY),
    .BRESP      (BRESP),
    .ARVALID    (ARVALID),
    .ARREADY    (ARREADY),
    .ARADDR     (ARADDR),
    .RVALID     (RVALID),
    .RREADY     (RREADY),
    .RDATA      (RDATA),
    .RRESP      (RRESP),
    .irq_o           (irq_o),
    .dbg_freeze_i    (dbg_freeze_i),
    .idle_o          (idle_o),
    .evt_underflow_o (evt_underflow_o),
    .test_mode_i     (test_mode_i),
    .scan_en_i       (scan_en_i)
  );

  // -------------------------------------------------------------------------
  // BFM task library and directed test tasks
  // -------------------------------------------------------------------------
  `include "tasks_axi4l.sv"
  `include "ip_test_pkg.sv"
  `include "test_reset.sv"
  `include "test_rw.sv"
  `include "test_back2back.sv"
  `include "test_strobe.sv"
  `include "test_timer_ops.sv"
  `include "test_sideband.sv"

  // -------------------------------------------------------------------------
  // Waveform dump
  // -------------------------------------------------------------------------
  // $vcdpluson is a VCS-only PLI task; Xcelium's xrun aborts if it is
  // referenced without being registered, so it must be excluded from any
  // non-VCS compile.  VCS predefines the `VCS macro automatically.
`ifdef VCS
  initial $vcdpluson(0, tb_timer_axi4l);
`endif

  // Xcelium: $shm_open/$shm_probe write a SimVision waveform database to
  // waves.shm/ in the sim work directory.  INCA is predefined by xrun.
`ifdef INCA
  initial begin
    $shm_open("waves.shm");
    $shm_probe(tb_timer_axi4l, "AS");
  end
`endif

  // -------------------------------------------------------------------------
  // Simulation timeout watchdog
  // -------------------------------------------------------------------------
  initial begin
    #1000000;
    $display("FAIL tb_timer_axi4l: simulation timeout");
    $finish(1);
  end

  // -------------------------------------------------------------------------
  // Test stimulus
  // -------------------------------------------------------------------------
  initial begin
    AWVALID = 1'b0;
    AWADDR  = 12'h000;
    WVALID  = 1'b0;
    WDATA   = 32'h0;
    WSTRB   = 4'hF;
    BREADY  = 1'b1;
    ARVALID = 1'b0;
    ARADDR  = 12'h000;
    RREADY  = 1'b1;

    apply_reset(8);

    test_reset;
    test_rw;
    test_back2back;
    test_strobe;
    test_timer_ops;
    test_sideband;

    $display("PASS tb_timer_axi4l: all tests passed");
    $finish;
  end

endmodule : tb_timer_axi4l
