// if_err_fv_common.svh - Shared properties of the claude_<proto>_if_err formal harnesses.
//
// Included inside each claude_<proto>_if_err_fv module (spec .agents/IP_SPEC_if_err.md,
// "Verification plan / Formal"), after its default clocking / disable and the protocol
// wires below. rd_data, wr_err and rd_err are free inputs (the solver plays the regfile);
// "valid" cycles per the regfile contract: wr_err in the wr_en cycle, rd_err / rd_data in the
// cycle after rd_en.
//
// Required in the including module:
//   parameters DATA_W, ADDR_W; inputs clk, rst_n, wr_en, wr_addr, wr_data, wr_strb, rd_en,
//   rd_addr, rd_data, wr_err, rd_err
//   c_wr, c_wr_err, c_wr_addr, c_wdata, c_wstrb   a write completes on the bus this cycle,
//                                                  its response (1 = error), address, data
//   c_rd, c_rd_err, c_rd_addr, c_rdata, c_rdata_chk  a read completes; check c_rdata if
//                                                  c_rdata_chk (the bus carries data then)
//   w_active / r_active                            a write / read transfer is in a phase in
//                                                  which the bridge may enable the regfile
//   localparam OUTS_W; new_outs / old_outs         every DUT output / the old bridge's same
//                                                  outputs (old bridge on the same inputs)
//
// Properties:
//   a_wr_once / a_rd_once   no second wr_en / rd_en before the transfer completes
//   a_wr_enabled            a completed write had its wr_en (this cycle or before)
//   a_rd_enabled            a completed read had its rd_en, and its rd_data was valid
//   a_wr_when / a_rd_when   wr_en / rd_en only inside a write / read transfer
//   a_wr_resp / a_rd_resp   error response <=> the error input of that access (exact mapping)
//   a_wr_path               wr_addr / wr_data / wr_strb of the wr_en = the bus transfer's
//   a_rd_addr / a_rd_data   rd_addr = the bus address; bus read data = rd_data of its valid cycle
//   a_equiv                 old / new outputs equal until the first error used (D-E3)
//   covers                  OKAY / error write and read, error followed by an OKAY transfer

logic                rd_valid_q;   // rd_data / rd_err valid this cycle
logic                err_seen_q;   // an error input was used (valid cycle) since reset
logic                w_seen_q;     // wr_en seen for the write in progress
logic                w_err_q;
logic [ADDR_W-1:0]   w_addr_q;
logic [DATA_W-1:0]   w_data_q;
logic [DATA_W/8-1:0] w_strb_q;
logic                r_req_q;      // rd_en seen for the read in progress
logic                r_vld_q;      // ... and its rd_data valid cycle has passed
logic [ADDR_W-1:0]   r_addr_q;
logic                r_err_q;
logic [DATA_W-1:0]   r_data_q;

wire wr_err_used = wr_en & wr_err;
wire rd_err_used = rd_valid_q & rd_err;

// The values of the transfer in progress: this cycle's when they are valid now, else latched.
wire                w_seen = w_seen_q | wr_en;
wire                w_err  = wr_en ? wr_err  : w_err_q;
wire [ADDR_W-1:0]   w_addr = wr_en ? wr_addr : w_addr_q;
wire [DATA_W-1:0]   w_data = wr_en ? wr_data : w_data_q;
wire [DATA_W/8-1:0] w_strb = wr_en ? wr_strb : w_strb_q;
wire                r_vld  = r_vld_q | rd_valid_q;
wire                r_err  = rd_valid_q ? rd_err  : r_err_q;
wire [DATA_W-1:0]   r_data = rd_valid_q ? rd_data : r_data_q;

always_ff @(posedge clk) begin : p_track
  if (!rst_n) begin
    rd_valid_q <= 1'b0;
    err_seen_q <= 1'b0;
    w_seen_q   <= 1'b0;
    w_err_q    <= 1'b0;
    w_addr_q   <= '0;
    w_data_q   <= '0;
    w_strb_q   <= '0;
    r_req_q    <= 1'b0;
    r_vld_q    <= 1'b0;
    r_addr_q   <= '0;
    r_err_q    <= 1'b0;
    r_data_q   <= '0;
  end else begin
    rd_valid_q <= rd_en;
    if (wr_err_used || rd_err_used)
      err_seen_q <= 1'b1;
    if (c_wr) begin
      w_seen_q <= 1'b0;
    end else if (wr_en) begin
      w_seen_q <= 1'b1;
    end
    if (wr_en) begin
      w_err_q  <= wr_err;
      w_addr_q <= wr_addr;
      w_data_q <= wr_data;
      w_strb_q <= wr_strb;
    end
    if (c_rd) begin
      r_req_q <= 1'b0;
      r_vld_q <= 1'b0;
    end else begin
      if (rd_en) begin
        r_req_q  <= 1'b1;
        r_addr_q <= rd_addr;
      end
      if (rd_valid_q)
        r_vld_q <= 1'b1;
    end
    if (rd_valid_q) begin
      r_err_q  <= rd_err;
      r_data_q <= rd_data;
    end
  end
end

a_wr_once    : assert property (wr_en |-> !w_seen_q);
a_rd_once    : assert property (rd_en |-> !r_req_q);
a_wr_enabled : assert property (c_wr |-> w_seen);
a_rd_enabled : assert property (c_rd |-> (r_req_q && r_vld));
a_wr_when    : assert property (wr_en |-> w_active);
a_rd_when    : assert property (rd_en |-> r_active);
a_wr_resp    : assert property (c_wr |-> (c_wr_err == w_err));
a_rd_resp    : assert property (c_rd |-> (c_rd_err == r_err));
a_wr_path    : assert property (c_wr |-> (w_addr == c_wr_addr && w_data == c_wdata &&
                                          w_strb == c_wstrb));
a_rd_addr    : assert property (c_rd |-> (r_addr_q == c_rd_addr));
a_rd_data    : assert property ((c_rd && c_rdata_chk) |-> (c_rdata == r_data));
a_equiv      : assert property (!(err_seen_q || wr_err_used || rd_err_used) |->
                                (new_outs == old_outs));

c_wr_okay    : cover property (c_wr && !c_wr_err);
c_wr_error   : cover property (c_wr && c_wr_err);
c_rd_okay    : cover property (c_rd && !c_rd_err);
c_rd_error   : cover property (c_rd && c_rd_err);
c_err_then_ok: cover property (((c_wr && c_wr_err) || (c_rd && c_rd_err)) ##[1:6]
                               ((c_wr && !c_wr_err) || (c_rd && !c_rd_err)));
