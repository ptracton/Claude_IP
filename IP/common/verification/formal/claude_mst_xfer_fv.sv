// claude_mst_xfer_fv.sv — End-to-end checker for a claude_<proto>_mst_if adapter.
//
// The mirror image of claude_mem_xfer_fv: here the memory bus (mem_*) is the
// adapter's INPUT and the protocol bus its output. Protocol-neutral: the
// per-protocol wrapper summarizes the bus side as
//
//   bus_busy    the adapter is presenting a transfer on the bus this cycle
//               (APB PSEL; AHB address or data phase; AXI any request VALID)
//   bus_start   one-cycle pulse: a new bus transfer starts
//   bus_done    one-cycle pulse: the bus transfer completes, response on the bus
//   bus_rdata   ... its read data
//   bus_err     ... it completed with the protocol's error response
//   req_nobus   (combinational on mem_*) the request presented now must be
//               answered with mem_err and no bus access (AHB-Lite without
//               HWSTRB: a write pattern the bus cannot carry, rule 8)
//
// Properties:
//   a_busy_needs_req   no bus activity without an accepted request that needs the bus
//   a_start_once       at most one bus transfer per request
//   a_done_needs_start a completion only for a started transfer (in its start cycle
//                      at the earliest: Wishbone may ACK the first STB cycle), at most once
//   a_resp_after_done  mem_rvalid only after the bus transfer completed
//                      (or, for a no-bus request, without any bus transfer)
//   a_resp_err         mem_err = the bus error response (1 for a no-bus request)
//   a_resp_rdata       read data on the requested lanes = the bus read data
// With the bounded-response rules of claude_mem_fv (asserted: the adapter is
// the target) and of the bus checker (assumed: the solver is the slave), this
// proves exactly one bus transfer and exactly one response per request.
//
// Assumptions (the solver is the initiator): initiator rules 6-9 of
// IP_SPEC_mem_bus_initiator.md (m_addr_lane, m_rd_aligned, m_be_nonzero; rule 8
// allows any write pattern) and mem_prot held with the request (m_prot_hold).
// Rules 1-2 come from claude_mem_fv with INITIATOR_IS_DUT = 0.
//
// The captured request (cap_*) and the progress flags are outputs, so the
// wrapper can check the protocol's field mapping (address, size, strobes,
// data, protection) without tracking the request again.

module claude_mst_xfer_fv #(
  parameter int unsigned DATA_W    = 32,
  parameter int unsigned ADDR_W    = 32,
  parameter bit          HAS_NOBUS = 0   // 1: the adapter can answer without a bus access
) (
  input  logic                  clk,
  input  logic                  rst,          // active-high

  // Memory-bus side of the adapter (it is the target)
  input  logic                  mem_req,
  input  logic                  mem_gnt,
  input  logic                  mem_we,
  input  logic [ADDR_W-1:0]     mem_addr,
  input  logic [DATA_W/8-1:0]   mem_be,
  input  logic [DATA_W-1:0]     mem_wdata,
  input  logic [2:0]            mem_prot,
  input  logic                  mem_rvalid,
  input  logic [DATA_W-1:0]     mem_rdata,
  input  logic                  mem_err,
  input  logic                  req_nobus,

  // Bus side, summarized by the per-protocol wrapper
  input  logic                  bus_busy,
  input  logic                  bus_start,
  input  logic                  bus_done,
  input  logic [DATA_W-1:0]     bus_rdata,
  input  logic                  bus_err,

  // The accepted request, for the wrapper's field checks
  output logic                  cap_vld,      // accepted, response not yet given
  output logic                  cap_we,
  output logic [ADDR_W-1:0]     cap_addr,
  output logic [DATA_W/8-1:0]   cap_be,
  output logic [DATA_W-1:0]     cap_wdata,
  output logic [2:0]            cap_prot,
  output logic                  cap_nobus,
  output logic                  started,      // its bus transfer has started
  output logic                  done          // its bus transfer has completed
);

  localparam int unsigned StrbW = DATA_W / 8;

  default clocking cb @(posedge clk); endclocking
  default disable iff (rst);

  logic              hs;
  logic [DATA_W-1:0] done_rdata_q;
  logic              done_err_q;
  logic [DATA_W-1:0] lane_mask;

  assign hs = mem_req & mem_gnt;

  always_ff @(posedge clk) begin
    if (rst) begin
      cap_vld      <= 1'b0;
      cap_we       <= 1'b0;
      cap_addr     <= '0;
      cap_be       <= '0;
      cap_wdata    <= '0;
      cap_prot     <= '0;
      cap_nobus    <= 1'b0;
      started      <= 1'b0;
      done         <= 1'b0;
      done_rdata_q <= '0;
      done_err_q   <= 1'b0;
    end else begin
      if (hs) begin
        cap_vld   <= 1'b1;
        cap_we    <= mem_we;
        cap_addr  <= mem_addr;
        cap_be    <= mem_be;
        cap_wdata <= mem_wdata;
        cap_prot  <= mem_prot;
        cap_nobus <= HAS_NOBUS & req_nobus;
        started   <= 1'b0;
        done      <= 1'b0;
      end else if (mem_rvalid) begin
        cap_vld <= 1'b0;
        started <= 1'b0;
        done    <= 1'b0;
      end else begin
        if (bus_start) started <= 1'b1;
        if (bus_done) begin
          done         <= 1'b1;
          done_rdata_q <= bus_rdata;
          done_err_q   <= bus_err;
        end
      end
    end
  end

  // Byte lanes the read asked for (rule 7: only these are defined).
  always_comb begin
    for (int b = 0; b < StrbW; b++) lane_mask[8*b +: 8] = {8{cap_be[b]}};
  end

  // -------------------------------------------------------------------------
  // Initiator rules 6-9 (IP_SPEC_mem_bus_initiator.md) and mem_prot held with
  // the request: ASSUMED, the solver plays a legal initiator. Rules 1-2 are in
  // claude_mem_fv (INITIATOR_IS_DUT = 0).
  // -------------------------------------------------------------------------
  function automatic logic be_aligned(logic [StrbW-1:0] be);
    // naturally aligned power-of-two block of lanes (rule 7)
    int unsigned lo, n;
    logic ok;
    lo = StrbW; n = 0; ok = 1'b1;
    for (int b = 0; b < StrbW; b++) begin
      if (be[b]) begin
        if (lo == StrbW) lo = b;
        else if (!be[b-1]) ok = 1'b0;     // a gap
        n++;
      end
    end
    if (n == 0 || (n & (n - 1)) != 0 || (lo % n) != 0) ok = 1'b0;
    return ok;
  endfunction

  function automatic int unsigned be_lowest(logic [StrbW-1:0] be);
    int unsigned lo;
    lo = 0;
    for (int b = StrbW - 1; b >= 0; b--) if (be[b]) lo = b;
    return lo;
  endfunction

  m_be_nonzero: assume property (mem_req |-> (mem_be != '0));                    // rule 9
  m_rd_aligned: assume property ((mem_req && !mem_we) |-> be_aligned(mem_be));    // rule 7
  m_prot_hold:  assume property ((mem_req && !mem_gnt) |=> $stable(mem_prot));
  if (StrbW > 1) begin : g_lane
    localparam int unsigned OffW = $clog2(StrbW);
    m_addr_lane: assume property (mem_req |->                                      // rule 6
                                  (mem_addr[OffW-1:0] == OffW'(be_lowest(mem_be))));
  end

  a_busy_needs_req:   assert property (bus_busy |-> (cap_vld && !cap_nobus));
  a_start_once:       assert property (bus_start |-> (cap_vld && !cap_nobus && !started));
  // In or after its start cycle: a Wishbone slave may terminate the first STB cycle.
  a_done_needs_start: assert property (bus_done |-> ((started || bus_start) && !done));
  a_resp_after_done:  assert property (mem_rvalid |-> (cap_vld &&
                                       (cap_nobus ? (!started && !bus_busy) : done)));
  a_resp_err:         assert property (mem_rvalid |-> (mem_err == (cap_nobus || done_err_q)));
  a_resp_rdata:       assert property ((mem_rvalid && !cap_we && !mem_err) |->
                                       (((mem_rdata ^ done_rdata_q) & lane_mask) == '0));

  c_write_ok: cover property (mem_rvalid && cap_we && !mem_err);
  c_read_ok:  cover property (mem_rvalid && !cap_we && !mem_err);
  c_bus_err:  cover property (mem_rvalid && !cap_nobus && mem_err);
  if (HAS_NOBUS) begin : g_nobus
    c_nobus: cover property (mem_rvalid && cap_nobus);
  end

endmodule : claude_mst_xfer_fv
