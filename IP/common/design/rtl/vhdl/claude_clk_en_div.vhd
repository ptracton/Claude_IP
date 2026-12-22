-- claude_clk_en_div.vhd - integer clock-enable generator (shared component).
--
-- VHDL-2008 twin of claude_clk_en_div.sv; behaviour is identical.
-- A one-cycle pulse on tick_o every N cycles of clk, N = div_i (run-time
-- programmable). No clock is created: logic that must run at clk / N keeps
-- clk and uses tick_o as its flop enable. Spec: .agents/IP_SPEC_clk.md
-- ("claude_clk_en_div").
--
-- Behaviour:
--   - div_i = N >= 2: a pulse every N enabled cycles. div_i = 0 or 1: every
--     enabled cycle.
--   - A down-counter is reloaded from div_i at each pulse, so a new div_i takes
--     effect at the next pulse: the interval in progress keeps its old length,
--     and no pulse ever comes earlier than either the old or the new period.
--   - en_i = 0 freezes the counter and gives no pulse.
--   - First pulse: in the first enabled cycle after reset (counter reset to 0);
--     tick_o comes from a flop, so it is high in the cycle after that.
--   - Reset: synchronous, active low; tick_o = 0.
-- No DFT ports: ordinary flops only (DFT rule 6).
--
-- Generics:
--   W : width of div_i, 1..32 (default 16)

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity claude_clk_en_div is
  generic (
    W : positive := 16  -- width of div_i (1..32)
  );
  port (
    clk    : in  std_ulogic;                         -- clock
    rst_n  : in  std_ulogic;                         -- sync active-low reset
    en_i   : in  std_ulogic;                         -- 1 = count, 0 = hold (no pulse)
    div_i  : in  std_ulogic_vector(W - 1 downto 0);  -- divide ratio N (0 and 1 = every cycle)
    tick_o : out std_ulogic                          -- one-cycle pulse every N enabled cycles
  );
end entity claude_clk_en_div;

architecture rtl of claude_clk_en_div is

  signal cnt_d  : unsigned(W - 1 downto 0);  -- cycles left before the next pulse
  signal cnt_q  : unsigned(W - 1 downto 0);
  signal tick_d : std_ulogic;                -- registered pulse
  signal tick_q : std_ulogic;
  signal reload : unsigned(W - 1 downto 0);  -- counter value after a pulse: N - 1, or 0

begin

  -- -------------------------------------------------------------------------
  -- Generic checks (rtl.md 4f)
  -- -------------------------------------------------------------------------
  assert W >= 1 and W <= 32
    report "claude_clk_en_div: W = " & integer'image(W) & " out of range [1, 32]"
    severity failure;

  -- -------------------------------------------------------------------------
  -- Counter and pulse
  -- -------------------------------------------------------------------------
  -- div_i = 0 and div_i = 1 both reload 0.
  reload <= (others => '0') when unsigned(div_i) = 0 else unsigned(div_i) - 1;

  -- Next counter value and pulse.
  p_next : process (all) is
  begin
    cnt_d  <= cnt_q;
    tick_d <= '0';
    if en_i = '1' then
      if cnt_q = 0 then
        cnt_d  <= reload;
        tick_d <= '1';
      else
        cnt_d <= cnt_q - 1;
      end if;
    end if;
  end process p_next;

  -- Counter and pulse registers.
  p_reg : process (clk) is
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        cnt_q  <= (others => '0');
        tick_q <= '0';
      else
        cnt_q  <= cnt_d;
        tick_q <= tick_d;
      end if;
    end if;
  end process p_reg;

  tick_o <= tick_q;

end architecture rtl;
