// claude_stream_fv.sv - port-only formal checker for one claude stream interface.
//
// The handshake rules of .agents/IP_SPEC_stream.md, written once. Bind it to
// a stream port of a design in either role (SV module or VHDL entity, every
// port an input):
//   SRC_IS_ENV = 1  the port is a DUT input (s_*): the solver plays the source,
//                   so the source rules are assumed and the sink rules asserted;
//   SRC_IS_ENV = 0  the port is a DUT output (m_*): the source rules are
//                   asserted and the sink rules assumed.
//
// Source rules:
//   p_valid_reset   rule 5: tvalid low in reset (from the second edge in reset:
//                   the IPs reset synchronously)
//   p_hold          rule 3: once tvalid is high it stays high, with tdata, tlast,
//                   tuser, tid and tkeep stable, until the transfer
//   p_keep_full     tkeep packed rule: every beat but the tlast beat has all lanes
//   p_keep_packed   ... and the tlast beat's lanes are contiguous from lane 0, at
//                   least one
// Sink rule:
//   p_readyless     HAS_READY = 0: a ready-less sink holds tready high (out of reset)
// Rule 2 (tvalid never waits for tready) is a liveness rule about the source's
// design, not its ports; each component's harness proves the progress it owes.
//
// Covers: a transfer, a stall (valid without ready), back-to-back transfers,
// a tlast transfer, and (HAS_KEEP) a partial tlast beat.
//
// Absent optional signals are 1 bit (IP_SPEC_skid_buffer.md, D-S1) and ignored
// here when their width parameter is 0.

`include "claude_fv_defines.svh"

module claude_stream_fv #(
  parameter int unsigned DW         = 16,
  parameter int unsigned UW         = 2,
  parameter int unsigned IW         = 0,
  parameter int unsigned HAS_KEEP   = 0,
  parameter int unsigned HAS_READY  = 1,
  parameter bit          SRC_IS_ENV = 1    // 1: the solver is the source (DUT input)
) (
  input  logic                                      clk,
  input  logic                                      rst_n,
  input  logic                                      tvalid,
  input  logic                                      tready,
  input  logic [DW-1:0]                             tdata,
  input  logic                                      tlast,
  input  logic [((UW > 0) ? UW : 1)-1:0]            tuser,
  input  logic [((IW > 0) ? IW : 1)-1:0]            tid,
  input  logic [((HAS_KEEP != 0) ? DW / 8 : 1)-1:0] tkeep
);

  localparam int unsigned KwP = (HAS_KEEP != 0) ? DW / 8 : 1;
  // The checker macros name the environment side MASTER: here the source.
  localparam bit MASTER_IS_ENV = SRC_IS_ENV;

  // Payload that must be stable while a beat waits (absent fields masked).
  logic [((UW > 0) ? UW : 1)-1:0] user_m;
  logic [((IW > 0) ? IW : 1)-1:0] id_m;
  logic [KwP-1:0]                 keep_m;
  assign user_m = (UW > 0) ? tuser : '0;
  assign id_m   = (IW > 0) ? tid : '0;
  assign keep_m = (HAS_KEEP != 0) ? tkeep : '0;

  logic rst_q;  // rst_n at the previous edge
  always_ff @(posedge clk) rst_q <= rst_n;

  // Source rules.
  `CLAUDE_FV_MASTER(p_valid_reset,
    @(posedge clk) (!rst_n && !rst_q) |-> !tvalid)
  `CLAUDE_FV_MASTER(p_hold,
    @(posedge clk) disable iff (!rst_n)
    (tvalid && !tready) |=> (tvalid && $stable(tdata) && $stable(tlast) &&
                             $stable(user_m) && $stable(id_m) && $stable(keep_m)))
  generate
    if (HAS_KEEP != 0) begin : g_keep
      `CLAUDE_FV_MASTER(p_keep_full,
        @(posedge clk) disable iff (!rst_n)
        (tvalid && !tlast) |-> (tkeep == {KwP{1'b1}}))
      `CLAUDE_FV_MASTER(p_keep_packed,
        @(posedge clk) disable iff (!rst_n)
        (tvalid && tlast) |-> ((tkeep != '0) && ((tkeep & (tkeep + 1'b1)) == '0)))
      c_partial_last : cover property (@(posedge clk) disable iff (!rst_n)
        tvalid && tready && tlast && (tkeep != {KwP{1'b1}}));
    end
  endgenerate

  // Sink rule.
  generate
    if (HAS_READY == 0) begin : g_readyless
      `CLAUDE_FV_SLAVE(p_readyless,
        @(posedge clk) disable iff (!rst_n) rst_q |-> tready)
    end
  endgenerate

  // Covers.
  c_xfer       : cover property (@(posedge clk) disable iff (!rst_n) tvalid && tready);
  c_stall      : cover property (@(posedge clk) disable iff (!rst_n) tvalid && !tready);
  c_back2back  : cover property (@(posedge clk) disable iff (!rst_n)
    (tvalid && tready) ##1 (tvalid && tready));
  c_last       : cover property (@(posedge clk) disable iff (!rst_n) tvalid && tready && tlast);

endmodule : claude_stream_fv
