-- claude_clk_mux_cell_saed14.vhd - saed14 leaf of claude_clk_mux_cell (internal primitive).
--
-- VHDL-2008 twin of claude_clk_mux_cell_saed14.sv.
-- saed14nm RVT SAEDRVT14_MUX2_1: X = S ? D1 : D0.
-- One library cell; the cell's SDC sets dont_touch on it (u_cell).
-- Selected by claude_clk_mux_cell (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_mux_cell_saed14 is
  port (
    clk0_i : in  std_ulogic;  -- clock selected while s_i = 0
    clk1_i : in  std_ulogic;  -- clock selected while s_i = 1
    s_i    : in  std_ulogic;  -- select (static)
    clk_o  : out std_ulogic   -- selected clock
  );
end entity claude_clk_mux_cell_saed14;

architecture rtl of claude_clk_mux_cell_saed14 is

  component SAEDRVT14_MUX2_1 is
    port (
      D0   : in  std_ulogic;
      D1   : in  std_ulogic;
      S    : in  std_ulogic;
      X    : out std_ulogic
    );
  end component SAEDRVT14_MUX2_1;

begin

  u_cell : component SAEDRVT14_MUX2_1
    port map (
      D0   => clk0_i,
      D1   => clk1_i,
      S    => s_i,
      X    => clk_o
    );

end architecture rtl;
