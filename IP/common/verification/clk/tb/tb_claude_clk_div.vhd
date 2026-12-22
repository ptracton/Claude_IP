-- tb_claude_clk_div.vhd - VHDL-2008 bench for claude_clk_div (.agents/IP_SPEC_clk.md).
--
-- Twin of tb_claude_clk_div.sv (RTL only). clk_i 100 MHz (50 % duty), '0' until 30 ns,
-- first rising edge at 35 ns. Model, from the spec, at every rising edge of clk_i: the
-- period counter k (0 at the first edge that samples rst_n = '1', then mod N) and
-- a = (k < N / 2); in the first half of the cycle clk_o = a, or-ed for odd N with a of the
-- cycle before (the falling-edge copy), in the second half clk_o = a; test_mode_i = '1':
-- clk_o = clk_i; N = 1: clk_o = clk_i always. Checks: 2.5 ns after every rising and every
-- falling edge clk_o equals the model; claude_clk_checker: no phase of clk_o shorter than
-- 4 ns, never 'X'; at the end the rising edges of clk_o equal the model's count. Tests:
-- reset, run (6 N cycles, at least 400), reset at random points of the period (50 times,
-- 1 to 3 cycles), test mode (entered and left in reset), run again. rst_n changes 1 ns
-- after a rising edge, test_mode_i 1 ns after a falling edge while in reset.
-- Reports "PASS tb_claude_clk_div: ..." or "FAIL ...".

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_claude_clk_div is
  generic (
    N : natural := 2
  );
end entity tb_claude_clk_div;

architecture sim of tb_claude_clk_div is

  signal clk_i       : std_ulogic := '0';
  signal rst_n       : std_ulogic := '0';
  signal test_mode_i : std_ulogic := '0';
  signal clk_o       : std_ulogic;
  signal check_en    : std_ulogic := '0';  -- checks on
  signal done        : boolean    := false;
  signal rises       : natural;            -- checker: rising edges of clk_o
  signal ck_errors   : natural;            -- checker: phase / X errors
  signal m_pulses    : natural    := 0;    -- model: expected rising edges of clk_o
  signal m_errors    : natural    := 0;    -- model: wrong clk_o samples
  signal m_checks    : natural    := 0;    -- model: half cycles checked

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

  u_dut : entity work.claude_clk_div
    generic map (
      N => N
    )
    port map (
      clk_i       => clk_i,
      rst_n       => rst_n,
      test_mode_i => test_mode_i,
      clk_o       => clk_o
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

  -- Model and per-half-cycle checks.
  p_model : process is
    variable k      : natural    := N - 1;  -- period counter
    variable a      : std_ulogic := '0';    -- a of this cycle
    variable a_prev : std_ulogic := '0';    -- a of the cycle before
    variable last   : std_ulogic := '0';    -- model clk_o at the last check
    variable pulses : natural    := 0;
    variable errs   : natural    := 0;
    variable chks   : natural    := 0;

    procedure check_half(first_half : boolean) is
      variable e    : std_ulogic;
      variable half : string(1 to 6) := "second";
    begin
      if first_half then
        half := "first ";
      end if;
      if N = 1 or test_mode_i = '1' then
        if first_half then
          e := '1';
        else
          e := '0';
        end if;
      elsif first_half and N mod 2 = 1 then
        e := a or a_prev;
      else
        e := a;
      end if;
      if check_en = '1' then
        chks := chks + 1;
        if e = '1' and last = '0' then
          pulses := pulses + 1;
        end if;
        if clk_o /= e then
          errs := errs + 1;
          if errs <= 10 then
            report "ERROR: clk_o = " & std_ulogic'image(clk_o) & " in the " &
                   half & " half, expected " &
                   std_ulogic'image(e) & " (k " & integer'image(k) & ")" severity error;
          end if;
        end if;
      end if;
      last := e;
    end procedure check_half;
  begin
    loop
      wait until rising_edge(clk_i);
      a_prev := a;
      if rst_n /= '1' then
        k := N - 1;
        a := '0';
      else
        k := (k + 1) mod N;
        if k < N / 2 then
          a := '1';
        else
          a := '0';
        end if;
      end if;
      wait for 2.5 ns;
      check_half(true);
      wait until falling_edge(clk_i);
      wait for 2.5 ns;
      check_half(false);
      m_pulses <= pulses;
      m_errors <= errs;
      m_checks <= chks;
    end loop;
  end process p_model;

  p_main : process is
    variable rng    : unsigned(31 downto 0) := x"9E3779B9";
    variable errors : natural := 0;

    procedure xs32 is
    begin
      rng := rng xor shift_left(rng, 13);
      rng := rng xor shift_right(rng, 17);
      rng := rng xor shift_left(rng, 5);
    end procedure xs32;

    procedure cycles(c : natural) is
    begin
      for i in 1 to c loop
        wait until rising_edge(clk_i);
      end loop;
    end procedure cycles;

    -- rst_n set 1 ns after the next rising edge.
    procedure set_rst(v : std_ulogic) is
    begin
      wait until rising_edge(clk_i);
      wait for 1 ns;
      rst_n <= v;
    end procedure set_rst;

    -- test_mode_i changed in reset (divided clock low), 1 ns after a falling edge.
    procedure set_test(v : std_ulogic) is
    begin
      set_rst('0');
      cycles(2);
      wait until falling_edge(clk_i);
      wait for 1 ns;
      test_mode_i <= v;
      cycles(2);
    end procedure set_test;

    procedure t_run is
    begin
      if 6 * N > 400 then
        cycles(6 * N);
      else
        cycles(400);
      end if;
    end procedure t_run;

  begin
    -- In reset from time 0; checks start in a low phase of clk_i after 3 reset edges.
    cycles(3);
    wait until falling_edge(clk_i);
    check_en <= '1';
    cycles(3);
    set_rst('1');
    t_run;

    -- reset at random points of the period, 1 to 3 cycles
    for i in 1 to 50 loop
      xs32;
      cycles(to_integer(rng mod (2 * N + 3)));
      set_rst('0');
      xs32;
      cycles(to_integer(rng mod 3));
      set_rst('1');
    end loop;
    t_run;

    -- test mode: in reset, then with the counter running
    set_test('1');
    cycles(20);
    set_rst('1');
    cycles(100);
    set_test('0');
    set_rst('1');
    t_run;

    -- End in reset with clk_o low, after a falling edge.
    set_rst('0');
    cycles(3);
    wait until falling_edge(clk_i);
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
      report "PASS tb_claude_clk_div: N = " & integer'image(N) & ", " &
             integer'image(m_checks) & " half cycles checked, " & integer'image(rises) &
             " pulses";
    else
      report "FAIL tb_claude_clk_div: N = " & integer'image(N) & ", " &
             integer'image(errors) & " error(s), " & integer'image(m_checks) &
             " half cycles checked" severity error;
    end if;
    done <= true;
    wait;
  end process p_main;

end architecture sim;
