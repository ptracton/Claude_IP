// tb_fifo_sync_apb.sv - Bench of fifo_sync_apb (spec .agents/IP_SPEC_fifo.md v1.2,
// "Verification plan", bus versions; Step 4 directed tests, .agents/directed_tests.md).
//
//   APB4 driver (below) --> fifo_sync_apb (DUT) <-- native driver / checker
//                                               (fifo_tb_common.svh)
//
// Model: design/behavioral/fifo_model.sv (u_model); native side: fifo_tb_common.svh; tests:
// verification/tests/test_*.sv. The driver is DATA_W wide (the shared tasks_apb.sv is
// 32-bit, directed_tests.md); the APB4 bridge is DATA_W 32 only (D-F9).
// Languages: the DUT is the SV or the VHDL top (file list of sim_fifo.py).

`timescale 1ns / 1ps

// Reference model of the FIFO register IP (design/behavioral, on the include path).
`include "fifo_model.sv"

module tb_fifo_sync_apb #(
  parameter int unsigned DATA_W    = 32,
  parameter int unsigned DEPTH     = 16,
  parameter int unsigned BUS_SIDE  = 0,
  parameter int unsigned FWFT      = 0,
  parameter int unsigned MEM_STYLE = 0,
  parameter int unsigned ECC_EN    = 0,
  parameter int unsigned HAS_DMA   = 0
);

  localparam int unsigned SW = DATA_W / 8;

  logic clk = 1'b0;
  logic rst_n = 1'b0;
  // Clock starts at 30 ns, first edge at 35 ns: a gate-level netlist settles from its time-0 X
  // state first (.agents/directed_tests.md, "Write SV testbenches").
  initial begin : p_clk_start
    #30;
    forever #5 clk = ~clk;
  end

  // APB4
  logic              PSEL = 1'b0, PENABLE = 1'b0, PWRITE = 1'b0;
  logic [11:0]       PADDR = '0;
  logic [DATA_W-1:0] PWDATA = '0;
  logic [SW-1:0]     PSTRB = '0;
  logic [DATA_W-1:0] PRDATA;
  logic              PREADY, PSLVERR;
  // native, side-band, DMA, DFT
  logic              fifo_wr_en, fifo_rd_en;
  logic [DATA_W-1:0] fifo_wr_data, fifo_rd_data;
  logic              fifo_full, fifo_empty, fifo_ecc_uncorr;
  logic              irq_o, idle_o, dma_tx_req_o, dma_rx_req_o;
  logic              dbg_freeze_i = 1'b0, dma_tx_ack_i = 1'b0, dma_rx_ack_i = 1'b0;
  logic              test_mode_i = 1'b0, scan_en_i = 1'b0;

  // Gate level (synthesis/run_vendor_synth.py --gls): +define+CLAUDE_POSTSYN and
  // +define+CLAUDE_DUT=<netlist module>, the netlist has no parameters.
`ifdef CLAUDE_POSTSYN
  `CLAUDE_DUT u_dut (
`else
  fifo_sync_apb #(
    .DATA_W(DATA_W), .DEPTH(DEPTH), .BUS_SIDE(BUS_SIDE), .FWFT(FWFT),
    .MEM_STYLE(MEM_STYLE), .TECH(0), .ECC_EN(ECC_EN), .HAS_DMA(HAS_DMA)
  ) u_dut (
`endif
    .PCLK(clk), .PRESETn(rst_n), .PSEL(PSEL), .PENABLE(PENABLE), .PADDR(PADDR),
    .PWRITE(PWRITE), .PWDATA(PWDATA), .PSTRB(PSTRB), .PRDATA(PRDATA), .PREADY(PREADY),
    .PSLVERR(PSLVERR),
    .fifo_wr_en(fifo_wr_en), .fifo_wr_data(fifo_wr_data), .fifo_full(fifo_full),
    .fifo_rd_en(fifo_rd_en), .fifo_rd_data(fifo_rd_data), .fifo_empty(fifo_empty),
    .fifo_ecc_uncorr(fifo_ecc_uncorr), .irq_o(irq_o), .dbg_freeze_i(dbg_freeze_i),
    .idle_o(idle_o), .dma_tx_req_o(dma_tx_req_o), .dma_tx_ack_i(dma_tx_ack_i),
    .dma_rx_req_o(dma_rx_req_o), .dma_rx_ack_i(dma_rx_ack_i), .test_mode_i(test_mode_i),
    .scan_en_i(scan_en_i));

  // Reference model (design/behavioral/fifo_model.sv): the monitor below reports every
  // completed transfer to it; it checks the responses, the native port and the side band.
  fifo_model #(
    .DATA_W(DATA_W), .DEPTH(DEPTH), .BUS_SIDE(BUS_SIDE), .FWFT(FWFT),
    .MEM_STYLE(MEM_STYLE), .ECC_EN(ECC_EN), .HAS_DMA(HAS_DMA)
  ) u_model (
    .clk(clk), .fifo_wr_en(fifo_wr_en), .fifo_wr_data(fifo_wr_data), .fifo_full(fifo_full),
    .fifo_rd_en(fifo_rd_en), .fifo_rd_data(fifo_rd_data), .fifo_empty(fifo_empty),
    .fifo_ecc_uncorr(fifo_ecc_uncorr), .irq_o(irq_o), .dbg_freeze_i(dbg_freeze_i),
    .idle_o(idle_o), .dma_tx_req_o(dma_tx_req_o), .dma_tx_ack_i(dma_tx_ack_i),
    .dma_rx_req_o(dma_rx_req_o), .dma_rx_ack_i(dma_rx_ack_i), .test_mode_i(test_mode_i));

  `include "fifo_tb_common.svh"
  `include "test_reset.sv"
  `include "test_rw.sv"
  `include "test_strobe.sv"
  `include "test_back2back.sv"
  `include "test_fifo_ops.sv"
  `include "test_sideband.sv"

  // -------------------------------------------------------------------------
  // Driver: changes at posedge + 3 ns (step); SETUP, then ACCESS until PREADY
  // -------------------------------------------------------------------------
  task automatic drv_bus_reset();
    PSEL = 1'b0; PENABLE = 1'b0; PWRITE = 1'b0; PADDR = '0; PWDATA = '0; PSTRB = '0;
  endtask

  task automatic drv_gap();
    int unsigned n;
    n = rnd_range(gap_max);
    if (n != 0) begin
      // idle: address and direction are don't-care, driven with junk
      PSEL = 1'b0; PENABLE = 1'b0; PWRITE = 1'(rnd()); PADDR = 12'(rnd());
      repeat (n) step();
    end
  endtask

  task automatic apb_xfer(bit we, int unsigned a, logic [DATA_W-1:0] d, logic [SW-1:0] s);
    logic rdy;
    drv_gap();
    PSEL = 1'b1; PENABLE = 1'b0; PWRITE = we; PADDR = 12'(a << 2);
    PWDATA = we ? d : '0; PSTRB = we ? s : '0;
    step();
    PENABLE = 1'b1;
    do begin
      @(smp_ev); rdy = PREADY;
      step();
    end while (rdy !== 1'b1);
    PSEL = 1'b0; PENABLE = 1'b0; PWRITE = 1'b0; PSTRB = '0;
  endtask

  task automatic drv_write(int unsigned a, logic [DATA_W-1:0] d, logic [SW-1:0] s);
    apb_xfer(1'b1, a, d, s);
  endtask

  task automatic drv_read(int unsigned a);
    apb_xfer(1'b0, a, '0, '0);
  endtask

  task automatic drv_flush();
    // APB transfers complete inside apb_xfer
  endtask

  // -------------------------------------------------------------------------
  // Monitor (sample point smp_ev, 6 ns after the rising edge): protocol checks, scoreboard
  // -------------------------------------------------------------------------
  always @(smp_ev) begin : p_mon
    if (rst_n === 1'b1) begin
      if ($isunknown(PREADY) || $isunknown(PSLVERR)) fail("PREADY / PSLVERR unknown");
      if (PSLVERR === 1'b1 && !(PSEL && PENABLE)) fail("PSLVERR outside ACCESS");
      if (PSEL && PENABLE && PREADY) begin
        acc_cyc = PWRITE ? cyc : cyc - 1;          // wr_en in ACCESS, rd_en in SETUP
        if (PWRITE) u_model.sb_wr(acc_cyc, PADDR[11:2], PWDATA, PSTRB, PSLVERR);
        else begin
          if ($isunknown(PRDATA)) fail($sformatf("PRDATA unknown: %h", PRDATA));
          u_model.sb_rd(acc_cyc, PADDR[11:2], PRDATA, PSLVERR);
        end
      end
      u_model.sb_cycle();
    end
  end

  initial begin : p_main
    drv_bus_reset();
    run_all_tests();
    if (n_fails() == 0) $display("PASS tb_fifo_sync_apb");
    else begin
      $display("FAIL tb_fifo_sync_apb: %0d errors", n_fails());
      $finish(1);
    end
    $finish;
  end

  initial begin : p_timeout
    #100ms;
    $display("FAIL tb_fifo_sync_apb: timeout");
    $finish(1);
  end

endmodule : tb_fifo_sync_apb
