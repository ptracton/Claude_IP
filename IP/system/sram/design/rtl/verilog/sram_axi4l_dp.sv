// sram_axi4l_dp.sv — AXI4-Lite dual-port top-level of the sram IP.
//
// Instantiates claude_axi4l_mem_if (one per port) and claude_axi4l_if_err (IP/common),
// sram_core and sram_regfile. Contains no
// logic — only port declarations and submodule wiring.
// Dual-port variant: two AXI4-Lite slave ports (A_*, B_*) on a two-port
// array (sram_core DUAL_PORT = 1). Port B may be narrower or wider
// (WIDTH_B; same capacity). Each port has its own clock and reset pins:
// with COMMON_CLK = 1 drive B_ACLK from the same clock as A_ACLK
// (same-word conflicts then complete in the order A then B); with
// COMMON_CLK = 0 the clocks are unrelated and same-word collisions are
// undefined. The side-band runs on port A's clock. With TECH_SKY130 port B
// is read-only (writes get a bus error); TECH_SAED14 needs COMMON_CLK = 1.
//
// Parameters (see doc/spec.md):
//   TECH            sram_pkg::TECH_* (GENERIC, XILINX, ALTERA, SAED90, SAED32, SAED14, SKY130)
//   ADDR_W          bus byte-address width (default 32)
//   WIDTH, DEPTH    word width (= bus data width) and number of words
//   BYTE_EN         byte-lane writes; PARTIAL_WR_ERR: with BYTE_EN = 0 a partial
//                   write is a bus error (1) or writes the whole word (0)
//   READ_LATENCY    1, or 2 for an output register
//   PWR_GATE        power modes; BANK_PG: one power domain per bank
//   NUM_BANKS       banks (power of two)
//   ECC_EN, BIST_EN SECDED ECC, March C- self-test
//   WIDTH_B         port B data width: WIDTH / WIDTH_B a power of two either way;
//                   port B has WIDTH * DEPTH / WIDTH_B words (same storage)
//   BYTE_EN_B, PARTIAL_WR_ERR_B, READ_LATENCY_B   port B options (default: A's)
//   COMMON_CLK      1: B_<clock> is the same clock as A_<clock>; 0: unrelated clocks
//   INIT_FILE       preload (GENERIC / FPGA)
//   RST_POL         0 = active-low reset (polarity is carried by the bus reset pin)
// Side-band ports of disabled options are present; tie their inputs to 0.
// Side-band retrofit 2026-12-16 (doc/spec.md): a register port (R_*, sram_regfile
// behind claude_axi4l_if_err) replaces the clear / status / ECC pins; irq_o,
// idle_o, dbg_freeze_i, evt_*_o and the DFT ports are added.

module sram_axi4l_dp #(
  parameter int unsigned TECH             = sram_pkg::TECH_GENERIC, // technology
  parameter int unsigned ADDR_W           = 32,             // bus byte-address width
  parameter int unsigned WIDTH            = 32,             // data width (multiple of 8)
  parameter int unsigned DEPTH            = 1024,           // words (power of two)
  parameter bit          BYTE_EN          = 1,              // byte-lane writes
  parameter bit          PARTIAL_WR_ERR   = 1,              // BYTE_EN = 0: partial write errors
  parameter int unsigned READ_LATENCY     = 1,              // 1 or 2
  parameter bit          PWR_GATE         = 1,              // power modes
  parameter bit          ECC_EN           = 0,              // SECDED
  parameter bit          BANK_PG          = 0,              // one power domain per bank
  parameter int unsigned NUM_BANKS        = 1,              // banks (power of two)
  parameter bit          BIST_EN          = 0,              // March C- engine
  parameter int unsigned WIDTH_B          = WIDTH,          // port B data width (multiple of 8)
  parameter bit          BYTE_EN_B        = BYTE_EN,        // port B byte-lane writes
  parameter bit          PARTIAL_WR_ERR_B = PARTIAL_WR_ERR, // port B partial-write error
  parameter int unsigned READ_LATENCY_B   = READ_LATENCY,   // port B: 1 or 2
  parameter bit          COMMON_CLK       = 1,              // 1: B clock is A's clock; 0: separate
  //spyglass disable_block VC_SYNTH_STRING
  parameter              INIT_FILE        = "",             // preload (GENERIC/FPGA)
  //spyglass enable_block VC_SYNTH_STRING
  /* verilator lint_off UNUSEDPARAM */
  parameter int unsigned RST_POL          = 0,              // 0 = active-low (reset pins)
  /* verilator lint_on UNUSEDPARAM */
  // Derived
  localparam int unsigned NPD             = BANK_PG ? NUM_BANKS : 1
) (
  input  logic                      A_ACLK,             // port A bus clock (core, side-band)
  input  logic                      A_ARESETn,          // port A AXI active-low reset
  input  logic                      B_ACLK,             // port B bus clock (= A's if COMMON_CLK)
  input  logic                      B_ARESETn,          // port B AXI active-low reset

  // AXI4-Lite bus, port A
  input  logic                      A_AWVALID,          // write address valid
  output logic                      A_AWREADY,          // write address accepted
  input  logic [ADDR_W-1:0]         A_AWADDR,           // write byte address
  input  logic                      A_WVALID,           // write data valid
  output logic                      A_WREADY,           // write data accepted
  input  logic [WIDTH-1:0]          A_WDATA,            // write data
  input  logic [WIDTH/8-1:0]        A_WSTRB,            // write byte strobes
  output logic                      A_BVALID,           // write response valid
  input  logic                      A_BREADY,           // write response accepted
  output logic [1:0]                A_BRESP,            // OKAY or SLVERR
  input  logic                      A_ARVALID,          // read address valid
  output logic                      A_ARREADY,          // read address accepted
  input  logic [ADDR_W-1:0]         A_ARADDR,           // read byte address
  output logic                      A_RVALID,           // read data valid
  input  logic                      A_RREADY,           // read data accepted
  output logic [WIDTH-1:0]          A_RDATA,            // read data
  output logic [1:0]                A_RRESP,            // OKAY or SLVERR

  // AXI4-Lite bus, port B
  input  logic                      B_AWVALID,          // write address valid
  output logic                      B_AWREADY,          // write address accepted
  input  logic [ADDR_W-1:0]         B_AWADDR,           // write byte address
  input  logic                      B_WVALID,           // write data valid
  output logic                      B_WREADY,           // write data accepted
  input  logic [WIDTH_B-1:0]        B_WDATA,            // write data
  input  logic [WIDTH_B/8-1:0]      B_WSTRB,            // write byte strobes
  output logic                      B_BVALID,           // write response valid
  input  logic                      B_BREADY,           // write response accepted
  output logic [1:0]                B_BRESP,            // OKAY or SLVERR
  input  logic                      B_ARVALID,          // read address valid
  output logic                      B_ARREADY,          // read address accepted
  input  logic [ADDR_W-1:0]         B_ARADDR,           // read byte address
  output logic                      B_RVALID,           // read data valid
  input  logic                      B_RREADY,           // read data accepted
  output logic [WIDTH_B-1:0]        B_RDATA,            // read data
  output logic [1:0]                B_RRESP,            // OKAY or SLVERR

  // AXI4-Lite register port (4 KiB window, claude_axi4l_if_err;
  // clock and reset: A_ACLK / A_ARESETn)
  input  logic                      R_AWVALID,          // register port: write address valid
  output logic                      R_AWREADY,          // register port: write address accepted
  input  logic [11:0]               R_AWADDR,           // register port: write byte address
  input  logic                      R_WVALID,           // register port: write data valid
  output logic                      R_WREADY,           // register port: write data accepted
  input  logic [31:0]               R_WDATA,            // register port: write data
  input  logic [3:0]                R_WSTRB,            // register port: write byte strobes
  output logic                      R_BVALID,           // register port: write response valid
  input  logic                      R_BREADY,           // register port: write response accepted
  output logic [1:0]                R_BRESP,            // register port: OKAY or SLVERR
  input  logic                      R_ARVALID,          // register port: read address valid
  output logic                      R_ARREADY,          // register port: read address accepted
  input  logic [11:0]               R_ARADDR,           // register port: read byte address
  output logic                      R_RVALID,           // register port: read data valid
  input  logic                      R_RREADY,           // register port: read data accepted
  output logic [31:0]               R_RDATA,            // register port: read data
  output logic [1:0]                R_RRESP,            // register port: OKAY or SLVERR

  // Power modes (unchanged by the side-band retrofit)
  input  logic [2*NPD-1:0]          pwr_mode_req_i,     // requested power mode per domain
  output logic [2*NPD-1:0]          pwr_mode_ack_o,     // power mode in effect per domain

  // BIST (BIST_EN; kept as pins for the planned mbist_ctrl)
  input  logic                      bist_start_i,       // BIST: start March C- (pulse)
  output logic                      bist_done_o,        // BIST: finished (pulse)
  output logic                      bist_fail_o,        // BIST: a word failed
  output logic [$clog2(DEPTH)-1:0]  bist_fail_addr_o,   // BIST: first failing word

  // Standard side-band (IP_SPEC_sideband.md)
  output logic                      irq_o,              // interrupt (level, registered)
  input  logic                      dbg_freeze_i,       // debug freeze (no effect in the sram)
  output logic                      idle_o,             // no clock edges needed

  // Events (IP_SPEC_event.md; registered pulses, enabled by EVT_EN[3:0])
  output logic                      evt_bus_err_o,      // error response on a data port
  output logic                      evt_ecc_corr_o,     // ECC: corrected error
  output logic                      evt_ecc_uncorr_o,   // ECC: uncorrectable error
  output logic                      evt_clr_done_o,     // clear pass finished

  // DFT
  input  logic                      test_mode_i,        // scan test mode
  input  logic                      scan_en_i           // scan shift enable
);

  // Register port and side-band nets (side-band retrofit 2026-12-16)
  logic        r_wr_en;        // regbus write enable
  logic [9:0]  r_wr_addr;      // regbus write word address
  logic [31:0] r_wr_data;      // regbus write data
  logic [3:0]  r_wr_strb;      // regbus byte write enables
  logic        r_rd_en;        // regbus read enable
  logic [9:0]  r_rd_addr;      // regbus read word address
  logic [31:0] r_rd_data;      // regbus read data
  logic        r_wr_err;       // regbus write error
  logic        r_rd_err;       // regbus read error
  logic        clr_req;        // CTRL.CLR pulse
  logic        bist_start;     // CTRL.BIST_START or bist_start_i
  logic [1:0]  ecc_inj;        // CTRL.ECC_INJ2 / ECC_INJ1 pulses
  logic        core_busy;      // STATUS.BUSY
  logic        core_quiet;     // core: nothing in flight (idle_o)
  logic [1:0]  ecc_armed;      // STATUS.ECC_ARMED
  logic        ev_bus_err;     // core pulse: error response
  logic        ev_ecc_corr;    // core pulse: corrected error
  logic        ev_ecc_uncorr;  // core pulse: uncorrectable error
  logic        ev_clr_done;    // core pulse: clear pass finished
  logic [3:0]  evt;            // event outputs

  // Memory bus between the adapters and the core
  logic                      a_mem_req;
  logic                      a_mem_gnt;
  logic                      a_mem_we;
  logic [ADDR_W-1:0]         a_mem_addr;
  logic [WIDTH/8-1:0]        a_mem_be;
  logic [WIDTH-1:0]          a_mem_wdata;
  logic                      a_mem_rvalid;
  logic [WIDTH-1:0]          a_mem_rdata;
  logic                      a_mem_err;
  logic                      b_mem_req;
  logic                      b_mem_gnt;
  logic                      b_mem_we;
  logic [ADDR_W-1:0]         b_mem_addr;
  logic [WIDTH_B/8-1:0]      b_mem_be;
  logic [WIDTH_B-1:0]        b_mem_wdata;
  logic                      b_mem_rvalid;
  logic [WIDTH_B-1:0]        b_mem_rdata;
  logic                      b_mem_err;

  claude_axi4l_mem_if #(
    .DATA_W(WIDTH),
    .ADDR_W(ADDR_W)
  ) u_if_a (
    .ACLK        (A_ACLK),
    .ARESETn     (A_ARESETn),
    .AWVALID     (A_AWVALID),
    .AWREADY     (A_AWREADY),
    .AWADDR      (A_AWADDR),
    .WVALID      (A_WVALID),
    .WREADY      (A_WREADY),
    .WDATA       (A_WDATA),
    .WSTRB       (A_WSTRB),
    .BVALID      (A_BVALID),
    .BREADY      (A_BREADY),
    .BRESP       (A_BRESP),
    .ARVALID     (A_ARVALID),
    .ARREADY     (A_ARREADY),
    .ARADDR      (A_ARADDR),
    .RVALID      (A_RVALID),
    .RREADY      (A_RREADY),
    .RDATA       (A_RDATA),
    .RRESP       (A_RRESP),
    .mem_req_o   (a_mem_req),
    .mem_gnt_i   (a_mem_gnt),
    .mem_we_o    (a_mem_we),
    .mem_addr_o  (a_mem_addr),
    .mem_be_o    (a_mem_be),
    .mem_wdata_o (a_mem_wdata),
    .mem_rvalid_i(a_mem_rvalid),
    .mem_rdata_i (a_mem_rdata),
    .mem_err_i   (a_mem_err)
  );

  claude_axi4l_mem_if #(
    .DATA_W(WIDTH_B),
    .ADDR_W(ADDR_W)
  ) u_if_b (
    .ACLK        (B_ACLK),
    .ARESETn     (B_ARESETn),
    .AWVALID     (B_AWVALID),
    .AWREADY     (B_AWREADY),
    .AWADDR      (B_AWADDR),
    .WVALID      (B_WVALID),
    .WREADY      (B_WREADY),
    .WDATA       (B_WDATA),
    .WSTRB       (B_WSTRB),
    .BVALID      (B_BVALID),
    .BREADY      (B_BREADY),
    .BRESP       (B_BRESP),
    .ARVALID     (B_ARVALID),
    .ARREADY     (B_ARREADY),
    .ARADDR      (B_ARADDR),
    .RVALID      (B_RVALID),
    .RREADY      (B_RREADY),
    .RDATA       (B_RDATA),
    .RRESP       (B_RRESP),
    .mem_req_o   (b_mem_req),
    .mem_gnt_i   (b_mem_gnt),
    .mem_we_o    (b_mem_we),
    .mem_addr_o  (b_mem_addr),
    .mem_be_o    (b_mem_be),
    .mem_wdata_o (b_mem_wdata),
    .mem_rvalid_i(b_mem_rvalid),
    .mem_rdata_i (b_mem_rdata),
    .mem_err_i   (b_mem_err)
  );

  sram_core #(
    .TECH            (TECH),
    .ADDR_W          (ADDR_W),
    .WIDTH           (WIDTH),
    .DEPTH           (DEPTH),
    .BYTE_EN         (BYTE_EN),
    .PARTIAL_WR_ERR  (PARTIAL_WR_ERR),
    .READ_LATENCY    (READ_LATENCY),
    .PWR_GATE        (PWR_GATE),
    .ECC_EN          (ECC_EN),
    .BANK_PG         (BANK_PG),
    .NUM_BANKS       (NUM_BANKS),
    .BIST_EN         (BIST_EN),
    .DUAL_PORT       (1),
    .WIDTH_B         (WIDTH_B),
    .BYTE_EN_B       (BYTE_EN_B),
    .PARTIAL_WR_ERR_B(PARTIAL_WR_ERR_B),
    .READ_LATENCY_B  (READ_LATENCY_B),
    .COMMON_CLK      (COMMON_CLK),
    .INIT_FILE       (INIT_FILE)
  ) u_core (
    .clk             (A_ACLK),
    .rst_n           (A_ARESETn),
    .clk_b           (B_ACLK),
    .rst_b_n         (B_ARESETn),
    .mem_req_i       (a_mem_req),
    .mem_gnt_o       (a_mem_gnt),
    .mem_we_i        (a_mem_we),
    .mem_addr_i      (a_mem_addr),
    .mem_be_i        (a_mem_be),
    .mem_wdata_i     (a_mem_wdata),
    .mem_rvalid_o    (a_mem_rvalid),
    .mem_rdata_o     (a_mem_rdata),
    .mem_err_o       (a_mem_err),
    .mem_b_req_i     (b_mem_req),
    .mem_b_gnt_o     (b_mem_gnt),
    .mem_b_we_i      (b_mem_we),
    .mem_b_addr_i    (b_mem_addr),
    .mem_b_be_i      (b_mem_be),
    .mem_b_wdata_i   (b_mem_wdata),
    .mem_b_rvalid_o  (b_mem_rvalid),
    .mem_b_rdata_o   (b_mem_rdata),
    .mem_b_err_o     (b_mem_err),
    .pwr_mode_req_i  (pwr_mode_req_i),
    .pwr_mode_ack_o  (pwr_mode_ack_o),
    .clr_req_i       (clr_req),
    .clr_done_o      (ev_clr_done),
    .busy_o          (core_busy),
    .bus_err_o       (ev_bus_err),
    .quiet_o         (core_quiet),
    .ecc_inj_i       (ecc_inj),
    .ecc_corr_o      (ev_ecc_corr),
    .ecc_uncorr_o    (ev_ecc_uncorr),
    .ecc_armed_o     (ecc_armed),
    .bist_start_i    (bist_start),
    .bist_done_o     (bist_done_o),
    .bist_fail_o     (bist_fail_o),
    .bist_fail_addr_o(bist_fail_addr_o),
    .test_mode_i     (test_mode_i)
  );

  // -------------------------------------------------------------------------
  // Register port (side-band retrofit 2026-12-16): bridge and register file
  // -------------------------------------------------------------------------
  claude_axi4l_if_err #(
    .DATA_W(32),
    .ADDR_W(10)
  ) u_reg_if (
    .ACLK    (A_ACLK),
    .ARESETn (A_ARESETn),
    .AWVALID (R_AWVALID),
    .AWREADY (R_AWREADY),
    .AWADDR  (R_AWADDR),
    .WVALID  (R_WVALID),
    .WREADY  (R_WREADY),
    .WDATA   (R_WDATA),
    .WSTRB   (R_WSTRB),
    .BVALID  (R_BVALID),
    .BREADY  (R_BREADY),
    .BRESP   (R_BRESP),
    .ARVALID (R_ARVALID),
    .ARREADY (R_ARREADY),
    .ARADDR  (R_ARADDR),
    .RVALID  (R_RVALID),
    .RREADY  (R_RREADY),
    .RDATA   (R_RDATA),
    .RRESP   (R_RRESP),
    .wr_en   (r_wr_en),
    .wr_addr (r_wr_addr),
    .wr_data (r_wr_data),
    .wr_strb (r_wr_strb),
    .rd_en   (r_rd_en),
    .rd_addr (r_rd_addr),
    .rd_data (r_rd_data),
    .wr_err  (r_wr_err),
    .rd_err  (r_rd_err)
  );

  sram_regfile #(
    .NPD  (NPD),
    .IDX_W($clog2(DEPTH))
  ) u_regfile (
    .clk             (A_ACLK),
    .rst_n           (A_ARESETn),
    .wr_en           (r_wr_en),
    .wr_addr         (r_wr_addr),
    .wr_data         (r_wr_data),
    .wr_strb         (r_wr_strb),
    .rd_en           (r_rd_en),
    .rd_addr         (r_rd_addr),
    .rd_data         (r_rd_data),
    .wr_err          (r_wr_err),
    .rd_err          (r_rd_err),
    .clr_req_o       (clr_req),
    .bist_start_o    (bist_start),
    .ecc_inj_o       (ecc_inj),
    .core_busy_i     (core_busy),
    .core_quiet_i    (core_quiet),
    .bist_fail_i     (bist_fail_o),
    .bist_fail_addr_i(bist_fail_addr_o),
    .ecc_armed_i     (ecc_armed),
    .pwr_mode_ack_i  (pwr_mode_ack_o),
    .ev_bus_err_i    (ev_bus_err),
    .ev_ecc_corr_i   (ev_ecc_corr),
    .ev_ecc_uncorr_i (ev_ecc_uncorr),
    .ev_clr_done_i   (ev_clr_done),
    .ev_bist_done_i  (bist_done_o),
    .pwr_mode_req_i  (pwr_mode_req_i),
    .bist_start_i    (bist_start_i),
    .irq_o           (irq_o),
    .dbg_freeze_i    (dbg_freeze_i),
    .idle_o          (idle_o),
    .evt_o           (evt),
    .test_mode_i     (test_mode_i)
  );

  assign evt_bus_err_o    = evt[0];
  assign evt_ecc_corr_o   = evt[1];
  assign evt_ecc_uncorr_o = evt[2];
  assign evt_clr_done_o   = evt[3];

  //spyglass disable_block W528
  logic unused_dft;  // scan_en_i: used by the scan insertion flow, not by the RTL
  assign unused_dft = scan_en_i;
  //spyglass enable_block W528

endmodule : sram_axi4l_dp
