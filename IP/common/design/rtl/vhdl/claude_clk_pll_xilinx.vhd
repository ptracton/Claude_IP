-- claude_clk_pll_xilinx.vhd - Xilinx leaf of claude_clk_pll (7-series MMCME2_ADV).
--
-- CLKFBOUT_MULT_F = MULT, DIVCLK_DIVIDE = DIVIN, CLKOUT0_DIVIDE_F / CLKOUT1..3_DIVIDE =
-- DIVOUT<k> (outputs beyond NOUT: divider 1, not connected), CLKIN1_PERIOD from
-- CLKIN_PERIOD_PS; BANDWIDTH "OPTIMIZED", COMPENSATION "ZHOLD" with the feedback CLKFBOUT ->
-- BUFG -> CLKFBIN; every used output through a BUFG. The wrapper checks the ranges.
-- Built by Vivado only (unisim). Selected by claude_clk_pll (TECH); not for direct use.
-- Spec: .agents/IP_SPEC_clk.md ("claude_clk_pll").

library ieee;
use ieee.std_logic_1164.all;

library unisim;
use unisim.vcomponents.all;

entity claude_clk_pll_xilinx is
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
    pwrdn_i  : in  std_ulogic;                            -- power down
    clk_o    : out std_ulogic_vector(NOUT - 1 downto 0);  -- output clocks
    locked_o : out std_ulogic                             -- lock indicator
  );
end entity claude_clk_pll_xilinx;

architecture rtl of claude_clk_pll_xilinx is

  function used(k, v : natural) return natural is
  begin
    if k >= NOUT then
      return 1;
    end if;
    return v;
  end function used;

  signal fb_out : std_ulogic;                     -- CLKFBOUT
  signal fb_in  : std_ulogic;                     -- CLKFBOUT through its BUFG
  signal co     : std_ulogic_vector(3 downto 0);  -- CLKOUT0..3 before their BUFGs

begin

  u_cell : MMCME2_ADV
    generic map (
      BANDWIDTH        => "OPTIMIZED",
      COMPENSATION     => "ZHOLD",
      CLKIN1_PERIOD    => real(CLKIN_PERIOD_PS) / 1000.0,
      CLKFBOUT_MULT_F  => real(MULT),
      DIVCLK_DIVIDE    => DIVIN,
      CLKOUT0_DIVIDE_F => real(DIVOUT0),
      CLKOUT1_DIVIDE   => used(1, DIVOUT1),
      CLKOUT2_DIVIDE   => used(2, DIVOUT2),
      CLKOUT3_DIVIDE   => used(3, DIVOUT3)
    )
    port map (
      CLKIN1       => clk_i,
      CLKIN2       => '0',
      CLKINSEL     => '1',
      CLKFBIN      => fb_in,
      CLKFBOUT     => fb_out,
      CLKFBOUTB    => open,
      CLKOUT0      => co(0),
      CLKOUT0B     => open,
      CLKOUT1      => co(1),
      CLKOUT1B     => open,
      CLKOUT2      => co(2),
      CLKOUT2B     => open,
      CLKOUT3      => co(3),
      CLKOUT3B     => open,
      CLKOUT4      => open,
      CLKOUT5      => open,
      CLKOUT6      => open,
      LOCKED       => locked_o,
      PWRDWN       => pwrdn_i,
      RST          => rst_i,
      DADDR        => (others => '0'),
      DCLK         => '0',
      DEN          => '0',
      DI           => (others => '0'),
      DWE          => '0',
      DO           => open,
      DRDY         => open,
      PSCLK        => '0',
      PSEN         => '0',
      PSINCDEC     => '0',
      PSDONE       => open,
      CLKINSTOPPED => open,
      CLKFBSTOPPED => open
    );

  u_fb : BUFG
    port map (
      I => fb_out,
      O => fb_in
    );

  g_buf : for k in 0 to NOUT - 1 generate
    u_buf : BUFG
      port map (
        I => co(k),
        O => clk_o(k)
      );
  end generate g_buf;

end architecture rtl;
