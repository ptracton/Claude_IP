// claude_ecc_fv_bind.sv - binds the formal harness into claude_ecc_pipe.
//
// Bind-only module: VC Formal applies binds found inside a module to a VHDL top as well
// (-sva_bind_enable claude_ecc_fv_bind), so one file serves the SV module and the VHDL
// entity. The configuration comes from claude_ecc_fv_cfg.svh, written per job by
// verify_ecc.py.

`include "claude_ecc_fv_cfg.svh"

module claude_ecc_fv_bind;

bind claude_ecc_pipe claude_ecc_fv #(
  .K (`CLAUDE_ECC_FV_K)
) u_fv (
  .clk      (clk),
  .rst_n    (rst_n),
  .data_i   (data_i),
  .err_i    (err_i),
  .code_o   (code_o),
  .data_o   (data_o),
  .single_o (single_o),
  .double_o (double_o)
);

endmodule : claude_ecc_fv_bind
