-- claude_clk_mux_cell_generic.vhd - generic leaf of claude_clk_mux_cell (internal primitive).
--
-- VHDL-2008 twin of claude_clk_mux_cell_generic.sv.
-- Behavioral 2:1 mux (simulation, formal, Yosys). Not glitch-free: static selects only.
-- Selected by claude_clk_mux_cell (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_mux_cell_generic is
  port (
    clk0_i : in  std_ulogic;  -- clock selected while s_i = 0
    clk1_i : in  std_ulogic;  -- clock selected while s_i = 1
    s_i    : in  std_ulogic;  -- select (static)
    clk_o  : out std_ulogic   -- selected clock
  );
end entity claude_clk_mux_cell_generic;

architecture rtl of claude_clk_mux_cell_generic is

begin

  clk_o <= clk1_i when s_i = '1' else clk0_i;

end architecture rtl;
