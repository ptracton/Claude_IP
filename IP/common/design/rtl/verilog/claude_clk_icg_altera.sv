// claude_clk_icg_altera.sv - altera leaf of claude_clk_icg (internal primitive).
//
// Altera clock control block (altclkctrl, Cyclone V): its clock enable ena gates the
// clock glitch-free (registered on the falling edge inside the block); ena = en_i | te_i.
// Built by Quartus only (altera_mf); FPGA builds use claude_clk_gate CLK_GATE_EN = 0 by
// default.
// Selected by claude_clk_icg (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

module claude_clk_icg_altera (
  input  logic clk_i,  // clock to gate
  input  logic en_i,   // functional enable
  input  logic te_i,   // test enable: forces the clock on
  output logic clk_o   // gated clock
);

  logic [3:0] inclk;  // clock inputs of the block: only inclk[0] used

  assign inclk = {3'b000, clk_i};

  altclkctrl #(
    .clock_type             ("AUTO"),
    .intended_device_family ("Cyclone V"),
    .number_of_clocks       (4),
    .width_clkselect        (2),
    .lpm_type               ("altclkctrl")
  ) u_cell (
    .inclk     (inclk),
    .clkselect (2'b00),
    .ena       (en_i | te_i),
    .outclk    (clk_o)
  );

endmodule : claude_clk_icg_altera
