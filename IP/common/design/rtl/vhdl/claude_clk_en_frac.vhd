-- claude_clk_en_frac.vhd - fractional (rational) clock-enable generator (shared component).
--
-- VHDL-2008 twin of claude_clk_en_frac.sv; behaviour is identical.
-- tick_o pulses num_i times every den_i enabled cycles of clk, exactly, for
-- any rational rate num_i / den_i <= 1 (e.g. 115200 baud x 16 from 50 MHz:
-- num = 1843200 / gcd, den = 50000000 / gcd). No clock is created: logic keeps
-- clk and uses tick_o as its flop enable. Spec: .agents/IP_SPEC_clk.md
-- ("claude_clk_en_frac"), decision D-C5.
--
-- Behaviour (en_i = 1, 0 < num_i < den_i):
--   acc + num_i >= den_i: acc <= acc + num_i - den_i and pulse;
--   else                : acc <= acc + num_i.
--   Pulses are spread as evenly as possible: the spacing is floor(den/num) or
--   ceil(den/num) cycles (jitter one source cycle).
-- Edge cases (defined, documented):
--   - num_i = 0: no pulse, accumulator held.
--   - num_i >= den_i (including den_i = 0): a pulse every enabled cycle,
--     accumulator cleared.
--   - den_i lowered at run time below the accumulator: one pulse per cycle
--     until the accumulator is under den_i again (it drops by den_i - num_i a
--     cycle; nothing overflows).
--   - en_i = 0: accumulator held, no pulse.
--   - First pulse: in the first enabled cycle where num_i x k >= den_i
--     (accumulator reset to 0); tick_o comes from a flop, one cycle later.
--   - Reset: synchronous, active low; tick_o = 0.
-- No DFT ports: ordinary flops only (DFT rule 6).
--
-- Generics:
--   W : width of num_i, den_i and the accumulator, 2..48 (default 32)

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity claude_clk_en_frac is
  generic (
    W : positive := 32  -- num / den / accumulator width (2..48)
  );
  port (
    clk    : in  std_ulogic;                         -- clock
    rst_n  : in  std_ulogic;                         -- sync active-low reset
    en_i   : in  std_ulogic;                         -- 1 = run, 0 = hold (no pulse)
    num_i  : in  std_ulogic_vector(W - 1 downto 0);  -- rate numerator (pulses per den_i cycles)
    den_i  : in  std_ulogic_vector(W - 1 downto 0);  -- rate denominator (cycles)
    tick_o : out std_ulogic                          -- one-cycle pulse, num_i / den_i per cycle
  );
end entity claude_clk_en_frac;

architecture rtl of claude_clk_en_frac is

  signal acc_d  : unsigned(W - 1 downto 0);  -- phase accumulator, < den_i in normal use
  signal acc_q  : unsigned(W - 1 downto 0);
  signal tick_d : std_ulogic;                -- registered pulse
  signal tick_q : std_ulogic;
  signal num    : unsigned(W - 1 downto 0);  -- num_i as a number
  signal den    : unsigned(W - 1 downto 0);  -- den_i as a number
  signal sum    : unsigned(W downto 0);      -- acc + num, one bit wider (no overflow)
  signal diff   : unsigned(W - 1 downto 0);  -- sum - den, used only when sum >= den: then
                                             -- < acc_q, so W-bit (modulo) arithmetic is exact

begin

  -- -------------------------------------------------------------------------
  -- Generic checks (rtl.md 4f)
  -- -------------------------------------------------------------------------
  assert W >= 2 and W <= 48
    report "claude_clk_en_frac: W = " & integer'image(W) & " out of range [2, 48]"
    severity failure;

  -- -------------------------------------------------------------------------
  -- Accumulator and pulse
  -- -------------------------------------------------------------------------
  num  <= unsigned(num_i);
  den  <= unsigned(den_i);
  sum  <= ('0' & acc_q) + ('0' & num);
  diff <= sum(W - 1 downto 0) - den;

  -- Next accumulator value and pulse.
  p_next : process (all) is
  begin
    acc_d  <= acc_q;
    tick_d <= '0';
    if en_i = '1' then
      if num = 0 then
        acc_d <= acc_q;                     -- rate 0: no pulse
      elsif num >= den then
        acc_d  <= (others => '0');          -- rate >= 1: every cycle
        tick_d <= '1';
      elsif sum >= ('0' & den) then
        acc_d  <= diff;                     -- < acc_q, so it fits in W bits
        tick_d <= '1';
      else
        acc_d <= sum(W - 1 downto 0);       -- < den_i, so it fits in W bits
      end if;
    end if;
  end process p_next;

  -- Accumulator and pulse registers.
  p_reg : process (clk) is
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        acc_q  <= (others => '0');
        tick_q <= '0';
      else
        acc_q  <= acc_d;
        tick_q <= tick_d;
      end if;
    end if;
  end process p_reg;

  tick_o <= tick_q;

end architecture rtl;
