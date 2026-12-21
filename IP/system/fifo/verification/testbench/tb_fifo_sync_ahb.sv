// tb_fifo_sync_ahb.sv - Bench of fifo_sync_ahb (spec .agents/IP_SPEC_fifo.md v1.2,
// "Verification plan", bus versions; Step 4 directed tests, .agents/directed_tests.md).
//
//   AHB-Lite driver (below) --> fifo_sync_ahb (DUT) <-- native driver / checker
//                                               (fifo_tb_common.svh)
//
// Model: design/behavioral/fifo_model.sv (u_model); native side: fifo_tb_common.svh; tests:
// verification/tests/test_*.sv. // The driver is DATA_W wide (the shared tasks_ahb.sv is 32-bit and idles after every
// transfer, directed_tests.md); it pipelines the next address phase into the data phase.
// Languages: the DUT is the SV or the VHDL top (file list of sim_fifo.py).

`timescale 1ns / 1ps

// Reference model of the FIFO register IP (design/behavioral, on the include path).
`include "fifo_model.sv"

module tb_fifo_sync_ahb #(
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

  localparam logic [1:0] IDLE = 2'b00, NONSEQ = 2'b10;

  // AHB-Lite
  logic              HSEL = 1'b0, HWRITE = 1'b0;
  logic [1:0]        HTRANS = IDLE;
  logic [11:0]       HADDR = '0;
  logic [DATA_W-1:0] HWDATA = '0;
  logic [SW-1:0]     HWSTRB = '0;
  logic [DATA_W-1:0] HRDATA;
  logic              HREADY, HRESP;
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
  fifo_sync_ahb #(
    .DATA_W(DATA_W), .DEPTH(DEPTH), .BUS_SIDE(BUS_SIDE), .FWFT(FWFT),
    .MEM_STYLE(MEM_STYLE), .TECH(0), .ECC_EN(ECC_EN), .HAS_DMA(HAS_DMA)
  ) u_dut (
`endif
    .HCLK(clk), .HRESETn(rst_n), .HSEL(HSEL), .HADDR(HADDR), .HTRANS(HTRANS),
    .HWRITE(HWRITE), .HWDATA(HWDATA), .HWSTRB(HWSTRB), .HRDATA(HRDATA), .HREADY(HREADY),
    .HRESP(HRESP),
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
  // Driver: changes at posedge + 3 ns (step). Address phase until accepted, then the
  // data phase (HWDATA / HWSTRB) overlapping the next call's address phase.
  // -------------------------------------------------------------------------
  logic              dp_valid = 1'b0;       // monitor: a data phase is in progress
  logic              dp_write = 1'b0;
  int unsigned       dp_addr = 0;
  int unsigned       dp_len = 0;
  logic [DATA_W-1:0] dp_rdata = '0;

  task automatic drv_bus_reset();
    HSEL = 1'b0; HTRANS = IDLE; HWRITE = 1'b0; HADDR = '0; HWDATA = '0; HWSTRB = '0;
  endtask

  task automatic drv_gap();
    int unsigned n;
    n = rnd_range(gap_max);
    repeat (n) begin
      // no transfer: HSEL = 0 (a NONSEQ for another slave) or HTRANS = IDLE
      if (rnd() % 2) begin HSEL = 1'b0; HTRANS = NONSEQ; end
      else begin HSEL = 1'b1; HTRANS = IDLE; end
      HWRITE = 1'(rnd()); HADDR = 12'(rnd());
      step();
    end
  endtask

  task automatic ahb_xfer(bit we, int unsigned a, logic [DATA_W-1:0] d, logic [SW-1:0] s);
    logic rdy;
    drv_gap();
    HSEL = 1'b1; HTRANS = NONSEQ; HWRITE = we; HADDR = 12'(a << 2);
    do begin
      @(smp_ev); rdy = HREADY;
      step();
    end while (rdy !== 1'b1);
    HWDATA = we ? d : '0;
    HWSTRB = we ? s : '0;
    HSEL = 1'b0; HTRANS = IDLE;
  endtask

  task automatic drv_write(int unsigned a, logic [DATA_W-1:0] d, logic [SW-1:0] s);
    ahb_xfer(1'b1, a, d, s);
  endtask

  task automatic drv_read(int unsigned a);
    ahb_xfer(1'b0, a, '0, '0);
  endtask

  task automatic drv_flush();
    while (dp_valid) step();
  endtask

  // -------------------------------------------------------------------------
  // Monitor (sample point smp_ev, 6 ns after the rising edge): ERROR response shape, scoreboard at the end of each data phase
  // -------------------------------------------------------------------------
  logic dp_err1 = 1'b0;                     // previous cycle: first ERROR cycle

  always @(smp_ev) begin : p_mon
    if (rst_n !== 1'b1) begin
      dp_valid = 1'b0;
      dp_len   = 0;
      dp_err1  = 1'b0;
    end else begin
      if ($isunknown(HREADY) || $isunknown(HRESP)) fail("HREADY / HRESP unknown");
      if (dp_err1 && !(HRESP === 1'b1 && HREADY === 1'b1))
        fail("ERROR response: first cycle not followed by HRESP = 1, HREADY = 1");
      if (!dp_err1 && HRESP === 1'b1 && HREADY === 1'b1)
        fail("ERROR response: HRESP = 1 with HREADY = 1 without the HREADY = 0 cycle");
      dp_err1 = (HRESP === 1'b1 && HREADY === 1'b0);
      if (!dp_valid) begin
        if (HRESP !== 1'b0 || HREADY !== 1'b1) fail("HRESP / HREADY not OKAY / 1 outside a data phase");
      end else begin
        dp_len++;
        if (!dp_write && dp_len == 2) dp_rdata = HRDATA;
        if (HREADY === 1'b1) begin
          acc_cyc = cyc - (dp_len - 1);            // enable in the first data-phase cycle
          if (dp_write) u_model.sb_wr(acc_cyc, dp_addr, HWDATA, HWSTRB, HRESP);
          else begin
            if ($isunknown(dp_rdata)) fail($sformatf("HRDATA unknown: %h", dp_rdata));
            u_model.sb_rd(acc_cyc, dp_addr, dp_rdata, HRESP);
          end
        end
      end
      // address phase accepted at the coming edge: data phase from the next cycle
      if (HREADY === 1'b1) begin
        dp_valid = HSEL && (HTRANS == NONSEQ);
        dp_write = HWRITE;
        dp_addr  = HADDR[11:2];
        dp_len   = 0;
      end
      u_model.sb_cycle();
    end
  end

  initial begin : p_main
    drv_bus_reset();
    run_all_tests();
    if (n_fails() == 0) $display("PASS tb_fifo_sync_ahb");
    else begin
      $display("FAIL tb_fifo_sync_ahb: %0d errors", n_fails());
      $finish(1);
    end
    $finish;
  end

  initial begin : p_timeout
    #100ms;
    $display("FAIL tb_fifo_sync_ahb: timeout");
    $finish(1);
  end

endmodule : tb_fifo_sync_ahb
