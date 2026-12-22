-- claude_clk_or_cell_saed32.vhd - saed32 leaf of claude_clk_or_cell (internal primitive).
--
-- VHDL-2008 twin of claude_clk_or_cell_saed32.sv.
-- saed32nm RVT OR2X1_RVT.
-- One library cell; the cell's SDC sets dont_touch on it (u_cell).
-- Selected by claude_clk_or_cell (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_or_cell_saed32 is
  port (
    a_i    : in  std_ulogic;  -- first input
    b_i    : in  std_ulogic;  -- second input
    clk_o  : out std_ulogic   -- a_i | b_i
  );
end entity claude_clk_or_cell_saed32;

architecture rtl of claude_clk_or_cell_saed32 is

  component OR2X1_RVT is
    port (
      A1   : in  std_ulogic;
      A2   : in  std_ulogic;
      Y    : out std_ulogic
    );
  end component OR2X1_RVT;

begin

  u_cell : component OR2X1_RVT
    port map (
      A1   => a_i,
      A2   => b_i,
      Y    => clk_o
    );

end architecture rtl;
