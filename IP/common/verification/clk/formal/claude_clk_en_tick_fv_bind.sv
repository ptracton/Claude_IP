// claude_clk_en_tick_fv_bind.sv - binds the formal harness into claude_clk_en_tick.
//
// Bind-only module: VC Formal applies binds found inside a module to a VHDL top as well
// (-sva_bind_enable claude_clk_en_tick_fv_bind), so one file serves the SV module and the
// VHDL entity. The configuration comes from claude_clk_en_tick_fv_cfg.svh, written per job by
// verify_clk.py.

`include "claude_clk_en_tick_fv_cfg.svh"

module claude_clk_en_tick_fv_bind;

bind claude_clk_en_tick claude_clk_en_tick_fv #(
  .CLK_HZ (`CLAUDE_CLK_EN_TICK_FV_CLK_HZ)
) u_fv (
  .clk       (clk),
  .rst_n     (rst_n),
  .en_i      (en_i),
  .tick_us_o (tick_us_o),
  .tick_ms_o (tick_ms_o)
);

endmodule : claude_clk_en_tick_fv_bind
