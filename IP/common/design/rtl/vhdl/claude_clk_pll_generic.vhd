-- claude_clk_pll_generic.vhd - generic leaf of claude_clk_pll: behavioral PLL model.
--
-- SIMULATION ONLY (delays, time arithmetic): not synthesizable, not for formal. Selected by
-- claude_clk_pll (TECH_GENERIC); not for direct use. Spec: .agents/IP_SPEC_clk.md
-- ("claude_clk_pll", generic leaf; user decision 2026-12-22: the model measures clk_i).
--
-- Reference monitor: each rising edge of clk_i is timed against the previous one; a period
-- within 1 % of CLKIN_PERIOD_PS is good. locked_o rises at the rising edge that completes
-- SIM_LOCK_CYCLES good periods in a row with rst_i and pwrdn_i low. It falls at once when
-- rst_i or pwrdn_i rises, at a rising edge that ends a bad period, or when clk_i has had no
-- rising edge for 2 nominal periods (a watchdog that waits for the next edge with a time-out
-- while clk_i runs: no free-running timer, so a simulation still ends when its clocks stop).
-- Outputs: low while unlocked. From the locking edge t0 on, clk_o(k) has its edge n at
-- t0 + n * Hk (Hk = CLKIN_PERIOD_PS * DIVIN * DIVOUT<k> / (2 * MULT) ps, rising for even
-- n): 50 % duty, phase-aligned to clk_i at t0, each edge placed from t0 (one rounding per
-- edge, none accumulated). After locked_o falls an output ends its current phase and then
-- stays low. Needs a simulator resolution of 1 ps or finer (VCS-MX: TIME_RESOLUTION).

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_pll_generic is
  generic (
    NOUT            : natural := 1;       -- output clocks, 1..4
    CLKIN_PERIOD_PS : natural := 10000;   -- nominal reference period (ps)
    MULT            : natural := 8;       -- feedback multiplier
    DIVIN           : natural := 1;       -- reference divider
    DIVOUT0         : natural := 8;       -- clk_o(0) divider
    DIVOUT1         : natural := 8;       -- clk_o(1) divider
    DIVOUT2         : natural := 8;       -- clk_o(2) divider
    DIVOUT3         : natural := 8;       -- clk_o(3) divider
    SIM_LOCK_CYCLES : natural := 64       -- good periods to lock
  );
  port (
    clk_i    : in  std_ulogic;                            -- reference clock
    rst_i    : in  std_ulogic;                            -- active-high reset (async)
    pwrdn_i  : in  std_ulogic;                            -- power down (active high)
    clk_o    : out std_ulogic_vector(NOUT - 1 downto 0);  -- output clocks
    locked_o : out std_ulogic                             -- lock indicator
  );
end entity claude_clk_pll_generic;

architecture model of claude_clk_pll_generic is

  constant TIN : time := CLKIN_PERIOD_PS * 1 ps;  -- nominal period
  constant TOL : time := TIN / 100;               -- good-period tolerance

  type nat4_t is array (0 to 3) of natural;
  constant DIVOUT : nat4_t := (DIVOUT0, DIVOUT1, DIVOUT2, DIVOUT3);

  signal lock_q   : std_ulogic := '0';  -- locked by the monitor
  signal t_lock   : time       := 0 ns; -- the locking edge (t0 of the outputs)
  signal epoch_q  : natural    := 0;    -- 0 unlocked, else the lock number (an output
                                        -- restarts on a new one)
  signal t_clk    : time       := 0 ns; -- last rising edge of clk_i, reset or not
  signal stall_q  : std_ulogic := '0';  -- no rising edge of clk_i for 2 nominal periods
  signal lk       : std_ulogic;         -- locked_o

begin

  -- -------------------------------------------------------------------------
  -- Reference monitor
  -- -------------------------------------------------------------------------
  p_ref : process (clk_i, rst_i, pwrdn_i) is
    variable have_last : boolean := false;  -- t_last holds an edge since the last reset
    variable t_last    : time    := 0 ns;   -- last rising edge (measured)
    variable good      : natural := 0;      -- good periods in a row (saturates)
    variable locked    : boolean := false;
    variable n_lock    : natural := 0;      -- locks so far
  begin
    if rst_i = '1' or pwrdn_i = '1' then
      locked    := false;
      have_last := false;
      good      := 0;
      lock_q    <= '0';
      epoch_q   <= 0;
    elsif rising_edge(clk_i) then
      if have_last then
        if now - t_last >= TIN - TOL and now - t_last <= TIN + TOL then
          if good < SIM_LOCK_CYCLES then
            good := good + 1;
          end if;
        else
          good   := 0;
          locked  := false;
          lock_q  <= '0';
          epoch_q <= 0;
        end if;
      end if;
      have_last := true;
      t_last    := now;
      if not locked and good >= SIM_LOCK_CYCLES then
        locked   := true;
        n_lock   := n_lock + 1;
        lock_q   <= '1';
        t_lock   <= now;
        epoch_q  <= n_lock;
      end if;
    end if;
  end process p_ref;

  p_clk : process (clk_i) is
  begin
    if rising_edge(clk_i) then
      t_clk <= now;
    end if;
  end process p_clk;

  -- Stopped-clock watchdog: from an edge, the next one must come within 2 nominal periods.
  p_wd : process is
  begin
    wait until rising_edge(clk_i);
    stall_q <= '0';
    loop
      wait until rising_edge(clk_i) for 2 * TIN;
      exit when not (clk_i'event and clk_i = '1');   -- timed out
    end loop;
    stall_q <= '1';
  end process p_wd;

  lk       <= lock_q and not stall_q;
  locked_o <= lk;

  -- -------------------------------------------------------------------------
  -- Output clocks
  -- -------------------------------------------------------------------------
  g_out : for k in 0 to NOUT - 1 generate
    -- Edge m at t0 + m * HNUM / HDEN: HNUM = CLKIN_PERIOD_PS * DIVIN * DIVOUT<k> ps.
    constant HNUM : time    := TIN * DIVIN * DIVOUT(k);
    constant HDEN : natural := 2 * MULT;
  begin
    p_out : process is
      variable t0  : time;
      variable gen : natural;
      variable m   : natural;
    begin
      -- Here locked_o is low: at time 0, or after the end of the last lock below.
      clk_o(k) <= '0';
      wait until lk = '1';
      t0  := t_lock;
      gen := epoch_q;
      -- Edge interval now running (0 at the locking edge; later if this output starts
      -- after a lock that it saw late).
      m := ((now - t0) * HDEN) / HNUM;
      loop
        -- A reset or a clk_i edge at this instant acts first (one delta); the stopped-clock
        -- test is on the edge time here: no new phase starts at the instant locked_o falls.
        wait for 0 ns;
        exit when epoch_q /= gen or now - t_clk >= 2 * TIN;
        if m mod 2 = 0 then
          clk_o(k) <= '1';
        else
          clk_o(k) <= '0';
        end if;
        m := m + 1;
        wait for t0 + (HNUM * m) / HDEN - now;
      end loop;
      clk_o(k) <= '0';
      -- Wait for this lock to end (the monitor clears the epoch; a stopped clk_i ends it
      -- at the first edge after the stop, whose period is out of tolerance).
      if epoch_q = gen then
        wait until epoch_q /= gen;
      end if;
    end process p_out;
  end generate g_out;

end architecture model;
