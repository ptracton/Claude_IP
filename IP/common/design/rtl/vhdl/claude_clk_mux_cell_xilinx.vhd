-- claude_clk_mux_cell_xilinx.vhd - xilinx leaf of claude_clk_mux_cell (internal primitive).
--
-- VHDL-2008 twin of claude_clk_mux_cell_xilinx.sv.
-- Xilinx 7-series BUFGMUX_CTRL: global clock mux (S = 0 -> I0, 1 -> I1). It switches
-- glitch-free while both clocks run, but this primitive is still for static selects (the
-- generic leaf is not glitch-free). Built by Vivado only (UNISIM).
-- Selected by claude_clk_mux_cell (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_mux_cell_xilinx is
  port (
    clk0_i : in  std_ulogic;  -- clock selected while s_i = 0
    clk1_i : in  std_ulogic;  -- clock selected while s_i = 1
    s_i    : in  std_ulogic;  -- select (static)
    clk_o  : out std_ulogic   -- selected clock
  );
end entity claude_clk_mux_cell_xilinx;

architecture rtl of claude_clk_mux_cell_xilinx is

  component BUFGMUX_CTRL is
    port (
      I0 : in  std_ulogic;
      I1 : in  std_ulogic;
      S  : in  std_ulogic;
      O  : out std_ulogic
    );
  end component BUFGMUX_CTRL;

begin

  u_cell : component BUFGMUX_CTRL
    port map (
      I0 => clk0_i,
      I1 => clk1_i,
      S  => s_i,
      O  => clk_o
    );

end architecture rtl;
