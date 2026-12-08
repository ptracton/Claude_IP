// claude_std_regs_fv_bind.sv - binds the formal harness into the verification wrapper
// claude_std_regs_syn.
//
// Bind-only module: VC Formal applies binds found inside a module to a VHDL top as well
// (-sva_bind_enable claude_std_regs_fv_bind), so one file serves the SV module and the VHDL
// entity. The configuration comes from claude_std_regs_fv_cfg.svh, written per job by
// verify_std_regs.py.

`include "claude_std_regs_fv_cfg.svh"

module claude_std_regs_fv_bind;

bind claude_std_regs_syn claude_std_regs_fv #(
  .IRQ_N          (`CLAUDE_STDREGS_FV_IRQ_N),
  .STICKY_LO      (`CLAUDE_STDREGS_FV_STICKY_LO),
  .STICKY_HI      (`CLAUDE_STDREGS_FV_STICKY_HI),
  .HAS_DMA        (`CLAUDE_STDREGS_FV_HAS_DMA),
  .HAS_FREEZE_ACT (`CLAUDE_STDREGS_FV_HAS_FREEZE_ACT),
  .HAS_HALT       (`CLAUDE_STDREGS_FV_HAS_HALT),
  .HAS_FRAME_ERR  (`CLAUDE_STDREGS_FV_HAS_FRAME_ERR),
  .EVT_N          (`CLAUDE_STDREGS_FV_EVT_N),
  .MISS_LO        (`CLAUDE_STDREGS_FV_MISS_LO),
  .MISS_HI        (`CLAUDE_STDREGS_FV_MISS_HI)
) u_fv (
  .clk              (clk),
  .rst_n            (rst_n),
  .test_mode_i      (test_mode_i),
  .wr_en            (wr_en),
  .wr_addr          (wr_addr),
  .wr_data          (wr_data),
  .wr_strb          (wr_strb),
  .rd_addr          (rd_addr),
  .rd_val           (rd_val),
  .wr_bad           (wr_bad),
  .rd_bad           (rd_bad),
  .reg_err_i        (reg_err_i),
  .dbg_freeze_i     (dbg_freeze_i),
  .freeze_o         (freeze_o),
  .err_en_o         (err_en_o),
  .freeze_action_o  (freeze_action_o),
  .soft_rst_o       (soft_rst_o),
  .soft_busy_i      (soft_busy_i),
  .halt_req_o       (halt_req_o),
  .abort_o          (abort_o),
  .halted_i         (halted_i),
  .frame_err_i      (frame_err_i),
  .irq_level_i      (irq_level_i),
  .irq_event_i      (irq_event_i),
  .irq_o            (irq_o),
  .evt_en_o         (evt_en_o),
  .evt_miss_i       (evt_miss_i),
  .dma_tx_en_o      (dma_tx_en_o),
  .dma_rx_en_o      (dma_rx_en_o),
  .dma_burst_o      (dma_burst_o),
  .dma_tx_wm_o      (dma_tx_wm_o),
  .dma_rx_wm_o      (dma_rx_wm_o),
  .dma_tx_ack_err_i (dma_tx_ack_err_i),
  .dma_rx_ack_err_i (dma_rx_ack_err_i),
  .dma_level_i      (dma_level_i)
);

endmodule : claude_std_regs_fv_bind
