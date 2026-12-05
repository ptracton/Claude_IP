-- tb_claude_ecc.vhd - pure-VHDL bench for claude_ecc_enc / claude_ecc_dec
-- (.agents/IP_SPEC_ecc.md). VHDL-2008 twin of tb_claude_ecc.sv: same tests, same
-- xorshift32 sequence.
--
--   clean, single (every codeword bit, 4 words), double (all pairs for K <= 32, else
--   600 random pairs), zero, sram_equiv (K <= 128: outputs equal sram_ecc_enc /
--   sram_ecc_dec), golden (generic GOLDEN = claude_ecc.py vector file).
-- Reports "PASS tb_claude_ecc: K=<k>" or "FAIL ...".

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.claude_ecc_pkg.all;

entity tb_claude_ecc is
  generic (
    K      : positive := 32;  -- data bits
    GOLDEN : string   := ""   -- claude_ecc.py vector file ("" = none)
  );
end entity tb_claude_ecc;

architecture sim of tb_claude_ecc is

  constant CB_C      : natural := ecc_check_bits(K);
  constant N_C       : natural := K + CB_C;
  constant SRAM_EQ_C : boolean := K <= 128;

  signal data       : std_ulogic_vector(K - 1 downto 0)   := (others => '0');
  signal err        : std_ulogic_vector(N_C - 1 downto 0) := (others => '0');
  signal code       : std_ulogic_vector(N_C - 1 downto 0);
  signal code_bad   : std_ulogic_vector(N_C - 1 downto 0);
  signal dec_data   : std_ulogic_vector(K - 1 downto 0);
  signal dec_single : std_ulogic;
  signal dec_double : std_ulogic;
  signal ref_code   : std_ulogic_vector(N_C - 1 downto 0);
  signal ref_data   : std_ulogic_vector(K - 1 downto 0);
  signal ref_single : std_ulogic;
  signal ref_double : std_ulogic;

begin

  code_bad <= code xor err;

  u_enc : entity work.claude_ecc_enc
    generic map (K => K)
    port map (data_i => data, code_o => code);

  u_dec : entity work.claude_ecc_dec
    generic map (K => K)
    port map (code_i => code_bad, data_o => dec_data, single_o => dec_single,
              double_o => dec_double);

  g_sram : if SRAM_EQ_C generate
    u_ref_enc : entity work.sram_ecc_enc
      generic map (K => K)
      port map (data_i => data, code_o => ref_code);
    u_ref_dec : entity work.sram_ecc_dec
      generic map (K => K)
      port map (code_i => code_bad, data_o => ref_data, single_o => ref_single,
                double_o => ref_double);
  end generate g_sram;

  g_no_sram : if not SRAM_EQ_C generate
    ref_code   <= code;
    ref_data   <= dec_data;
    ref_single <= dec_single;
    ref_double <= dec_double;
  end generate g_no_sram;

  p_main : process
    variable rng    : unsigned(31 downto 0) := x"12345678" xor to_unsigned(K, 32);
    variable errors : natural := 0;
    variable checks : natural := 0;
    variable tests  : natural := 0;
    variable d      : std_ulogic_vector(K - 1 downto 0);
    variable e      : std_ulogic_vector(N_C - 1 downto 0);
    variable a, b   : natural;

    procedure xs32 is
    begin
      rng := rng xor shift_left(rng, 13);
      rng := rng xor shift_right(rng, 17);
      rng := rng xor shift_left(rng, 5);
    end procedure xs32;

    procedure rand_data(variable v : out std_ulogic_vector(K - 1 downto 0)) is
      variable bb : natural := 0;
    begin
      while bb < K loop
        xs32;
        for i in 0 to 31 loop
          if bb + i < K then
            v(bb + i) := rng(i);
          end if;
        end loop;
        bb := bb + 32;
      end loop;
    end procedure rand_data;

    procedure rand_bit(variable p : out natural) is
    begin
      xs32;
      p := to_integer(rng mod to_unsigned(N_C, 32));
    end procedure rand_bit;

    procedure fail(what : string) is
    begin
      errors := errors + 1;
      if errors <= 10 then
        report "FAIL [tb] " & what severity error;
      end if;
    end procedure fail;

    -- Apply d / e, settle, check by expected weight (0 clean, 1 single, 2 double).
    procedure check(weight : natural) is
    begin
      data <= d;
      err  <= e;
      wait for 1 ns;
      checks := checks + 1;
      if weight = 0 then
        if dec_data /= d or dec_single /= '0' or dec_double /= '0' then
          fail("clean decode");
        end if;
      elsif weight = 1 then
        if dec_data /= d or dec_single /= '1' or dec_double /= '0' then
          fail("single not corrected");
        end if;
      else
        if dec_data /= (d xor e(K - 1 downto 0)) or dec_single /= '0' or dec_double /= '1' then
          fail("double not flagged / data changed");
        end if;
      end if;
      if SRAM_EQ_C and (code /= ref_code or dec_data /= ref_data or
                        dec_single /= ref_single or dec_double /= ref_double) then
        fail("differs from sram_ecc_enc / sram_ecc_dec");
      end if;
    end procedure check;

    procedure t_golden is
      file     fh      : text;
      variable status  : file_open_status;
      variable l       : line;
      variable g_code  : std_ulogic_vector(N_C - 1 downto 0);
      variable g_data  : std_ulogic_vector(K - 1 downto 0);
      variable g_s     : integer;
      variable g_d     : integer;
      variable ok      : boolean;
      variable lines_n : natural := 0;
    begin
      tests := tests + 1;
      file_open(status, fh, GOLDEN, read_mode);
      if status /= open_ok then
        fail("cannot open golden file " & GOLDEN);
        return;
      end if;
      while not endfile(fh) loop
        readline(fh, l);
        if l'length > 2 and l(l'low) /= '#' then
          hread(l, d, ok);
          if ok then hread(l, e, ok); end if;
          if ok then hread(l, g_code, ok); end if;
          if ok then hread(l, g_data, ok); end if;
          if ok then read(l, g_s, ok); end if;
          if ok then read(l, g_d, ok); end if;
          if not ok then
            fail("golden line not understood");
          else
            lines_n := lines_n + 1;
            data <= d;
            err  <= e;
            wait for 1 ns;
            if code /= g_code then
              fail("golden: codeword differs from claude_ecc.py");
            end if;
            if dec_data /= g_data or (dec_single = '1') /= (g_s = 1) or
               (dec_double = '1') /= (g_d = 1) then
              fail("golden: decode differs from claude_ecc.py");
            end if;
          end if;
        end if;
      end loop;
      file_close(fh);
      report "[ecc] golden lines " & integer'image(lines_n);
      if lines_n = 0 then
        fail("golden: no vectors read");
      end if;
    end procedure t_golden;

  begin
    -- zero
    tests := tests + 1;
    d := (others => '0');
    e := (others => '0');
    data <= d;
    err  <= e;
    wait for 1 ns;
    if code /= (code'range => '0') then
      fail("all-zero data does not give the all-zero codeword");
    end if;

    -- clean
    tests := tests + 1;
    e := (others => '0');
    d := (others => '0');  check(0);
    d := (others => '1');  check(0);
    for i in 0 to K - 1 loop
      if i mod 2 = 1 then d(i) := '1'; else d(i) := '0'; end if;
    end loop;
    check(0);
    d := not d;  check(0);
    for j in 0 to K - 1 loop
      d := (others => '0');
      d(j) := '1';
      check(0);
      d := (others => '1');
      d(j) := '0';
      check(0);
    end loop;
    for r in 1 to 200 loop
      rand_data(d);
      check(0);
    end loop;

    -- single
    tests := tests + 1;
    for w in 0 to 3 loop
      if w = 0 then
        d := (others => '0');
      else
        rand_data(d);
      end if;
      for i in 0 to N_C - 1 loop
        e := (others => '0');
        e(i) := '1';
        check(1);
      end loop;
    end loop;

    -- double
    tests := tests + 1;
    rand_data(d);
    if K <= 32 then
      for i in 0 to N_C - 1 loop
        for j in i + 1 to N_C - 1 loop
          e := (others => '0');
          e(i) := '1';
          e(j) := '1';
          check(2);
        end loop;
      end loop;
    else
      for r in 0 to 599 loop
        if r mod 50 = 0 then
          rand_data(d);
        end if;
        rand_bit(a);
        rand_bit(b);
        if a = b then
          b := (a + 1) mod N_C;
        end if;
        e := (others => '0');
        e(a) := '1';
        e(b) := '1';
        check(2);
      end loop;
    end if;

    if GOLDEN /= "" then
      t_golden;
    end if;

    report "[ecc] K=" & integer'image(K) & " check bits " & integer'image(CB_C) & ", " &
           integer'image(checks) & " checks, " & integer'image(tests) & " tests";
    if errors = 0 then
      report "PASS tb_claude_ecc: K=" & integer'image(K);
    else
      report "FAIL tb_claude_ecc: " & integer'image(errors) & " errors" severity error;
    end if;
    std.env.finish;
  end process p_main;

end architecture sim;
