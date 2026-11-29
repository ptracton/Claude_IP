// claude_wb_mst_if_fv.sv — Formal harness for claude_wb_mst_if (bound into it).
//
// Every port is an input (bind-friendly, SV and VHDL). The solver plays a legal
// initiator on mem_* (claude_mem_fv INITIATOR_IS_DUT=0, plus rules 6-9 in
// claude_mst_xfer_fv) and a legal Wishbone B4 classic slave that may also answer
// RTY (claude_wb_fv MASTER_IS_ENV=0). claude_wb_fv has no RTY, so it sees
// ACK_I | RTY_I as its acknowledge: RTY is then a termination for its rules
// (the master holds the cycle until ACK / ERR / RTY; a termination only for a
// request, within BUS_WAIT cycles), and the wrapper assumes RTY never comes with
// ACK or ERR.
//
// Retries are modelled here: a request's first attempt is its bus "start"; it
// is "done" at ACK / ERR, or at the RTY that leaves no retries (MAX_RETRY RTYs
// already seen), which must be answered with mem_err. claude_mst_xfer_fv then
// proves that a request is answered exactly once and only when done (so the
// adapter neither gives up early nor answers a retried attempt), and
// claude_mem_fv's response bound proves it does retry (a request whose retry
// never comes is never answered). The field checks below prove every attempt
// carries the request's fields; a_no_cycle_after_done that no attempt follows
// the last one.
//
// Parameters come from the bind (generated claude_mst_if_fv_cfg.svh): an SV
// bind cannot see VHDL generics.

module claude_wb_mst_if_fv #(
  parameter int unsigned DATA_W    = 32,
  parameter int unsigned ADDR_W    = 32,
  parameter int unsigned MAX_RETRY = 4,
  parameter int unsigned BUS_WAIT  = 2     // termination bound (slave, assumed)
) (
  input  logic                  CLK_I,
  input  logic                  RST_I,
  input  logic                  CYC_O,
  input  logic                  STB_O,
  input  logic                  WE_O,
  input  logic [ADDR_W-1:0]     ADR_O,
  input  logic [DATA_W-1:0]     DAT_O,
  input  logic [DATA_W/8-1:0]   SEL_O,
  input  logic [DATA_W-1:0]     DAT_I,
  input  logic                  ACK_I,
  input  logic                  ERR_I,
  input  logic                  RTY_I,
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
  // Per attempt: up to BUS_WAIT cycles to the termination plus the idle clock;
  // MAX_RETRY + 1 attempts, then mem_rvalid_o.
  localparam int unsigned MEM_WAIT = (MAX_RETRY + 1) * (BUS_WAIT + 2) + 2;

  logic rst;
  assign rst = RST_I;

  // Attempt and retry tracking.
  logic        stb_q;           // STB_O at the previous edge
  logic [8:0]  rty_cnt_q;       // RTYs seen by the current request (MAX_RETRY <= 255)
  logic        hs, attempt, rty_term, give_up;
  assign hs       = mem_req_i & mem_gnt_o;
  assign attempt  = STB_O & ~stb_q;                  // an attempt starts
  assign rty_term = STB_O & RTY_I & ~ACK_I & ~ERR_I;
  assign give_up  = rty_term & (rty_cnt_q == MAX_RETRY);

  always_ff @(posedge CLK_I) begin
    if (rst) begin
      stb_q     <= 1'b0;
      rty_cnt_q <= '0;
    end else begin
      stb_q <= STB_O;
      if (hs)            rty_cnt_q <= '0;
      else if (rty_term) rty_cnt_q <= rty_cnt_q + 1'b1;
    end
  end

  logic                obs_wr_vld, obs_wr_busy, obs_rd_req, obs_rd_vld;
  logic [ObsW-1:0]     obs_wr_addr, obs_rd_addr;
  logic [DATA_W-1:0]   obs_wr_data, obs_rd_data;
  logic [StrbW-1:0]    obs_wr_strb;
  logic                mem_outstanding;

  claude_wb_fv #(
    .DATA_W       (DATA_W),
    .ADDR_W       (ObsW),
    .ADR_W        (ADDR_W),
    .MASTER_IS_ENV(1'b0),
    .MAX_WAIT     (BUS_WAIT)
  ) u_bus (
    .CLK_I      (CLK_I),
    .RST_I      (RST_I),
    .CYC_I      (CYC_O),
    .STB_I      (STB_O),
    .WE_I       (WE_O),
    .ADR_I      (ADR_O),
    .DAT_I      (DAT_O),
    .SEL_I      (SEL_O),
    .DAT_O      (DAT_I),
    .ACK_O      (ACK_I | RTY_I),
    .ERR_O      (ERR_I),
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
    .clk        (CLK_I),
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

  claude_mst_xfer_fv #(
    .DATA_W(DATA_W),
    .ADDR_W(ADDR_W)
  ) u_xfer (
    .clk       (CLK_I),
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
    .bus_busy  (STB_O),
    .bus_start (attempt && (rty_cnt_q == 0)),
    .bus_done  ((STB_O && (ACK_I || ERR_I)) || give_up),
    .bus_rdata (DAT_I),
    .bus_err   (ERR_I || give_up),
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

  default clocking cb @(posedge CLK_I); endclocking
  default disable iff (rst);

  // Slave side, assumed: RTY is a termination of its own (claude_wb_fv covers it
  // together with ACK, see the header).
  m_rty_excl: assume property (!(RTY_I && (ACK_I || ERR_I)));

  // Every attempt carries the request's fields, in every cycle (implies they are
  // held, and that a retry repeats them).
  a_cyc_stb:  assert property (CYC_O == STB_O);
  a_we:       assert property (STB_O |-> (WE_O == cap_we));
  a_adr:      assert property (STB_O |-> (ADR_O == cap_addr));
  a_sel:      assert property (STB_O |-> (SEL_O == cap_be));          // reads too
  a_dat:      assert property ((STB_O && WE_O) |-> (((DAT_O ^ cap_wdata) & be_mask) == '0));
  // One transfer at a time: the bus is idle for a clock after every termination,
  // and no attempt follows the last one.
  a_gap_after_term:      assert property ((STB_O && (ACK_I || ERR_I || RTY_I)) |=> !STB_O);
  a_no_cycle_after_done: assert property (done |-> !STB_O);

  // Covers: spec latency (an acknowledge one clock after STB: mem_rvalid_o in
  // cycle 3), a wait state, a request that completes after MAX_RETRY retries,
  // and one whose retries run out.
  c_zero_wait:  cover property ((mem_req_i && mem_gnt_o) ##1 (STB_O && !ACK_I) ##1 (STB_O && ACK_I)
                                ##1 mem_rvalid_o);
  c_wait_state: cover property (STB_O && !ACK_I && !ERR_I && !RTY_I ##1 STB_O);
  c_exhausted:  cover property (give_up ##1 (mem_rvalid_o && mem_err_o));
  if (MAX_RETRY > 0) begin : g_retry
    c_retry_ok: cover property ((STB_O && ACK_I && rty_cnt_q == MAX_RETRY) ##1
                                (mem_rvalid_o && !mem_err_o));
  end

endmodule : claude_wb_mst_if_fv
