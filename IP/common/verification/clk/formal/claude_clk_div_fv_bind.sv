// claude_clk_div_fv_bind.sv - binds the formal harness into claude_clk_div.
//
// Bind-only module: VC Formal applies binds found inside a module to a VHDL top as well
// (-sva_bind_enable claude_clk_div_fv_bind), so one file serves the SV module and the VHDL
// entity. The configuration comes from claude_clk_div_fv_cfg.svh, written per job by
// verify_clk.py.

`include "claude_clk_div_fv_cfg.svh"

module claude_clk_div_fv_bind;

bind claude_clk_div claude_clk_div_fv #(
  .N (`CLAUDE_CLK_DIV_FV_N)
) u_fv (
  .clk_i       (clk_i),
  .rst_n       (rst_n),
  .test_mode_i (test_mode_i),
  .clk_o       (clk_o)
);

endmodule : claude_clk_div_fv_bind
