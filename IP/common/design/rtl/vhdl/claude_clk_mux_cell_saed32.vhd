-- claude_clk_mux_cell_saed32.vhd - saed32 leaf of claude_clk_mux_cell (internal primitive).
--
-- VHDL-2008 twin of claude_clk_mux_cell_saed32.sv.
-- saed32nm RVT MUX21X1_RVT: Y = S0 ? A2 : A1.
-- One library cell; the cell's SDC sets dont_touch on it (u_cell).
-- Selected by claude_clk_mux_cell (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_mux_cell_saed32 is
  port (
    clk0_i : in  std_ulogic;  -- clock selected while s_i = 0
    clk1_i : in  std_ulogic;  -- clock selected while s_i = 1
    s_i    : in  std_ulogic;  -- select (static)
    clk_o  : out std_ulogic   -- selected clock
  );
end entity claude_clk_mux_cell_saed32;

architecture rtl of claude_clk_mux_cell_saed32 is

  component MUX21X1_RVT is
    port (
      A1   : in  std_ulogic;
      A2   : in  std_ulogic;
      S0   : in  std_ulogic;
      Y    : out std_ulogic
    );
  end component MUX21X1_RVT;

begin

  u_cell : component MUX21X1_RVT
    port map (
      A1   => clk0_i,
      A2   => clk1_i,
      S0   => s_i,
      Y    => clk_o
    );

end architecture rtl;
