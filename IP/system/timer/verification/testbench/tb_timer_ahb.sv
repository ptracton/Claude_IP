// tb_timer_ahb.sv — AHB-Lite testbench for timer IP.
//
// Instantiates timer_ahb and drives the AHB-Lite bus to run all directed tests.
// No compile-time defines are used to select the DUT — this file always
// instantiates timer_ahb explicitly.

`timescale 1ns / 1ps

module tb_timer_ahb;

  // -------------------------------------------------------------------------
  // Clock and reset
  // -------------------------------------------------------------------------
  logic clk;   // 10 ns period
  logic rst_n; // synchronous active-low reset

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
  // AHB-Lite bus signals
  // -------------------------------------------------------------------------
  logic        HSEL;
  logic [11:0] HADDR;
  logic [1:0]  HTRANS;
  logic        HWRITE;
  logic [31:0] HWDATA;
  logic [3:0]  HWSTRB;
  logic [31:0] HRDATA;
  logic        HREADY;
  logic        HRESP;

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
  // DUT instantiation — timer_ahb (explicit)
  // -------------------------------------------------------------------------
  timer_ahb #(
    .DATA_W  (32),
    .RST_POL (0)
  ) u_dut (
    .HCLK       (clk),
    .HRESETn    (rst_n),
    .HSEL       (HSEL),
    .HADDR      (HADDR),
    .HTRANS     (HTRANS),
    .HWRITE     (HWRITE),
    .HWDATA     (HWDATA),
    .HWSTRB     (HWSTRB),
    .HRDATA     (HRDATA),
    .HREADY     (HREADY),
    .HRESP      (HRESP),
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
  `include "tasks_ahb.sv"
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
  initial $vcdpluson(0, tb_timer_ahb);
`endif

  // Xcelium: $shm_open/$shm_probe write a SimVision waveform database to
  // waves.shm/ in the sim work directory.  INCA is predefined by xrun.
`ifdef INCA
  initial begin
    $shm_open("waves.shm");
    $shm_probe(tb_timer_ahb, "AS");
  end
`endif

  // -------------------------------------------------------------------------
  // Simulation timeout watchdog
  // -------------------------------------------------------------------------
  initial begin
    #1000000;
    $display("FAIL tb_timer_ahb: simulation timeout");
    $finish(1);
  end

  // -------------------------------------------------------------------------
  // Test stimulus
  // -------------------------------------------------------------------------
  initial begin
    HSEL   = 1'b0;
    HADDR  = 12'h000;
    HTRANS = 2'b00; // IDLE
    HWRITE = 1'b0;
    HWDATA = 32'h0;
    HWSTRB = 4'hF;

    apply_reset(8);

    test_reset;
    test_rw;
    test_back2back;
    test_strobe;
    test_timer_ops;
    test_sideband;

    $display("PASS tb_timer_ahb: all tests passed");
    $finish;
  end

endmodule : tb_timer_ahb
