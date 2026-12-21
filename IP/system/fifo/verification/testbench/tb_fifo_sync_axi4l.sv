// tb_fifo_sync_axi4l.sv - Bench of fifo_sync_axi4l (spec .agents/IP_SPEC_fifo.md v1.2,
// "Verification plan", bus versions; Step 4 directed tests, .agents/directed_tests.md).
//
//   AXI4-Lite driver (below) --> fifo_sync_axi4l (DUT) <-- native driver / checker
//                                               (fifo_tb_common.svh)
//
// Model: design/behavioral/fifo_model.sv (u_model); native side: fifo_tb_common.svh; tests:
// verification/tests/test_*.sv. // The driver is DATA_W wide (the shared tasks_axi4l.sv is 32-bit, directed_tests.md);
// AW / W / B / AR / R with random valid delays and ready back-pressure (bp_max).
// Languages: the DUT is the SV or the VHDL top (file list of sim_fifo.py).

`timescale 1ns / 1ps

// Reference model of the FIFO register IP (design/behavioral, on the include path).
`include "fifo_model.sv"

module tb_fifo_sync_axi4l #(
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

  // AXI4-Lite
  logic              AWVALID = 1'b0, WVALID = 1'b0, BREADY = 1'b0, ARVALID = 1'b0, RREADY = 1'b0;
  logic [11:0]       AWADDR = '0, ARADDR = '0;
  logic [DATA_W-1:0] WDATA = '0;
  logic [SW-1:0]     WSTRB = '0;
  logic              AWREADY, WREADY, BVALID, ARREADY, RVALID;
  logic [1:0]        BRESP, RRESP;
  logic [DATA_W-1:0] RDATA;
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
  fifo_sync_axi4l #(
    .DATA_W(DATA_W), .DEPTH(DEPTH), .BUS_SIDE(BUS_SIDE), .FWFT(FWFT),
    .MEM_STYLE(MEM_STYLE), .TECH(0), .ECC_EN(ECC_EN), .HAS_DMA(HAS_DMA)
  ) u_dut (
`endif
    .ACLK(clk), .ARESETn(rst_n), .AWVALID(AWVALID), .AWREADY(AWREADY), .AWADDR(AWADDR),
    .WVALID(WVALID), .WREADY(WREADY), .WDATA(WDATA), .WSTRB(WSTRB), .BVALID(BVALID),
    .BREADY(BREADY), .BRESP(BRESP), .ARVALID(ARVALID), .ARREADY(ARREADY), .ARADDR(ARADDR),
    .RVALID(RVALID), .RREADY(RREADY), .RDATA(RDATA), .RRESP(RRESP),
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
  // Driver: changes at posedge + 3 ns (step); one transfer at a time, random channel
  // delays and response back-pressure up to bp_max cycles.
  // -------------------------------------------------------------------------
  function automatic logic rnd_ready();
    return (bp_max == 0) ? 1'b1 : (rnd() % 2 == 0);
  endfunction

  task automatic drv_bus_reset();
    AWVALID = 1'b0; WVALID = 1'b0; BREADY = 1'b0; ARVALID = 1'b0; RREADY = 1'b0;
    AWADDR = '0; ARADDR = '0; WDATA = '0; WSTRB = '0;
  endtask

  task automatic drv_gap();
    int unsigned n;
    n = rnd_range(gap_max);
    repeat (n) begin
      BREADY = rnd_ready(); RREADY = rnd_ready();
      step();
    end
  endtask

  task automatic drv_write(int unsigned a, logic [DATA_W-1:0] d, logic [SW-1:0] s);
    int unsigned aw_dly, w_dly, c;
    bit aw_done, w_done, b_done;
    logic aw_hs, w_hs, b_hs;
    drv_gap();
    aw_dly = rnd_range(bp_max); w_dly = rnd_range(bp_max);
    aw_done = 0; w_done = 0; b_done = 0; c = 0;
    while (!b_done) begin
      AWVALID = !aw_done && (c >= aw_dly);
      AWADDR  = AWVALID ? 12'(a << 2) : 12'(rnd());
      WVALID  = !w_done && (c >= w_dly);
      WDATA   = WVALID ? d : rnd_data();
      WSTRB   = WVALID ? s : SW'(rnd());
      BREADY  = rnd_ready();
      @(smp_ev);
      aw_hs = AWVALID && AWREADY; w_hs = WVALID && WREADY; b_hs = BVALID && BREADY;
      step();
      if (aw_hs) aw_done = 1;
      if (w_hs) w_done = 1;
      if (b_hs) b_done = 1;
      c++;
      if (c > 1000) begin fail("write: no response"); b_done = 1; end
    end
    AWVALID = 1'b0; WVALID = 1'b0;
  endtask

  task automatic drv_read(int unsigned a);
    int unsigned ar_dly, c;
    bit ar_done, r_done;
    logic ar_hs, r_hs;
    drv_gap();
    ar_dly = rnd_range(bp_max);
    ar_done = 0; r_done = 0; c = 0;
    while (!r_done) begin
      ARVALID = !ar_done && (c >= ar_dly);
      ARADDR  = ARVALID ? 12'(a << 2) : 12'(rnd());
      RREADY  = rnd_ready();
      @(smp_ev);
      ar_hs = ARVALID && ARREADY; r_hs = RVALID && RREADY;
      step();
      if (ar_hs) ar_done = 1;
      if (r_hs) r_done = 1;
      c++;
      if (c > 1000) begin fail("read: no response"); r_done = 1; end
    end
    ARVALID = 1'b0;
  endtask

  task automatic drv_flush();
    // transfers complete inside drv_write / drv_read
  endtask

  // -------------------------------------------------------------------------
  // Monitor (sample point smp_ev, 6 ns after the rising edge). The bridge raises wr_en in the cycle after it holds both AW
  // and W (BVALID one cycle later): the model is updated in that cycle (the regfile's
  // write edge follows), the response compared at the B handshake.
  // -------------------------------------------------------------------------
  int unsigned       m_aw_addr = 0, m_ar_addr = 0, m_ar_cyc = 0;
  bit                m_aw = 0, m_w = 0, m_ar = 0, m_wr_due = 0, m_wr_done = 0;
  logic [DATA_W-1:0] m_wdata;
  logic [SW-1:0]     m_wstrb;
  logic              m_wr_exp = 1'b0;      // expected BRESP[1]
  logic              p_bvalid = 1'b0, p_bready = 1'b0, p_rvalid = 1'b0, p_rready = 1'b0;
  logic [1:0]        p_bresp, p_rresp;
  logic [DATA_W-1:0] p_rdata;

  always @(smp_ev) begin : p_mon
    if (rst_n !== 1'b1) begin
      m_aw = 0; m_w = 0; m_ar = 0; m_wr_due = 0; m_wr_done = 0;
      p_bvalid = 1'b0; p_rvalid = 1'b0;
    end else begin
      if ((^{AWREADY, WREADY, BVALID, ARREADY, RVALID}) === 1'bx) fail("handshake output unknown");
      if (BVALID === 1'b1 && BRESP !== 2'b00 && BRESP !== 2'b10) fail($sformatf("BRESP %b", BRESP));
      if (RVALID === 1'b1 && RRESP !== 2'b00 && RRESP !== 2'b10) fail($sformatf("RRESP %b", RRESP));
      if (p_bvalid && !p_bready && (BVALID !== 1'b1 || BRESP !== p_bresp))
        fail("BVALID dropped or BRESP changed before BREADY");
      if (p_rvalid && !p_rready && (RVALID !== 1'b1 || RRESP !== p_rresp || RDATA !== p_rdata))
        fail("RVALID dropped or RRESP / RDATA changed before RREADY");
      // the write enable cycle: one cycle after both AW and W are held
      if (m_wr_due) begin
        m_wr_exp = u_model.m_err_en & ~u_model.map_wr_ok(m_aw_addr);
        acc_cyc  = cyc;                            // wr_en now
        u_model.sb_wr(acc_cyc, m_aw_addr, m_wdata, m_wstrb, m_wr_exp);
        m_wr_due = 0;
        m_wr_done = 1;
      end
      if (AWVALID && AWREADY) begin m_aw = 1; m_aw_addr = AWADDR[11:2]; end
      if (WVALID && WREADY) begin m_w = 1; m_wdata = WDATA; m_wstrb = WSTRB; end
      if (m_aw && m_w && !m_wr_done && !m_wr_due) m_wr_due = 1;
      if (m_ar && cyc == m_ar_cyc) u_model.sb_rd_snap();   // the rd_en cycle
      if (ARVALID && ARREADY) begin                // rd_en in the next cycle
        m_ar = 1; m_ar_addr = ARADDR[11:2]; m_ar_cyc = cyc + 1;
        u_model.mark_act(m_ar_cyc);                        // now: the response comes 2+ cycles later
      end
      if (BVALID === 1'b1 && BREADY) begin
        if (!m_wr_done) fail("write response before the write");
        if (BRESP[1] !== m_wr_exp)
          fail($sformatf("write %03h: BRESP %b, expected error %b", m_aw_addr << 2, BRESP,
                         m_wr_exp));
        m_aw = 0; m_w = 0; m_wr_done = 0;
      end
      if (RVALID === 1'b1 && RREADY) begin
        if (!m_ar) fail("read response without a read request");
        if ($isunknown(RDATA)) fail($sformatf("RDATA unknown: %h", RDATA));
        acc_cyc = m_ar_cyc;
        u_model.sb_rd(acc_cyc, m_ar_addr, RDATA, RRESP[1]);
        m_ar = 0;
      end
      p_bvalid = BVALID; p_bready = BREADY; p_bresp = BRESP;
      p_rvalid = RVALID; p_rready = RREADY; p_rresp = RRESP; p_rdata = RDATA;
      u_model.sb_cycle();
    end
  end

  initial begin : p_main
    drv_bus_reset();
    run_all_tests();
    if (n_fails() == 0) $display("PASS tb_fifo_sync_axi4l");
    else begin
      $display("FAIL tb_fifo_sync_axi4l: %0d errors", n_fails());
      $finish(1);
    end
    $finish;
  end

  initial begin : p_timeout
    #100ms;
    $display("FAIL tb_fifo_sync_axi4l: timeout");
    $finish(1);
  end

endmodule : tb_fifo_sync_axi4l
