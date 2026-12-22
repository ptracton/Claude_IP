-- claude_clk_pll.vhd - PLL / MMCM wrapper (shared clock cell).
--
-- clk_o(k) = f(clk_i) * MULT / (DIVIN * DIVOUT<k>), k < NOUT; locked_o = '1' while the PLL is
-- locked (asynchronous: synchronize it before use). Spec: .agents/IP_SPEC_clk.md
-- ("claude_clk_pll"); DFT rule 1: .agents/IP_PLAN.md §3.9 (no test-mode port: in test the SoC
-- muxes a test clock after the PLL with claude_clk_mux2).
--
-- Elaboration checks per leaf (spec table; frequencies in integer kHz, f(clk_i) =
-- 1e9 / CLKIN_PERIOD_PS truncated, the same in the SV twin):
--   TECH_XILINX (7-series MMCME2_ADV, -1): clk_i 10..800 MHz, PFD 10..450 MHz,
--     VCO 600..1200 MHz, MULT 2..64, DIVIN 1..106, DIVOUT 1..128
--   TECH_ALTERA (Cyclone V altera_pll): clk_i 5..800 MHz, PFD 5..325 MHz, VCO 600..1300 MHz,
--     MULT / DIVIN / DIVOUT 1..512
--   generic and ASIC: VCO 100..5000 MHz, MULT 1..256, DIVIN 1..128, DIVOUT 1..256
-- Only DIVOUT<k> with k < NOUT is checked.
--
-- Leaves (TECH, one if-generate each; no else generate: Design Compiler's VHDL-2008 subset),
-- instantiated as components (only the selected one must be analysed and bound):
--   GENERIC          claude_clk_pll_generic: behavioral model, simulation only
--   XILINX           claude_clk_pll_xilinx: MMCME2_ADV (Vivado only)
--   ALTERA           claude_clk_pll_altera: altera_pll (Quartus only)
--   SAED90 .. SKY130 claude_clk_pll_asic: the SoC's hard PLL macro, generics as constant
--                    pins (this IP ships no RTL for it; DC / PrimeTime use the pin-only
--                    Liberty model IP/common/synthesis/clk/claude_clk_pll_asic.lib)
-- Constraints (ASIC): IP/common/synthesis/clk/claude_clk_pll.sdc.
--
-- Generics:
--   TECH            : technology, 0..6 (claude_tech_pkg, default TECH_GENERIC)
--   NOUT            : output clocks, 1..4 (default 1)
--   CLKIN_PERIOD_PS : reference period in ps, 1000..1000000 (default 10000)
--   MULT            : feedback multiplier (default 8)
--   DIVIN           : reference divider (default 1)
--   DIVOUT0..3      : output dividers (default 8)
--   SIM_LOCK_CYCLES : generic model: good reference periods to lock, 1..65535 (default 64)

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.claude_tech_pkg.all;

entity claude_clk_pll is
  generic (
    TECH            : natural := TECH_GENERIC_C;  -- technology (claude_tech_pkg)
    NOUT            : natural := 1;               -- output clocks
    CLKIN_PERIOD_PS : natural := 10000;           -- reference period (ps)
    MULT            : natural := 8;               -- feedback multiplier
    DIVIN           : natural := 1;               -- reference divider
    DIVOUT0         : natural := 8;               -- clk_o(0) divider
    DIVOUT1         : natural := 8;               -- clk_o(1) divider
    DIVOUT2         : natural := 8;               -- clk_o(2) divider
    DIVOUT3         : natural := 8;               -- clk_o(3) divider
    SIM_LOCK_CYCLES : natural := 64               -- generic model: periods to lock
  );
  port (
    clk_i    : in  std_ulogic;                            -- reference clock
    rst_i    : in  std_ulogic;                            -- active-high PLL reset (async)
    pwrdn_i  : in  std_ulogic;                            -- power down (active high)
    clk_o    : out std_ulogic_vector(NOUT - 1 downto 0);  -- output clocks
    locked_o : out std_ulogic                             -- lock indicator (asynchronous)
  );
end entity claude_clk_pll;

architecture rtl of claude_clk_pll is

  -- Limit of the selected leaf: x for Xilinx, a for Altera, g for generic and ASIC.
  function lim(x, a, g : natural) return natural is
  begin
    if TECH = TECH_XILINX_C then
      return x;
    end if;
    if TECH = TECH_ALTERA_C then
      return a;
    end if;
    return g;
  end function lim;

  function nz(v : natural) return positive is
  begin
    if v < 1 then
      return 1;
    end if;
    return v;
  end function nz;

  -- VCO in kHz; an out-of-range product saturates (it fails its check, never wraps).
  function vco_of(f, m, d : natural) return natural is
  begin
    if f > 0 and m > integer'high / f then
      return integer'high;
    end if;
    return f * m / nz(d);
  end function vco_of;

  -- '1' when DIVOUT<k> (k < NOUT) is in [1, max].
  function dout_ok(k, v, max : natural) return boolean is
  begin
    return k >= NOUT or (v >= 1 and v <= max);
  end function dout_ok;

  constant FIN_MIN    : natural := lim(10000, 5000, 1000);
  constant FIN_MAX    : natural := lim(800000, 800000, 1000000);
  constant PFD_MIN    : natural := lim(10000, 5000, 0);
  constant PFD_MAX    : natural := lim(450000, 325000, 1000000);
  constant VCO_MIN    : natural := lim(600000, 600000, 100000);
  constant VCO_MAX    : natural := lim(1200000, 1300000, 5000000);
  constant MULT_MIN   : natural := lim(2, 1, 1);
  constant MULT_MAX   : natural := lim(64, 512, 256);
  constant DIVIN_MAX  : natural := lim(106, 512, 128);
  constant DIVOUT_MAX : natural := lim(128, 512, 256);
  constant FIN_KHZ    : natural := 1000000000 / nz(CLKIN_PERIOD_PS);
  constant PFD_KHZ    : natural := FIN_KHZ / nz(DIVIN);
  constant VCO_KHZ    : natural := vco_of(FIN_KHZ, MULT, DIVIN);

  -- Leaves (components: GHDL binds only the generated one; the others are black boxes in
  -- simulation, IP/common/verification/clk/lint/blackbox/claude_clk_leaf_stubs.vhd).
  component claude_clk_pll_generic is
    generic (
      NOUT            : natural;
      CLKIN_PERIOD_PS : natural;
      MULT            : natural;
      DIVIN           : natural;
      DIVOUT0         : natural;
      DIVOUT1         : natural;
      DIVOUT2         : natural;
      DIVOUT3         : natural;
      SIM_LOCK_CYCLES : natural
    );
    port (
      clk_i    : in  std_ulogic;
      rst_i    : in  std_ulogic;
      pwrdn_i  : in  std_ulogic;
      clk_o    : out std_ulogic_vector(NOUT - 1 downto 0);
      locked_o : out std_ulogic
    );
  end component claude_clk_pll_generic;

  component claude_clk_pll_xilinx is
    generic (
      NOUT            : natural;
      CLKIN_PERIOD_PS : natural;
      MULT            : natural;
      DIVIN           : natural;
      DIVOUT0         : natural;
      DIVOUT1         : natural;
      DIVOUT2         : natural;
      DIVOUT3         : natural
    );
    port (
      clk_i    : in  std_ulogic;
      rst_i    : in  std_ulogic;
      pwrdn_i  : in  std_ulogic;
      clk_o    : out std_ulogic_vector(NOUT - 1 downto 0);
      locked_o : out std_ulogic
    );
  end component claude_clk_pll_xilinx;

  component claude_clk_pll_altera is
    generic (
      NOUT            : natural;
      CLKIN_PERIOD_PS : natural;
      MULT            : natural;
      DIVIN           : natural;
      DIVOUT0         : natural;
      DIVOUT1         : natural;
      DIVOUT2         : natural;
      DIVOUT3         : natural
    );
    port (
      clk_i    : in  std_ulogic;
      rst_i    : in  std_ulogic;
      pwrdn_i  : in  std_ulogic;
      clk_o    : out std_ulogic_vector(NOUT - 1 downto 0);
      locked_o : out std_ulogic
    );
  end component claude_clk_pll_altera;

  component claude_clk_pll_asic is
    port (
      clk_i     : in  std_ulogic;
      rst_i     : in  std_ulogic;
      pwrdn_i   : in  std_ulogic;
      mult_i    : in  std_ulogic_vector(8 downto 0);
      divin_i   : in  std_ulogic_vector(7 downto 0);
      divout0_i : in  std_ulogic_vector(8 downto 0);
      divout1_i : in  std_ulogic_vector(8 downto 0);
      divout2_i : in  std_ulogic_vector(8 downto 0);
      divout3_i : in  std_ulogic_vector(8 downto 0);
      clk_o     : out std_ulogic_vector(3 downto 0);
      locked_o  : out std_ulogic
    );
  end component claude_clk_pll_asic;

begin

  -- -------------------------------------------------------------------------
  -- Generic checks (rtl.md 4f)
  -- -------------------------------------------------------------------------
  assert TECH <= TECH_MAX_C
    report "claude_clk_pll: TECH = " & integer'image(TECH) & " out of range [0, 6]"
    severity failure;
  assert NOUT >= 1 and NOUT <= 4
    report "claude_clk_pll: NOUT = " & integer'image(NOUT) & " out of range [1, 4]"
    severity failure;
  assert CLKIN_PERIOD_PS >= 1000 and CLKIN_PERIOD_PS <= 1000000
    report "claude_clk_pll: CLKIN_PERIOD_PS = " & integer'image(CLKIN_PERIOD_PS) &
           " out of range [1000, 1000000]"
    severity failure;
  assert FIN_KHZ >= FIN_MIN and FIN_KHZ <= FIN_MAX
    report "claude_clk_pll: clk_i = " & integer'image(FIN_KHZ) & " kHz out of range [" &
           integer'image(FIN_MIN) & ", " & integer'image(FIN_MAX) & "] (TECH " &
           integer'image(TECH) & ")"
    severity failure;
  assert MULT >= MULT_MIN and MULT <= MULT_MAX
    report "claude_clk_pll: MULT = " & integer'image(MULT) & " out of range [" &
           integer'image(MULT_MIN) & ", " & integer'image(MULT_MAX) & "] (TECH " &
           integer'image(TECH) & ")"
    severity failure;
  assert DIVIN >= 1 and DIVIN <= DIVIN_MAX
    report "claude_clk_pll: DIVIN = " & integer'image(DIVIN) & " out of range [1, " &
           integer'image(DIVIN_MAX) & "] (TECH " & integer'image(TECH) & ")"
    severity failure;
  assert dout_ok(0, DIVOUT0, DIVOUT_MAX) and dout_ok(1, DIVOUT1, DIVOUT_MAX) and
         dout_ok(2, DIVOUT2, DIVOUT_MAX) and dout_ok(3, DIVOUT3, DIVOUT_MAX)
    report "claude_clk_pll: DIVOUT = " & integer'image(DIVOUT0) & "/" &
           integer'image(DIVOUT1) & "/" & integer'image(DIVOUT2) & "/" &
           integer'image(DIVOUT3) & " out of range [1, " & integer'image(DIVOUT_MAX) &
           "] (NOUT " & integer'image(NOUT) & ", TECH " & integer'image(TECH) & ")"
    severity failure;
  assert PFD_KHZ >= PFD_MIN and PFD_KHZ <= PFD_MAX
    report "claude_clk_pll: PFD = " & integer'image(PFD_KHZ) & " kHz out of range [" &
           integer'image(PFD_MIN) & ", " & integer'image(PFD_MAX) & "] (TECH " &
           integer'image(TECH) & ")"
    severity failure;
  assert VCO_KHZ >= VCO_MIN and VCO_KHZ <= VCO_MAX
    report "claude_clk_pll: VCO = " & integer'image(VCO_KHZ) & " kHz out of range [" &
           integer'image(VCO_MIN) & ", " & integer'image(VCO_MAX) & "] (TECH " &
           integer'image(TECH) & ")"
    severity failure;
  assert SIM_LOCK_CYCLES >= 1 and SIM_LOCK_CYCLES <= 65535
    report "claude_clk_pll: SIM_LOCK_CYCLES = " & integer'image(SIM_LOCK_CYCLES) &
           " out of range [1, 65535]"
    severity failure;

  -- -------------------------------------------------------------------------
  -- Leaf per technology
  -- -------------------------------------------------------------------------
  g_generic : if TECH = TECH_GENERIC_C generate
    u_leaf : component claude_clk_pll_generic
      generic map (
        NOUT            => NOUT,
        CLKIN_PERIOD_PS => CLKIN_PERIOD_PS,
        MULT            => MULT,
        DIVIN           => DIVIN,
        DIVOUT0         => DIVOUT0,
        DIVOUT1         => DIVOUT1,
        DIVOUT2         => DIVOUT2,
        DIVOUT3         => DIVOUT3,
        SIM_LOCK_CYCLES => SIM_LOCK_CYCLES
      )
      port map (
        clk_i    => clk_i,
        rst_i    => rst_i,
        pwrdn_i  => pwrdn_i,
        clk_o    => clk_o,
        locked_o => locked_o
      );
  end generate g_generic;

  g_xilinx : if TECH = TECH_XILINX_C generate
    u_leaf : component claude_clk_pll_xilinx
      generic map (
        NOUT            => NOUT,
        CLKIN_PERIOD_PS => CLKIN_PERIOD_PS,
        MULT            => MULT,
        DIVIN           => DIVIN,
        DIVOUT0         => DIVOUT0,
        DIVOUT1         => DIVOUT1,
        DIVOUT2         => DIVOUT2,
        DIVOUT3         => DIVOUT3
      )
      port map (
        clk_i    => clk_i,
        rst_i    => rst_i,
        pwrdn_i  => pwrdn_i,
        clk_o    => clk_o,
        locked_o => locked_o
      );
  end generate g_xilinx;

  g_altera : if TECH = TECH_ALTERA_C generate
    u_leaf : component claude_clk_pll_altera
      generic map (
        NOUT            => NOUT,
        CLKIN_PERIOD_PS => CLKIN_PERIOD_PS,
        MULT            => MULT,
        DIVIN           => DIVIN,
        DIVOUT0         => DIVOUT0,
        DIVOUT1         => DIVOUT1,
        DIVOUT2         => DIVOUT2,
        DIVOUT3         => DIVOUT3
      )
      port map (
        clk_i    => clk_i,
        rst_i    => rst_i,
        pwrdn_i  => pwrdn_i,
        clk_o    => clk_o,
        locked_o => locked_o
      );
  end generate g_altera;

  g_asic : if TECH >= TECH_SAED90_C and TECH <= TECH_MAX_C generate
    -- The SoC's hard PLL: the generics as constant pins (binary; output dividers beyond NOUT
    -- tied 0), four outputs.
    function pin(k, v, w : natural) return std_ulogic_vector is
    begin
      if k >= NOUT then
        return std_ulogic_vector(to_unsigned(0, w));
      end if;
      return std_ulogic_vector(to_unsigned(v mod 2 ** w, w));
    end function pin;
    constant MULT_P    : std_ulogic_vector(8 downto 0) := pin(0, MULT, 9);
    constant DIVIN_P   : std_ulogic_vector(7 downto 0) := pin(0, DIVIN, 8);
    constant DIVOUT0_P : std_ulogic_vector(8 downto 0) := pin(0, DIVOUT0, 9);
    constant DIVOUT1_P : std_ulogic_vector(8 downto 0) := pin(1, DIVOUT1, 9);
    constant DIVOUT2_P : std_ulogic_vector(8 downto 0) := pin(2, DIVOUT2, 9);
    constant DIVOUT3_P : std_ulogic_vector(8 downto 0) := pin(3, DIVOUT3, 9);
    signal clk4 : std_ulogic_vector(3 downto 0);  -- macro outputs; clk4(3 downto NOUT) unused
  begin
    u_leaf : component claude_clk_pll_asic
      port map (
        clk_i     => clk_i,
        rst_i     => rst_i,
        pwrdn_i   => pwrdn_i,
        mult_i    => MULT_P,
        divin_i   => DIVIN_P,
        divout0_i => DIVOUT0_P,
        divout1_i => DIVOUT1_P,
        divout2_i => DIVOUT2_P,
        divout3_i => DIVOUT3_P,
        clk_o     => clk4,
        locked_o  => locked_o
      );
    clk_o <= clk4(NOUT - 1 downto 0);
  end generate g_asic;

end architecture rtl;
