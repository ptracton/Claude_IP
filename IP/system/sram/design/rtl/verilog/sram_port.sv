// sram_port.sv — One memory-bus port of the sram core.
//
// Target side of the Claude memory bus (IP/common/design/rtl/mem_bus.md),
// driving the array. Accepts one request at a time (the adapters never
// issue more) and answers it READ_LATENCY cycles after the grant (one cycle
// later for an ECC read-modify-write).
//
// Request (cycle s0, mem_req_i high):
//   stall_i (an engine is pending/running)       -> wait (no grant)
//   address beyond DEPTH words                   -> grant, error response
//   partial write with BYTE_EN = 0, PARTIAL_WR_ERR -> grant, error response
//   domain requested DS or SD (dom_err_i)        -> grant, error response
//   domain not awake (LS, or waking)             -> wait, wake_o[domain]
//   otherwise                                    -> grant, array access:
//     read                    read the word
//     write, ECC, partial     read (read-modify-write, finished in s2)
//     write otherwise         write (ECC-encoded when ECC_EN; with BYTE_EN
//                             and no ECC only the strobed lanes)
// Response (cycle s1 for READ_LATENCY = 1, s2 for 2):
//   read data (SECDED-corrected when ECC_EN); error on an uncorrectable
//   word.
// s2 stage (READ_LATENCY = 2, and every ECC read-modify-write): the word
//   read in s0 is registered at the array output in s1 (rd_q) and decoded in
//   s2, so the macro access and the SECDED decoder never share a cycle. A
//   read-modify-write decodes rd_q, merges the strobed bytes into the
//   corrected word, encodes and writes it back in s2 (no write if
//   uncorrectable), and responds in s2 — READ_LATENCY = 1: one cycle later
//   than other accesses; READ_LATENCY = 2: on time. The port takes no new
//   request until the write-back is done.
//
// ECC codewords: the WIDTH-bit word is stored as WIDTH / CW SECDED
// codewords of CW data bits (CW = WIDTH except on the wide port of a dual
// port with different widths, where CW is the narrow width). Each codeword
// is one write lane: a write only stores the codewords it strobes, and a
// partial write inside a codeword reads the word first and writes back
// only the strobed codewords (read-modify-write). The other port's words in
// the untouched codewords are never rewritten.
//
// ECC error injection: ecc_inj_i[0] / [1] arm a 1-bit / 2-bit flip (stored
// bits 0, or 0 and 1: codeword 0) applied to the next write from this port.
// ecc_armed_o shows what is armed (STATUS.ECC_ARMED).
//
// bus_err_o: a registered pulse for each error response (address, partial write,
// read-only port, uncorrectable read). Side-band retrofit 2026-12-16: it no longer
// includes corrected errors (they are ecc_corr_o), so the regfile keeps the two
// interrupt causes apart.
//
// READ_ONLY: every write is answered with a bus error (port B of a SKY130
// dual-port array, whose second macro port cannot write).
// Conflict outputs (req_*, acc_o, rmw_*) let the core keep the two ports of
// a DUAL_PORT array off the same word; stall_i holds a request back.

module sram_port #(
  parameter int unsigned ADDR_W         = 32,    // bus byte-address width
  parameter int unsigned WIDTH          = 32,    // data width (multiple of 8)
  parameter int unsigned DEPTH          = 1024,  // words
  parameter bit          BYTE_EN        = 1,     // byte-lane writes
  parameter bit          PARTIAL_WR_ERR = 1,     // BYTE_EN = 0: partial write is an error
  parameter int unsigned READ_LATENCY   = 1,     // 1 or 2
  parameter bit          ECC_EN         = 0,     // SECDED
  parameter int unsigned NPD            = 1,     // power domains
  parameter bit          READ_ONLY      = 0,     // writes are bus errors
  parameter int unsigned CW             = WIDTH, // ECC codeword data width (divides WIDTH)
  // Derived
  localparam int unsigned MW     = sram_pkg::stored_width(WIDTH, CW, ECC_EN),
  localparam int unsigned NLANES = sram_pkg::stored_lanes(WIDTH, CW, BYTE_EN, ECC_EN)
) (
  input  logic                       clk,          // clock
  input  logic                       rst_n,        // synchronous active-low reset

  // Memory bus (target side)
  input  logic                       mem_req_i,    // request
  output logic                       mem_gnt_o,    // request accepted
  input  logic                       mem_we_i,     // 1 = write
  input  logic [ADDR_W-1:0]          mem_addr_i,   // byte address
  input  logic [WIDTH/8-1:0]         mem_be_i,     // byte enables
  input  logic [WIDTH-1:0]           mem_wdata_i,  // write data
  output logic                       mem_rvalid_o, // response
  output logic [WIDTH-1:0]           mem_rdata_o,  // read data
  output logic                       mem_err_o,    // response is an error

  // Power domains and engines
  input  logic [NPD-1:0]             dom_awake_i,  // domain accepts bus accesses
  input  logic [NPD-1:0]             dom_err_i,    // domain access is a bus error
  input  logic                       stall_i,      // an engine owns the array
  //spyglass disable_block Ac_conv02
  output logic [NPD-1:0]             wake_o,       // a request waits for this domain
  //spyglass enable_block Ac_conv02
  output logic [NPD-1:0]             dom_busy_o,   // access to this domain in flight
  output logic                       idle_o,       // nothing in flight on the array

  // Conflict information (DUAL_PORT)
  output logic [$clog2(DEPTH)-1:0]   req_idx_o,    // word index of the request
  output logic                       req_we_o,     // the request is a write
  output logic                       acc_o,        // granted with an array access now
  output logic                       rmw_pend_o,   // read-modify-write write-back pending
  output logic [$clog2(DEPTH)-1:0]   rmw_idx_o,    // its word index

  // Array
  output logic                       arr_cs_o,     // array access
  output logic                       arr_we_o,     // 1 = write
  output logic [$clog2(DEPTH)-1:0]   arr_idx_o,    // word index
  output logic [MW-1:0]              arr_wdata_o,  // stored word
  output logic [NLANES-1:0]          arr_lane_we_o,// lanes to write
  input  logic [MW-1:0]              arr_rdata_i,  // stored word (cycle after a read)

  // ECC and status
  input  logic [1:0]                 ecc_inj_i,    // arm 1-bit [0] / 2-bit [1] error
  output logic                       ecc_corr_o,   // corrected error (registered pulse)
  output logic                       ecc_uncorr_o, // uncorrectable error (registered pulse)
  output logic                       bus_err_o,    // error response (registered pulse)
  output logic [1:0]                 ecc_armed_o,  // injection armed, not yet used
  output logic                       busy_o        // read-modify-write in progress
);

  localparam int unsigned StrbW  = WIDTH / 8;
  localparam int unsigned OffW   = (StrbW > 1) ? $clog2(StrbW) : 0;
  localparam int unsigned IdxW   = $clog2(DEPTH);
  localparam int unsigned DomW   = (NPD > 1) ? $clog2(NPD) : 1;
  localparam int unsigned DomSh  = $clog2(DEPTH / NPD);
  localparam int unsigned UpperW = (ADDR_W > OffW + IdxW) ? ADDR_W - OffW - IdxW : 1;
  localparam int unsigned NCW    = WIDTH / CW;                          // codewords
  localparam int unsigned CWS    = ECC_EN ? MW / NCW : CW;              // stored codeword
  localparam int unsigned CWB    = CW / 8;                              // bytes per codeword
  localparam bit          HasRmw = ECC_EN && BYTE_EN;                   // read-modify-write possible
  localparam bit          HasS2  = (READ_LATENCY == 2) || HasRmw;       // s2 stage exists

  // -------------------------------------------------------------------------
  // Request decode (s0)
  // -------------------------------------------------------------------------
  logic [IdxW-1:0] idx;
  logic [DomW-1:0] dom;
  logic            oor;        // beyond the last word
  logic            partial;    // write with some byte enables clear
  logic [NCW-1:0]  cw_touch;   // codewords with a strobed byte
  logic [NCW-1:0]  cw_part;    // codewords only partly strobed
  logic            req_err;    // grant with an error response
  logic            rmw;        // ECC partial write: read first
  logic            grant;      // mem_gnt_o
  logic            do_access;     // grant with an array access

  logic            s1_valid_q;
  logic            s2_valid_q;   // s2 holds a request (READ_LATENCY 2, or a read-modify-write)
  logic            s2_rmw_q;     // ... which is a read-modify-write (write-back this cycle)

  assign idx = mem_addr_i[OffW +: IdxW];

  if (NPD > 1) begin : g_dom
    assign dom = DomW'(idx >> DomSh);
  end else begin : g_one_dom
    assign dom = '0;
  end

  if (ADDR_W > OffW + IdxW) begin : g_oor
    assign oor = (mem_addr_i[ADDR_W-1:OffW+IdxW] != UpperW'(0));
  end else begin : g_no_oor
    assign oor = 1'b0;
  end

  assign partial = mem_we_i && (mem_be_i != {StrbW{1'b1}});
  assign req_err = oor || dom_err_i[dom] || (READ_ONLY && mem_we_i) ||
                   (!BYTE_EN && PARTIAL_WR_ERR && partial);
  for (genvar c = 0; c < NCW; c++) begin : g_cw_strobe
    assign cw_touch[c] = |mem_be_i[c * CWB +: CWB];
    assign cw_part[c]  = cw_touch[c] && !(&mem_be_i[c * CWB +: CWB]);
  end

  // ECC: a write that covers whole codewords stores them directly.
  assign rmw     = ECC_EN && BYTE_EN && mem_we_i && (|cw_part);

  // Grant: never while an engine owns the array, a response is pending or a
  // read-modify-write is writing back.
  always_comb begin : p_grant
    grant  = 1'b0;
    do_access = 1'b0;
    wake_o = '0;
    if (mem_req_i && !stall_i && !s1_valid_q && !(s2_valid_q && s2_rmw_q)) begin
      if (req_err) begin
        grant = 1'b1;
      end else if (dom_awake_i[dom]) begin
        grant  = 1'b1;
        do_access = 1'b1;
      end else begin
        wake_o[dom] = 1'b1;
      end
    end
  end

  assign mem_gnt_o = grant;

  // -------------------------------------------------------------------------
  // s1: request registers
  // -------------------------------------------------------------------------
  logic                s1_err_q;    // respond with an error, no array access
  logic                s1_we_q;
  logic                s1_rmw_q;
  logic [IdxW-1:0]     s1_idx_q;
  logic [DomW-1:0]     s1_dom_q;
  logic [StrbW-1:0]    s1_be_q;
  logic [WIDTH-1:0]    s1_wdata_q;

  // Capture the granted request for its response cycle.
  always_ff @(posedge clk) begin : p_s1
    if (!rst_n) begin
      s1_valid_q <= 1'b0;
      s1_err_q   <= 1'b0;
      s1_we_q    <= 1'b0;
      s1_rmw_q   <= 1'b0;
      s1_idx_q   <= '0;
      s1_dom_q   <= '0;
      s1_be_q    <= '0;
      s1_wdata_q <= '0;
    end else begin
      s1_valid_q <= grant;
      if (grant) begin
        s1_err_q   <= req_err;
        s1_we_q    <= mem_we_i;
        s1_rmw_q   <= do_access && rmw;
        s1_idx_q   <= idx;
        s1_dom_q   <= dom;
        s1_be_q    <= mem_be_i;
        s1_wdata_q <= mem_wdata_i;
      end
    end
  end

  // -------------------------------------------------------------------------
  // s2: the request and the raw word read in s0, registered at the array
  // output (READ_LATENCY = 2: every request; otherwise read-modify-writes)
  // -------------------------------------------------------------------------
  logic                s2_err_q;
  logic                s2_we_q;
  logic [IdxW-1:0]     s2_idx_q;
  logic [DomW-1:0]     s2_dom_q;
  logic [StrbW-1:0]    s2_be_q;
  logic [WIDTH-1:0]    s2_wdata_q;
  logic [MW-1:0]       rd_q;        // stored word read in s0 (raw, before ECC)

  if (HasS2) begin : g_s2
    always_ff @(posedge clk) begin : p_s2
      if (!rst_n) begin
        s2_valid_q <= 1'b0;
        s2_rmw_q   <= 1'b0;
        s2_err_q   <= 1'b0;
        s2_we_q    <= 1'b0;
        s2_idx_q   <= '0;
        s2_dom_q   <= '0;
        s2_be_q    <= '0;
        s2_wdata_q <= '0;
        rd_q       <= '0;
      end else begin
        s2_valid_q <= s1_valid_q && ((READ_LATENCY == 2) || s1_rmw_q);
        s2_rmw_q   <= s1_valid_q && s1_rmw_q;
        if (s1_valid_q) begin
          s2_err_q   <= s1_err_q;
          s2_we_q    <= s1_we_q;
          s2_idx_q   <= s1_idx_q;
          s2_dom_q   <= s1_dom_q;
          s2_be_q    <= s1_be_q;
          s2_wdata_q <= s1_wdata_q;
          rd_q       <= arr_rdata_i;
        end
      end
    end
  end else begin : g_no_s2
    assign s2_valid_q = 1'b0;
    assign s2_rmw_q   = 1'b0;
    assign s2_err_q   = 1'b0;
    assign s2_we_q    = 1'b0;
    assign s2_idx_q   = '0;
    assign s2_dom_q   = '0;
    assign s2_be_q    = '0;
    assign s2_wdata_q = '0;
    assign rd_q       = '0;
  end

  // -------------------------------------------------------------------------
  // Response stage x: s2 for READ_LATENCY = 2 and for a read-modify-write,
  // s1 otherwise (an s1 read-modify-write has no response yet)
  // -------------------------------------------------------------------------
  logic             x_sel;      // 1: s2
  logic             x_valid;
  logic             x_err;
  logic             x_we;
  logic             x_rmw;
  logic [IdxW-1:0]  x_idx;
  logic [StrbW-1:0] x_be;
  logic [WIDTH-1:0] x_wdata;
  logic [MW-1:0]    x_rdata;    // stored word to decode

  assign x_sel   = (READ_LATENCY == 2) || s2_valid_q;
  assign x_valid = x_sel ? s2_valid_q : (s1_valid_q && !s1_rmw_q);
  assign x_err   = x_sel ? s2_err_q   : s1_err_q;
  assign x_we    = x_sel ? s2_we_q    : s1_we_q;
  assign x_rmw   = x_sel && s2_rmw_q;
  assign x_idx   = s2_idx_q;
  assign x_be    = x_sel ? s2_be_q    : s1_be_q;
  assign x_wdata = s2_wdata_q;
  assign x_rdata = x_sel ? rd_q       : arr_rdata_i;

  // -------------------------------------------------------------------------
  // ECC: decode the word read, merge for read-modify-write, encode
  // -------------------------------------------------------------------------
  logic [WIDTH-1:0] rd_data;     // data read (corrected)
  logic [NCW-1:0]   cw_single;   // per codeword: corrected error
  logic [NCW-1:0]   cw_double;   // per codeword: uncorrectable error
  logic [NCW-1:0]   cw_used;     // codewords that matter for the response
  logic             dec_single;
  logic             dec_double;
  logic [NCW-1:0]   x_touch;     // codewords strobed by the x request
  logic [WIDTH-1:0] merged;      // read-modify-write result
  logic             rmw_write;   // s2 write-back of a read-modify-write
  logic [WIDTH-1:0] enc_data;    // data to encode / write
  logic [MW-1:0]    stored;      // word written to the array (before injection)
  logic [1:0]       inj_q;       // armed error injection
  logic             bus_write;   // a write from this port reaches the array
  logic [MW-1:0]    flip;        // injected bit flips

  if (ECC_EN) begin : g_ecc
    for (genvar c = 0; c < NCW; c++) begin : g_cw
      claude_ecc_dec #(
        .K(CW)
      ) u_dec (
        .code_i  (x_rdata[c * CWS +: CWS]),
        .data_o  (rd_data[c * CW +: CW]),
        .single_o(cw_single[c]),
        .double_o(cw_double[c])
      );
      claude_ecc_enc #(
        .K(CW)
      ) u_enc (
        .data_i(enc_data[c * CW +: CW]),
        .code_o(stored[c * CWS +: CWS])
      );
    end
  end else begin : g_no_ecc
    assign rd_data   = x_rdata[WIDTH-1:0];
    assign cw_single = '0;
    assign cw_double = '0;
    assign stored    = MW'(enc_data);
  end

  // A read checks every codeword; a read-modify-write only the codewords it
  // writes back.
  for (genvar c = 0; c < NCW; c++) begin : g_x_touch
    assign x_touch[c] = |x_be[c * CWB +: CWB];
  end
  assign cw_used    = x_rmw ? x_touch : '1;
  assign dec_single = |(cw_single & cw_used);
  assign dec_double = |(cw_double & cw_used);

  for (genvar b = 0; b < StrbW; b++) begin : g_merge
    assign merged[8*b +: 8] = x_be[b] ? x_wdata[8*b +: 8] : rd_data[8*b +: 8];
  end

  assign rmw_write = HasRmw && x_valid && x_rmw && !dec_double;
  assign enc_data  = rmw_write ? merged : mem_wdata_i;
  assign bus_write = rmw_write || (do_access && mem_we_i && !rmw);
  assign flip      = !ECC_EN    ? '0 :
                     inj_q[1]   ? MW'(2'b11) :
                     inj_q[0]   ? MW'(2'b01) : '0;

  // Armed error injection; consumed by the next write from this port.
  always_ff @(posedge clk) begin : p_inject
    if (!rst_n) begin
      inj_q <= '0;
    end else begin
      inj_q <= (bus_write ? 2'b00 : inj_q) | (ECC_EN ? ecc_inj_i : 2'b00);
    end
  end

  // -------------------------------------------------------------------------
  // Array access: s0 request, or the s2 write-back of a read-modify-write
  // -------------------------------------------------------------------------
  always_comb begin : p_array
    arr_cs_o      = 1'b0;
    arr_we_o      = 1'b0;
    arr_idx_o     = idx;
    arr_wdata_o   = stored ^ flip;
    arr_lane_we_o = '1;
    if (rmw_write) begin
      arr_cs_o  = 1'b1;
      arr_we_o  = 1'b1;
      arr_idx_o = x_idx;
      if (ECC_EN && BYTE_EN) begin
        arr_lane_we_o = NLANES'(x_touch);
      end
    end else if (do_access) begin
      arr_cs_o = 1'b1;
      arr_we_o = mem_we_i && !rmw;
      if (ECC_EN && BYTE_EN) begin
        arr_lane_we_o = NLANES'(cw_touch);
      end else if (BYTE_EN) begin
        // One lane per byte (also for an 8-bit word: an all-zero strobe
        // writes nothing).
        arr_lane_we_o = NLANES'(mem_be_i);
      end
    end
  end

  // -------------------------------------------------------------------------
  // Response (stage x)
  // -------------------------------------------------------------------------
  logic             checked;    // the response used read data
  logic             rsp_err;
  logic [WIDTH-1:0] rsp_data;

  assign checked  = x_valid && !x_err && (x_rmw || !x_we);
  assign rsp_err  = x_err || (checked && dec_double);
  assign rsp_data = (x_valid && !x_err && !x_we && !dec_double) ? rd_data : '0;

  // Status pulses are registered (one cycle after the response cycle): the
  // read data behind them comes from the array (or rd_q) through the
  // decoder, so a combinational pulse could glitch at the IP boundary.
  logic ecc_corr_q, ecc_uncorr_q, bus_err_q;

  always_ff @(posedge clk) begin : p_status
    if (!rst_n) begin
      ecc_corr_q   <= 1'b0;
      ecc_uncorr_q <= 1'b0;
      bus_err_q    <= 1'b0;
    end else begin
      ecc_corr_q   <= ECC_EN && checked && dec_single;
      ecc_uncorr_q <= ECC_EN && checked && dec_double;
      bus_err_q    <= x_valid && rsp_err;
    end
  end

  assign ecc_corr_o   = ecc_corr_q;
  assign ecc_uncorr_o = ecc_uncorr_q;
  assign bus_err_o    = bus_err_q;
  assign ecc_armed_o  = inj_q;

  assign mem_rvalid_o = x_valid;
  assign mem_err_o    = rsp_err;
  assign mem_rdata_o  = rsp_data;

  // A read-modify-write is pending from its s1 (read) to its s2 (write-back).
  assign busy_o       = (s1_valid_q && s1_rmw_q) || s2_rmw_q;
  assign idle_o       = !s1_valid_q && !s2_rmw_q;

  assign req_idx_o  = idx;
  assign req_we_o   = mem_we_i;
  assign acc_o      = do_access;
  assign rmw_pend_o = (s1_valid_q && s1_rmw_q) || s2_rmw_q;
  assign rmw_idx_o  = s2_rmw_q ? s2_idx_q : s1_idx_q;

  for (genvar d = 0; d < NPD; d++) begin : g_busy
    assign dom_busy_o[d] = (do_access && (dom == DomW'(d))) ||
                           (s1_valid_q && !s1_err_q && (s1_dom_q == DomW'(d))) ||
                           (s2_rmw_q && (s2_dom_q == DomW'(d)));
  end

endmodule : sram_port
