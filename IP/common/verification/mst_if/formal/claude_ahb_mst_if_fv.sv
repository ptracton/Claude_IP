// claude_ahb_mst_if_fv.sv — Formal harness for claude_ahb_mst_if (bound into it).
//
// Every port is an input (bind-friendly, SV and VHDL). The solver plays a
// legal initiator on mem_* (claude_mem_fv INITIATOR_IS_DUT=0, plus rules 6-9
// in claude_mst_xfer_fv) and a legal AHB-Lite slave side (claude_ahb_fv
// MASTER_IS_ENV=0). HREADY is the bus-wide HREADY, so the solver may also hold
// it low outside the adapter's own data phase (IDLE_STALL=1, as another slave
// stretching its data phase would): that stalls the address phase, which the
// adapter must hold. Every request is issued as exactly one SINGLE transfer
// with the request's fields, or, with HAS_HWSTRB = 0 and a write pattern the
// bus cannot carry (rule 8), answered with mem_err and no bus access.
//
// Parameters come from the bind (generated claude_mst_if_fv_cfg.svh): an SV
// bind cannot see VHDL generics.

module claude_ahb_mst_if_fv #(
  parameter int unsigned DATA_W      = 32,
  parameter int unsigned ADDR_W      = 32,
  parameter int unsigned HAS_HWSTRB  = 1,
  parameter int unsigned HAS_HNONSEC = 0,
  parameter int unsigned BUS_WAIT    = 2     // HREADY-low bound (slave, assumed)
) (
  input  logic                  HCLK,
  input  logic                  HRESETn,
  input  logic [ADDR_W-1:0]     HADDR,
  input  logic [1:0]            HTRANS,
  input  logic                  HWRITE,
  input  logic [2:0]            HSIZE,
  input  logic [2:0]            HBURST,
  input  logic [3:0]            HPROT,
  input  logic                  HMASTLOCK,
  input  logic                  HNONSEC,
  input  logic [DATA_W-1:0]     HWDATA,
  input  logic [DATA_W/8-1:0]   HWSTRB,
  input  logic [DATA_W-1:0]     HRDATA,
  input  logic                  HREADY,
  input  logic                  HRESP,
  input  logic                  mem_req_i,
  input  logic                  mem_gnt_o,
  input  logic                  mem_we_i,
  input  logic [ADDR_W-1:0]     mem_addr_i,
  input  logic [DATA_W/8-1:0]   mem_be_i,
  input  logic [DATA_W-1:0]     mem_wdata_i,
  input  logic [2:0]            mem_prot_i,
  input  logic                  mem_rvalid_o,
  input  logic [DATA_W-1:0]     mem_rdata_o,
  input  logic                  mem_err_o
);

  localparam int unsigned StrbW    = DATA_W / 8;
  localparam int unsigned ObsW     = 4;
  localparam logic [2:0]  FullSz   = 3'($clog2(StrbW));
  localparam logic [ADDR_W-1:0] OffMask = ADDR_W'(StrbW - 1);
  // hs, address phase (stalled up to BUS_WAIT), data phase (up to BUS_WAIT), rvalid
  localparam int unsigned MEM_WAIT = 2 * BUS_WAIT + 3;

  logic rst;
  assign rst = ~HRESETn;

  // Naturally aligned power-of-two block of lanes, and its log2 size.
  function automatic logic be_aligned(logic [StrbW-1:0] be);
    int unsigned lo, n;
    logic ok;
    lo = StrbW; n = 0; ok = 1'b1;
    for (int b = 0; b < StrbW; b++) begin
      if (be[b]) begin
        if (lo == StrbW) lo = b;
        else if (!be[b-1]) ok = 1'b0;
        n++;
      end
    end
    if (n == 0 || (n & (n - 1)) != 0 || (lo % n) != 0) ok = 1'b0;
    return ok;
  endfunction

  function automatic logic [2:0] be_size(logic [StrbW-1:0] be);
    int unsigned n;
    n = 0;
    for (int b = 0; b < StrbW; b++) if (be[b]) n++;
    return 3'($clog2(n));
  endfunction

  // Own address / data phase tracking (HTRANS[1] = NONSEQ: the adapter has no HSEL).
  logic aphase, dph_q, dwr_q;
  assign aphase = HTRANS[1];
  always_ff @(posedge HCLK) begin
    if (rst) begin
      dph_q <= 1'b0;
      dwr_q <= 1'b0;
    end else if (HREADY) begin
      dph_q <= aphase;
      dwr_q <= HWRITE;
    end
  end

  logic                obs_wr_vld, obs_wr_busy, obs_rd_req, obs_rd_vld;
  logic [ObsW-1:0]     obs_wr_addr, obs_rd_addr;
  logic [DATA_W-1:0]   obs_wr_data, obs_rd_data;
  logic [StrbW-1:0]    obs_wr_strb;
  logic                mem_outstanding;

  claude_ahb_fv #(
    .DATA_W       (DATA_W),
    .ADDR_W       (ObsW),
    .HADDR_W      (ADDR_W),
    .MASTER_IS_ENV(1'b0),
    .SINGLE_ONLY  (1'b1),
    .MAX_WAIT     (BUS_WAIT),
    .IDLE_STALL   (1'b1)
  ) u_bus (
    .HCLK       (HCLK),
    .HRESETn    (HRESETn),
    .HSEL       (1'b1),
    .HADDR      (HADDR),
    .HTRANS     (HTRANS),
    .HWRITE     (HWRITE),
    .HWDATA     (HWDATA),
    .HWSTRB     (HWSTRB),
    .HRDATA     (HRDATA),
    .HREADY     (HREADY),
    .HRESP      (HRESP),
    .obs_wr_vld (obs_wr_vld),
    .obs_wr_addr(obs_wr_addr),
    .obs_wr_data(obs_wr_data),
    .obs_wr_strb(obs_wr_strb),
    .obs_wr_busy(obs_wr_busy),
    .obs_rd_req (obs_rd_req),
    .obs_rd_vld (obs_rd_vld),
    .obs_rd_addr(obs_rd_addr),
    .obs_rd_data(obs_rd_data)
  );

  claude_mem_fv #(
    .DATA_W          (DATA_W),
    .ADDR_W          (ADDR_W),
    .INITIATOR_IS_DUT(1'b0),
    .MAX_WAIT        (MEM_WAIT)
  ) u_mem (
    .clk        (HCLK),
    .rst        (rst),
    .mem_req    (mem_req_i),
    .mem_gnt    (mem_gnt_o),
    .mem_we     (mem_we_i),
    .mem_addr   (mem_addr_i),
    .mem_be     (mem_be_i),
    .mem_wdata  (mem_wdata_i),
    .mem_rvalid (mem_rvalid_o),
    .mem_rdata  (mem_rdata_o),
    .mem_err    (mem_err_o),
    .outstanding(mem_outstanding)
  );

  logic                cap_vld, cap_we, cap_nobus, started, done;
  logic [ADDR_W-1:0]   cap_addr;
  logic [StrbW-1:0]    cap_be;
  logic [DATA_W-1:0]   cap_wdata;
  logic [2:0]          cap_prot;
  logic [DATA_W-1:0]   be_mask;
  logic                req_nobus;

  // Rule 8: without HWSTRB only aligned write patterns can be carried.
  assign req_nobus = (HAS_HWSTRB == 0) && mem_we_i && !be_aligned(mem_be_i);

  claude_mst_xfer_fv #(
    .DATA_W   (DATA_W),
    .ADDR_W   (ADDR_W),
    .HAS_NOBUS(HAS_HWSTRB == 0)
  ) u_xfer (
    .clk       (HCLK),
    .rst       (rst),
    .mem_req   (mem_req_i),
    .mem_gnt   (mem_gnt_o),
    .mem_we    (mem_we_i),
    .mem_addr  (mem_addr_i),
    .mem_be    (mem_be_i),
    .mem_wdata (mem_wdata_i),
    .mem_prot  (mem_prot_i),
    .mem_rvalid(mem_rvalid_o),
    .mem_rdata (mem_rdata_o),
    .mem_err   (mem_err_o),
    .req_nobus (req_nobus),
    .bus_busy  (aphase || dph_q),
    .bus_start (aphase && HREADY),
    .bus_done  (dph_q && HREADY),
    .bus_rdata (HRDATA),
    .bus_err   (HRESP),
    .cap_vld   (cap_vld),
    .cap_we    (cap_we),
    .cap_addr  (cap_addr),
    .cap_be    (cap_be),
    .cap_wdata (cap_wdata),
    .cap_prot  (cap_prot),
    .cap_nobus (cap_nobus),
    .started   (started),
    .done      (done)
  );

  always_comb begin
    for (int b = 0; b < StrbW; b++) be_mask[8*b +: 8] = {8{cap_be[b]}};
  end

  // Expected address phase: the request's address and size for an aligned
  // block (rule 7), the word-aligned address at full width for a sparse write.
  logic              cap_aligned;
  logic [ADDR_W-1:0] exp_haddr;
  logic [2:0]        exp_hsize;
  assign cap_aligned = be_aligned(cap_be);
  assign exp_haddr   = cap_aligned ? cap_addr : (cap_addr & ~OffMask);
  assign exp_hsize   = cap_aligned ? be_size(cap_be) : FullSz;

  default clocking cb @(posedge HCLK); endclocking
  default disable iff (rst);

  // Address phase fields, in every cycle of it (implies they are held while
  // HREADY is low, beyond the HADDR/HTRANS/HWRITE that claude_ahb_fv checks).
  a_hwrite:    assert property (aphase |-> (HWRITE == cap_we));
  a_haddr:     assert property (aphase |-> (HADDR == exp_haddr));
  a_hsize:     assert property (aphase |-> (HSIZE == exp_hsize));
  a_hprot:     assert property (aphase |-> (HPROT == {2'b00, cap_prot[0], ~cap_prot[2]}));
  if (HAS_HNONSEC != 0) begin : g_hnonsec
    a_hnonsec: assert property (aphase |-> (HNONSEC == cap_prot[1]));
  end
  a_hburst_single: assert property (HBURST == 3'b000);
  a_hmastlock_0:   assert property (!HMASTLOCK);
  a_no_pipeline:   assert property (dph_q |-> !aphase);   // one transfer outstanding

  // Data phase of a write.
  a_hwdata: assert property ((dph_q && dwr_q) |-> (((HWDATA ^ cap_wdata) & be_mask) == '0));
  if (HAS_HWSTRB != 0) begin : g_hwstrb
    a_hwstrb: assert property ((dph_q && dwr_q) |-> (HWSTRB == cap_be));
  end

  // Spec latency with a zero-wait slave: response in cycle 3 after the handshake.
  c_zero_wait:   cover property ((mem_req_i && mem_gnt_o) ##1 (aphase && HREADY)
                                 ##1 (dph_q && HREADY) ##1 mem_rvalid_o);
  c_addr_stall:  cover property (aphase && !HREADY);
  c_error:       cover property ((dph_q && HRESP && !HREADY) ##1 (HRESP && HREADY));
  c_sparse_wr:   cover property (dph_q && dwr_q && !cap_aligned && HREADY);
  c_byte_rd:     cover property (dph_q && !dwr_q && (HSIZE == 3'b000) && HREADY);

endmodule : claude_ahb_mst_if_fv
