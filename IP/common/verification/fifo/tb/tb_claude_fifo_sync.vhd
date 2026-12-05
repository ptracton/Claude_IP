-- tb_claude_fifo_sync.vhd - pure-VHDL bench for claude_fifo_sync (.agents/IP_SPEC_fifo.md).
-- VHDL-2008 twin of tb_claude_fifo_sync.sv: same reference model, tests and xorshift32.
--
-- One procedure per clock cycle: drive the inputs at the rising edge, then at the falling
-- edge check every output against the model (state after that rising edge) and advance the
-- model by the next rising edge with the inputs just applied. Checked: count, full, empty
-- (FWFT 0: count = 0; FWFT 1: rd_data valid, bounded prefetch latency), almost_*,
-- overflow / underflow, rd_data (FWFT 0: entry popped RL edges earlier, held; FWFT 1: head
-- or 0), ecc_corr / ecc_uncorr pulses, ignored inputs (random test / scan pins, ecc_inj
-- without ECC). Tests: fill_drain, overflow_underflow, simul_full, simul_empty, full_rate,
-- thresholds, latency, ecc, clr_mid, reset_mid, random (3 seeds x 3 traffic mixes).
-- Reports "PASS tb_claude_fifo_sync: ..." or "FAIL ...".

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_claude_fifo_sync is
  generic (
    W         : positive := 16;
    DEPTH     : positive := 16;
    FWFT      : natural  := 0;
    MEM_STYLE : natural  := 0;
    TECH      : natural  := 0;
    ECC_EN    : natural  := 0
  );
end entity tb_claude_fifo_sync;

architecture sim of tb_claude_fifo_sync is

  function clog2(n : positive) return natural is
    variable r : natural := 0;
  begin
    while 2 ** r < n loop
      r := r + 1;
    end loop;
    return r;
  end function clog2;

  constant CW_C     : positive := clog2(DEPTH + 1);
  constant RL_C     : positive := 1 + ECC_EN;
  constant DIRECT_C : boolean  := MEM_STYLE = 0 and ECC_EN = 0;
  constant PREF_C   : boolean  := FWFT /= 0 and not DIRECT_C;
  constant WLAT_C   : positive := 2 + RL_C;  -- prefetch value; direct paths use 1 (below)
  constant QMAX_C   : positive := DEPTH + 1;

  function wlat return positive is
  begin
    if PREF_C then
      return WLAT_C;
    end if;
    return 1;
  end function wlat;

  function full_rate_ok return boolean is
  begin
    if PREF_C then
      return DEPTH >= RL_C + 3;
    end if;
    return DEPTH >= 2;
  end function full_rate_ok;

  signal clk          : std_ulogic := '0';
  signal rst_n        : std_ulogic := '0';
  signal clr          : std_ulogic := '0';
  signal wr_en        : std_ulogic := '0';
  signal wr_data      : std_ulogic_vector(W - 1 downto 0) := (others => '0');
  signal full         : std_ulogic;
  signal rd_en        : std_ulogic := '0';
  signal rd_data      : std_ulogic_vector(W - 1 downto 0);
  signal empty        : std_ulogic;
  signal count        : std_ulogic_vector(CW_C - 1 downto 0);
  signal af_thresh    : std_ulogic_vector(CW_C - 1 downto 0);
  signal ae_thresh    : std_ulogic_vector(CW_C - 1 downto 0);
  signal almost_full  : std_ulogic;
  signal almost_empty : std_ulogic;
  signal overflow     : std_ulogic;
  signal underflow    : std_ulogic;
  signal ecc_inj      : std_ulogic_vector(1 downto 0) := "00";
  signal ecc_corr     : std_ulogic;
  signal ecc_uncorr   : std_ulogic;
  signal test_mode_i  : std_ulogic := '0';
  signal scan_en_i    : std_ulogic := '0';
  signal done         : boolean := false;

begin

  clk <= not clk after 5 ns when not done;

  u_dut : entity work.claude_fifo_sync
    generic map (
      W         => W,
      DEPTH     => DEPTH,
      FWFT      => FWFT,
      MEM_STYLE => MEM_STYLE,
      TECH      => TECH,
      ECC_EN    => ECC_EN
    )
    port map (
      clk          => clk,
      rst_n        => rst_n,
      clr          => clr,
      wr_en        => wr_en,
      wr_data      => wr_data,
      full         => full,
      rd_en        => rd_en,
      rd_data      => rd_data,
      empty        => empty,
      count        => count,
      af_thresh    => af_thresh,
      ae_thresh    => ae_thresh,
      almost_full  => almost_full,
      almost_empty => almost_empty,
      overflow     => overflow,
      underflow    => underflow,
      ecc_inj      => ecc_inj,
      ecc_corr     => ecc_corr,
      ecc_uncorr   => ecc_uncorr,
      test_mode_i  => test_mode_i,
      scan_en_i    => scan_en_i
    );

  p_main : process
    type data_arr_t is array (0 to QMAX_C - 1) of std_ulogic_vector(W - 1 downto 0);
    type int_arr_t  is array (0 to QMAX_C - 1) of natural;
    type dl_data_t  is array (0 to 3) of std_ulogic_vector(W - 1 downto 0);
    type dl_int_t   is array (0 to 3) of natural;
    type dl_bool_t  is array (0 to 3) of boolean;

    variable rng      : unsigned(31 downto 0) := x"9E3779B9";
    variable errors   : natural := 0;
    variable tests    : natural := 0;
    variable n_push   : natural := 0;
    variable n_pop    : natural := 0;
    variable n_corr   : natural := 0;
    variable n_unc    : natural := 0;
    -- model
    variable q_data   : data_arr_t;
    variable q_ecc    : int_arr_t;
    variable q_head   : natural := 0;
    variable m_size   : natural := 0;
    variable m_ovf    : boolean := false;
    variable m_unf    : boolean := false;
    variable m_afull  : boolean := false;
    variable m_aempty : boolean := true;
    variable m_arm    : std_ulogic_vector(1 downto 0) := "00";
    variable dl_data  : dl_data_t;
    variable dl_ecc   : dl_int_t := (others => 0);
    variable dl_v     : dl_bool_t := (others => false);
    variable m_rd     : std_ulogic_vector(W - 1 downto 0) := (others => '0');
    variable m_pulse  : natural := 0;
    variable e_wait   : natural := 0;
    variable checking : boolean := false;
    variable p0       : natural;
    variable n        : natural;
    -- Next values of the other inputs: applied by cycle at the rising edge, with the rest.
    variable nx_af    : std_ulogic_vector(CW_C - 1 downto 0) :=
      std_ulogic_vector(to_unsigned(DEPTH - 1, CW_C));
    variable nx_ae    : std_ulogic_vector(CW_C - 1 downto 0) := std_ulogic_vector(to_unsigned(1, CW_C));
    variable nx_inj   : std_ulogic_vector(1 downto 0) := "00";
    variable nx_tm    : std_ulogic := '0';
    variable nx_se    : std_ulogic := '0';

    procedure xs32 is
    begin
      rng := rng xor shift_left(rng, 13);
      rng := rng xor shift_right(rng, 17);
      rng := rng xor shift_left(rng, 5);
    end procedure xs32;

    impure function rnd_word return std_ulogic_vector is
      variable d  : std_ulogic_vector(W - 1 downto 0);
      variable bb : natural := 0;
    begin
      while bb < W loop
        xs32;
        for i in 0 to 31 loop
          if bb + i < W then
            d(bb + i) := rng(i);
          end if;
        end loop;
        bb := bb + 32;
      end loop;
      return d;
    end function rnd_word;

    procedure fail(what : string) is
    begin
      errors := errors + 1;
      if errors <= 12 then
        report "FAIL [tb] " & what severity error;
      end if;
    end procedure fail;

    impure function q_at(i : natural) return std_ulogic_vector is
    begin
      return q_data((q_head + i) mod QMAX_C);
    end function q_at;

    procedure model_reset is
    begin
      q_head  := 0;
      m_size  := 0;
      m_ovf   := false;
      m_unf   := false;
      m_arm   := "00";
      m_rd    := (others => '0');
      m_pulse := 0;
      dl_v    := (others => false);
      e_wait  := 0;
    end procedure model_reset;

    procedure check_outputs is
    begin
      if unsigned(count) /= m_size then
        fail("count " & integer'image(to_integer(unsigned(count))) & ", model " &
             integer'image(m_size));
      end if;
      if (full = '1') /= (m_size = DEPTH) then fail("full"); end if;
      if (almost_full = '1') /= m_afull then fail("almost_full"); end if;
      if (almost_empty = '1') /= m_aempty then fail("almost_empty"); end if;
      if (overflow = '1') /= m_ovf then fail("overflow"); end if;
      if (underflow = '1') /= m_unf then fail("underflow"); end if;
      if FWFT = 0 then
        if (empty = '1') /= (m_size = 0) then fail("empty"); end if;
        if rd_data /= m_rd then fail("rd_data differs from the model"); end if;
      else
        if empty = '0' then
          if m_size = 0 then
            fail("not empty, but the model holds nothing");
          elsif rd_data /= q_at(0) then
            fail("head differs from the model");
          end if;
        elsif rd_data /= (rd_data'range => '0') then
          fail("rd_data not 0 while empty");
        end if;
        if empty = '1' and m_size > 0 then
          e_wait := e_wait + 1;
          if e_wait > wlat then fail("entry not visible in time"); end if;
        else
          e_wait := 0;
        end if;
      end if;
      if (ecc_corr = '1') /= (m_pulse = 1) then fail("ecc_corr"); end if;
      if (ecc_uncorr = '1') /= (m_pulse = 2) then fail("ecc_uncorr"); end if;
      if ecc_corr = '1' then n_corr := n_corr + 1; end if;
      if ecc_uncorr = '1' then n_unc := n_unc + 1; end if;
    end procedure check_outputs;

    -- Advance the model by the next rising edge with the inputs now applied.
    procedure model_edge is
      variable wr_acc, rd_acc : boolean;
      variable wd             : std_ulogic_vector(W - 1 downto 0);
      variable cls            : natural;
    begin
      m_pulse := 0;
      if clr = '1' then
        model_reset;
      else
        wr_acc := wr_en = '1' and m_size /= DEPTH;
        rd_acc := rd_en = '1' and empty = '0';
        if rd_acc and m_size = 0 then
          fail("pop accepted while the model holds nothing");
          rd_acc := false;
        end if;
        if wr_en = '1' and full = '1' then m_ovf := true; end if;
        if rd_en = '1' and empty = '1' then m_unf := true; end if;
        if rd_acc then
          n_pop := n_pop + 1;
          if FWFT = 0 then
            dl_data(RL_C - 1) := q_at(0);
            dl_ecc(RL_C - 1)  := q_ecc(q_head);
            dl_v(RL_C - 1)    := true;
          elsif ECC_EN /= 0 then
            m_pulse := q_ecc(q_head);
          end if;
          q_head := (q_head + 1) mod QMAX_C;
          m_size := m_size - 1;
        end if;
        if FWFT = 0 then
          if dl_v(0) then
            m_rd := dl_data(0);
            if ECC_EN /= 0 then
              m_pulse := dl_ecc(0);
            end if;
          end if;
          for i in 0 to 2 loop
            dl_data(i) := dl_data(i + 1);
            dl_ecc(i)  := dl_ecc(i + 1);
            dl_v(i)    := dl_v(i + 1);
          end loop;
          dl_v(3) := false;
        end if;
        if wr_acc then
          n_push := n_push + 1;
          wd  := wr_data;
          cls := 0;
          if ECC_EN /= 0 then
            if m_arm(1) = '1' then
              cls := 2;
              wd(0) := not wd(0);
              if W >= 2 then
                wd(1) := not wd(1);
              end if;
            elsif m_arm(0) = '1' then
              cls := 1;
            end if;
            m_arm := "00";
          end if;
          q_data((q_head + m_size) mod QMAX_C) := wd;
          q_ecc((q_head + m_size) mod QMAX_C)  := cls;
          m_size := m_size + 1;
        end if;
        if ECC_EN /= 0 then
          m_arm := m_arm or ecc_inj;
        end if;
      end if;
      m_afull  := m_size >= to_integer(unsigned(af_thresh));
      m_aempty := m_size <= to_integer(unsigned(ae_thresh));
    end procedure model_edge;

    -- One clock cycle with the given inputs (other inputs keep their values).
    procedure cycle(w_en, r_en, c : std_ulogic; d : std_ulogic_vector) is
      variable x : unsigned(31 downto 0);
    begin
      wait until rising_edge(clk);
      wr_en       <= w_en;
      rd_en       <= r_en;
      clr         <= c;
      wr_data     <= d;
      af_thresh   <= nx_af;
      ae_thresh   <= nx_ae;
      ecc_inj     <= nx_inj;
      test_mode_i <= nx_tm;
      scan_en_i   <= nx_se;
      wait until falling_edge(clk);
      if checking then
        if rst_n = '1' then
          check_outputs;
        end if;
      end if;
      if rst_n = '1' then
        model_edge;
        checking := true;
      else
        model_reset;
        m_afull  := unsigned(af_thresh) = 0;
        m_aempty := true;
        checking := false;
      end if;
    end procedure cycle;

    procedure idle(k : natural) is
    begin
      for i in 1 to k loop
        cycle('0', '0', '0', wr_data);
      end loop;
    end procedure idle;

    procedure traffic(pw, pr : natural) is
      variable we, re : std_ulogic;
    begin
      xs32;
      if to_integer(rng mod 100) < pw then we := '1'; else we := '0'; end if;
      xs32;
      if to_integer(rng mod 100) < pr then re := '1'; else re := '0'; end if;
      xs32;
      nx_tm := rng(0);
      nx_se := rng(1);
      if ECC_EN = 0 then
        nx_inj := std_ulogic_vector(rng(3 downto 2));
      elsif rng(11 downto 4) = 0 then
        nx_inj := "01";
      elsif rng(11 downto 4) = 1 then
        nx_inj := "10";
      else
        nx_inj := "00";
      end if;
      cycle(we, re, '0', rnd_word);
    end procedure traffic;

    procedure drain is
      variable guard : natural := 0;
    begin
      nx_inj := "00";
      loop
        cycle('0', '1', '0', wr_data);
        guard := guard + 1;
        exit when (m_size = 0 and empty = '1') or guard >= 4 * DEPTH + 20;
      end loop;
      idle(RL_C + 2);
      if m_size /= 0 then
        fail("drain did not empty the FIFO");
      end if;
    end procedure drain;

    procedure do_reset(k : natural) is
    begin
      wait until rising_edge(clk);
      rst_n <= '0';
      for i in 1 to k loop
        cycle('0', '0', '0', wr_data);
      end loop;
      wait until rising_edge(clk);
      rst_n <= '1';
      wait until falling_edge(clk);   -- still in reset until the next rising edge
      if unsigned(count) /= 0 or full /= '0' or empty /= '1' or overflow /= '0' or
         underflow /= '0' or rd_data /= (rd_data'range => '0') or almost_empty /= '1' or
         ecc_corr /= '0' or ecc_uncorr /= '0' then
        fail("outputs not at their reset values");
      end if;
      model_reset;
      m_afull  := unsigned(af_thresh) = 0;
      m_aempty := true;
      model_edge;                     -- the first edge out of reset (inputs idle)
      checking := true;
    end procedure do_reset;

  begin
    nx_af := std_ulogic_vector(to_unsigned(DEPTH - 1, CW_C));
    nx_ae := std_ulogic_vector(to_unsigned(1, CW_C));
    af_thresh <= nx_af;
    ae_thresh <= nx_ae;
    do_reset(4);

    -- fill_drain
    tests := tests + 1;
    for i in 1 to DEPTH + 3 loop
      cycle('1', '0', '0', rnd_word);
    end loop;
    idle(2);
    if m_size /= DEPTH or full /= '1' then fail("fill_drain: not full"); end if;
    drain;

    -- overflow_underflow
    tests := tests + 1;
    cycle('0', '1', '0', wr_data);
    idle(2);
    if underflow /= '1' then fail("underflow not set"); end if;
    cycle('0', '0', '1', wr_data);
    idle(2);
    if underflow /= '0' then fail("clr did not clear underflow"); end if;
    for i in 0 to DEPTH loop
      cycle('1', '0', '0', std_ulogic_vector(to_unsigned(i mod 2 ** (W mod 31 + 1), W)));
    end loop;
    idle(2);
    if overflow /= '1' then fail("overflow not set"); end if;
    drain;
    cycle('0', '0', '1', wr_data);
    idle(1);

    -- simul_full
    tests := tests + 1;
    for i in 1 to DEPTH loop
      cycle('1', '0', '0', rnd_word);
    end loop;
    idle(RL_C + 2);
    cycle('1', '1', '0', (W - 1 downto 0 => '1'));
    idle(1);
    drain;
    cycle('0', '0', '1', wr_data);
    idle(1);

    -- simul_empty
    tests := tests + 1;
    cycle('1', '1', '0', rnd_word);
    idle(RL_C + 2);
    if m_size /= 1 then fail("simul_empty: the write was not taken alone"); end if;
    drain;
    cycle('0', '0', '1', wr_data);
    idle(1);

    -- full_rate
    tests := tests + 1;
    for i in 1 to DEPTH - 1 loop
      cycle('1', '0', '0', rnd_word);
    end loop;
    idle(RL_C + 3);
    for i in 0 to 199 loop
      cycle('1', '1', '0', rnd_word);
      -- The model has already advanced to the next edge: after cycle 19 it holds the
      -- pops up to edge 20, so pops of edges 21 .. 200 are counted (180 cycles).
      if i = 19 then
        p0 := n_pop;
      end if;
    end loop;
    cycle('0', '0', '0', wr_data);
    if full_rate_ok and n_pop - p0 /= 180 then
      fail("full_rate: " & integer'image(n_pop - p0) & " pops in 180 cycles");
    end if;
    drain;

    -- thresholds
    tests := tests + 1;
    for t in 0 to DEPTH loop
      exit when t >= 40;
      nx_af := std_ulogic_vector(to_unsigned(t, CW_C));
      nx_ae := std_ulogic_vector(to_unsigned(DEPTH - t, CW_C));
      cycle('1', '0', '0', rnd_word);
    end loop;
    idle(2);
    drain;
    nx_af := std_ulogic_vector(to_unsigned(DEPTH - 1, CW_C));
    nx_ae := std_ulogic_vector(to_unsigned(1, CW_C));
    idle(2);

    -- latency: a write into an empty FIFO is first sampled as not empty WLAT edges later
    tests := tests + 1;
    cycle('0', '0', '1', wr_data);
    idle(RL_C + 2);
    cycle('1', '0', '0', rnd_word);    -- taken at the next rising edge (edge n)
    cycle('0', '0', '0', wr_data);     -- falling edge after edge n
    n := 1;
    while empty = '1' and n < 10 loop
      cycle('0', '0', '0', wr_data);
      n := n + 1;
    end loop;
    if n /= wlat then
      fail("latency: empty sampled low " & integer'image(n) & " edges after the write, spec " &
           integer'image(wlat));
    end if;
    drain;

    -- ecc
    tests := tests + 1;
    if ECC_EN /= 0 then
      for k in 0 to 5 loop
        if k mod 2 = 1 then nx_inj := "10"; else nx_inj := "01"; end if;
        cycle('0', '0', '0', wr_data);
        nx_inj := "00";
        cycle('1', '0', '0', rnd_word);
        cycle('0', '0', '0', wr_data);
      end loop;
      drain;
    end if;

    -- clr_mid
    tests := tests + 1;
    for i in 0 to DEPTH / 2 loop
      traffic(90, 10);
    end loop;
    cycle('1', '1', '1', wr_data);     -- clr: write and read ignored
    idle(RL_C + 3);
    if m_size /= 0 or empty /= '1' then fail("clr_mid: not empty after clr"); end if;

    -- reset_mid
    tests := tests + 1;
    for i in 1 to DEPTH loop
      traffic(90, 20);
    end loop;
    do_reset(3);

    -- random
    for s in 0 to 2 loop
      rng := x"13579BDF" + resize(to_unsigned(s, 32) * x"01010101", 32);  -- as SV: 32-bit
      for mix in 0 to 2 loop
        tests := tests + 1;
        for i in 1 to 1500 loop
          case mix is
            when 0      => traffic(50, 50);
            when 1      => traffic(80, 30);
            when others => traffic(30, 80);
          end case;
          if i mod 397 = 396 then
            xs32;
            nx_af := std_ulogic_vector(to_unsigned(to_integer(rng mod (DEPTH + 1)), CW_C));
            nx_ae := std_ulogic_vector(to_unsigned(to_integer(shift_right(rng, 8) mod
                                                                  (DEPTH + 1)), CW_C));
          end if;
        end loop;
        idle(1);
        drain;
      end loop;
    end loop;
    idle(4);

    report "[fifo] W=" & integer'image(W) & " DEPTH=" & integer'image(DEPTH) & " FWFT=" &
           integer'image(FWFT) & " MEM_STYLE=" & integer'image(MEM_STYLE) & " ECC_EN=" &
           integer'image(ECC_EN) & ": " & integer'image(n_push) & " pushes, " &
           integer'image(n_pop) & " pops, " & integer'image(tests) & " tests, ecc corr " &
           integer'image(n_corr) & " uncorr " & integer'image(n_unc);
    if ECC_EN /= 0 and (n_corr = 0 or n_unc = 0) then
      fail("ECC events not exercised");
    end if;
    if errors = 0 then
      report "PASS tb_claude_fifo_sync: W=" & integer'image(W) & " DEPTH=" &
             integer'image(DEPTH) & " FWFT=" & integer'image(FWFT) & " MEM_STYLE=" &
             integer'image(MEM_STYLE) & " ECC_EN=" & integer'image(ECC_EN);
    else
      report "FAIL tb_claude_fifo_sync: " & integer'image(errors) & " errors" severity error;
    end if;
    done <= true;
    wait;
  end process p_main;

end architecture sim;
