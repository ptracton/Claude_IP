// tb_timer_apb.sv — APB4 testbench for timer IP.
//
// Instantiates timer_apb and drives the APB4 bus to run all directed tests.
// No compile-time defines are used to select the DUT — this file always
// instantiates timer_apb explicitly.
//
// Test sequence:
//   1. apply_reset   — deassert reset, verify clean state
//   2. test_reset    — verify register reset values
//   3. test_rw       — write-then-read-back RW registers
//   4. test_back2back — back-to-back transactions
//   5. test_strobe   — byte-enable combinations
//   6. test_timer_ops — timer functional tests
//   7. test_sideband  — standard block, errors, freeze, soft reset, idle_o
//
// On success prints "PASS" and calls $finish.
// On any assertion failure calls $finish(1).

`timescale 1ns / 1ps

module tb_timer_apb;

  // -------------------------------------------------------------------------
  // Clock and reset
  // -------------------------------------------------------------------------
  logic clk;   // 10 ns period (100 MHz)
  logic rst_n; // synchronous active-low reset

  // Clock generator: 10 ns period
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
  // APB4 bus signals — driven by BFM tasks
  // -------------------------------------------------------------------------
  logic        PSEL;
  logic        PENABLE;
  logic [11:0] PADDR;
  logic        PWRITE;
  logic [31:0] PWDATA;
  logic [3:0]  PSTRB;
  logic [31:0] PRDATA;
  logic        PREADY;
  logic        PSLVERR;

  // -------------------------------------------------------------------------
  // Side-band — observable / driven by the timer_ops and sideband tests
  // -------------------------------------------------------------------------
  logic irq_o;                   // interrupt (IRQ_STATUS & IRQ_ENABLE)
  logic idle_o;                  // idle (clock may be gated)
  logic evt_underflow_o;         // underflow event (EVT_EN[0])
  logic dbg_freeze_i = 1'b0;     // debug freeze (test_sideband drives it)
  logic test_mode_i  = 1'b0;     // DFT test mode (test_sideband drives it)
  logic scan_en_i    = 1'b0;     // DFT scan enable (tied off)

  // -------------------------------------------------------------------------
  // DUT instantiation — timer_apb (explicit, no defines)
  // -------------------------------------------------------------------------
  timer_apb #(
    .DATA_W  (32),
    .RST_POL (0)
  ) u_dut (
    .PCLK       (clk),
    .PRESETn    (rst_n),
    .PSEL       (PSEL),
    .PENABLE    (PENABLE),
    .PADDR      (PADDR),
    .PWRITE     (PWRITE),
    .PWDATA     (PWDATA),
    .PSTRB      (PSTRB),
    .PRDATA     (PRDATA),
    .PREADY     (PREADY),
    .PSLVERR    (PSLVERR),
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
  `include "tasks_apb.sv"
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
  initial $vcdpluson(0, tb_timer_apb);
`endif

  // Xcelium: $shm_open/$shm_probe write a SimVision waveform database to
  // waves.shm/ in the sim work directory.  INCA is predefined by xrun.
`ifdef INCA
  initial begin
    $shm_open("waves.shm");
    $shm_probe(tb_timer_apb, "AS");
  end
`endif

  // -------------------------------------------------------------------------
  // Simulation timeout watchdog (fail-safe)
  // -------------------------------------------------------------------------
  initial begin
    #1000000; // 1 ms @ 1 ns resolution
    $display("FAIL tb_timer_apb: simulation timeout");
    $finish(1);
  end

  // -------------------------------------------------------------------------
  // Test stimulus
  // -------------------------------------------------------------------------
  initial begin
    // Initialise all bus signals to idle state before reset
    PSEL    = 1'b0;
    PENABLE = 1'b0;
    PADDR   = 12'h000;
    PWRITE  = 1'b0;
    PWDATA  = 32'h0;
    PSTRB   = 4'hF;

    // Apply reset for 8 cycles
    apply_reset(8);

    // Run directed tests
    test_reset;
    test_rw;
    test_back2back;
    test_strobe;
    test_timer_ops;
    test_sideband;

    // All tests passed
    $display("PASS tb_timer_apb: all tests passed");
    $finish;
  end

endmodule : tb_timer_apb
