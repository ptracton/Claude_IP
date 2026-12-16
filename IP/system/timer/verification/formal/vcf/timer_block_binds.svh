// timer_block_binds.svh - binds the block checkers into timer_regfile and timer_core.
//
// Included by every timer_<proto>_fv_bind. The blocks are the same in all four tops and
// have the same port names in SV and VHDL; the checkers use only those ports, so one bind
// serves every top and both languages.

bind timer_regfile timer_regfile_fv u_regfile_fv (
  .clk(clk),
  .rst_n(rst_n),
  .wr_en(wr_en),
  .wr_addr(wr_addr),
  .wr_data(wr_data),
  .wr_strb(wr_strb),
  .rd_en(rd_en),
  .rd_addr(rd_addr),
  .rd_data(rd_data),
  .wr_err(wr_err),
  .rd_err(rd_err),
  .ctrl_en(ctrl_en),
  .ctrl_mode(ctrl_mode),
  .ctrl_prescale(ctrl_prescale),
  .ctrl_restart(ctrl_restart),
  .load_val(load_val),
  .freeze(freeze),
  .soft_rst(soft_rst),
  .evt_en(evt_en),
  .bus_act(bus_act),
  .hw_count_val(hw_count_val),
  .hw_active(hw_active),
  .ev_underflow(ev_underflow),
  .irq_o(irq_o),
  .dbg_freeze_i(dbg_freeze_i),
  .test_mode_i(test_mode_i)
);

bind timer_core timer_core_fv #(.DATA_W(32)) u_core_fv (
  .clk(clk),
  .rst_n(rst_n),
  .ctrl_en(ctrl_en),
  .ctrl_mode(ctrl_mode),
  .ctrl_prescale(ctrl_prescale),
  .ctrl_restart(ctrl_restart),
  .load_val(load_val),
  .freeze(freeze),
  .soft_rst(soft_rst),
  .evt_en(evt_en),
  .bus_act(bus_act),
  .hw_count_val(hw_count_val),
  .hw_active(hw_active),
  .ev_underflow(ev_underflow),
  .evt_underflow_o(evt_underflow_o),
  .idle_o(idle_o),
  .test_mode_i(test_mode_i)
);
