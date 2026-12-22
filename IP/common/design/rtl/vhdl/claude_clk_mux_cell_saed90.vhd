-- claude_clk_mux_cell_saed90.vhd - saed90 leaf of claude_clk_mux_cell (internal primitive).
--
-- VHDL-2008 twin of claude_clk_mux_cell_saed90.sv.
-- saed90nm MUX21X1: Q = S ? IN2 : IN1.
-- One library cell; the cell's SDC sets dont_touch on it (u_cell).
-- Selected by claude_clk_mux_cell (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_mux_cell_saed90 is
  port (
    clk0_i : in  std_ulogic;  -- clock selected while s_i = 0
    clk1_i : in  std_ulogic;  -- clock selected while s_i = 1
    s_i    : in  std_ulogic;  -- select (static)
    clk_o  : out std_ulogic   -- selected clock
  );
end entity claude_clk_mux_cell_saed90;

architecture rtl of claude_clk_mux_cell_saed90 is

  component MUX21X1 is
    port (
      IN1  : in  std_ulogic;
      IN2  : in  std_ulogic;
      S    : in  std_ulogic;
      Q    : out std_ulogic
    );
  end component MUX21X1;

begin

  u_cell : component MUX21X1
    port map (
      IN1  => clk0_i,
      IN2  => clk1_i,
      S    => s_i,
      Q    => clk_o
    );

end architecture rtl;
