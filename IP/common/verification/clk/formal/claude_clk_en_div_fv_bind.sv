// claude_clk_en_div_fv_bind.sv - binds the formal harness into claude_clk_en_div.
//
// Bind-only module: VC Formal applies binds found inside a module to a VHDL top as well
// (-sva_bind_enable claude_clk_en_div_fv_bind), so one file serves the SV module and the
// VHDL entity. The configuration comes from claude_clk_en_div_fv_cfg.svh, written per job by
// verify_clk.py.

`include "claude_clk_en_div_fv_cfg.svh"

module claude_clk_en_div_fv_bind;

bind claude_clk_en_div claude_clk_en_div_fv #(
  .W (`CLAUDE_CLK_EN_DIV_FV_W)
) u_fv (
  .clk    (clk),
  .rst_n  (rst_n),
  .en_i   (en_i),
  .div_i  (div_i),
  .tick_o (tick_o)
);

endmodule : claude_clk_en_div_fv_bind
