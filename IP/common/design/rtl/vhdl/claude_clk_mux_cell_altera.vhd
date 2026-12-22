-- claude_clk_mux_cell_altera.vhd - altera leaf of claude_clk_mux_cell (internal primitive).
--
-- VHDL-2008 twin of claude_clk_mux_cell_altera.sv.
-- Altera clock control block (altclkctrl, Cyclone V) as a 2:1 clock select: inclk[0] =
-- clk0_i, inclk[1] = clk1_i, clkselect = {0, s_i}. Dynamic clkselect needs clock inputs
-- the block can reach (dedicated clock pins, PLL outputs); static selects only. Built by
-- Quartus only (altera_mf).
-- Selected by claude_clk_mux_cell (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_mux_cell_altera is
  port (
    clk0_i : in  std_ulogic;  -- clock selected while s_i = 0
    clk1_i : in  std_ulogic;  -- clock selected while s_i = 1
    s_i    : in  std_ulogic;  -- select (static)
    clk_o  : out std_ulogic   -- selected clock
  );
end entity claude_clk_mux_cell_altera;

architecture rtl of claude_clk_mux_cell_altera is

  component altclkctrl is
    generic (
      clock_type             : string  := "AUTO";
      intended_device_family : string  := "Cyclone V";
      number_of_clocks       : natural := 4;
      width_clkselect        : natural := 2;
      lpm_type               : string  := "altclkctrl"
    );
    port (
      inclk     : in  std_logic_vector(number_of_clocks - 1 downto 0);
      clkselect : in  std_logic_vector(width_clkselect - 1 downto 0);
      ena       : in  std_logic;
      outclk    : out std_logic
    );
  end component altclkctrl;

  signal inclk     : std_logic_vector(3 downto 0);  -- clock inputs of the block
  signal clkselect : std_logic_vector(1 downto 0);  -- input select

begin

  inclk     <= "00" & clk1_i & clk0_i;
  clkselect <= '0' & s_i;

  u_cell : component altclkctrl
    generic map (
      clock_type             => "AUTO",
      intended_device_family => "Cyclone V",
      number_of_clocks       => 4,
      width_clkselect        => 2,
      lpm_type               => "altclkctrl"
    )
    port map (
      inclk     => inclk,
      clkselect => clkselect,
      ena       => '1',
      outclk    => clk_o
    );

end architecture rtl;
