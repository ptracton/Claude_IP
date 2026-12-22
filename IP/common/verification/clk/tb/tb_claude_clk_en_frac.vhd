-- tb_claude_clk_en_frac.vhd - pure-VHDL bench for claude_clk_en_frac (.agents/IP_SPEC_clk.md).
-- VHDL-2008 twin of tb_claude_clk_en_frac.sv: same model, tests and xorshift32.
--
-- One procedure per clock cycle: the inputs are set before the rising edge; at the rising
-- edge the spec's accumulator model advances with them (acc += num; acc >= den: acc -= den
-- and pulse; num = 0: hold; num >= den: pulse, acc = 0); at the falling edge tick_o must
-- equal the model. Tests: reset, edge (num = 0, num = den, num > den, den = 0), rate (every
-- window of den enabled cycles holds exactly num pulses, every gap floor / ceil of den / num;
-- 1/2, 1/3, 2/3, 3/7, 2/9, 5/6, 1/max, 4608 / 125000, random pairs), enable, den_drop,
-- random. Reports "PASS tb_claude_clk_en_frac: ..." or "FAIL ...".

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_claude_clk_en_frac is
  generic (
    W : positive := 32
  );
end entity tb_claude_clk_en_frac;

architecture sim of tb_claude_clk_en_frac is

  -- min(2^W - 1, cap)
  function vmax_f(w_c : positive; cap : natural) return natural is
  begin
    if w_c >= 30 then
      return cap;
    elsif 2 ** w_c - 1 > cap then
      return cap;
    end if;
    return 2 ** w_c - 1;
  end function vmax_f;

  constant V65K_C : natural := vmax_f(W, 65535);  -- 1/max pair
  constant DLIM_C : natural := vmax_f(W, 2000);   -- random den bound

  signal clk    : std_ulogic := '0';
  signal rst_n  : std_ulogic := '0';
  signal en_i   : std_ulogic := '0';
  signal num_i  : std_ulogic_vector(W - 1 downto 0) := (others => '0');
  signal den_i  : std_ulogic_vector(W - 1 downto 0) := (others => '0');
  signal tick_o : std_ulogic;
  signal done   : boolean := false;

begin

  clk <= not clk after 5 ns when not done;

  u_dut : entity work.claude_clk_en_frac
    generic map (
      W => W
    )
    port map (
      clk    => clk,
      rst_n  => rst_n,
      en_i   => en_i,
      num_i  => num_i,
      den_i  => den_i,
      tick_o => tick_o
    );

  p_main : process is
    variable rng      : unsigned(31 downto 0) := x"12345678";
    variable m_acc    : unsigned(W downto 0) := (others => '0');  -- accumulator
    variable m_tick   : std_ulogic := '0';
    variable en_cnt   : natural := 0;
    variable last_en  : natural := 0;
    variable last_gap : natural := 0;
    variable npulse   : natural := 0;
    variable checks   : natural := 0;
    variable errors   : natural := 0;
    variable p0, n, d : natural;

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

    procedure set_nd(nv : natural; dv : natural) is
    begin
      num_i <= std_ulogic_vector(to_unsigned(nv, W));
      den_i <= std_ulogic_vector(to_unsigned(dv, W));
    end procedure set_nd;

    -- One clock cycle: model at the rising edge, check at the falling edge.
    procedure cycle is
      variable nu, du : unsigned(W downto 0);
    begin
      wait until rising_edge(clk);
      nu := '0' & unsigned(num_i);
      du := '0' & unsigned(den_i);
      if rst_n /= '1' then
        m_acc  := (others => '0');
        m_tick := '0';
      elsif en_i = '1' then
        en_cnt := en_cnt + 1;
        if nu = 0 then
          m_tick := '0';
        elsif nu >= du then
          m_acc  := (others => '0');
          m_tick := '1';
        elsif m_acc + nu >= du then
          m_acc  := m_acc + nu - du;
          m_tick := '1';
        else
          m_acc  := m_acc + nu;
          m_tick := '0';
        end if;
      else
        m_tick := '0';
      end if;
      wait until falling_edge(clk);
      checks := checks + 1;
      if tick_o /= m_tick then
        fail("tick_o = " & std_ulogic'image(tick_o) & ", expected " & std_ulogic'image(m_tick));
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

    procedure do_reset is
    begin
      rst_n <= '0';
      cycles(2);
      rst_n <= '1';
    end procedure do_reset;

    -- Fixed num / den from reset: `wins` windows of den enabled cycles, each with exactly
    -- num pulses; every gap floor or ceil of den / num.
    procedure rate(nv : natural; dv : natural; wins : natural; rnd_en : boolean) is
      variable lo, hi, q0, de : natural;
      variable first          : boolean := true;
      variable en_v           : std_ulogic := '1';
    begin
      lo := dv / nv;
      hi := (dv + nv - 1) / nv;
      set_nd(nv, dv);
      en_i <= '1';
      do_reset;
      for win in 1 to wins loop
        q0 := npulse;
        de := 0;
        while de < dv loop
          if rnd_en then
            xs32;
            if rng(1 downto 0) /= 0 then en_v := '1'; else en_v := '0'; end if;
            en_i <= en_v;
          end if;
          if en_v = '1' then
            de := de + 1;
          end if;
          cycle;
          if tick_o = '1' then
            if not first and (last_gap < lo or last_gap > hi) then
              fail("rate " & integer'image(nv) & "/" & integer'image(dv) & ": gap " &
                   integer'image(last_gap));
            end if;
            first := false;
          end if;
        end loop;
        if npulse - q0 /= nv then
          fail("rate " & integer'image(nv) & "/" & integer'image(dv) & ": " &
               integer'image(npulse - q0) & " pulses in a window");
        end if;
      end loop;
      en_i <= '1';
    end procedure rate;

  begin
    wait until falling_edge(clk);

    -- reset
    rst_n <= '0';
    en_i  <= '1';
    set_nd(1, 1);
    cycles(4);
    if tick_o /= '0' then
      fail("reset: tick_o = 1 in reset");
    end if;
    rst_n <= '1';
    cycle;
    if tick_o /= '1' then
      fail("reset: num = den = 1: no pulse in the first enabled cycle");
    end if;

    -- edge: num = 0: no pulse; num = den, num > den, den = 0: every cycle
    set_nd(0, 3);
    do_reset;
    p0 := npulse;
    cycles(50);
    if npulse /= p0 then
      fail("edge: num = 0 pulsed");
    end if;
    for k in 0 to 2 loop
      case k is
        when 0      => set_nd(3, 3);
        when 1      => set_nd(3, 2);
        when others => set_nd(1, 0);
      end case;
      do_reset;
      cycle;
      p0 := npulse;
      cycles(50);
      if npulse /= p0 + 50 then
        fail("edge " & integer'image(k) & ": " & integer'image(npulse - p0) &
             " pulses in 50 cycles");
      end if;
    end loop;

    -- rate
    rate(1, 2, 3, false);
    rate(1, 3, 3, false);
    rate(2, 3, 3, false);
    if W >= 3 then
      rate(3, 7, 4, false);
    end if;
    if W >= 4 then
      rate(2, 9, 4, false);
      rate(5, 6, 4, false);
    end if;
    rate(1, V65K_C, 2, false);
    if W >= 17 then
      rate(4608, 125000, 2, false);
    end if;
    for i in 1 to 30 loop
      xs32;
      d := 2 + to_integer(rng(15 downto 0)) mod (DLIM_C - 1);
      xs32;
      n := 1 + to_integer(rng(15 downto 0)) mod (d - 1);
      rate(n, d, 2, false);
    end loop;

    -- enable
    if W >= 4 then
      rate(3, 10, 3, true);
      rate(7, 9, 3, true);
    else
      rate(1, 3, 3, true);
    end if;

    -- den_drop: the accumulator climbs at 1/d0; den lowered below it drains one per cycle
    if W >= 8 then d := 200; else d := 2 ** W - 1; end if;
    set_nd(1, d);
    do_reset;
    cycles(d - 2);
    set_nd(1, 2);
    cycles(d + 4);
    p0 := npulse;
    cycles(20);
    if npulse /= p0 + 10 then
      fail("den_drop: " & integer'image(npulse - p0) & " pulses in 20 cycles at 1/2");
    end if;

    -- random
    for i in 1 to 20000 loop
      xs32;
      if rng(4 downto 0) = 0 then
        num_i <= std_ulogic_vector(resize(rng(12 downto 5), W));
        xs32;
        den_i <= std_ulogic_vector(resize(rng(9 downto 0), W));
        xs32;
      end if;
      if rng(22 downto 20) /= 0 then en_i <= '1'; else en_i <= '0'; end if;
      if rng(31 downto 23) /= 0 then rst_n <= '1'; else rst_n <= '0'; end if;
      cycle;
    end loop;
    rst_n <= '1';
    cycles(4);

    if errors = 0 and checks > 1000 then
      report "PASS tb_claude_clk_en_frac: W = " & integer'image(W) & ", " &
             integer'image(checks) & " cycles checked, " & integer'image(npulse) & " pulses";
    else
      report "FAIL tb_claude_clk_en_frac: W = " & integer'image(W) & ", " &
             integer'image(errors) & " error(s), " & integer'image(checks) &
             " cycles checked" severity error;
    end if;
    done <= true;
    wait;
  end process p_main;

end architecture sim;
