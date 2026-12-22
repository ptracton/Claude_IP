-- tb_claude_clk_en_div.vhd - pure-VHDL bench for claude_clk_en_div (.agents/IP_SPEC_clk.md).
-- VHDL-2008 twin of tb_claude_clk_en_div.sv: same model, tests and xorshift32.
--
-- One procedure per clock cycle: the inputs are set before the rising edge; at the rising
-- edge the model (spec: after a pulse the next comes after max(N, 1) enabled cycles, N =
-- div_i at the edge of the pulse; the first in the first enabled cycle after reset) advances
-- with them; at the falling edge tick_o must equal the model, and the gap between pulses is
-- measured in enabled cycles. Tests: reset, spacing (N = 0 .. 5, 1000, 2^W - 1 up to 65535),
-- change (div_i changed mid-count), enable, reset_mid, random.
-- Reports "PASS tb_claude_clk_en_div: ..." or "FAIL ...".

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_claude_clk_en_div is
  generic (
    W : positive := 16
  );
end entity tb_claude_clk_en_div;

architecture sim of tb_claude_clk_en_div is

  -- Largest tested divider: 2^W - 1, at most 65535.
  function tmax_f(w_c : positive) return natural is
  begin
    if w_c >= 16 then
      return 65535;
    end if;
    return 2 ** w_c - 1;
  end function tmax_f;

  constant TMAX_C : natural := tmax_f(W);

  signal clk    : std_ulogic := '0';
  signal rst_n  : std_ulogic := '0';
  signal en_i   : std_ulogic := '0';
  signal div_i  : std_ulogic_vector(W - 1 downto 0) := (others => '0');
  signal tick_o : std_ulogic;
  signal done   : boolean := false;

begin

  clk <= not clk after 5 ns when not done;

  u_dut : entity work.claude_clk_en_div
    generic map (
      W => W
    )
    port map (
      clk    => clk,
      rst_n  => rst_n,
      en_i   => en_i,
      div_i  => div_i,
      tick_o => tick_o
    );

  p_main : process is
    variable rng      : unsigned(31 downto 0) := x"9E3779B9";
    variable m_first  : boolean := true;    -- no pulse since reset
    variable m_len    : natural := 1;       -- length of the running interval
    variable m_el     : natural := 0;       -- enabled cycles of it so far
    variable m_tick   : std_ulogic := '0';  -- expected tick_o after this edge
    variable en_cnt   : natural := 0;       -- enabled edges
    variable last_en  : natural := 0;       -- en_cnt at the last pulse
    variable last_gap : natural := 0;       -- enabled cycles between the last two pulses
    variable npulse   : natural := 0;
    variable checks   : natural := 0;
    variable errors   : natural := 0;
    variable a, b, n  : natural;

    procedure xs32 is
    begin
      rng := rng xor shift_left(rng, 13);
      rng := rng xor shift_right(rng, 17);
      rng := rng xor shift_left(rng, 5);
    end procedure xs32;

    procedure fail(msg : string) is
    begin
      errors := errors + 1;
      if errors <= 10 then
        report "ERROR: " & msg severity error;
      end if;
    end procedure fail;

    procedure set_div(v : natural) is
    begin
      div_i <= std_ulogic_vector(to_unsigned(v, W));
    end procedure set_div;

    -- One clock cycle: model at the rising edge, check at the falling edge.
    procedure cycle is
      variable d : natural;
    begin
      wait until rising_edge(clk);
      d := to_integer(unsigned(div_i));
      if rst_n /= '1' then
        m_first := true;
        m_tick  := '0';
      elsif en_i = '1' then
        en_cnt := en_cnt + 1;
        if m_first or m_el + 1 = m_len then
          m_tick  := '1';
          m_len   := d;
          if d = 0 then
            m_len := 1;
          end if;
          m_el    := 0;
          m_first := false;
        else
          m_tick := '0';
          m_el   := m_el + 1;
        end if;
      else
        m_tick := '0';
      end if;
      wait until falling_edge(clk);
      checks := checks + 1;
      if tick_o /= m_tick then
        fail("tick_o = " & std_ulogic'image(tick_o) & ", expected " &
             std_ulogic'image(m_tick) & " (div_i " & integer'image(d) & ")");
      end if;
      if tick_o = '1' then
        last_gap := en_cnt - last_en;
        last_en  := en_cnt;
        npulse   := npulse + 1;
      end if;
    end procedure cycle;

    procedure cycles(k : natural) is
    begin
      for i in 1 to k loop
        cycle;
      end loop;
    end procedure cycles;

    procedure wait_pulse(limit : natural; what : string) is
      variable n0 : natural;
      variable i  : natural := 0;
    begin
      n0 := npulse;
      while npulse = n0 and i <= limit loop
        cycle;
        i := i + 1;
      end loop;
      if npulse = n0 then
        fail(what & ": no pulse within " & integer'image(limit) & " cycles");
      end if;
    end procedure wait_pulse;

    procedure check_gap(e : natural; what : string) is
    begin
      if last_gap /= e then
        fail(what & ": gap " & integer'image(last_gap) & " enabled cycles, expected " &
             integer'image(e));
      end if;
    end procedure check_gap;

    type nat_arr_t is array (natural range <>) of natural;
    constant SPACING_C : nat_arr_t(0 to 7) := (0, 1, 2, 3, 4, 5, 1000, TMAX_C);

  begin
    wait until falling_edge(clk);

    -- reset: tick_o 0 in reset; the first enabled cycle after it pulses.
    rst_n <= '0';
    en_i  <= '1';
    set_div(0);
    cycles(5);
    if tick_o /= '0' then
      fail("reset: tick_o = 1 in reset");
    end if;
    if W > 2 then set_div(3); else set_div(TMAX_C); end if;
    rst_n <= '1';
    cycle;
    if tick_o /= '1' then
      fail("reset: no pulse in the first enabled cycle");
    end if;

    -- spacing
    en_i <= '1';
    for k in SPACING_C'range loop
      if SPACING_C(k) <= TMAX_C then
        set_div(SPACING_C(k));
        wait_pulse(TMAX_C + 2, "spacing flush");
        for j in 1 to 3 loop
          wait_pulse(SPACING_C(k) + 2, "spacing");
          if SPACING_C(k) = 0 then
            check_gap(1, "spacing N = 0");
          else
            check_gap(SPACING_C(k), "spacing N = " & integer'image(SPACING_C(k)));
          end if;
        end loop;
      end if;
    end loop;

    -- change: div_i changed mid-count (needs W >= 4)
    if W >= 4 then
      for r in 0 to 1 loop
        if r = 0 then a := 10; b := 4; else a := 4; b := 10; end if;
        en_i <= '1';
        set_div(a);
        wait_pulse(TMAX_C + 2, "change flush");
        wait_pulse(a + 2, "change settle");
        cycles(2);
        set_div(b);
        wait_pulse(a + 2, "change old");
        check_gap(a, "change: running interval");
        if last_gap < a and last_gap < b then
          fail("change: gap shorter than both periods");
        end if;
        wait_pulse(b + 2, "change new");
        check_gap(b, "change: next interval");
      end loop;
    end if;

    -- enable: random enable pattern; gaps in enabled cycles stay N
    if W >= 3 then n := 5; else n := TMAX_C; end if;
    set_div(n);
    en_i <= '1';
    wait_pulse(TMAX_C + 2, "enable flush");
    for j in 0 to 39 loop
      loop
        xs32;
        en_i <= rng(0) or rng(1);
        cycle;
        exit when tick_o = '1';
      end loop;
      if j > 0 then
        check_gap(n, "enable");
      end if;
    end loop;
    en_i <= '0';
    cycles(3 * n + 3);
    en_i <= '1';

    -- reset_mid
    if W >= 4 then n := 9; else n := TMAX_C; end if;
    set_div(n);
    en_i <= '1';
    wait_pulse(TMAX_C + 2, "reset_mid flush");
    cycles(3);
    rst_n <= '0';
    cycles(2);
    rst_n <= '1';
    cycle;
    if tick_o /= '1' then
      fail("reset_mid: no pulse in the first enabled cycle");
    end if;
    wait_pulse(n + 2, "reset_mid next");
    check_gap(n, "reset_mid");

    -- random
    for i in 1 to 20000 loop
      xs32;
      if rng(3 downto 0) = 0 then
        if rng(4) = '1' then
          set_div(to_integer(rng(7 downto 5)) mod (TMAX_C + 1));
        else
          set_div(to_integer(rng(13 downto 8)) mod (TMAX_C + 1));
        end if;
      end if;
      if rng(18 downto 16) /= 0 then en_i <= '1'; else en_i <= '0'; end if;
      if rng(31 downto 20) = 0 then rst_n <= '0'; else rst_n <= '1'; end if;
      cycle;
    end loop;
    rst_n <= '1';
    cycles(4);

    if errors = 0 and checks > 1000 then
      report "PASS tb_claude_clk_en_div: W = " & integer'image(W) & ", " &
             integer'image(checks) & " cycles checked, " & integer'image(npulse) & " pulses";
    else
      report "FAIL tb_claude_clk_en_div: W = " & integer'image(W) & ", " &
             integer'image(errors) & " error(s), " & integer'image(checks) &
             " cycles checked" severity error;
    end if;
    done <= true;
    wait;
  end process p_main;

end architecture sim;
