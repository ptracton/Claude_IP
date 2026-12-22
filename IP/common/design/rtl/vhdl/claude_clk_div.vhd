-- claude_clk_div.vhd - integer clock divider (shared clock cell).
--
-- VHDL-2008 twin of claude_clk_div.sv; behaviour is identical.
-- clk_o = clk_i / N with a 50 % duty cycle for every N >= 2: high for N / 2 source periods
-- (N odd: a half period more than (N - 1) / 2), low for the rest. Spec:
-- .agents/IP_SPEC_clk.md ("claude_clk_div"); DFT rule 1: .agents/IP_PLAN.md §3.9.
--
-- Behaviour:
--   - A counter of clk_i cycles (period N) and a flop a_q, high in the first Ha cycles of
--     every period (Ha = N / 2 for even N, (N - 1) / 2 for odd N). Even N: clk_o = a_q.
--     Odd N: b_q is a_q taken at the falling edge of clk_i, clk_o = a_q or b_q
--     (claude_clk_or_cell): high from a rising edge for Ha + 1/2 periods = N / 2 periods.
--     clk_o comes only from flops and library cells, never from a counter decode.
--   - rst_n (synchronous, clk_i domain): clk_o low in reset (odd N: from the falling edge
--     after the reset edge, b_q has no reset of its own and follows a_q). The first rising
--     edge of clk_i that samples rst_n = '1' starts a period: clk_o rises with it.
--   - test_mode_i = '1': clk_o = clk_i (bypass through claude_clk_mux_cell, DFT rule 1); a
--     static select, not glitch-free. The counter keeps running on clk_i.
--   - N = 1: clk_o = clk_i, no flops; rst_n and test_mode_i are ignored.
-- TECH selects the leaves of claude_clk_mux_cell / claude_clk_or_cell. Constraints:
-- IP/common/synthesis/clk/claude_clk_div.sdc (generated clock -edges {1 N+1 2N+1}).
--
-- Generics:
--   TECH : technology, 0..6 (claude_tech_pkg, default TECH_GENERIC_C)
--   N    : divide ratio, 1..65535 (default 2)

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.claude_tech_pkg.all;

entity claude_clk_div is
  generic (
    TECH : natural := TECH_GENERIC_C;  -- technology (claude_tech_pkg)
    N    : natural := 2                -- divide ratio
  );
  port (
    clk_i       : in  std_ulogic;  -- source clock
    rst_n       : in  std_ulogic;  -- synchronous active-low reset (clk_i domain)
    test_mode_i : in  std_ulogic;  -- '1' = clk_o = clk_i (DFT bypass)
    clk_o       : out std_ulogic   -- divided clock
  );
end entity claude_clk_div;

architecture rtl of claude_clk_div is

  function clog2(v : positive) return natural is
  begin
    for i in 0 to 16 loop
      if 2 ** i >= v then
        return i;
      end if;
    end loop;
    return 16;
  end function clog2;

  function max1(v : natural) return positive is
  begin
    if v < 1 then
      return 1;
    end if;
    return v;
  end function max1;

  constant CW  : positive := max1(clog2(max1(N)));  -- counter width
  constant HA  : natural  := N / 2;                 -- a_q high cycles = floor(N / 2)

begin

  -- -------------------------------------------------------------------------
  -- Generic checks (rtl.md 4f)
  -- -------------------------------------------------------------------------
  assert TECH <= TECH_MAX_C
    report "claude_clk_div: TECH = " & integer'image(TECH) & " out of range [0, 6]"
    severity failure;
  assert N >= 1 and N <= 65535
    report "claude_clk_div: N = " & integer'image(N) & " out of range [1, 65535]"
    severity failure;

  -- -------------------------------------------------------------------------
  -- N = 1: pass-through (rst_n and test_mode_i are ignored)
  -- -------------------------------------------------------------------------
  g_pass : if N <= 1 generate
    clk_o <= clk_i;
  end generate g_pass;

  -- -------------------------------------------------------------------------
  -- N >= 2: counter, a_q (and b_q for odd N), test bypass
  -- -------------------------------------------------------------------------
  g_div : if N >= 2 generate
    -- The counter runs down from N - 1 (first cycle of a period) to 0 (last cycle); a_q is
    -- high while it is >= N - HA.
    constant TOP : unsigned(CW - 1 downto 0) := to_unsigned(N - 1, CW);
    constant AON : unsigned(CW - 1 downto 0) := to_unsigned(N - HA, CW);
    signal cnt_q   : unsigned(CW - 1 downto 0);
    signal cnt_d   : unsigned(CW - 1 downto 0);
    signal a_q     : std_ulogic;
    signal div_clk : std_ulogic;  -- divided clock before the test bypass
  begin

    cnt_d <= TOP when cnt_q = 0 else cnt_q - 1;

    p_cnt : process (clk_i) is
    begin
      if rising_edge(clk_i) then
        if rst_n = '0' then
          cnt_q <= (others => '0');  -- the last cycle of a period: the next edge starts one
          a_q   <= '0';
        else
          cnt_q <= cnt_d;
          if cnt_d >= AON then
            a_q <= '1';
          else
            a_q <= '0';
          end if;
        end if;
      end if;
    end process p_cnt;

    g_odd : if N mod 2 = 1 generate
      signal b_q : std_ulogic;
    begin
      -- a_q delayed by half a period: no reset (it follows a_q, low in reset).
      p_half : process (clk_i) is
      begin
        if falling_edge(clk_i) then
          b_q <= a_q;
        end if;
      end process p_half;

      u_or : entity work.claude_clk_or_cell
        generic map (
          TECH => TECH
        )
        port map (
          a_i   => a_q,
          b_i   => b_q,
          clk_o => div_clk
        );
    end generate g_odd;

    g_even : if N mod 2 = 0 generate
      div_clk <= a_q;
    end generate g_even;

    u_mux : entity work.claude_clk_mux_cell
      generic map (
        TECH => TECH
      )
      port map (
        clk0_i => div_clk,
        clk1_i => clk_i,
        s_i    => test_mode_i,
        clk_o  => clk_o
      );

  end generate g_div;

end architecture rtl;
