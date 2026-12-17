// bus_matrix_ahb.sv — AHB-Lite bus matrix top-level.
//
// Crossbar interconnect connecting NUM_MASTERS AHB-Lite masters to NUM_SLAVES
// AHB-Lite slaves. All configuration (address map, arbitration mode,
// priorities) is set via elaboration-time parameters; there are no runtime
// registers. The defaults (bus_matrix_pkg) are the synthesized configuration.
//
// Structure: one bus_matrix_ahb_tgt per master port, one bus_matrix_ahb_ini
// per slave port, and the protocol-agnostic bus_matrix_core between them.
// Ports are flat-packed: master i / slave j occupy slice [i*W+:W] / [j*W+:W].
//
// Side-band (.agents/IP_SPEC_sideband.md, retrofit 2026-12-17): idle_o and the DFT
// ports only. No irq_o, dbg_freeze_i, events or register port: the matrix has no
// registers, interrupts, counters or timeouts (doc/spec.md "Side-band").

module bus_matrix_ahb #(
  // Defaults from bus_matrix_pkg (package-qualified rather than imported in
  // the header, which Yosys cannot parse).
  parameter int unsigned NUM_MASTERS = bus_matrix_pkg::BM_NUM_MASTERS,             // 1-16 active masters
  parameter int unsigned NUM_SLAVES  = bus_matrix_pkg::BM_NUM_SLAVES,              // 1-32 active slaves
  parameter int unsigned DATA_W      = 32,                                         // data bus width
  parameter int unsigned ADDR_W      = 32,                                         // address width (must be 32)
  parameter int unsigned ARB_MODE    = bus_matrix_pkg::BM_ARB_MODE,                // 0=fixed-priority, 1=round-robin
  parameter logic [NUM_MASTERS*4-1:0]  M_PRIORITY = bus_matrix_pkg::BM_M_PRIORITY, // master i priority [i*4+:4]
  parameter logic [NUM_SLAVES*32-1:0]  S_BASE     = bus_matrix_pkg::BM_S_BASE,     // slave j base [j*32+:32]
  parameter logic [NUM_SLAVES*32-1:0]  S_MASK     = bus_matrix_pkg::BM_S_MASK      // slave j mask [j*32+:32]
) (
  input  logic                              clk,      // system clock
  input  logic                              rst_n,    // synchronous active-low reset

  // Master ports (the matrix is the AHB-Lite slave)
  input  logic [NUM_MASTERS-1:0]            M_HSEL,   // master i HSEL
  input  logic [NUM_MASTERS*ADDR_W-1:0]     M_HADDR,  // master i HADDR
  input  logic [NUM_MASTERS*2-1:0]          M_HTRANS, // master i HTRANS [i*2+:2]
  input  logic [NUM_MASTERS-1:0]            M_HWRITE, // master i HWRITE
  input  logic [NUM_MASTERS*3-1:0]          M_HSIZE,  // master i HSIZE [i*3+:3]
  input  logic [NUM_MASTERS*DATA_W-1:0]     M_HWDATA, // master i HWDATA
  input  logic [NUM_MASTERS*DATA_W/8-1:0]   M_HWSTRB, // master i HWSTRB
  output logic [NUM_MASTERS-1:0]            M_HREADY, // master i HREADY
  output logic [NUM_MASTERS*DATA_W-1:0]     M_HRDATA, // master i HRDATA
  output logic [NUM_MASTERS-1:0]            M_HRESP,  // master i HRESP

  // Slave ports (the matrix is the AHB-Lite master)
  output logic [NUM_SLAVES-1:0]             S_HSEL,   // slave j HSEL
  output logic [NUM_SLAVES*ADDR_W-1:0]      S_HADDR,  // slave j HADDR
  output logic [NUM_SLAVES*2-1:0]           S_HTRANS, // slave j HTRANS [j*2+:2]
  output logic [NUM_SLAVES-1:0]             S_HWRITE, // slave j HWRITE
  output logic [NUM_SLAVES*3-1:0]           S_HSIZE,  // slave j HSIZE [j*3+:3]
  output logic [NUM_SLAVES*DATA_W-1:0]      S_HWDATA, // slave j HWDATA
  output logic [NUM_SLAVES*DATA_W/8-1:0]    S_HWSTRB, // slave j HWSTRB
  input  logic [NUM_SLAVES-1:0]             S_HREADY, // slave j HREADYOUT
  input  logic [NUM_SLAVES*DATA_W-1:0]      S_HRDATA, // slave j HRDATA
  input  logic [NUM_SLAVES-1:0]             S_HRESP,  // slave j HRESP

  // Side-band (IP_SPEC_sideband.md)
  output logic                              idle_o,         // no clock edges needed (registered)

  // DFT
  input  logic                              test_mode_i,    // scan test mode (0 in functional use)
  input  logic                              scan_en_i       // scan shift enable (0 in functional use)
);

  // -------------------------------------------------------------------------
  // Parameter checks (rtl.md 4f, IP_SPEC_sideband.md rule 6; doc/spec.md ranges)
  // -------------------------------------------------------------------------
  generate
    if (NUM_MASTERS < 1 || NUM_MASTERS > 16) begin : g_chk_num_masters
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_num_masters ();
`else
      $error("bus_matrix_ahb: NUM_MASTERS = %0d out of range [1, 16]", NUM_MASTERS);
`endif
    end
    if (NUM_SLAVES < 1 || NUM_SLAVES > 32) begin : g_chk_num_slaves
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_num_slaves ();
`else
      $error("bus_matrix_ahb: NUM_SLAVES = %0d out of range [1, 32]", NUM_SLAVES);
`endif
    end
    if (DATA_W < 8 || DATA_W > 1024 || DATA_W % 8 != 0) begin : g_chk_data_w
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_data_w ();
`else
      $error("bus_matrix_ahb: DATA_W = %0d out of range [8, 1024], multiple of 8", DATA_W);
`endif
    end
    if (ADDR_W != 32) begin : g_chk_addr_w
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_addr_w ();
`else
      $error("bus_matrix_ahb: ADDR_W = %0d out of range {32}", ADDR_W);
`endif
    end
    if (ARB_MODE > 1) begin : g_chk_arb_mode
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_arb_mode ();
`else
      $error("bus_matrix_ahb: ARB_MODE = %0d out of range [0, 1]", ARB_MODE);
`endif
    end
  endgenerate
`ifdef __ICARUS__
  initial begin : p_chk_icarus
    if (NUM_MASTERS < 1 || NUM_MASTERS > 16) $fatal(1, "bus_matrix_ahb: NUM_MASTERS = %0d out of range", NUM_MASTERS);
    if (NUM_SLAVES < 1 || NUM_SLAVES > 32)   $fatal(1, "bus_matrix_ahb: NUM_SLAVES = %0d out of range", NUM_SLAVES);
    if (DATA_W < 8 || DATA_W > 1024 || DATA_W % 8 != 0) $fatal(1, "bus_matrix_ahb: DATA_W = %0d out of range", DATA_W);
    if (ADDR_W != 32)                        $fatal(1, "bus_matrix_ahb: ADDR_W = %0d out of range", ADDR_W);
    if (ARB_MODE > 1)                        $fatal(1, "bus_matrix_ahb: ARB_MODE = %0d out of range", ARB_MODE);
  end
`endif

  localparam int unsigned STRB_W = DATA_W / 8;

  // Core handshake wires
  logic [NUM_MASTERS-1:0]         mst_req;
  logic [NUM_MASTERS*ADDR_W-1:0]  mst_addr;
  logic [NUM_MASTERS*DATA_W-1:0]  mst_wdata;
  logic [NUM_MASTERS-1:0]         mst_we;
  logic [NUM_MASTERS*STRB_W-1:0]  mst_be;
  logic [NUM_MASTERS-1:0]         mst_done;
  logic [NUM_MASTERS*DATA_W-1:0]  mst_rdata;
  logic [NUM_MASTERS-1:0]         mst_active; // target adapter i busy (idle_o)
  logic [NUM_MASTERS-1:0]         mst_err;

  logic [NUM_SLAVES-1:0]          slv_req;
  logic [NUM_SLAVES*ADDR_W-1:0]   slv_addr;
  logic [NUM_SLAVES*DATA_W-1:0]   slv_wdata;
  logic [NUM_SLAVES-1:0]          slv_we;
  logic [NUM_SLAVES*STRB_W-1:0]   slv_be;
  logic [NUM_SLAVES-1:0]          slv_done;
  logic [NUM_SLAVES*DATA_W-1:0]   slv_rdata;
  logic [NUM_SLAVES-1:0]          slv_err;

  // -------------------------------------------------------------------------
  // Master ports
  // -------------------------------------------------------------------------
  genvar gi, gj;
  generate
    for (gi = 0; gi < NUM_MASTERS; gi++) begin : gen_mst
      bus_matrix_ahb_tgt #(
        .DATA_W (DATA_W),
        .ADDR_W (ADDR_W)
      ) u_tgt (
        .clk        (clk),
        .rst_n      (rst_n),
        .HSEL       (M_HSEL[gi]),
        .HADDR      (M_HADDR[gi*ADDR_W+:ADDR_W]),
        .HTRANS     (M_HTRANS[gi*2+:2]),
        .HWRITE     (M_HWRITE[gi]),
        .HSIZE      (M_HSIZE[gi*3+:3]),
        .HWDATA     (M_HWDATA[gi*DATA_W+:DATA_W]),
        .HWSTRB     (M_HWSTRB[gi*STRB_W+:STRB_W]),
        .HRDATA     (M_HRDATA[gi*DATA_W+:DATA_W]),
        .HREADY     (M_HREADY[gi]),
        .HRESP      (M_HRESP[gi]),
        .core_req   (mst_req[gi]),
        .core_addr  (mst_addr[gi*ADDR_W+:ADDR_W]),
        .core_wdata (mst_wdata[gi*DATA_W+:DATA_W]),
        .core_we    (mst_we[gi]),
        .core_be    (mst_be[gi*STRB_W+:STRB_W]),
        .core_done  (mst_done[gi]),
        .core_rdata (mst_rdata[gi*DATA_W+:DATA_W]),
        .core_err   (mst_err[gi]),
        .active     (mst_active[gi])
      );
    end
  endgenerate

  // -------------------------------------------------------------------------
  // Slave ports
  // -------------------------------------------------------------------------
  generate
    for (gj = 0; gj < NUM_SLAVES; gj++) begin : gen_slv
      bus_matrix_ahb_ini #(
        .DATA_W (DATA_W),
        .ADDR_W (ADDR_W)
      ) u_ini (
        .clk        (clk),
        .rst_n      (rst_n),
        .core_req   (slv_req[gj]),
        .core_addr  (slv_addr[gj*ADDR_W+:ADDR_W]),
        .core_wdata (slv_wdata[gj*DATA_W+:DATA_W]),
        .core_we    (slv_we[gj]),
        .core_be    (slv_be[gj*STRB_W+:STRB_W]),
        .core_done  (slv_done[gj]),
        .core_rdata (slv_rdata[gj*DATA_W+:DATA_W]),
        .core_err   (slv_err[gj]),
        .HSEL       (S_HSEL[gj]),
        .HADDR      (S_HADDR[gj*ADDR_W+:ADDR_W]),
        .HTRANS     (S_HTRANS[gj*2+:2]),
        .HWRITE     (S_HWRITE[gj]),
        .HSIZE      (S_HSIZE[gj*3+:3]),
        .HWDATA     (S_HWDATA[gj*DATA_W+:DATA_W]),
        .HWSTRB     (S_HWSTRB[gj*STRB_W+:STRB_W]),
        .HRDATA     (S_HRDATA[gj*DATA_W+:DATA_W]),
        .HREADY     (S_HREADY[gj]),
        .HRESP      (S_HRESP[gj])
      );
    end
  endgenerate

  // -------------------------------------------------------------------------
  // Crossbar core
  // -------------------------------------------------------------------------
  bus_matrix_core #(
    .NUM_MASTERS (NUM_MASTERS),
    .NUM_SLAVES  (NUM_SLAVES),
    .DATA_W      (DATA_W),
    .ADDR_W      (ADDR_W),
    .ARB_MODE    (ARB_MODE),
    .M_PRIORITY  (M_PRIORITY),
    .S_BASE      (S_BASE),
    .S_MASK      (S_MASK)
  ) u_core (
    .clk       (clk),
    .rst_n     (rst_n),
    .mst_req   (mst_req),
    .mst_addr  (mst_addr),
    .mst_wdata (mst_wdata),
    .mst_we    (mst_we),
    .mst_be    (mst_be),
    .mst_done  (mst_done),
    .mst_rdata (mst_rdata),
    .mst_err   (mst_err),
    .slv_req   (slv_req),
    .slv_addr  (slv_addr),
    .slv_wdata (slv_wdata),
    .slv_we    (slv_we),
    .slv_be    (slv_be),
    .slv_done  (slv_done),
    .slv_rdata (slv_rdata),
    .slv_err   (slv_err),
    .mst_active  (mst_active),
    .idle_o      (idle_o),
    .test_mode_i (test_mode_i)
  );

  //spyglass disable_block W528
  logic unused_dft;  // scan_en_i: used by the scan insertion flow, not by the RTL
  assign unused_dft = scan_en_i;
  //spyglass enable_block W528

endmodule : bus_matrix_ahb
