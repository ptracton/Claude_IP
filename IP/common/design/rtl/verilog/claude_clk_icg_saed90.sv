// claude_clk_icg_saed90.sv - saed90 leaf of claude_clk_icg (internal primitive).
//
// saed90nm CGLPPRX2 (library clock_gating/saed90nm_max_cg, linked in addition to the
// standard cells): latch_posedge_precontrol, SE latched with EN. Not CGLPPSX2: that one is
// post-control (SE after the latch, spec v1.1).
// One library cell; the cell's SDC sets dont_touch on it (u_cell).
// Selected by claude_clk_icg (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

module claude_clk_icg_saed90 (
  input  logic clk_i,  // clock to gate
  input  logic en_i,   // functional enable
  input  logic te_i,   // test enable: forces the clock on
  output logic clk_o   // gated clock
);

  CGLPPRX2 u_cell (
    .CLK  (clk_i),
    .EN   (en_i),
    .SE   (te_i),
    .GCLK (clk_o)
  );

endmodule : claude_clk_icg_saed90
