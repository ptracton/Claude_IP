-- claude_clk_checker.vhd - shared bench clock checker for the claude_clk_* clock cells
-- (.agents/IP_SPEC_clk.md, "Verification plan": the clock checker).
--
-- VHDL-2008 twin of claude_clk_checker.sv. Watches one clock (clk) while en = '1':
--   - every high phase must last at least MIN_HIGH and every low phase at least MIN_LOW
--     (glitch check: a runt pulse from a gate or a mux shows up as a short phase);
--   - the clock must be '0' or '1' (never 'X', 'U', 'Z', ...);
--   - rises counts the rising edges (the bench compares it with its model).
-- A phase that began while en = '0' is not judged. Errors are counted in errors and the
-- first ten are reported with NAME.

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_checker is
  generic (
    MIN_HIGH : time   := 4 ns;     -- shortest allowed high phase
    MIN_LOW  : time   := 4 ns;     -- shortest allowed low phase
    NAME     : string := "clk_o"   -- name in messages
  );
  port (
    clk    : in  std_ulogic;  -- clock under check
    en     : in  std_ulogic;  -- '1' = check
    rises  : out natural;     -- rising edges seen while en = '1'
    errors : out natural      -- phase / X errors
  );
end entity claude_clk_checker;

architecture sim of claude_clk_checker is
begin

  p_watch : process is
    variable t_last : time    := 0 ns;   -- time of the last edge
    variable judged : boolean := false;  -- the phase now ending began while en = '1'
    variable n_rise : natural := 0;
    variable n_err  : natural := 0;
  begin
    rises  <= 0;
    errors <= 0;
    loop
      wait on clk;
      if en = '1' then
        if clk /= '0' and clk /= '1' then
          n_err := n_err + 1;
          if n_err <= 10 then
            report NAME & " = " & std_ulogic'image(clk) severity error;
          end if;
        else
          if judged and clk = '0' and now - t_last < MIN_HIGH then
            n_err := n_err + 1;
            if n_err <= 10 then
              report NAME & " high for " & time'image(now - t_last) & " (min " &
                     time'image(MIN_HIGH) & ")" severity error;
            end if;
          end if;
          if judged and clk = '1' and now - t_last < MIN_LOW then
            n_err := n_err + 1;
            if n_err <= 10 then
              report NAME & " low for " & time'image(now - t_last) & " (min " &
                     time'image(MIN_LOW) & ")" severity error;
            end if;
          end if;
          if clk = '1' then
            n_rise := n_rise + 1;
          end if;
        end if;
      end if;
      judged := en = '1';
      t_last := now;
      rises  <= n_rise;
      errors <= n_err;
    end loop;
  end process p_watch;

end architecture sim;
