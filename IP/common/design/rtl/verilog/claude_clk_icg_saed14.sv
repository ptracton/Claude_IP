// claude_clk_icg_saed14.sv - saed14 leaf of claude_clk_icg (internal primitive).
//
// saed14nm RVT SAEDRVT14_CKGTPLT_V5_1 (library saed14rvt_cg_*, linked in addition to
// base): pre-control clock gate, SE latched with EN.
// One library cell; the cell's SDC sets dont_touch on it (u_cell).
// Selected by claude_clk_icg (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

module claude_clk_icg_saed14 (
  input  logic clk_i,  // clock to gate
  input  logic en_i,   // functional enable
  input  logic te_i,   // test enable: forces the clock on
  output logic clk_o   // gated clock
);

  SAEDRVT14_CKGTPLT_V5_1 u_cell (
    .CK   (clk_i),
    .EN   (en_i),
    .SE   (te_i),
    .Q    (clk_o)
  );

endmodule : claude_clk_icg_saed14
