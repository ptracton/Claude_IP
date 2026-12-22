-- tb_claude_clk_pll.vhd - self-checking bench of claude_clk_pll, generic model
-- (.agents/IP_SPEC_clk.md "claude_clk_pll"; verify_clk.py, component clk_pll). VHDL twin of
-- tb_claude_clk_pll.sv.
--
-- The bench drives clk_i itself (nominal period, stopped, 2 % off, jittered) and checks:
--   - lock: locked_o rises at a rising edge of clk_i, the (SIM_LOCK_CYCLES + 1)-th since the
--     reference became good (reset released, or clk_i restarted: the first edge only starts
--     the measurement); every output rises at that same instant (phase-aligned);
--   - outputs: every period CLKIN_PERIOD_PS * DIVIN * DIVOUT<k> / MULT and every high phase
--     half of it (+-2 ps: one rounding per edge); no rising edge while locked_o = '0'; an
--     output low half a period after locked_o falls; the shared clock checker (no runt
--     phase, no 'X');
--   - loss of lock: at the instant rst_i or pwrdn_i rises; 2 nominal periods after the last
--     rising edge of a stopped clk_i; at a rising edge within 3 periods of a 2 % frequency
--     step (and no lock while it lasts); never under 0.4 % per-edge jitter.
-- Ends by event starvation (reference stopped, PLL in reset). Needs a simulator resolution
-- of 1 ps or finer (VCS-MX: TIME_RESOLUTION, verify_clk.py vcs_vhdl_time_res).
-- Reports "PASS tb_claude_clk_pll: ..." or "FAIL ...".

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_claude_clk_pll is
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
end entity tb_claude_clk_pll;

architecture sim of tb_claude_clk_pll is

  constant TIN : time := CLKIN_PERIOD_PS * 1 ps;  -- nominal period
  constant TOL : time := 2 ps;                    -- edge tolerance

  function divout(k : natural) return natural is
  begin
    case k is
      when 0      => return DIVOUT0;
      when 1      => return DIVOUT1;
      when 2      => return DIVOUT2;
      when others => return DIVOUT3;
    end case;
  end function divout;

  function per_of(k : natural) return time is
  begin
    return TIN * (DIVIN * divout(k)) / MULT;
  end function per_of;

  function pmax return time is
    variable p : time := 0 ns;
  begin
    for k in 0 to NOUT - 1 loop
      if per_of(k) > p then
        p := per_of(k);
      end if;
    end loop;
    return p;
  end function pmax;

  function trun return time is
  begin
    if 40 * pmax > 50 * TIN then
      return 40 * pmax;
    end if;
    return 50 * TIN;
  end function trun;

  constant TRUN_T : time := trun;

  type nat_arr is array (0 to 3) of natural;

  -- DUT
  signal clk_i    : std_ulogic := '0';
  signal rst_i    : std_ulogic := '1';
  signal pwrdn_i  : std_ulogic := '0';
  signal clk_o    : std_ulogic_vector(NOUT - 1 downto 0);
  signal locked_o : std_ulogic;

  -- Reference clock controls (driven by p_main)
  signal per : time    := TIN;    -- period
  signal jit : time    := 0 ns;   -- per-edge jitter amplitude
  signal run : boolean := true;

  -- Checks
  signal n_total  : natural := 0;        -- rising edges of clk_i with rst_i, pwrdn_i low
  signal n_base   : natural := 0;        -- n_total when the reference became good (p_main)
  signal exp_lock : natural := 0;        -- locked_o must rise at this edge (0: no check)
  signal exp_unl  : time    := -1 ns;    -- locked_o must fall at this time (< 0: no check)
  signal t_clk    : time    := 0 ns;     -- last rising edge of clk_i
  signal locks    : natural := 0;        -- rises of locked_o
  signal unlocks  : natural := 0;        -- falls of locked_o
  signal unl_edge : boolean := false;    -- the last fall was at a rising edge of clk_i
  signal e_lock   : natural := 0;        -- errors of p_lock
  signal e_unl    : natural := 0;        -- errors of p_unlock
  signal e_out    : nat_arr := (others => 0);  -- errors of the output checks
  signal e_stop   : nat_arr := (others => 0);  -- errors of the stop checks
  signal ck_err   : nat_arr := (others => 0);  -- clock-checker errors
  signal rises    : nat_arr := (others => 0);  -- output rising edges

begin

  u_dut : entity work.claude_clk_pll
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

  -- -------------------------------------------------------------------------
  -- Reference clock
  -- -------------------------------------------------------------------------
  p_clk : process is
    variable rng : unsigned(31 downto 0) := x"2468ACE1";
    variable h   : time;
  begin
    if not run then
      clk_i <= '0';
      wait until run;
    end if;
    rng := rng xor shift_left(rng, 13);
    rng := rng xor shift_right(rng, 17);
    rng := rng xor shift_left(rng, 5);
    h := per / 2;
    if jit > 0 ns then
      h := h - jit + (2 * jit * to_integer(rng mod 1001)) / 1000;
    end if;
    wait for h;
    if run then
      clk_i <= not clk_i;
    end if;
  end process p_clk;

  -- -------------------------------------------------------------------------
  -- Checks
  -- -------------------------------------------------------------------------
  p_edges : process (clk_i) is
  begin
    if rising_edge(clk_i) then
      t_clk <= now;
      if rst_i = '0' and pwrdn_i = '0' then
        n_total <= n_total + 1;
      end if;
    end if;
  end process p_edges;

  p_lock : process is
    variable e : natural := 0;
  begin
    wait until rising_edge(locked_o);
    locks <= locks + 1;
    if now /= t_clk then
      e := e + 1;
      report "ERROR: locked_o rose " & time'image(now - t_clk) &
             " after the last rising edge of clk_i" severity error;
    end if;
    if exp_lock /= 0 and n_total - n_base /= exp_lock then
      e := e + 1;
      report "ERROR: locked_o rose at reference edge " & integer'image(n_total - n_base) &
             " (expected " & integer'image(exp_lock) & ")" severity error;
    end if;
    e_lock <= e;
  end process p_lock;

  p_unlock : process is
    variable e : natural := 0;
  begin
    wait until falling_edge(locked_o);
    unlocks  <= unlocks + 1;
    unl_edge <= now = t_clk;
    if exp_unl >= 0 ns and (now - exp_unl > TOL or exp_unl - now > TOL) then
      e := e + 1;
      report "ERROR: locked_o fell " & time'image(now - exp_unl) &
             " after the expected time" severity error;
    end if;
    e_unl <= e;
  end process p_unlock;

  g_chk : for k in 0 to NOUT - 1 generate
    constant PK : time := per_of(k);
    signal ck_rises  : natural;
    signal ck_errors : natural;
  begin
    u_chk : entity work.claude_clk_checker
      generic map (
        MIN_HIGH => PK / 2 - TOL,
        MIN_LOW  => PK / 2 - TOL,
        NAME     => "clk_o"
      )
      port map (
        clk    => clk_o(k),
        en     => '1',
        rises  => ck_rises,
        errors => ck_errors
      );
    ck_err(k) <= ck_errors;

    -- The lock time is now - locked_o'last_event: the DUT drives locked_o and the outputs
    -- in the same delta at the locking edge.
    p_out : process is
      variable e      : natural := 0;
      variable nr     : natural := 0;
      variable t_r    : time    := 0 ns;
      variable ep_r   : time    := 0 ns;   -- lock time of the last rising edge
      variable have_r : boolean := false;
    begin
      wait on clk_o(k);
      if rising_edge(clk_o(k)) then
        nr := nr + 1;
        if locked_o /= '1' then
          e := e + 1;
          report "ERROR: clk_o(" & integer'image(k) & ") rose while locked_o = 0"
            severity error;
        end if;
        if have_r and ep_r = now - locked_o'last_event then
          if now - t_r - PK > TOL or PK - (now - t_r) > TOL then
            e := e + 1;
            report "ERROR: clk_o(" & integer'image(k) & ") period " & time'image(now - t_r) &
                   " (expected " & time'image(PK) & ")" severity error;
          end if;
        elsif locked_o'last_event /= 0 ns then
          e := e + 1;
          report "ERROR: clk_o(" & integer'image(k) & ") first rise " &
                 time'image(locked_o'last_event) & " after locked_o" severity error;
        end if;
        t_r    := now;
        ep_r   := now - locked_o'last_event;
        have_r := true;
      elsif falling_edge(clk_o(k)) and have_r then
        if now - t_r - PK / 2 > TOL or PK / 2 - (now - t_r) > TOL then
          e := e + 1;
          report "ERROR: clk_o(" & integer'image(k) & ") high " & time'image(now - t_r) &
                 " (expected " & time'image(PK / 2) & ")" severity error;
        end if;
      end if;
      e_out(k) <= e;
      rises(k) <= nr;
    end process p_out;

    p_stop : process is
      variable e : natural := 0;
    begin
      wait until falling_edge(locked_o);
      wait for PK / 2 + TOL;
      if locked_o = '0' and clk_o(k) /= '0' then
        e := e + 1;
        report "ERROR: clk_o(" & integer'image(k) &
               ") still high half a period after locked_o fell" severity error;
      end if;
      e_stop(k) <= e;
    end process p_stop;
  end generate g_chk;

  -- -------------------------------------------------------------------------
  -- Tests
  -- -------------------------------------------------------------------------
  p_main : process is
    variable errors : natural := 0;
    variable rng    : unsigned(31 downto 0) := x"13579BDF";
    variable u0     : natural;

    procedure err(msg : string) is
    begin
      errors := errors + 1;
      report "ERROR: " & msg severity error;
    end procedure err;

    procedure wait_lock(n : natural) is
    begin
      for i in 0 to 4 * n + 8 loop
        exit when locked_o = '1';
        wait for TIN / 4;
      end loop;
      if locked_o /= '1' then
        err("no lock");
      end if;
    end procedure wait_lock;

    -- The reference counts as good from the next edge on; locked_o due at edge
    -- SIM_LOCK_CYCLES + 1.
    procedure expect_lock is
    begin
      n_base   <= n_total;
      exp_lock <= SIM_LOCK_CYCLES + 1;
    end procedure expect_lock;

    procedure t_lock_from_reset is
    begin
      rst_i <= '1';
      wait for 5 * TIN + TIN / 4;
      if locked_o /= '0' then
        err("locked_o = 1 in reset");
      end if;
      if clk_o /= (clk_o'range => '0') then
        err("clk_o running in reset");
      end if;
      expect_lock;
      rst_i <= '0';
      wait for 0 ns;
      wait_lock(SIM_LOCK_CYCLES + 2);
      exp_lock <= 0;
      wait for TRUN_T;
    end procedure t_lock_from_reset;

    procedure t_reset_pin(pd : boolean) is
    begin
      rng := rng xor shift_left(rng, 13);
      rng := rng xor shift_right(rng, 17);
      rng := rng xor shift_left(rng, 5);
      wait for TIN * to_integer(rng mod 1000) / 1000;   -- any phase of clk_i
      exp_unl <= now;
      if pd then
        pwrdn_i <= '1';
      else
        rst_i <= '1';
      end if;
      wait for 3 * TIN + TIN / 3;
      exp_unl <= -1 ns;
      if locked_o /= '0' then
        err("locked_o = 1 in reset / power-down");
      end if;
      expect_lock;
      if pd then
        pwrdn_i <= '0';
      else
        rst_i <= '0';
      end if;
      wait for 0 ns;
      wait_lock(SIM_LOCK_CYCLES + 2);
      exp_lock <= 0;
      wait for TRUN_T / 4;
    end procedure t_reset_pin;

    procedure t_stop is
    begin
      run <= false;
      wait for TIN;                                -- the generator has parked clk_i low
      exp_unl <= t_clk + 2 * TIN;
      wait for 3 * TIN;
      exp_unl <= -1 ns;
      if locked_o /= '0' then
        err("locked_o = 1 with clk_i stopped");
      end if;
      expect_lock;
      run <= true;
      wait for 0 ns;
      wait_lock(SIM_LOCK_CYCLES + 2);
      exp_lock <= 0;
      wait for TRUN_T / 4;
    end procedure t_stop;

    procedure t_freq(pct : integer) is
    begin
      u0  := unlocks;
      per <= TIN * (100 + pct) / 100;
      wait for 3 * TIN * (100 + pct) / 100 + TOL;
      if unlocks = u0 then
        err("still locked 3 periods after a " & integer'image(pct) & " % step");
      elsif not unl_edge then
        err("locked_o fell between reference edges after a step");
      end if;
      wait for (SIM_LOCK_CYCLES + 5) * TIN;
      if locked_o /= '0' then
        err("locked with the reference off frequency");
      end if;
      per <= TIN;
      wait_lock(SIM_LOCK_CYCLES + 4);
      wait for TRUN_T / 4;
    end procedure t_freq;

    procedure t_jitter is
    begin
      u0  := unlocks;
      jit <= TIN * 4 / 1000;
      wait for 200 * TIN;
      jit <= 0 ns;
      wait for 2 * TIN;
      if unlocks /= u0 then
        err("lost lock under 0.4 % jitter");
      end if;
    end procedure t_jitter;

  begin
    t_lock_from_reset;
    t_reset_pin(false);
    t_reset_pin(true);
    t_stop;
    t_freq(2);
    t_freq(-2);
    t_jitter;
    t_reset_pin(false);
    -- End: reset, then stop the reference (all activity ends).
    rst_i <= '1';
    run   <= false;
    wait for 4 * TIN + pmax;

    errors := errors + e_lock + e_unl;
    for k in 0 to NOUT - 1 loop
      errors := errors + e_out(k) + e_stop(k) + ck_err(k);
      if rises(k) < 40 then
        err("clk_o(" & integer'image(k) & "): only " & integer'image(rises(k)) &
            " rising edges");
      end if;
    end loop;
    if locks /= 7 then
      err(integer'image(locks) & " locks (expected 7)");
    end if;
    if errors = 0 then
      report "PASS tb_claude_clk_pll: NOUT = " & integer'image(NOUT) & ", CLKIN " &
             integer'image(CLKIN_PERIOD_PS) & " ps, MULT " & integer'image(MULT) &
             ", DIVIN " & integer'image(DIVIN) & ", DIVOUT " & integer'image(DIVOUT0) & "/" &
             integer'image(DIVOUT1) & "/" & integer'image(DIVOUT2) & "/" &
             integer'image(DIVOUT3) & ", lock " & integer'image(SIM_LOCK_CYCLES) & ", " &
             integer'image(locks) & " locks, " & integer'image(unlocks) & " unlocks, clk_o(0) " &
             integer'image(rises(0)) & " rises";
    else
      report "FAIL tb_claude_clk_pll: NOUT = " & integer'image(NOUT) & ", CLKIN " &
             integer'image(CLKIN_PERIOD_PS) & " ps, MULT " & integer'image(MULT) & ": " &
             integer'image(errors) & " error(s)" severity error;
    end if;
    wait;
  end process p_main;

end architecture sim;
