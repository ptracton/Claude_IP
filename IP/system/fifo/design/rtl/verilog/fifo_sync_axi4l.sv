// fifo_sync_axi4l.sv - AXI4-Lite top of the FIFO register IP.
//
// Spec: .agents/IP_SPEC_fifo.md v1.2 ("Bus versions"). Instantiates claude_axi4l_if_err
// (IP/common), fifo_regfile and fifo_core. Contains no logic: port declarations and
// wiring only.
//
// Parameters (ranges checked in fifo_core / fifo_regfile / claude_fifo_sync):
//   DATA_W    : bus width = entry width, 32 or 64 (D-F9)
//   DEPTH     : entries, 1..65535 (any value)
//   BUS_SIDE  : 0 bus pushes and pops, 1 bus pushes (native pops), 2 bus pops
//   FWFT      : native read port with BUS_SIDE 1: 0 standard, 1 first-word fall-through
//   MEM_STYLE : 0 flops, 1 inferred RAM, 2 sram macro (IP/system/sram)
//   TECH      : MEM_STYLE 2: sram_pkg::TECH_* (0 = generic)
//   ECC_EN    : 1 = SECDED per entry
//   HAS_DMA   : 1 = DMA request / acknowledge
//   RST_POL   : 0 = active-low (the polarity is the bus's own reset pin)
// Register window: 4 KiB (regfile word address ADDR[11:2]), standard block at 0xFC0.

module fifo_sync_axi4l #(
  parameter int unsigned DATA_W    = 32, // bus width = entry width
  parameter int unsigned DEPTH     = 16, // entries
  parameter int unsigned BUS_SIDE  = 0,  // 0 both, 1 push, 2 pop
  parameter int unsigned FWFT      = 0,  // native read port (BUS_SIDE 1)
  parameter int unsigned MEM_STYLE = 0,  // 0 flops, 1 RAM, 2 sram macro
  parameter int unsigned TECH      = 0,  // sram technology (MEM_STYLE 2)
  parameter int unsigned ECC_EN    = 0,  // 1 = SECDED per entry
  parameter int unsigned HAS_DMA   = 0,  // 1 = DMA request / ack
  /* verilator lint_off UNUSEDPARAM */
  parameter int unsigned RST_POL   = 0   // 0 = active-low; polarity carried by the bus reset pin
  /* verilator lint_on UNUSEDPARAM */
) (
  // AXI4-Lite bus
  input  logic                  ACLK,             // AXI clock
  input  logic                  ARESETn,          // AXI active-low reset
  input  logic                  AWVALID,          // write address valid
  output logic                  AWREADY,          // write address ready
  input  logic [11:0]           AWADDR,           // write byte address
  input  logic                  WVALID,           // write data valid
  output logic                  WREADY,           // write data ready
  input  logic [DATA_W-1:0]     WDATA,            // write data
  input  logic [DATA_W/8-1:0]   WSTRB,            // byte write enables
  output logic                  BVALID,           // write response valid
  input  logic                  BREADY,           // write response ready
  output logic [1:0]            BRESP,            // write response (OKAY / SLVERR)
  input  logic                  ARVALID,          // read address valid
  output logic                  ARREADY,          // read address ready
  input  logic [11:0]           ARADDR,           // read byte address
  output logic                  RVALID,           // read data valid
  input  logic                  RREADY,           // read data ready
  output logic [DATA_W-1:0]     RDATA,            // read data
  output logic [1:0]            RRESP,            // read response (OKAY / SLVERR)

  // Native FIFO ports (inputs the mode does not use are ignored, outputs 0)
  input  logic                  fifo_wr_en,       // native push (BUS_SIDE 2)
  input  logic [DATA_W-1:0]     fifo_wr_data,     // native entry to push (BUS_SIDE 2)
  output logic                  fifo_full,        // FIFO full (every mode)
  input  logic                  fifo_rd_en,       // native pop (BUS_SIDE 1)
  output logic [DATA_W-1:0]     fifo_rd_data,     // native popped entry / head (BUS_SIDE 1)
  output logic                  fifo_empty,       // FIFO empty (every mode)
  output logic                  fifo_ecc_uncorr,  // pulse with fifo_rd_data: uncorrectable (BUS_SIDE 1, ECC_EN 1)

  // Side-band (IP_SPEC_sideband.md)
  output logic                  irq_o,            // interrupt, level (IRQ_STATUS & IRQ_ENABLE)
  input  logic                  dbg_freeze_i,     // debug freeze: DATA reads do not pop
  output logic                  idle_o,           // no clock edges needed (registered)

  // DMA request / acknowledge
  output logic                  dma_tx_req_o,     // DMA: room for a unit (HAS_DMA 1)
  input  logic                  dma_tx_ack_i,     // DMA: TX unit done (pulse)
  output logic                  dma_rx_req_o,     // DMA: a unit to read (HAS_DMA 1)
  input  logic                  dma_rx_ack_i,     // DMA: RX unit done (pulse)

  // DFT
  input  logic                  test_mode_i,      // scan test mode (0 in functional use)
  input  logic                  scan_en_i         // scan shift enable (0 in functional use)
);

  localparam int unsigned AddrW = 10;  // regfile word address: the whole 4 KiB window

  // -------------------------------------------------------------------------
  // Internal wires
  // -------------------------------------------------------------------------
  logic                if_wr_en;    // regbus write enable
  logic [AddrW-1:0]    if_wr_addr;  // regbus write word address
  logic [DATA_W-1:0]   if_wr_data;  // regbus write data
  logic [DATA_W/8-1:0] if_wr_strb;  // regbus byte strobes
  logic                if_rd_en;    // regbus read enable
  logic [AddrW-1:0]    if_rd_addr;  // regbus read word address
  logic [DATA_W-1:0]   if_rd_data;  // regbus read data
  logic                if_wr_err;   // regbus write error
  logic                if_rd_err;   // regbus read error
  logic                bus_push;
  logic [DATA_W-1:0]   bus_push_data;
  logic                bus_pop;
  logic                bus_act;
  logic                clr_req;
  logic [15:0]         af_thresh;
  logic [15:0]         ae_thresh;
  logic [1:0]          ecc_inj;
  logic                dma_tx_en;
  logic                dma_rx_en;
  logic [1:0]          dma_burst;
  logic [11:0]         dma_tx_wm;
  logic [11:0]         dma_rx_wm;
  logic [DATA_W-1:0]   head_data;
  logic                st_empty;
  logic                st_full;
  logic                st_almost_empty;
  logic                st_almost_full;
  logic [15:0]         st_level;
  logic                ev_overflow;
  logic                ev_underflow;
  logic                ev_ecc_corr;
  logic                ev_ecc_uncorr;
  logic                ev_tx_ack_err;
  logic                ev_rx_ack_err;

  // -------------------------------------------------------------------------
  // Bus bridge (error-capable, IP_SPEC_if_err.md)
  // -------------------------------------------------------------------------
  claude_axi4l_if_err #(
    .DATA_W (DATA_W),
    .ADDR_W (AddrW)
  ) u_bus_if (
    .ACLK     (ACLK),
    .ARESETn  (ARESETn),
    .AWVALID  (AWVALID),
    .AWREADY  (AWREADY),
    .AWADDR   (AWADDR),
    .WVALID   (WVALID),
    .WREADY   (WREADY),
    .WDATA    (WDATA),
    .WSTRB    (WSTRB),
    .BVALID   (BVALID),
    .BREADY   (BREADY),
    .BRESP    (BRESP),
    .ARVALID  (ARVALID),
    .ARREADY  (ARREADY),
    .ARADDR   (ARADDR),
    .RVALID   (RVALID),
    .RREADY   (RREADY),
    .RDATA    (RDATA),
    .RRESP    (RRESP),
    .wr_en    (if_wr_en),
    .wr_addr  (if_wr_addr),
    .wr_data  (if_wr_data),
    .wr_strb  (if_wr_strb),
    .rd_en    (if_rd_en),
    .rd_addr  (if_rd_addr),
    .rd_data  (if_rd_data),
    .wr_err   (if_wr_err),
    .rd_err   (if_rd_err)
  );

  // -------------------------------------------------------------------------
  // Register file
  // -------------------------------------------------------------------------
  fifo_regfile #(
    .DATA_W    (DATA_W),
    .DEPTH     (DEPTH),
    .BUS_SIDE  (BUS_SIDE),
    .FWFT      (FWFT),
    .MEM_STYLE (MEM_STYLE),
    .ECC_EN    (ECC_EN),
    .HAS_DMA   (HAS_DMA),
    .ADDR_W    (AddrW)
  ) u_regfile (
    .clk             (ACLK),
    .rst_n           (ARESETn),
    .wr_en           (if_wr_en),
    .wr_addr         (if_wr_addr),
    .wr_data         (if_wr_data),
    .wr_strb         (if_wr_strb),
    .rd_en           (if_rd_en),
    .rd_addr         (if_rd_addr),
    .rd_data         (if_rd_data),
    .rd_peek         (1'b0),  // no control-stream port (CTL_PORT is not offered)
    .wr_err          (if_wr_err),
    .rd_err          (if_rd_err),
    .bus_push        (bus_push),
    .bus_push_data   (bus_push_data),
    .bus_pop         (bus_pop),
    .bus_act         (bus_act),
    .clr_req         (clr_req),
    .af_thresh       (af_thresh),
    .ae_thresh       (ae_thresh),
    .ecc_inj         (ecc_inj),
    .dma_tx_en       (dma_tx_en),
    .dma_rx_en       (dma_rx_en),
    .dma_burst       (dma_burst),
    .dma_tx_wm       (dma_tx_wm),
    .dma_rx_wm       (dma_rx_wm),
    .head_data       (head_data),
    .st_empty        (st_empty),
    .st_full         (st_full),
    .st_almost_empty (st_almost_empty),
    .st_almost_full  (st_almost_full),
    .st_level        (st_level),
    .ev_overflow     (ev_overflow),
    .ev_underflow    (ev_underflow),
    .ev_ecc_corr     (ev_ecc_corr),
    .ev_ecc_uncorr   (ev_ecc_uncorr),
    .ev_tx_ack_err   (ev_tx_ack_err),
    .ev_rx_ack_err   (ev_rx_ack_err),
    .irq_o           (irq_o),
    .dbg_freeze_i    (dbg_freeze_i),
    .test_mode_i     (test_mode_i)
  );

  // -------------------------------------------------------------------------
  // Core
  // -------------------------------------------------------------------------
  fifo_core #(
    .DATA_W    (DATA_W),
    .DEPTH     (DEPTH),
    .BUS_SIDE  (BUS_SIDE),
    .FWFT      (FWFT),
    .MEM_STYLE (MEM_STYLE),
    .TECH      (TECH),
    .ECC_EN    (ECC_EN),
    .HAS_DMA   (HAS_DMA)
  ) u_core (
    .clk             (ACLK),
    .rst_n           (ARESETn),
    .bus_push        (bus_push),
    .bus_push_data   (bus_push_data),
    .bus_pop         (bus_pop),
    .bus_act         (bus_act),
    .clr_req         (clr_req),
    .af_thresh       (af_thresh),
    .ae_thresh       (ae_thresh),
    .ecc_inj         (ecc_inj),
    .dma_tx_en       (dma_tx_en),
    .dma_rx_en       (dma_rx_en),
    .dma_burst       (dma_burst),
    .dma_tx_wm       (dma_tx_wm),
    .dma_rx_wm       (dma_rx_wm),
    .head_data       (head_data),
    .st_empty        (st_empty),
    .st_full         (st_full),
    .st_almost_empty (st_almost_empty),
    .st_almost_full  (st_almost_full),
    .st_level        (st_level),
    .ev_overflow     (ev_overflow),
    .ev_underflow    (ev_underflow),
    .ev_ecc_corr     (ev_ecc_corr),
    .ev_ecc_uncorr   (ev_ecc_uncorr),
    .ev_tx_ack_err   (ev_tx_ack_err),
    .ev_rx_ack_err   (ev_rx_ack_err),
    .fifo_wr_en      (fifo_wr_en),
    .fifo_wr_data    (fifo_wr_data),
    .fifo_full       (fifo_full),
    .fifo_rd_en      (fifo_rd_en),
    .fifo_rd_data    (fifo_rd_data),
    .fifo_empty      (fifo_empty),
    .fifo_ecc_uncorr (fifo_ecc_uncorr),
    .idle_o          (idle_o),
    .dma_tx_req_o    (dma_tx_req_o),
    .dma_tx_ack_i    (dma_tx_ack_i),
    .dma_rx_req_o    (dma_rx_req_o),
    .dma_rx_ack_i    (dma_rx_ack_i),
    .test_mode_i     (test_mode_i),
    .scan_en_i       (scan_en_i)
  );

endmodule : fifo_sync_axi4l
