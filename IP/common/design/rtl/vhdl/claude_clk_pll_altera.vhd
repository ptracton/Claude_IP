-- claude_clk_pll_altera.vhd - Altera leaf of claude_clk_pll (Cyclone V altera_pll).
--
-- altera_pll in "normal" mode with NOUT outputs; the reference and output frequencies are
-- passed as "MMMM.ffffff MHz" strings computed from the generics (f = 1e12 * MULT /
-- (CLKIN_PERIOD_PS * DIVIN * DIVOUT<k>) Hz, rounded to 1 Hz; real arithmetic, the integer
-- range is too small); Quartus derives its own counters. rst = rst_i or pwrdn_i (altera_pll
-- has no power-down). The wrapper checks the ranges. Built by Quartus only (altera_lnsim).
-- Selected by claude_clk_pll (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_pll_altera is
  generic (
    NOUT            : natural := 1;       -- output clocks, 1..4
    CLKIN_PERIOD_PS : natural := 10000;   -- reference period (ps)
    MULT            : natural := 8;       -- feedback multiplier
    DIVIN           : natural := 1;       -- reference divider
    DIVOUT0         : natural := 8;       -- clk_o(0) divider
    DIVOUT1         : natural := 8;       -- clk_o(1) divider
    DIVOUT2         : natural := 8;       -- clk_o(2) divider
    DIVOUT3         : natural := 8        -- clk_o(3) divider
  );
  port (
    clk_i    : in  std_ulogic;                            -- reference clock
    rst_i    : in  std_ulogic;                            -- active-high reset
    pwrdn_i  : in  std_ulogic;                            -- power down (OR-ed into the reset)
    clk_o    : out std_ulogic_vector(NOUT - 1 downto 0);  -- output clocks
    locked_o : out std_ulogic                             -- lock indicator
  );
end entity claude_clk_pll_altera;

architecture rtl of claude_clk_pll_altera is

  -- Frequency in Hz of the reference times mul / div (rounded); 0 for an unused output.
  function hz(k, mul, div : natural) return natural is
  begin
    if k >= NOUT or div = 0 then
      return 0;
    end if;
    return integer(1.0e12 * real(mul) / (real(CLKIN_PERIOD_PS) * real(div)));
  end function hz;

  function digit(v : natural) return character is
  begin
    return character'val(character'pos('0') + v mod 10);
  end function digit;

  -- "MMMM.ffffff MHz" (15 characters) of a frequency in Hz below 10 GHz.
  function mhz(f : natural) return string is
    constant ip : natural := f / 1000000;
    constant fp : natural := f mod 1000000;
  begin
    return digit(ip / 1000) & digit(ip / 100) & digit(ip / 10) & digit(ip) & "." &
           digit(fp / 100000) & digit(fp / 10000) & digit(fp / 1000) & digit(fp / 100) &
           digit(fp / 10) & digit(fp) & " MHz";
  end function mhz;

  component altera_pll is
    generic (
      fractional_vco_multiplier : string  := "false";
      reference_clock_frequency : string  := "0 ps";
      operation_mode            : string  := "normal";
      number_of_clocks          : natural := 1;
      output_clock_frequency0   : string  := "0 MHz";
      phase_shift0              : string  := "0 ps";
      duty_cycle0               : natural := 50;
      output_clock_frequency1   : string  := "0 MHz";
      phase_shift1              : string  := "0 ps";
      duty_cycle1               : natural := 50;
      output_clock_frequency2   : string  := "0 MHz";
      phase_shift2              : string  := "0 ps";
      duty_cycle2               : natural := 50;
      output_clock_frequency3   : string  := "0 MHz";
      phase_shift3              : string  := "0 ps";
      duty_cycle3               : natural := 50;
      pll_type                  : string  := "General";
      pll_subtype               : string  := "General"
    );
    port (
      refclk   : in  std_logic;
      rst      : in  std_logic;
      outclk   : out std_logic_vector(number_of_clocks - 1 downto 0);
      locked   : out std_logic;
      fboutclk : out std_logic;
      fbclk    : in  std_logic
    );
  end component altera_pll;

  signal rst    : std_logic;                             -- rst_i or pwrdn_i
  signal outclk : std_logic_vector(NOUT - 1 downto 0);   -- altera_pll outputs

begin

  rst <= rst_i or pwrdn_i;

  u_cell : component altera_pll
    generic map (
      fractional_vco_multiplier => "false",
      reference_clock_frequency => mhz(hz(0, 1, 1)),
      operation_mode            => "normal",
      number_of_clocks          => NOUT,
      output_clock_frequency0   => mhz(hz(0, MULT, DIVIN * DIVOUT0)),
      phase_shift0              => "0 ps",
      duty_cycle0               => 50,
      output_clock_frequency1   => mhz(hz(1, MULT, DIVIN * DIVOUT1)),
      phase_shift1              => "0 ps",
      duty_cycle1               => 50,
      output_clock_frequency2   => mhz(hz(2, MULT, DIVIN * DIVOUT2)),
      phase_shift2              => "0 ps",
      duty_cycle2               => 50,
      output_clock_frequency3   => mhz(hz(3, MULT, DIVIN * DIVOUT3)),
      phase_shift3              => "0 ps",
      duty_cycle3               => 50,
      pll_type                  => "General",
      pll_subtype               => "General"
    )
    port map (
      refclk   => clk_i,
      rst      => rst,
      outclk   => outclk,
      locked   => locked_o,
      fboutclk => open,
      fbclk    => '0'
    );

  clk_o <= std_ulogic_vector(outclk);

end architecture rtl;
