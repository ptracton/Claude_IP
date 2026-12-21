// tb_fifo_sync_wb.sv - Bench of fifo_sync_wb (spec .agents/IP_SPEC_fifo.md v1.2,
// "Verification plan", bus versions; Step 4 directed tests, .agents/directed_tests.md).
//
//   Wishbone B4 driver (below) --> fifo_sync_wb (DUT) <-- native driver / checker
//                                               (fifo_tb_common.svh)
//
// Model: design/behavioral/fifo_model.sv (u_model); native side: fifo_tb_common.svh; tests:
// verification/tests/test_*.sv. // The driver is DATA_W wide (the shared tasks_wb.sv is 32-bit, directed_tests.md);
// classic single cycles, CYC / STB held until ACK_O or ERR_O. RST_I is active high.
// Languages: the DUT is the SV or the VHDL top (file list of sim_fifo.py).

`timescale 1ns / 1ps

// Reference model of the FIFO register IP (design/behavioral, on the include path).
`include "fifo_model.sv"

module tb_fifo_sync_wb #(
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

  // Wishbone B4
  logic              CYC = 1'b0, STB = 1'b0, WE = 1'b0;
  logic [11:0]       ADR = '0;
  logic [DATA_W-1:0] DAT_W = '0;
  logic [SW-1:0]     SEL = '0;
  logic [DATA_W-1:0] DAT_O;
  logic              ACK_O, ERR_O;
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
  fifo_sync_wb #(
    .DATA_W(DATA_W), .DEPTH(DEPTH), .BUS_SIDE(BUS_SIDE), .FWFT(FWFT),
    .MEM_STYLE(MEM_STYLE), .TECH(0), .ECC_EN(ECC_EN), .HAS_DMA(HAS_DMA)
  ) u_dut (
`endif
    .CLK_I(clk), .RST_I(~rst_n), .CYC_I(CYC), .STB_I(STB), .WE_I(WE), .ADR_I(ADR),
    .DAT_I(DAT_W), .SEL_I(SEL), .DAT_O(DAT_O), .ACK_O(ACK_O), .ERR_O(ERR_O),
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
  // Driver: changes at posedge + 3 ns (step); CYC / STB until ACK_O or ERR_O
  // -------------------------------------------------------------------------
  task automatic drv_bus_reset();
    CYC = 1'b0; STB = 1'b0; WE = 1'b0; ADR = '0; DAT_W = '0; SEL = '0;
  endtask

  task automatic drv_gap();
    int unsigned n;
    n = rnd_range(gap_max);
    repeat (n) begin
      CYC = 1'(rnd()); STB = 1'b0; WE = 1'(rnd()); ADR = 12'(rnd());
      step();
    end
  endtask

  task automatic wb_xfer(bit we, int unsigned a, logic [DATA_W-1:0] d, logic [SW-1:0] s);
    logic term;
    int unsigned c;
    drv_gap();
    CYC = 1'b1; STB = 1'b1; WE = we; ADR = 12'(a << 2);
    DAT_W = we ? d : '0; SEL = we ? s : '0;
    c = 0;
    do begin
      @(smp_ev); term = ACK_O | ERR_O;
      step();
      c++;
      if (c > 1000) begin fail("no ACK_O / ERR_O"); term = 1'b1; end
    end while (term !== 1'b1);
    CYC = 1'b0; STB = 1'b0;
  endtask

  task automatic drv_write(int unsigned a, logic [DATA_W-1:0] d, logic [SW-1:0] s);
    wb_xfer(1'b1, a, d, s);
  endtask

  task automatic drv_read(int unsigned a);
    wb_xfer(1'b0, a, '0, '0);
  endtask

  task automatic drv_flush();
    // transfers complete inside wb_xfer
  endtask

  // -------------------------------------------------------------------------
  // Monitor (sample point smp_ev, 6 ns after the rising edge): termination rules, scoreboard. The bridge raises wr_en / rd_en
  // in the first STB cycle and terminates in the next: a write updates the model in its
  // wr_en cycle (the regfile's write edge follows) and the response is compared at the
  // termination; a read is scored at the termination.
  // -------------------------------------------------------------------------
  logic stb_prev = 1'b0;                     // CYC & STB in the previous cycle, no termination
  logic m_wr_exp = 1'b0;                     // expected ERR_O of the write in progress

  always @(smp_ev) begin : p_mon
    if (rst_n !== 1'b1) begin
      stb_prev = 1'b0;
    end else begin
      if ($isunknown(ACK_O) || $isunknown(ERR_O)) fail("ACK_O / ERR_O unknown");
      if (ACK_O === 1'b1 && ERR_O === 1'b1) fail("ACK_O and ERR_O together");
      if ((ACK_O === 1'b1 || ERR_O === 1'b1) && !(CYC && STB))
        fail("ACK_O / ERR_O outside CYC_I & STB_I");
      if (CYC && STB && !stb_prev && WE) begin    // write enable cycle
        acc_cyc  = cyc;
        m_wr_exp = u_model.m_err_en & ~u_model.map_wr_ok(ADR[11:2]);
        u_model.sb_wr(acc_cyc, ADR[11:2], DAT_W, SEL, m_wr_exp);
      end
      if (CYC && STB && (ACK_O === 1'b1 || ERR_O === 1'b1)) begin
        if (WE) begin
          if (ERR_O !== m_wr_exp)
            fail($sformatf("write %03h: ERR_O %b, expected %b", ADR, ERR_O, m_wr_exp));
        end else begin
          acc_cyc = cyc - 1;                       // rd_en in the first STB cycle
          if ($isunknown(DAT_O)) fail($sformatf("DAT_O unknown: %h", DAT_O));
          u_model.sb_rd(acc_cyc, ADR[11:2], DAT_O, ERR_O);
        end
      end
      stb_prev = CYC && STB && !(ACK_O === 1'b1 || ERR_O === 1'b1);
      u_model.sb_cycle();
    end
  end

  initial begin : p_main
    drv_bus_reset();
    run_all_tests();
    if (n_fails() == 0) $display("PASS tb_fifo_sync_wb");
    else begin
      $display("FAIL tb_fifo_sync_wb: %0d errors", n_fails());
      $finish(1);
    end
    $finish;
  end

  initial begin : p_timeout
    #100ms;
    $display("FAIL tb_fifo_sync_wb: timeout");
    $finish(1);
  end

endmodule : tb_fifo_sync_wb
