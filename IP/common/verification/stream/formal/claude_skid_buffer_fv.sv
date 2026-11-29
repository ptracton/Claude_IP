// claude_skid_buffer_fv.sv - formal harness for claude_skid_buffer (bound into it).
//
// Every port is an input (bind-friendly, SV and VHDL). Contract:
// .agents/IP_SPEC_skid_buffer.md.
//
//   u_in   claude_stream_fv SRC_IS_ENV = 1 on s_data_*: the solver is a legal
//          source (rules assumed); in ready-less mode the DUT input must hold
//          tready high (asserted)
//   u_out  claude_stream_fv SRC_IS_ENV = 0 on m_data_*: the DUT output obeys
//          the source rules (asserted); the solver is a sink that may stall at
//          will (no assumption unless ready-less)
//
// REG = 1, with held = beats accepted minus beats delivered (earlier edges):
//   a_held_max      held <= 2 (capacity)
//   a_ready_exact   s_data_tready = (held < 2), from the second cycle after reset
//                   (s_data_tready rises at the first edge after reset)
//   a_valid_exact   m_data_tvalid = (held > 0): latency 1, no bubble
//   a_full_rate     a sink that was ready in the last cycle never sees the input
//                   stalled (full throughput)
//   a_data          shadow queue: every delivered beat is, field for field
//                   (tdata, tlast, tuser, tid, tkeep), the accepted beat with the
//                   same sequence number. With the counts above this proves
//                   strict order, no loss and no duplicate.
// REG = 0:
//   a_wire          every output equals its input (absent outputs 0), latency 0
// Absent outputs are 0 for every REG (a_absent_zero).
//
// Parameters come from the bind (generated claude_skid_buffer_fv_cfg.svh): an
// SV bind cannot see VHDL generics.

module claude_skid_buffer_fv #(
  parameter int unsigned DW        = 16,
  parameter int unsigned UW        = 2,
  parameter int unsigned IW        = 0,
  parameter int unsigned HAS_KEEP  = 0,
  parameter int unsigned REG       = 1,
  parameter int unsigned HAS_READY = 1    // 0: the sink is ready-less (tready tied 1)
) (
  input  logic                                      clk,
  input  logic                                      rst_n,
  input  logic                                      s_data_tvalid,
  input  logic                                      s_data_tready,
  input  logic [DW-1:0]                             s_data_tdata,
  input  logic                                      s_data_tlast,
  input  logic [((UW > 0) ? UW : 1)-1:0]            s_data_tuser,
  input  logic [((IW > 0) ? IW : 1)-1:0]            s_data_tid,
  input  logic [((HAS_KEEP != 0) ? DW / 8 : 1)-1:0] s_data_tkeep,
  input  logic                                      m_data_tvalid,
  input  logic                                      m_data_tready,
  input  logic [DW-1:0]                             m_data_tdata,
  input  logic                                      m_data_tlast,
  input  logic [((UW > 0) ? UW : 1)-1:0]            m_data_tuser,
  input  logic [((IW > 0) ? IW : 1)-1:0]            m_data_tid,
  input  logic [((HAS_KEEP != 0) ? DW / 8 : 1)-1:0] m_data_tkeep
);

  localparam int unsigned UwP = (UW > 0) ? UW : 1;
  localparam int unsigned IwP = (IW > 0) ? IW : 1;
  localparam int unsigned KwP = (HAS_KEEP != 0) ? DW / 8 : 1;
  localparam int unsigned BW  = DW + 1 + UwP + IwP + KwP;

  claude_stream_fv #(
    .DW(DW), .UW(UW), .IW(IW), .HAS_KEEP(HAS_KEEP), .HAS_READY(1), .SRC_IS_ENV(1'b1)
  ) u_in (
    .clk   (clk),
    .rst_n (rst_n),
    .tvalid(s_data_tvalid),
    .tready(s_data_tready),
    .tdata (s_data_tdata),
    .tlast (s_data_tlast),
    .tuser (s_data_tuser),
    .tid   (s_data_tid),
    .tkeep (s_data_tkeep)
  );

  claude_stream_fv #(
    .DW(DW), .UW(UW), .IW(IW), .HAS_KEEP(HAS_KEEP), .HAS_READY(HAS_READY), .SRC_IS_ENV(1'b0)
  ) u_out (
    .clk   (clk),
    .rst_n (rst_n),
    .tvalid(m_data_tvalid),
    .tready(m_data_tready),
    .tdata (m_data_tdata),
    .tlast (m_data_tlast),
    .tuser (m_data_tuser),
    .tid   (m_data_tid),
    .tkeep (m_data_tkeep)
  );

  // Ready-less sink (HAS_READY = 0): with tready always high the input must
  // never stall either (IP_SPEC_skid_buffer.md "Ready-less streams").
  generate
    if (HAS_READY == 0) begin : g_readyless
      a_readyless_in : assert property (@(posedge clk) disable iff (!rst_n)
        started |-> s_data_tready);
    end
  endgenerate

  logic s_xfer, m_xfer;
  assign s_xfer = s_data_tvalid && s_data_tready;
  assign m_xfer = m_data_tvalid && m_data_tready;

  logic started;  // at least one edge out of reset
  always_ff @(posedge clk) begin
    if (!rst_n) started <= 1'b0;
    else started <= 1'b1;
  end

  // Absent outputs are 0.
  a_absent_zero : assert property (@(posedge clk) disable iff (!rst_n)
    ((UW > 0) || (m_data_tuser == '0)) && ((IW > 0) || (m_data_tid == '0)) &&
    ((HAS_KEEP != 0) || (m_data_tkeep == '0)));

  generate
    if (REG != 0) begin : g_reg
      // Sequence numbers (mod 8; at most 2 beats are in flight).
      logic [2:0] acc_q, del_q, held;
      always_ff @(posedge clk) begin
        if (!rst_n) begin
          acc_q <= '0;
          del_q <= '0;
        end else begin
          if (s_xfer) acc_q <= acc_q + 3'd1;
          if (m_xfer) del_q <= del_q + 3'd1;
        end
      end
      assign held = acc_q - del_q;

      a_held_max    : assert property (@(posedge clk) disable iff (!rst_n) held <= 3'd2);
      a_ready_exact : assert property (@(posedge clk) disable iff (!rst_n)
        started |-> (s_data_tready == (held < 3'd2)));
      a_valid_exact : assert property (@(posedge clk) disable iff (!rst_n)
        m_data_tvalid == (held != 3'd0));
      a_full_rate   : assert property (@(posedge clk) disable iff (!rst_n)
        (started && $past(started) && $past(m_data_tready)) |-> s_data_tready);

      // Shadow queue: every accepted beat, in order (4 entries; held <= 2).
      logic [BW-1:0] shadow [4];
      logic [BW-1:0] s_beat, m_beat;
      assign s_beat = {(HAS_KEEP != 0) ? s_data_tkeep : {KwP{1'b0}},
                       (IW > 0) ? s_data_tid : {IwP{1'b0}},
                       (UW > 0) ? s_data_tuser : {UwP{1'b0}}, s_data_tlast, s_data_tdata};
      assign m_beat = {m_data_tkeep, m_data_tid, m_data_tuser, m_data_tlast, m_data_tdata};
      always_ff @(posedge clk) begin
        if (s_xfer) shadow[acc_q[1:0]] <= s_beat;
      end
      a_data : assert property (@(posedge clk) disable iff (!rst_n)
        m_xfer |-> (m_beat == shadow[del_q[1:0]]));

      c_full       : cover property (@(posedge clk) disable iff (!rst_n) held == 3'd2);
      c_both_one   : cover property (@(posedge clk) disable iff (!rst_n)
        held == 3'd1 && s_xfer && m_xfer);
      c_drain_two  : cover property (@(posedge clk) disable iff (!rst_n)
        held == 3'd2 && m_xfer);
      c_four       : cover property (@(posedge clk) disable iff (!rst_n)
        m_xfer && del_q == 3'd4);
    end else begin : g_wire
      a_wire : assert property (@(posedge clk) disable iff (!rst_n)
        (s_data_tready == m_data_tready) && (m_data_tvalid == s_data_tvalid) &&
        (m_data_tdata == s_data_tdata) && (m_data_tlast == s_data_tlast) &&
        ((UW == 0) || (m_data_tuser == s_data_tuser)) &&
        ((IW == 0) || (m_data_tid == s_data_tid)) &&
        ((HAS_KEEP == 0) || (m_data_tkeep == s_data_tkeep)));
    end
  endgenerate

endmodule : claude_skid_buffer_fv
