// claude_skid_buffer_fv_bind.sv - binds the formal harness into claude_skid_buffer.
//
// Bind-only module: VC Formal applies binds found inside a module to a VHDL
// top as well (-sva_bind_enable claude_skid_buffer_fv_bind), so one file serves
// both the SV module and the VHDL entity. The configuration comes from
// claude_skid_buffer_fv_cfg.svh, written per job by verify_stream.py.

`include "claude_skid_buffer_fv_cfg.svh"

module claude_skid_buffer_fv_bind;

bind claude_skid_buffer claude_skid_buffer_fv #(
  .DW       (`CLAUDE_STR_FV_DW),
  .UW       (`CLAUDE_STR_FV_UW),
  .IW       (`CLAUDE_STR_FV_IW),
  .HAS_KEEP (`CLAUDE_STR_FV_HAS_KEEP),
  .REG      (`CLAUDE_STR_FV_REG),
  .HAS_READY(`CLAUDE_STR_FV_HAS_READY)
) u_fv (
  .clk          (clk),
  .rst_n        (rst_n),
  .s_data_tvalid(s_data_tvalid),
  .s_data_tready(s_data_tready),
  .s_data_tdata (s_data_tdata),
  .s_data_tlast (s_data_tlast),
  .s_data_tuser (s_data_tuser),
  .s_data_tid   (s_data_tid),
  .s_data_tkeep (s_data_tkeep),
  .m_data_tvalid(m_data_tvalid),
  .m_data_tready(m_data_tready),
  .m_data_tdata (m_data_tdata),
  .m_data_tlast (m_data_tlast),
  .m_data_tuser (m_data_tuser),
  .m_data_tid   (m_data_tid),
  .m_data_tkeep (m_data_tkeep)
);

endmodule : claude_skid_buffer_fv_bind
