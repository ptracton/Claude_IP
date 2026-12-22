-- claude_clk_icg_altera.vhd - altera leaf of claude_clk_icg (internal primitive).
--
-- VHDL-2008 twin of claude_clk_icg_altera.sv.
-- Altera clock control block (altclkctrl, Cyclone V): its clock enable ena gates the
-- clock glitch-free (registered on the falling edge inside the block); ena = en_i | te_i.
-- Built by Quartus only (altera_mf); FPGA builds use claude_clk_gate CLK_GATE_EN = 0 by
-- default.
-- Selected by claude_clk_icg (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_icg_altera is
  port (
    clk_i  : in  std_ulogic;  -- clock to gate
    en_i   : in  std_ulogic;  -- functional enable
    te_i   : in  std_ulogic;  -- test enable: forces the clock on
    clk_o  : out std_ulogic   -- gated clock
  );
end entity claude_clk_icg_altera;

architecture rtl of claude_clk_icg_altera is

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

  signal inclk : std_logic_vector(3 downto 0);  -- only inclk(0) used
  signal ena   : std_logic;                     -- en_i or te_i

begin

  inclk <= "000" & clk_i;
  ena   <= en_i or te_i;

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
      clkselect => "00",
      ena       => ena,
      outclk    => clk_o
    );

end architecture rtl;
