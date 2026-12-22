-- tb_claude_clk_en_tick.vhd - pure-VHDL bench for claude_clk_en_tick (.agents/IP_SPEC_clk.md).
-- VHDL-2008 twin of tb_claude_clk_en_tick.sv: same model, tests and xorshift32.
--
-- One procedure per clock cycle: inputs set before the rising edge; at the rising edge the
-- model (microsecond accumulator at 1e6 / CLK_HZ, reduced with the bench's own gcd, and the
-- millisecond count) advances; at the falling edge tick_us_o / tick_ms_o must equal it,
-- tick_ms_o only with tick_us_o, 1000 tick_us_o between two tick_ms_o, every microsecond
-- gap floor or ceil of CLK_HZ / 1e6 enabled cycles. Tests: reset, window (CLK_HZ a multiple
-- of 1 kHz: CLK_HZ / 1000 enabled cycles hold 1000 tick_us_o and one tick_ms_o; two windows
-- up to 100 MHz, one above; else two milliseconds under the checks), enable (up to
-- 100 MHz), reset_mid, random.
-- Reports "PASS tb_claude_clk_en_tick: ..." or "FAIL ...".

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_claude_clk_en_tick is
  generic (
    CLK_HZ : positive := 100000000
  );
end entity tb_claude_clk_en_tick;

architecture sim of tb_claude_clk_en_tick is

  function gcd(a0 : natural; b0 : natural) return natural is
    variable a : natural := a0;
    variable b : natural := b0;
    variable t : natural;
  begin
    while b /= 0 loop
      t := a mod b;
      a := b;
      b := t;
    end loop;
    return a;
  end function gcd;

  constant G_C   : positive := gcd(CLK_HZ, 1000000);
  constant NUM_C : positive := 1000000 / G_C;
  constant DEN_C : positive := CLK_HZ / G_C;
  constant LO_C  : natural  := DEN_C / NUM_C;
  constant HI_C  : natural  := (DEN_C - 1) / NUM_C + 1;   -- ceil, without overflow

  signal clk       : std_ulogic := '0';
  signal rst_n     : std_ulogic := '0';
  signal en_i      : std_ulogic := '0';
  signal tick_us_o : std_ulogic;
  signal tick_ms_o : std_ulogic;
  signal done      : boolean := false;

begin

  clk <= not clk after 5 ns when not done;

  u_dut : entity work.claude_clk_en_tick
    generic map (
      CLK_HZ => CLK_HZ
    )
    port map (
      clk       => clk,
      rst_n     => rst_n,
      en_i      => en_i,
      tick_us_o => tick_us_o,
      tick_ms_o => tick_ms_o
    );

  p_main : process is
    variable rng      : unsigned(31 downto 0) := x"C0FFEE11";
    variable m_acc    : natural := 0;       -- < DEN_C; acc + NUM_C < 2^31
    variable m_ms     : natural := 0;
    variable m_us     : std_ulogic := '0';
    variable m_msp    : std_ulogic := '0';
    variable en_cnt   : natural := 0;
    variable last_en  : natural := 0;
    variable n_us     : natural := 0;
    variable n_ms     : natural := 0;
    variable us_in_ms : natural := 0;
    variable ms_seen  : boolean := false;
    variable us_seen  : boolean := false;
    variable checks   : natural := 0;
    variable errors   : natural := 0;
    variable gap      : natural;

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

    -- One clock cycle: model at the rising edge, checks at the falling edge.
    procedure cycle is
    begin
      wait until rising_edge(clk);
      m_us  := '0';
      m_msp := '0';
      if rst_n /= '1' then
        m_acc := 0;
        m_ms  := 0;
      elsif en_i = '1' then
        en_cnt := en_cnt + 1;
        if m_acc >= DEN_C - NUM_C then          -- m_acc + NUM_C >= DEN_C
          m_acc := m_acc - (DEN_C - NUM_C);
          m_us  := '1';
          if m_ms = 999 then
            m_ms  := 0;
            m_msp := '1';
          else
            m_ms := m_ms + 1;
          end if;
        else
          m_acc := m_acc + NUM_C;
        end if;
      end if;
      wait until falling_edge(clk);
      checks := checks + 1;
      if tick_us_o /= m_us or tick_ms_o /= m_msp then
        fail("tick_us_o = " & std_ulogic'image(tick_us_o) & ", tick_ms_o = " &
             std_ulogic'image(tick_ms_o) & ", expected " & std_ulogic'image(m_us) & " " &
             std_ulogic'image(m_msp));
      end if;
      if rst_n /= '1' then
        ms_seen := false;
        us_seen := false;
      end if;
      if tick_ms_o = '1' and tick_us_o /= '1' then
        fail("tick_ms_o without tick_us_o");
      end if;
      if tick_us_o = '1' then
        gap := en_cnt - last_en;
        if us_seen and (gap < LO_C or gap > HI_C) then
          fail("microsecond gap " & integer'image(gap));
        end if;
        us_seen  := true;
        last_en  := en_cnt;
        n_us     := n_us + 1;
        us_in_ms := us_in_ms + 1;
      end if;
      if tick_ms_o = '1' then
        if ms_seen and us_in_ms /= 1000 then
          fail(integer'image(us_in_ms) & " tick_us_o between two tick_ms_o");
        end if;
        ms_seen  := true;
        us_in_ms := 0;
        n_ms     := n_ms + 1;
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

    procedure window(rnd_en : boolean; wins : natural) is
      variable u0, m0, de : natural;
      variable en_v       : std_ulogic := '1';
    begin
      en_i <= '1';
      do_reset;
      for k in 1 to wins loop
        u0 := n_us;
        m0 := n_ms;
        de := 0;
        while de < CLK_HZ / 1000 loop
          if rnd_en then
            xs32;
            if rng(1 downto 0) /= 0 then en_v := '1'; else en_v := '0'; end if;
            en_i <= en_v;
          end if;
          if en_v = '1' then
            de := de + 1;
          end if;
          cycle;
        end loop;
        if n_us - u0 /= 1000 or n_ms - m0 /= 1 then
          fail("window " & integer'image(k) & ": " & integer'image(n_us - u0) &
               " tick_us_o, " & integer'image(n_ms - m0) & " tick_ms_o");
        end if;
      end loop;
      en_i <= '1';
    end procedure window;

  begin
    wait until falling_edge(clk);

    -- reset
    rst_n <= '0';
    en_i  <= '1';
    cycles(4);
    if tick_us_o /= '0' or tick_ms_o /= '0' then
      fail("reset: a tick in reset");
    end if;
    rst_n <= '1';

    -- window / enable
    if CLK_HZ mod 1000 = 0 then
      if CLK_HZ <= 100000000 then
        window(false, 2);
        window(true, 1);
      else
        window(false, 1);
      end if;
    else
      en_i <= '1';
      cycles(CLK_HZ / 500);
    end if;

    -- reset_mid
    en_i <= '1';
    cycles(HI_C + 3);
    do_reset;
    cycles(3 * HI_C + 2);

    -- random
    for i in 1 to 20000 loop
      xs32;
      if rng(2 downto 0) /= 0 then en_i <= '1'; else en_i <= '0'; end if;
      if rng(31 downto 20) /= 0 then rst_n <= '1'; else rst_n <= '0'; end if;
      cycle;
    end loop;
    rst_n <= '1';
    cycles(4);

    if errors = 0 and n_ms > 0 and checks > 1000 then
      report "PASS tb_claude_clk_en_tick: CLK_HZ = " & integer'image(CLK_HZ) & " (" &
             integer'image(NUM_C) & " / " & integer'image(DEN_C) & "), " &
             integer'image(checks) & " cycles checked, " & integer'image(n_us) & " us, " &
             integer'image(n_ms) & " ms ticks";
    else
      report "FAIL tb_claude_clk_en_tick: CLK_HZ = " & integer'image(CLK_HZ) & ", " &
             integer'image(errors) & " error(s), " & integer'image(checks) &
             " cycles checked" severity error;
    end if;
    done <= true;
    wait;
  end process p_main;

end architecture sim;
