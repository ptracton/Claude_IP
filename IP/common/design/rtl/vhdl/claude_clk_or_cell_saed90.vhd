-- claude_clk_or_cell_saed90.vhd - saed90 leaf of claude_clk_or_cell (internal primitive).
--
-- VHDL-2008 twin of claude_clk_or_cell_saed90.sv.
-- saed90nm OR2X1.
-- One library cell; the cell's SDC sets dont_touch on it (u_cell).
-- Selected by claude_clk_or_cell (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_or_cell_saed90 is
  port (
    a_i    : in  std_ulogic;  -- first input
    b_i    : in  std_ulogic;  -- second input
    clk_o  : out std_ulogic   -- a_i | b_i
  );
end entity claude_clk_or_cell_saed90;

architecture rtl of claude_clk_or_cell_saed90 is

  component OR2X1 is
    port (
      IN1  : in  std_ulogic;
      IN2  : in  std_ulogic;
      Q    : out std_ulogic
    );
  end component OR2X1;

begin

  u_cell : component OR2X1
    port map (
      IN1  => a_i,
      IN2  => b_i,
      Q    => clk_o
    );

end architecture rtl;
