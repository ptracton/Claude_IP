// tb_fifo_uvm_ahb.sv - UVM testbench top of fifo_sync_ahb (AHB-Lite; fifo_uvm_pkg).
//
// Generated layout shared by tb_fifo_uvm_{apb,ahb,axi4l,wb}.sv (edit all four alike):
//   claude_uvm_bus_if (AHB-Lite) -> fifo_sync_ahb (DUT, SV or VHDL: the runner's file list
//   picks it) <- native side / side-band pins -> fifo_uvm_ctl_if
//   DUT pins -> fifo_model u_model (design/behavioral/fifo_model.sv) <- fifo_scoreboard, through
//   fifo_model_api_c (fifo_uvm_model_api.svh)
// Clock 10 ns, reset 8 cycles (plus ctl.rst_req). DFT inputs tied 0 (functional mode,
// .agents/uvm.md). Slave-side bus checks (p_bus_chk) report UVM errors.
// Parameters (set per run with -generic_top / -pvalue): the DUT's, as sim_fifo.py's sets.

`timescale 1ns / 1ps

module tb_fifo_uvm_ahb #(
  parameter int unsigned DATA_W    = 32,
  parameter int unsigned DEPTH     = 16,
  parameter int unsigned BUS_SIDE  = 0,
  parameter int unsigned FWFT      = 0,
  parameter int unsigned MEM_STYLE = 0,
  parameter int unsigned ECC_EN    = 0,
  parameter int unsigned HAS_DMA   = 0
);

  import uvm_pkg::*;
  import fifo_uvm_pkg::*;

  localparam int unsigned StrbW = DATA_W / 8;

  logic clk = 1'b0;
  logic por_n = 1'b0;
  logic rst_n;
  always #5 clk = ~clk;

  fifo_uvm_ctl_if ctl (.clk(clk));
  claude_uvm_bus_if b (.clk(clk), .rst_n(rst_n));

  initial begin
    repeat (8) @(posedge clk);
    por_n <= 1'b1;
  end
  assign rst_n     = por_n & ~ctl.rst_req;
  assign ctl.rst_n = rst_n;

  // Native side and side-band pins
  logic              n_wr_en, n_rd_en, n_full, n_empty, n_unc, s_irq, s_frz, s_idle;
  logic              s_tx_req, s_tx_ack, s_rx_req, s_rx_ack;
  logic [DATA_W-1:0] n_wr_data, n_rd_data;
  assign n_wr_en          = ctl.fifo_wr_en;
  assign n_wr_data        = ctl.fifo_wr_data[DATA_W-1:0];
  assign n_rd_en          = ctl.fifo_rd_en;
  assign s_frz            = ctl.dbg_freeze_i;
  assign s_tx_ack         = ctl.dma_tx_ack_i;
  assign s_rx_ack         = ctl.dma_rx_ack_i;
  assign ctl.fifo_full    = n_full;
  assign ctl.fifo_empty   = n_empty;
  assign ctl.fifo_rd_data = n_rd_data;   // zero-extended
  assign ctl.fifo_ecc_uncorr = n_unc;
  assign ctl.irq_o        = s_irq;
  assign ctl.idle_o       = s_idle;
  assign ctl.dma_tx_req_o = s_tx_req;
  assign ctl.dma_rx_req_o = s_rx_req;

  logic [DATA_W-1:0] rdata;
  logic              hready, hresp;

  fifo_sync_ahb #(
    .DATA_W   (DATA_W),
    .DEPTH    (DEPTH),
    .BUS_SIDE (BUS_SIDE),
    .FWFT     (FWFT),
    .MEM_STYLE(MEM_STYLE),
    .TECH     (0),
    .ECC_EN   (ECC_EN),
    .HAS_DMA  (HAS_DMA)
  ) u_dut (
    .HCLK           (clk),
    .HRESETn        (rst_n),
    .HSEL           (b.HSEL),
    .HADDR          (b.HADDR[11:0]),
    .HTRANS         (b.HTRANS),
    .HWRITE         (b.HWRITE),
    .HWDATA         (b.HWDATA[DATA_W-1:0]),
    .HWSTRB         (b.HWSTRB[StrbW-1:0]),
    .HRDATA         (rdata),
    .HREADY         (hready),          // the only slave: HREADY = its own ready
    .HRESP          (hresp),
    .fifo_wr_en     (n_wr_en),
    .fifo_wr_data   (n_wr_data),
    .fifo_full      (n_full),
    .fifo_rd_en     (n_rd_en),
    .fifo_rd_data   (n_rd_data),
    .fifo_empty     (n_empty),
    .fifo_ecc_uncorr(n_unc),
    .irq_o          (s_irq),
    .dbg_freeze_i   (s_frz),
    .idle_o         (s_idle),
    .dma_tx_req_o   (s_tx_req),
    .dma_tx_ack_i   (s_tx_ack),
    .dma_rx_req_o   (s_rx_req),
    .dma_rx_ack_i   (s_rx_ack),
    .test_mode_i    (1'b0),
    .scan_en_i      (1'b0)
  );
  assign b.HRDATA = rdata;   // zero-extended
  assign b.HREADY = hready;
  assign b.HRESP  = hresp;

  // Behavioural model (fifo_model, shared with the directed benches) and its class handle
  `include "fifo_uvm_model_api.svh"

  // Slave-side bus checks (the agent's monitor reports responses only). AHB-Lite: HREADY / HRESP never X;
  // HRESP = 1 with HREADY = 0 must be followed by HRESP = 1 with HREADY = 1 (two-cycle ERROR).
  logic err1_q = 1'b0;    // last cycle was the first ERROR cycle (HRESP = 1, HREADY = 0)
  always @(posedge clk) err1_q <= (rst_n === 1'b1) && b.HRESP === 1'b1 && b.HREADY === 1'b0;

  always @(posedge clk) begin : p_bus_chk
    if (rst_n === 1'b1) begin
      if ($isunknown(b.HREADY) || $isunknown(b.HRESP))
        uvm_report_error("BUS", $sformatf("AHB: HREADY / HRESP unknown (%b / %b)", b.HREADY, b.HRESP));
      if (err1_q && !(b.HRESP === 1'b1 && b.HREADY === 1'b1))
        uvm_report_error("BUS", "AHB: ERROR first cycle not followed by HRESP = 1, HREADY = 1");
      if (b.HRESP === 1'b1 && b.HREADY === 1'b1 && !err1_q)
        uvm_report_error("BUS", "AHB: ERROR with HREADY = 1 without the HREADY = 0 cycle");
    end
  end

  initial begin
    uvm_config_db #(virtual claude_uvm_bus_if)::set(null, "*", "vif", b);
    uvm_config_db #(virtual fifo_uvm_ctl_if)::set(null, "*", "fifo_ctl", ctl);
    uvm_config_db #(string)::set(null, "*", "PROTO", "ahb");
    uvm_config_db #(int unsigned)::set(null, "*", "DATA_W", DATA_W);
    uvm_config_db #(int unsigned)::set(null, "*", "DEPTH", DEPTH);
    uvm_config_db #(int unsigned)::set(null, "*", "BUS_SIDE", BUS_SIDE);
    uvm_config_db #(int unsigned)::set(null, "*", "FWFT", FWFT);
    uvm_config_db #(int unsigned)::set(null, "*", "MEM_STYLE", MEM_STYLE);
    uvm_config_db #(int unsigned)::set(null, "*", "ECC_EN", ECC_EN);
    uvm_config_db #(int unsigned)::set(null, "*", "HAS_DMA", HAS_DMA);
    u_model_api = new();
    uvm_config_db #(fifo_model_api)::set(null, "*", "fifo_model", u_model_api);
    run_test();
  end

endmodule : tb_fifo_uvm_ahb
