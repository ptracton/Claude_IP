-- tb_claude_clk_mux2.vhd - VHDL-2008 bench for claude_clk_mux2 (.agents/IP_SPEC_clk.md).
--
-- Twin of tb_claude_clk_mux2.sv (RTL only). clk0_i period T0_PS, clk1_i period T1_PS with
-- every half period moved by up to +-JIT_PS at random, test_clk_i period TT_PS; all start
-- after 30 ns at different phases. Checks: every high phase of clk_o is one source's high
-- phase (it rises with a rising edge of clk0_i, clk1_i or test_clk_i, its owner, and falls
-- with that clock's next falling edge); claude_clk_checker: no low phase shorter than the
-- shortest half period (less the jitter), never 'X'. Settled (sel_i, the resets and
-- test_mode_i unchanged for SETTLE): the owner is the selected clock (reset: RST_SEL's;
-- test mode: test_clk_i), sel_o = the selected side, and clk_o keeps running. Tests: reset
-- (both, from time 0), switches held long, switches toggled back before they complete, reset
-- in either state and mid-switch (both resets, then each alone), test mode (entered and left
-- with the checks paused), random run. Each reset changes a quarter period after a rising
-- edge of its own clock. Reports "PASS tb_claude_clk_mux2: ..." or "FAIL ...".

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_claude_clk_mux2 is
  generic (
    SYNC_STAGES : natural := 2;
    RST_SEL     : natural := 0;
    T0_PS       : natural := 10000;  -- clk0_i period
    T1_PS       : natural := 10000;  -- clk1_i mean period
    JIT_PS      : natural := 0;      -- clk1_i jitter per half period (+-)
    TT_PS       : natural := 8000    -- test_clk_i period
  );
end entity tb_claude_clk_mux2;

architecture sim of tb_claude_clk_mux2 is

  function tmax_f return time is
  begin
    if T0_PS > T1_PS + 2 * JIT_PS then
      return T0_PS * 1 ps;
    end if;
    return (T1_PS + 2 * JIT_PS) * 1 ps;
  end function tmax_f;

  function tmin_f return time is
    variable m : natural := T0_PS;
  begin
    if T1_PS < m then
      m := T1_PS;
    end if;
    if TT_PS < m then
      m := TT_PS;
    end if;
    return m * 1 ps;
  end function tmin_f;

  constant TOL    : time := 1 ps;
  constant TMAX   : time := tmax_f;
  constant HMIN   : time := tmin_f / 2 - JIT_PS * 1 ps - 2 * TOL;  -- shortest allowed phase
  -- A switch: SYNC_STAGES + 1 cycles of each clock plus the synchronizer uncertainty.
  constant SETTLE : time := (SYNC_STAGES + 3) * 2 * TMAX + 5 ns;

  type time_arr is array (0 to 2) of time;

  signal clk0_i      : std_ulogic := '0';
  signal clk1_i      : std_ulogic := '0';
  signal test_clk_i  : std_ulogic := '0';
  signal rst0_n      : std_ulogic := '0';
  signal rst1_n      : std_ulogic := '0';
  signal sel_i       : std_ulogic := '0';
  signal test_mode_i : std_ulogic := '0';
  signal clk_o       : std_ulogic;
  signal sel_o       : std_ulogic;
  signal check_en    : std_ulogic := '0';  -- checks on
  signal done        : boolean    := false;
  signal rises       : natural;            -- checker: rising edges of clk_o
  signal ck_errors   : natural;            -- checker: phase / X errors
  signal t_settle    : time       := 0 ns; -- last change of sel_i, a reset or test_mode_i
  signal m_errors    : natural    := 0;
  signal m_checks    : natural    := 0;
  signal m_settled   : natural    := 0;
  signal m_switches  : natural    := 0;

begin

  -- ---------------------------------------------------------------------------
  -- Clocks (after 30 ns, .agents/directed_tests.md; different phases)
  -- ---------------------------------------------------------------------------
  p_clk0 : process is
  begin
    wait for 30 ns;
    while not done loop
      wait for (T0_PS / 2) * 1 ps;
      clk0_i <= not clk0_i;
    end loop;
    wait;
  end process p_clk0;

  p_clk1 : process is
    variable rngc : unsigned(31 downto 0) := x"12345678";
    variable h    : integer;
  begin
    wait for 31370 ps;
    while not done loop
      rngc := rngc xor shift_left(rngc, 13);
      rngc := rngc xor shift_right(rngc, 17);
      rngc := rngc xor shift_left(rngc, 5);
      h := T1_PS / 2;
      if JIT_PS > 0 then
        h := h - JIT_PS + (2 * JIT_PS * to_integer(rngc mod 1001)) / 1000;
      end if;
      wait for h * 1 ps;
      clk1_i <= not clk1_i;
    end loop;
    wait;
  end process p_clk1;

  p_test_clk : process is
  begin
    wait for 32110 ps;
    while not done loop
      wait for (TT_PS / 2) * 1 ps;
      test_clk_i <= not test_clk_i;
    end loop;
    wait;
  end process p_test_clk;

  u_dut : entity work.claude_clk_mux2
    generic map (
      SYNC_STAGES => SYNC_STAGES,
      RST_SEL     => RST_SEL
    )
    port map (
      clk0_i      => clk0_i,
      clk1_i      => clk1_i,
      rst0_n      => rst0_n,
      rst1_n      => rst1_n,
      sel_i       => sel_i,
      test_clk_i  => test_clk_i,
      test_mode_i => test_mode_i,
      clk_o       => clk_o,
      sel_o       => sel_o
    );

  u_ck : entity work.claude_clk_checker
    generic map (
      MIN_HIGH => HMIN,
      MIN_LOW  => HMIN,
      NAME     => "clk_o"
    )
    port map (
      clk    => clk_o,
      en     => check_en,
      rises  => rises,
      errors => ck_errors
    );

  -- ---------------------------------------------------------------------------
  -- Owner checks
  -- ---------------------------------------------------------------------------
  p_check : process is
    variable t_r, t_f  : time_arr := (others => -1 us);
    variable owner     : integer  := -1;
    variable last_own  : integer  := -1;
    variable expect    : integer;
    variable best      : time;
    variable errs      : natural  := 0;
    variable chks      : natural  := 0;
    variable settled   : natural  := 0;
    variable switches  : natural  := 0;
    variable t_rise    : time     := 0 ns;

    procedure err(msg : string) is
    begin
      errs := errs + 1;
      if errs <= 10 then
        report "ERROR: " & msg severity error;
      end if;
    end procedure err;

    -- The selected source now: test clock, RST_SEL's clock in reset (both resets), sel_i.
    impure function expected_owner return integer is
    begin
      if test_mode_i = '1' then
        return 2;
      elsif rst0_n = '0' and rst1_n = '0' then
        return RST_SEL;
      elsif rst0_n = '1' and rst1_n = '1' then
        if sel_i = '1' then
          return 1;
        end if;
        return 0;
      end if;
      return -1;                                   -- one side in reset: no expectation
    end function expected_owner;

    function bit_of(b : boolean) return std_ulogic is
    begin
      if b then
        return '1';
      end if;
      return '0';
    end function bit_of;
  begin
    wait on clk0_i, clk1_i, test_clk_i, clk_o;
    -- Source edges first (clk_o follows them by delta cycles only).
    if rising_edge(clk0_i) then
      t_r(0) := now;
      -- A settled selection must keep clk_o running.
      expect := expected_owner;
      if check_en = '1' and expect >= 0 and now - t_settle > SETTLE + 4 * TMAX and
         now - t_rise > 2 * maximum(TMAX, TT_PS * 1 ps) then
        err("clk_o stopped with a settled selection");
      end if;
    end if;
    if falling_edge(clk0_i) then
      t_f(0) := now;
    end if;
    if rising_edge(clk1_i) then
      t_r(1) := now;
    end if;
    if falling_edge(clk1_i) then
      t_f(1) := now;
    end if;
    if rising_edge(test_clk_i) then
      t_r(2) := now;
    end if;
    if falling_edge(test_clk_i) then
      t_f(2) := now;
    end if;
    if rising_edge(clk_o) then
      t_rise := now;
      owner  := -1;
      best   := TOL + 1 ps;
      for i in 0 to 2 loop
        if now - t_r(i) <= TOL and now - t_r(i) < best then
          best  := now - t_r(i);
          owner := i;
        end if;
      end loop;
      if check_en = '1' then
        chks := chks + 1;
        if owner < 0 then
          err("clk_o rose without a rising edge of a source clock");
        else
          if last_own >= 0 and owner /= last_own then
            switches := switches + 1;
          end if;
          last_own := owner;
          expect   := expected_owner;
          if now - t_settle > SETTLE and expect >= 0 then
            settled := settled + 1;
            if owner /= expect then
              err("clk_o from source " & integer'image(owner) & ", expected " &
                  integer'image(expect) & " (settled)");
            end if;
            if expect < 2 and sel_o /= bit_of(expect = 1) then
              err("sel_o = " & std_ulogic'image(sel_o) & " with source " &
                  integer'image(expect));
            end if;
          end if;
        end if;
      end if;
    end if;
    if falling_edge(clk_o) and check_en = '1' and owner >= 0 then
      if now - t_f(owner) > TOL then
        err("clk_o fell " & time'image(now - t_f(owner)) & " after the falling edge of " &
            "source " & integer'image(owner));
      end if;
    end if;
    m_errors   <= errs;
    m_checks   <= chks;
    m_settled  <= settled;
    m_switches <= switches;
  end process p_check;

  -- ---------------------------------------------------------------------------
  -- Stimulus
  -- ---------------------------------------------------------------------------
  p_main : process is
    variable rng    : unsigned(31 downto 0) := x"9E3779B9";
    variable errors : natural := 0;
    variable k      : natural;

    procedure xs32 is
    begin
      rng := rng xor shift_left(rng, 13);
      rng := rng xor shift_right(rng, 17);
      rng := rng xor shift_left(rng, 5);
    end procedure xs32;

    -- A random wait: 0.1 .. f periods of the slower clock (f in tenths).
    procedure rnd_wait(f10 : natural) is
    begin
      xs32;
      wait for TMAX / 10 + ((f10 - 1) * TMAX / 10) * to_integer(rng mod 1000) / 1000;
    end procedure rnd_wait;

    procedure set_sel(v : std_ulogic) is
    begin
      sel_i    <= v;
      t_settle <= now;
      wait for 0 ns;
    end procedure set_sel;

    procedure set_rst0(v : std_ulogic) is
    begin
      wait until rising_edge(clk0_i);
      wait for (T0_PS / 4) * 1 ps;
      rst0_n   <= v;
      t_settle <= now;
    end procedure set_rst0;

    procedure set_rst1(v : std_ulogic) is
    begin
      wait until rising_edge(clk1_i);
      wait for (T1_PS / 4) * 1 ps;
      rst1_n   <= v;
      t_settle <= now;
    end procedure set_rst1;

    -- Both resets, each a quarter period after its own clock's rising edge.
    -- t_settle moves to each reset change as it is scheduled (a time in the future holds
    -- the settled checks off until then).
    procedure set_rst_both(v : std_ulogic) is
      variable d0, d1 : boolean := false;
      variable ts     : time    := 0 ns;
    begin
      while not (d0 and d1) loop
        wait until rising_edge(clk0_i) or rising_edge(clk1_i);
        if rising_edge(clk0_i) and not d0 then
          d0 := true;
          rst0_n <= v after (T0_PS / 4) * 1 ps;
          ts := maximum(ts, now + (T0_PS / 4) * 1 ps);
          t_settle <= ts;
        end if;
        if rising_edge(clk1_i) and not d1 then
          d1 := true;
          rst1_n <= v after (T1_PS / 4) * 1 ps;
          ts := maximum(ts, now + (T1_PS / 4) * 1 ps);
          t_settle <= ts;
        end if;
      end loop;
      wait for (maximum(T0_PS, T1_PS) / 4) * 1 ps;
    end procedure set_rst_both;

  begin
    if RST_SEL = 1 then
      sel_i <= '1';
    end if;
    -- Both resets from time 0: clk_o settles on RST_SEL's clock (checks after one switch).
    wait for 40 ns;
    t_settle <= now;
    wait for SETTLE;
    check_en <= '1';
    rnd_wait(100);
    set_rst_both('1');
    wait for SETTLE;

    -- switches held long
    for i in 1 to 20 loop
      rnd_wait(30);
      set_sel(not sel_i);
      wait for SETTLE;
      rnd_wait(60);
    end loop;

    -- switches toggled back before they complete
    for i in 1 to 30 loop
      xs32;
      k := to_integer(rng mod 3);
      for j in 0 to k loop
        set_sel(not sel_i);
        rnd_wait(20 * (SYNC_STAGES + 2));
      end loop;
      wait for SETTLE;
      rnd_wait(40);
    end loop;

    -- reset in either state and mid-switch: both resets, rst0_n alone, rst1_n alone
    for i in 0 to 11 loop
      xs32;
      if i mod 2 = 1 then
        set_sel('1');
      else
        set_sel('0');
      end if;
      if rng(0) = '1' then
        wait for SETTLE;
      else
        rnd_wait(20 * (SYNC_STAGES + 1));
      end if;
      if i mod 3 = 0 then
        set_rst_both('0');
        wait for SETTLE;
        rnd_wait(40);
        set_rst_both('1');
      elsif i mod 3 = 1 then
        set_rst0('0');
        wait for SETTLE;
        rnd_wait(40);
        set_rst0('1');
      else
        set_rst1('0');
        wait for SETTLE;
        rnd_wait(40);
        set_rst1('1');
      end if;
      wait for SETTLE;
    end loop;

    -- test mode: a static select, changed with the checks paused
    check_en <= '0';
    rnd_wait(20);
    test_mode_i <= '1';
    t_settle    <= now;
    wait for 2 * TMAX + 2 * TT_PS * 1 ps;
    check_en <= '1';
    for i in 1 to 6 loop
      rnd_wait(80);
      sel_i <= not sel_i;
    end loop;
    wait for SETTLE;
    check_en    <= '0';
    test_mode_i <= '0';
    t_settle    <= now;
    wait for 2 * TMAX + 2 * TT_PS * 1 ps;
    check_en <= '1';
    wait for SETTLE;

    -- random run
    for i in 1 to 150 loop
      xs32;
      set_sel(not sel_i);
      if rng(1 downto 0) = "00" then
        wait for SETTLE;
      end if;
      if rng(2) = '1' then
        rnd_wait(20 * (SYNC_STAGES + 2));
      else
        rnd_wait(120);
      end if;
    end loop;
    wait for SETTLE;
    check_en <= '0';
    wait for 1 ns;

    errors := m_errors + ck_errors;
    if m_switches < 20 then
      errors := errors + 1;
      report "ERROR: only " & integer'image(m_switches) & " source changes of clk_o"
        severity error;
    end if;
    if errors = 0 and m_settled > 500 then
      report "PASS tb_claude_clk_mux2: SYNC_STAGES = " & integer'image(SYNC_STAGES) &
             ", RST_SEL = " & integer'image(RST_SEL) & ", T0 " & integer'image(T0_PS) &
             " ps, T1 " & integer'image(T1_PS) & " ps (+-" & integer'image(JIT_PS) & "), " &
             integer'image(m_checks) & " pulses, " & integer'image(m_settled) &
             " settled, " & integer'image(m_switches) & " source changes";
    else
      report "FAIL tb_claude_clk_mux2: SYNC_STAGES = " & integer'image(SYNC_STAGES) &
             ", RST_SEL = " & integer'image(RST_SEL) & ", " & integer'image(errors) &
             " error(s), " & integer'image(m_checks) & " pulses, " &
             integer'image(m_settled) & " settled, " & integer'image(m_switches) &
             " source changes" severity error;
    end if;
    done <= true;
    wait;
  end process p_main;

end architecture sim;
