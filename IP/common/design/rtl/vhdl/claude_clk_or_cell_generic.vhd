-- claude_clk_or_cell_generic.vhd - generic leaf of claude_clk_or_cell (internal primitive).
--
-- VHDL-2008 twin of claude_clk_or_cell_generic.sv.
-- Behavioral OR (simulation, formal, Yosys; also the FPGA leaf: no vendor OR clock buffer).
-- Selected by claude_clk_or_cell (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_or_cell_generic is
  port (
    a_i    : in  std_ulogic;  -- first input
    b_i    : in  std_ulogic;  -- second input
    clk_o  : out std_ulogic   -- a_i | b_i
  );
end entity claude_clk_or_cell_generic;

architecture rtl of claude_clk_or_cell_generic is

begin

  clk_o <= a_i or b_i;

end architecture rtl;
