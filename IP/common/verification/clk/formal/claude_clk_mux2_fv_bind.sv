// claude_clk_mux2_fv_bind.sv - binds the formal harness into claude_clk_mux2.
//
// Bind-only module: VC Formal applies binds found inside a module to a VHDL top as well
// (-sva_bind_enable claude_clk_mux2_fv_bind), so one file serves the SV module and the VHDL
// entity. The harness also reads the side state signals en0, en1, busy0_q and busy1_q, which
// both RTL versions keep at module / architecture scope under these names. The configuration
// comes from claude_clk_mux2_fv_cfg.svh, written per job by verify_clk.py.

`include "claude_clk_mux2_fv_cfg.svh"

module claude_clk_mux2_fv_bind;

bind claude_clk_mux2 claude_clk_mux2_fv #(
  .SYNC_STAGES (`CLAUDE_CLK_MUX2_FV_SYNC_STAGES),
  .RST_SEL     (`CLAUDE_CLK_MUX2_FV_RST_SEL)
) u_fv (
  .clk0_i      (clk0_i),
  .clk1_i      (clk1_i),
  .rst0_n      (rst0_n),
  .rst1_n      (rst1_n),
  .sel_i       (sel_i),
  .test_clk_i  (test_clk_i),
  .test_mode_i (test_mode_i),
  .clk_o       (clk_o),
  .sel_o       (sel_o),
  .en0         (en0),
  .en1         (en1),
  .busy0_q     (busy0_q),
  .busy1_q     (busy1_q)
);

endmodule : claude_clk_mux2_fv_bind
