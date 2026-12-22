-- tb_claude_clk_gate.vhd - VHDL-2008 bench for claude_clk_gate (.agents/IP_SPEC_clk.md).
--
-- Twin of tb_claude_clk_gate.sv (RTL only). clk_i 100 MHz, '0' until 30 ns, first rising
-- edge at 35 ns. Model: at every rising edge of clk_i the gate passes this cycle iff
-- CLK_GATE_EN = 0 or (en_i or te_i) just before the edge. Checks: 2.5 ns after every
-- rising edge clk_o equals the model, 2.5 ns after every falling edge clk_o is '0';
-- claude_clk_checker: no phase of clk_o shorter than 4 ns, never 'X'; at the end the
-- rising edges of clk_o equal the model's count. Tests: static, random (en_i changed once
-- per cycle at a random time, also while clk_i = '1'), burst (several en_i edges inside one
-- cycle), te (te_i forces the clock on), mixed random en_i / te_i. en_i and te_i never
-- change within 1.5 ns before to 0.5 ns after a rising edge (the gate's setup / hold).
-- Reports "PASS tb_claude_clk_gate: ..." or "FAIL ...".

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_claude_clk_gate is
  generic (
    CLK_GATE_EN : natural := 1
  );
end entity tb_claude_clk_gate;

architecture sim of tb_claude_clk_gate is

  signal clk_i     : std_ulogic := '0';
  signal en_i      : std_ulogic := '0';
  signal te_i      : std_ulogic := '0';
  signal clk_o     : std_ulogic;
  signal check_en  : std_ulogic := '0';  -- checks on, from the first falling edge of clk_i
  signal done      : boolean    := false;
  signal rises     : natural;            -- checker: rising edges of clk_o
  signal ck_errors : natural;            -- checker: phase / X errors
  signal m_pulses  : natural    := 0;    -- model: expected rising edges of clk_o
  signal m_errors  : natural    := 0;    -- model: wrong clk_o samples
  signal m_checks  : natural    := 0;    -- model: cycles checked

begin

  -- Clock starts at 30 ns, first edge at 35 ns (.agents/directed_tests.md).
  p_clk : process is
  begin
    wait for 30 ns;
    while not done loop
      wait for 5 ns;
      clk_i <= not clk_i;
    end loop;
    wait;
  end process p_clk;

  u_dut : entity work.claude_clk_gate
    generic map (
      CLK_GATE_EN => CLK_GATE_EN
    )
    port map (
      clk_i => clk_i,
      en_i  => en_i,
      te_i  => te_i,
      clk_o => clk_o
    );

  u_ck : entity work.claude_clk_checker
    generic map (
      MIN_HIGH => 4 ns,
      MIN_LOW  => 4 ns,
      NAME     => "clk_o"
    )
    port map (
      clk    => clk_o,
      en     => check_en,
      rises  => rises,
      errors => ck_errors
    );

  -- Model and per-phase checks.
  p_model : process is
    variable on_v   : boolean;
    variable pulses : natural := 0;
    variable errs   : natural := 0;
    variable chks   : natural := 0;
  begin
    loop
      wait until rising_edge(clk_i);
      on_v := CLK_GATE_EN = 0 or en_i = '1' or te_i = '1';
      if check_en = '1' and on_v then
        pulses := pulses + 1;
      end if;
      wait for 2.5 ns;
      if check_en = '1' then
        chks := chks + 1;
        if (on_v and clk_o /= '1') or (not on_v and clk_o /= '0') then
          errs := errs + 1;
          if errs <= 10 then
            report "ERROR: clk_o = " & std_ulogic'image(clk_o) & " in the high phase, " &
                   "expected " & boolean'image(on_v) severity error;
          end if;
        end if;
      end if;
      m_pulses <= pulses;
      m_errors <= errs;
      m_checks <= chks;
      wait until falling_edge(clk_i);
      wait for 2.5 ns;
      if check_en = '1' and clk_o /= '0' then
        errs := errs + 1;
        if errs <= 10 then
          report "ERROR: clk_o = " & std_ulogic'image(clk_o) & " in the low phase"
            severity error;
        end if;
      end if;
      m_errors <= errs;
    end loop;
  end process p_model;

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

    procedure cycles(n : natural) is
    begin
      for i in 1 to n loop
        wait until rising_edge(clk_i);
      end loop;
    end procedure cycles;

    -- One cycle: after the rising edge wait a random 0.5 .. 8.5 ns, set en_i / te_i, then
    -- wait for the next rising edge.
    procedure one_cycle(en : std_ulogic; te : std_ulogic) is
    begin
      xs32;
      wait for 0.5 ns + to_integer(rng mod 8001) * 1 ps;
      en_i <= en;
      te_i <= te;
      wait until rising_edge(clk_i);
    end procedure one_cycle;

    procedure t_random(n : natural; use_te : boolean) is
      variable te : std_ulogic;
    begin
      for i in 1 to n loop
        xs32;
        te := '0';
        if use_te and rng(3 downto 1) = 0 then
          te := '1';
        end if;
        one_cycle(rng(0), te);
      end loop;
    end procedure t_random;

  begin
    -- Checks start in a low phase: the model and the checker then count from the same edge.
    wait until falling_edge(clk_i);
    check_en <= '1';
    wait until rising_edge(clk_i);

    -- static: en_i held 0, 1, 0
    one_cycle('0', '0');
    cycles(20);
    one_cycle('1', '0');
    cycles(20);
    one_cycle('0', '0');
    cycles(20);

    -- random en_i
    t_random(3000, false);

    -- burst: 2 .. 6 en_i edges per cycle, 0.5 .. 1.3 ns apart (ends by 7.8 ns)
    for i in 1 to 1000 loop
      xs32;
      k := 2 + to_integer(rng mod 5);
      for j in 1 to k loop
        xs32;
        wait for 0.5 ns + to_integer(rng mod 801) * 1 ps;
        en_i <= not en_i;
      end loop;
      wait until rising_edge(clk_i);
    end loop;

    -- te: te_i forces the clock on
    for i in 1 to 200 loop
      xs32;
      one_cycle(rng(0), '1');
    end loop;
    one_cycle('0', '0');
    cycles(10);

    -- mixed random en_i / te_i
    t_random(3000, true);
    one_cycle('0', '0');
    cycles(4);
    wait for 2.6 ns;
    check_en <= '0';
    wait for 1 ns;

    errors := m_errors + ck_errors;
    if rises /= m_pulses then
      errors := errors + 1;
      report "ERROR: " & integer'image(rises) & " rising edges of clk_o, expected " &
             integer'image(m_pulses) severity error;
    end if;
    if errors = 0 and m_checks > 1000 then
      report "PASS tb_claude_clk_gate: CLK_GATE_EN = " & integer'image(CLK_GATE_EN) & ", " &
             integer'image(m_checks) & " cycles checked, " & integer'image(rises) & " pulses";
    else
      report "FAIL tb_claude_clk_gate: CLK_GATE_EN = " & integer'image(CLK_GATE_EN) & ", " &
             integer'image(errors) & " error(s), " & integer'image(m_checks) &
             " cycles checked" severity error;
    end if;
    done <= true;
    wait;
  end process p_main;

end architecture sim;
