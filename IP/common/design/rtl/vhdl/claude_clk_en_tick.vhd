-- claude_clk_en_tick.vhd - shared microsecond / millisecond tick generator (shared component).
--
-- VHDL-2008 twin of claude_clk_en_tick.sv; behaviour is identical.
-- tick_us_o pulses once per microsecond on average and tick_ms_o once per
-- millisecond, from a clk of CLK_HZ Hz. Exact for any integer CLK_HZ: the
-- microsecond tick is the rational enable of claude_clk_en_frac with the
-- constant rate 1e6 / CLK_HZ reduced (NUM = 1e6 / g, DEN = CLK_HZ / g,
-- g = gcd(CLK_HZ, 1e6)); a whole-MHz CLK_HZ gives NUM = 1, an exact divider.
-- No clock is created: logic keeps clk and uses the ticks as flop enables.
-- Spec: .agents/IP_SPEC_clk.md ("claude_clk_en_tick").
--
-- Behaviour:
--   - tick_us_o: spacing floor(CLK_HZ / 1e6) or ceil(CLK_HZ / 1e6) cycles
--     (jitter one cycle when CLK_HZ is not a whole MHz); exactly 1000 pulses
--     in every CLK_HZ / 1000 enabled cycles when CLK_HZ is a multiple of 1 kHz.
--   - tick_ms_o: every 1000th tick_us_o, in the same cycle as it.
--   - en_i = 0: both counters held, no pulse.
--   - Reset: synchronous, active low; both ticks 0. The first tick_us_o comes
--     DEN / NUM cycles (rounded up) after reset, the first tick_ms_o with the
--     1000th tick_us_o.
--   - Both outputs come from flops. The accumulator is written inline (not a
--     claude_clk_en_frac instance) so that tick_ms_o can be registered in the
--     same cycle as tick_us_o; with constant NUM / DEN it is also smaller.
-- No DFT ports: ordinary flops only (DFT rule 6).
--
-- Generics:
--   CLK_HZ : clk frequency in Hz, 1000000..2000000000 (default 100000000)

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity claude_clk_en_tick is
  generic (
    CLK_HZ : positive := 100000000  -- clk frequency, Hz (1e6..2e9)
  );
  port (
    clk       : in  std_ulogic;  -- clock
    rst_n     : in  std_ulogic;  -- sync active-low reset
    en_i      : in  std_ulogic;  -- 1 = run, 0 = hold (no pulse)
    tick_us_o : out std_ulogic;  -- one-cycle pulse per microsecond (average, exact)
    tick_ms_o : out std_ulogic   -- one-cycle pulse per millisecond (with a tick_us_o)
  );
end entity claude_clk_en_tick;

architecture rtl of claude_clk_en_tick is

  -- Greatest common divisor (Euclid). Bounded for loop (rtl.md 4g: no while):
  -- 31-bit operands need at most 47 steps.
  function gcd_f(a : natural; b : natural) return natural is
    variable x : natural := a;
    variable y : natural := b;
    variable t : natural;
  begin
    for i in 0 to 63 loop
      if y /= 0 then
        t := x mod y;
        x := y;
        y := t;
      end if;
    end loop;
    return x;
  end function gcd_f;

  -- Bits needed to hold v (at least 1).
  function bits_f(v : natural) return positive is
    variable r : natural := 0;
    variable x : natural := v;
  begin
    for i in 0 to 31 loop
      if x /= 0 then
        r := r + 1;
        x := x / 2;
      end if;
    end loop;
    if r = 0 then
      r := 1;
    end if;
    return r;
  end function bits_f;

  constant G_C   : positive := gcd_f(CLK_HZ, 1000000);  -- gcd(CLK_HZ, 1e6)
  constant NUM_C : positive := 1000000 / G_C;           -- pulses ...
  constant DEN_C : positive := CLK_HZ / G_C;            -- ... per DEN cycles (NUM <= DEN)
  constant AW_C  : positive := bits_f(DEN_C);           -- accumulator width (acc < DEN)

  constant NUM_V_C : unsigned(AW_C downto 0) := to_unsigned(NUM_C, AW_C + 1);
  constant DEN_V_C : unsigned(AW_C downto 0) := to_unsigned(DEN_C, AW_C + 1);

  signal acc_d : unsigned(AW_C - 1 downto 0);  -- phase accumulator, always < DEN
  signal acc_q : unsigned(AW_C - 1 downto 0);
  signal sum   : unsigned(AW_C downto 0);      -- acc + NUM, < 2 x DEN
  signal diff  : unsigned(AW_C - 1 downto 0);  -- sum - DEN, used only when sum >= DEN: then
                                               -- < NUM, so AW-bit (modulo) arithmetic is exact
  signal ms_d  : unsigned(9 downto 0);         -- microsecond ticks in this millisecond
  signal ms_q  : unsigned(9 downto 0);
  signal us_d  : std_ulogic;                   -- registered microsecond pulse
  signal us_q  : std_ulogic;
  signal msp_d : std_ulogic;                   -- registered millisecond pulse
  signal msp_q : std_ulogic;

begin

  -- -------------------------------------------------------------------------
  -- Generic checks (rtl.md 4f)
  -- -------------------------------------------------------------------------
  assert CLK_HZ >= 1000000 and CLK_HZ <= 2000000000
    report "claude_clk_en_tick: CLK_HZ = " & integer'image(CLK_HZ) &
           " out of range [1000000, 2000000000]"
    severity failure;

  -- -------------------------------------------------------------------------
  -- Microsecond accumulator and millisecond counter
  -- -------------------------------------------------------------------------
  sum  <= ('0' & acc_q) + NUM_V_C;
  diff <= sum(AW_C - 1 downto 0) - DEN_V_C(AW_C - 1 downto 0);

  -- Next accumulator, millisecond count and pulses.
  p_next : process (all) is
  begin
    acc_d <= acc_q;
    ms_d  <= ms_q;
    us_d  <= '0';
    msp_d <= '0';
    if en_i = '1' then
      if sum >= DEN_V_C then
        acc_d <= diff;                     -- < NUM <= DEN, fits in AW bits
        us_d  <= '1';
        if ms_q = 999 then
          ms_d  <= (others => '0');
          msp_d <= '1';
        else
          ms_d <= ms_q + 1;
        end if;
      else
        acc_d <= sum(AW_C - 1 downto 0);   -- < DEN, fits in AW bits
      end if;
    end if;
  end process p_next;

  -- Accumulator, counter and pulse registers.
  p_reg : process (clk) is
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        acc_q <= (others => '0');
        ms_q  <= (others => '0');
        us_q  <= '0';
        msp_q <= '0';
      else
        acc_q <= acc_d;
        ms_q  <= ms_d;
        us_q  <= us_d;
        msp_q <= msp_d;
      end if;
    end if;
  end process p_reg;

  tick_us_o <= us_q;
  tick_ms_o <= msp_q;

end architecture rtl;
