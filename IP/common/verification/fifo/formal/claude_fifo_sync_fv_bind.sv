// claude_fifo_sync_fv_bind.sv - binds the formal harness into claude_fifo_sync.
//
// Bind-only module: VC Formal applies binds found inside a module to a VHDL top as well
// (-sva_bind_enable claude_fifo_sync_fv_bind), so one file serves the SV module and the
// VHDL entity. The configuration comes from claude_fifo_sync_fv_cfg.svh, written per job by
// verify_fifo.py.

`include "claude_fifo_sync_fv_cfg.svh"

module claude_fifo_sync_fv_bind;

bind claude_fifo_sync claude_fifo_sync_fv #(
  .W         (`CLAUDE_FIFO_FV_W),
  .DEPTH     (`CLAUDE_FIFO_FV_DEPTH),
  .FWFT      (`CLAUDE_FIFO_FV_FWFT),
  .MEM_STYLE (`CLAUDE_FIFO_FV_MEM_STYLE),
  .ECC_EN    (`CLAUDE_FIFO_FV_ECC_EN)
) u_fv (
  .clk          (clk),
  .rst_n        (rst_n),
  .clr          (clr),
  .wr_en        (wr_en),
  .wr_data      (wr_data),
  .full         (full),
  .rd_en        (rd_en),
  .rd_data      (rd_data),
  .empty        (empty),
  .count        (count),
  .af_thresh    (af_thresh),
  .ae_thresh    (ae_thresh),
  .almost_full  (almost_full),
  .almost_empty (almost_empty),
  .overflow     (overflow),
  .underflow    (underflow),
  .ecc_inj      (ecc_inj),
  .ecc_corr     (ecc_corr),
  .ecc_uncorr   (ecc_uncorr)
);

endmodule : claude_fifo_sync_fv_bind
