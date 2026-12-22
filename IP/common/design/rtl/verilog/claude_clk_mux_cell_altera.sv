// claude_clk_mux_cell_altera.sv - altera leaf of claude_clk_mux_cell (internal primitive).
//
// Altera clock control block (altclkctrl, Cyclone V) as a 2:1 clock select: inclk[0] =
// clk0_i, inclk[1] = clk1_i, clkselect = {0, s_i}. Dynamic clkselect needs clock inputs
// the block can reach (dedicated clock pins, PLL outputs); static selects only. Built by
// Quartus only (altera_mf).
// Selected by claude_clk_mux_cell (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

module claude_clk_mux_cell_altera (
  input  logic clk0_i,  // clock selected while s_i = 0
  input  logic clk1_i,  // clock selected while s_i = 1
  input  logic s_i,     // select (static)
  output logic clk_o    // selected clock
);

  logic [3:0] inclk;      // clock inputs of the block
  logic [1:0] clkselect;  // input select

  assign inclk     = {2'b00, clk1_i, clk0_i};
  assign clkselect = {1'b0, s_i};

  altclkctrl #(
    .clock_type             ("AUTO"),
    .intended_device_family ("Cyclone V"),
    .number_of_clocks       (4),
    .width_clkselect        (2),
    .lpm_type               ("altclkctrl")
  ) u_cell (
    .inclk     (inclk),
    .clkselect (clkselect),
    .ena       (1'b1),
    .outclk    (clk_o)
  );

endmodule : claude_clk_mux_cell_altera
