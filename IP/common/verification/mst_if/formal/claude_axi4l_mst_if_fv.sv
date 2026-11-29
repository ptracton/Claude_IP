// claude_axi4l_mst_if_fv.sv — Formal harness for claude_axi4l_mst_if (bound into it).
//
// Every port is an input (bind-friendly, SV and VHDL). The solver plays a
// legal initiator on mem_* (claude_mem_fv INITIATOR_IS_DUT=0, plus rules 6-9
// in claude_mst_xfer_fv) and a legal AXI4-Lite slave (claude_axi4l_fv
// MASTER_IS_ENV=0: READYs and responses within BUS_WAIT cycles, in any order
// the protocol allows, W before AW included). Every request is issued as
// exactly one write (AW + W raised together) or one read with the request's
// fields, and answered from its B / R response.
//
// Parameters come from the bind (generated claude_mst_if_fv_cfg.svh): an SV
// bind cannot see VHDL generics.

module claude_axi4l_mst_if_fv #(
  parameter int unsigned DATA_W   = 32,
  parameter int unsigned ADDR_W   = 32,
  parameter int unsigned BUS_WAIT = 2     // READY / response bound (slave, assumed)
) (
  input  logic                  ACLK,
  input  logic                  ARESETn,
  input  logic                  AWVALID,
  input  logic                  AWREADY,
  input  logic [ADDR_W-1:0]     AWADDR,
  input  logic [2:0]            AWPROT,
  input  logic                  WVALID,
  input  logic                  WREADY,
  input  logic [DATA_W-1:0]     WDATA,
  input  logic [DATA_W/8-1:0]   WSTRB,
  input  logic                  BVALID,
  input  logic                  BREADY,
  input  logic [1:0]            BRESP,
  input  logic                  ARVALID,
  input  logic                  ARREADY,
  input  logic [ADDR_W-1:0]     ARADDR,
  input  logic [2:0]            ARPROT,
  input  logic                  RVALID,
  input  logic                  RREADY,
  input  logic [DATA_W-1:0]     RDATA,
  input  logic [1:0]            RRESP,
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
  // hs, VALID, READY within BUS_WAIT, response within BUS_WAIT, rvalid
  localparam int unsigned MEM_WAIT = 2 * BUS_WAIT + 3;

  logic rst;
  assign rst = ~ARESETn;

  logic b_hs, r_hs, req_valid, req_valid_q;
  assign b_hs      = BVALID & BREADY;
  assign r_hs      = RVALID & RREADY;
  assign req_valid = AWVALID | WVALID | ARVALID;

  always_ff @(posedge ACLK) begin
    if (rst) req_valid_q <= 1'b0;
    else     req_valid_q <= req_valid;
  end

  logic                obs_wr_vld, obs_wr_busy, obs_rd_req, obs_rd_vld;
  logic [ObsW-1:0]     obs_wr_addr, obs_rd_addr;
  logic [DATA_W-1:0]   obs_wr_data, obs_rd_data;
  logic [StrbW-1:0]    obs_wr_strb;
  logic                mem_outstanding;

  claude_axi4l_fv #(
    .DATA_W       (DATA_W),
    .ADDR_W       (ObsW),
    .AXADDR_W     (ADDR_W),
    .MASTER_IS_ENV(1'b0),
    .MAX_WAIT     (BUS_WAIT)
  ) u_bus (
    .ACLK       (ACLK),
    .ARESETn    (ARESETn),
    .AWVALID    (AWVALID),
    .AWREADY    (AWREADY),
    .AWADDR     (AWADDR),
    .WVALID     (WVALID),
    .WREADY     (WREADY),
    .WDATA      (WDATA),
    .WSTRB      (WSTRB),
    .BVALID     (BVALID),
    .BREADY     (BREADY),
    .BRESP      (BRESP),
    .ARVALID    (ARVALID),
    .ARREADY    (ARREADY),
    .ARADDR     (ARADDR),
    .RVALID     (RVALID),
    .RREADY     (RREADY),
    .RDATA      (RDATA),
    .RRESP      (RRESP),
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
    .clk        (ACLK),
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

  // SLVERR (10) and DECERR (11) are errors; OKAY (00) and EXOKAY (01) are not.
  claude_mst_xfer_fv #(
    .DATA_W(DATA_W),
    .ADDR_W(ADDR_W)
  ) u_xfer (
    .clk       (ACLK),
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
    .req_nobus (1'b0),
    .bus_busy  (req_valid),
    .bus_start (req_valid && !req_valid_q),
    .bus_done  (b_hs || r_hs),
    .bus_rdata (RDATA),
    .bus_err   (b_hs ? BRESP[1] : RRESP[1]),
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

  default clocking cb @(posedge ACLK); endclocking
  default disable iff (rst);

  // Kind of transfer: never a read and a write at once; AW and W raised together.
  a_wr_kind:       assert property ((AWVALID || WVALID) |-> (cap_vld && cap_we));
  a_rd_kind:       assert property (ARVALID |-> (cap_vld && !cap_we));
  a_aw_w_together: assert property ((req_valid && !req_valid_q && cap_we) |-> (AWVALID && WVALID));
  // Fields while VALID is high (implies they are held until READY, which
  // claude_axi4l_fv checks for the address and data but not for AxPROT).
  a_awaddr: assert property (AWVALID |-> (AWADDR == cap_addr));
  a_awprot: assert property (AWVALID |-> (AWPROT == cap_prot));
  a_araddr: assert property (ARVALID |-> (ARADDR == cap_addr));
  a_arprot: assert property (ARVALID |-> (ARPROT == cap_prot));
  a_wstrb:  assert property (WVALID |-> (WSTRB == cap_be));
  a_wdata:  assert property (WVALID |-> (((WDATA ^ cap_wdata) & be_mask) == '0));
  // BREADY / RREADY only while that response is expected (raised with the
  // first VALID cycle, before `started` is set).
  a_bready: assert property (BREADY |-> (cap_vld && cap_we && (started || !req_valid_q) && !done));
  a_rready: assert property (RREADY |-> (cap_vld && !cap_we && (started || !req_valid_q) && !done));

  // Spec latency with a zero-wait slave: response in cycle 3 after the handshake.
  c_zero_wait_wr: cover property ((mem_req_i && mem_gnt_o && mem_we_i)
                                  ##1 (AWVALID && AWREADY && WVALID && WREADY)
                                  ##1 b_hs ##1 mem_rvalid_o);
  c_zero_wait_rd: cover property ((mem_req_i && mem_gnt_o && !mem_we_i)
                                  ##1 (ARVALID && ARREADY) ##1 r_hs ##1 mem_rvalid_o);
  c_aw_before_w:  cover property (AWVALID && AWREADY && WVALID && !WREADY);
  c_decerr:       cover property (r_hs && (RRESP == 2'b11));
  c_exokay:       cover property (b_hs && (BRESP == 2'b01));

endmodule : claude_axi4l_mst_if_fv
