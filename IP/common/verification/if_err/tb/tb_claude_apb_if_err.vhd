-- tb_claude_apb_if_err.vhd - Pure-VHDL bench of claude_apb_if_err (spec .agents/IP_SPEC_if_err.md).
--
--   if_err_seq (tests) -> driver (below) -- APB4 --+--> claude_apb_if_err (DUT) --> claude_regfile_model
--                                                  +--> claude_apb_if (old bridge, same bus)
--
-- Twin of tb_claude_apb_if_err.sv: same tests (if_err_seq.vhd), scoreboard (if_err_tb_pkg.vhd)
-- and checks (PREADY always 1, PSLVERR only in the completing ACCESS cycle, outputs never X,
-- old / new outputs equal until the first error response since reset).
-- Generics: DATA_W (8 / 16 / 32 / 64), ADDR_W (1..10).

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.if_err_tb_pkg.all;
use work.if_err_sb_pkg.all;

entity tb_claude_apb_if_err is
  generic (
    DATA_W : positive := 32;
    ADDR_W : positive := 4
  );
end entity tb_claude_apb_if_err;

architecture sim of tb_claude_apb_if_err is

  constant SW    : positive := DATA_W / 8;
  constant WORDS : positive := 2 ** ADDR_W;

  signal clk   : std_ulogic := '0';
  signal rst_n : std_ulogic := '0';

  signal PSEL, PENABLE, PWRITE : std_ulogic := '0';
  signal PADDR  : std_ulogic_vector(11 downto 0) := (others => '0');
  signal PWDATA : std_ulogic_vector(DATA_W - 1 downto 0) := (others => '0');
  signal PSTRB  : std_ulogic_vector(SW - 1 downto 0) := (others => '0');

  signal PRDATA, o_PRDATA         : std_ulogic_vector(DATA_W - 1 downto 0);
  signal PREADY, PSLVERR          : std_ulogic;
  signal o_PREADY, o_PSLVERR      : std_ulogic;
  signal wr_en, rd_en, wr_err, rd_err, o_wr_en, o_rd_en : std_ulogic;
  signal wr_addr, rd_addr, o_wr_addr, o_rd_addr : std_ulogic_vector(ADDR_W - 1 downto 0);
  signal wr_data, rd_data, o_wr_data : std_ulogic_vector(DATA_W - 1 downto 0);
  signal wr_strb, o_wr_strb       : std_ulogic_vector(SW - 1 downto 0);

  signal map_v    : std_ulogic_vector(2 * WORDS - 1 downto 0);
  signal err_en_v : std_ulogic;
  signal reg_err  : std_ulogic;
  signal n_wr, n_rd, n_wr_bad, n_rd_bad, proto_errors : natural;

  signal op_kind  : op_kind_t;
  signal op_addr  : natural;
  signal op_data  : word_t;
  signal op_strb  : strb_t;
  signal req, ack : boolean := false;

begin

  clk <= not clk after 5 ns;

  u_dut : entity work.claude_apb_if_err
    generic map (DATA_W => DATA_W, ADDR_W => ADDR_W)
    port map (PCLK => clk, PRESETn => rst_n, PSEL => PSEL, PENABLE => PENABLE, PADDR => PADDR,
              PWRITE => PWRITE, PWDATA => PWDATA, PSTRB => PSTRB, PRDATA => PRDATA,
              PREADY => PREADY, PSLVERR => PSLVERR, wr_en => wr_en, wr_addr => wr_addr,
              wr_data => wr_data, wr_strb => wr_strb, rd_en => rd_en, rd_addr => rd_addr,
              rd_data => rd_data, wr_err => wr_err, rd_err => rd_err);

  u_old : entity work.claude_apb_if
    generic map (DATA_W => DATA_W, ADDR_W => ADDR_W)
    port map (PCLK => clk, PRESETn => rst_n, PSEL => PSEL, PENABLE => PENABLE, PADDR => PADDR,
              PWRITE => PWRITE, PWDATA => PWDATA, PSTRB => PSTRB, PRDATA => o_PRDATA,
              PREADY => o_PREADY, PSLVERR => o_PSLVERR, wr_en => o_wr_en, wr_addr => o_wr_addr,
              wr_data => o_wr_data, wr_strb => o_wr_strb, rd_en => o_rd_en,
              rd_addr => o_rd_addr, rd_data => rd_data);

  u_rf : entity work.claude_regfile_model
    generic map (DATA_W => DATA_W, ADDR_W => ADDR_W)
    port map (clk => clk, rst_n => rst_n, wr_en => wr_en, wr_addr => wr_addr,
              wr_data => wr_data, wr_strb => wr_strb, wr_err => wr_err, rd_en => rd_en,
              rd_addr => rd_addr, rd_data => rd_data, rd_err => rd_err, map_i => map_v,
              err_en => err_en_v, reg_err_clr => '0', reg_err => reg_err, n_wr => n_wr,
              n_rd => n_rd, n_wr_bad => n_wr_bad, n_rd_bad => n_rd_bad,
              proto_errors => proto_errors);

  u_seq : entity work.if_err_seq
    generic map (DATA_W => DATA_W, ADDR_W => ADDR_W, TB_NAME => "tb_claude_apb_if_err")
    port map (map_v => map_v, err_en_v => err_en_v, op_kind => op_kind, op_addr => op_addr,
              op_data => op_data, op_strb => op_strb, req => req, ack => ack, n_wr => n_wr,
              n_rd => n_rd, proto_errors => proto_errors);

  -- Driver: changes at rising edge + 3 ns (the synthesis IO_DELAY, as the SV benches).
  p_drv : process
    procedure step is
    begin
      wait until rising_edge(clk);
      wait for 3 ns;
    end procedure;

    procedure bus_idle is
    begin
      PSEL <= '0'; PENABLE <= '0'; PWRITE <= '0'; PADDR <= (others => '0');
      PWDATA <= (others => '0'); PSTRB <= (others => '0');
    end procedure;

    procedure gap is
      variable n : natural;
    begin
      n := sb.rnd_range(sb.gap_max);
      if n /= 0 then
        -- Idle: address / direction are don't-care, driven with junk (as the SV bench).
        PSEL <= '0'; PENABLE <= '0';
        if sb.rnd mod 2 = 1 then PWRITE <= '1'; else PWRITE <= '0'; end if;
        PADDR  <= std_ulogic_vector(to_unsigned(sb.rnd mod 4096, 12));
        for i in 1 to n loop step; end loop;
      end if;
    end procedure;

    procedure xfer(we : std_ulogic; a : natural; d : word_t; s : strb_t) is
      variable rdy : std_ulogic;
    begin
      gap;
      PSEL <= '1'; PENABLE <= '0'; PWRITE <= we;
      PADDR <= std_ulogic_vector(to_unsigned(a * 4, 12));
      if we = '1' then
        PWDATA <= d(DATA_W - 1 downto 0); PSTRB <= s(SW - 1 downto 0);
      else
        PWDATA <= (others => 'X'); PSTRB <= (others => '0');
      end if;
      step;
      PENABLE <= '1';
      loop
        wait until falling_edge(clk);
        rdy := PREADY;
        step;
        exit when rdy = '1';
      end loop;
      PSEL <= '0'; PENABLE <= '0'; PWRITE <= '0'; PSTRB <= (others => '0');
    end procedure;

    procedure reset_mid is
    begin
      PSEL <= '1'; PENABLE <= '0'; PWRITE <= '1'; PADDR <= (others => '0');
      PWDATA <= (others => '1'); PSTRB <= (others => '1');
      -- ACCESS driven at rising edge + 1 ns, not step's + 3 ns: the reset must land after
      -- PSLVERR has settled (about 2 ns through SAED90 gates) and before the falling edge
      -- the monitor samples at (+ 5 ns); + 3 + 2 ns hit that edge (race, VCS 2026-12-06).
      wait until rising_edge(clk);
      wait for 1 ns;
      PENABLE <= '1';
      wait for 2 ns;
      if PSLVERR /= '1' then sb.fail("reset_mid: no PSLVERR in ACCESS before the reset"); end if;
      rst_n <= '0';
      step;
      bus_idle;
      step; step;
      if PSLVERR /= '0' or PREADY /= '1' or wr_en /= '0' or rd_en /= '0' then
        sb.fail("reset_mid: bus not idle in reset");
      end if;
      rst_n <= '1';
      step;
    end procedure;

  begin
    bus_idle;
    loop
      wait on req;
      case op_kind is
        when OP_WRITE => xfer('1', op_addr, op_data, op_strb);
        when OP_READ  => xfer('0', op_addr, op_data, op_strb);
        when OP_FLUSH => step; step;
        when OP_RESET =>
          step;
          rst_n <= '0';
          bus_idle;
          for i in 1 to 3 loop wait until rising_edge(clk); end loop;
          sb.reset_state;
          wait for 1 ns;
          rst_n <= '1';
          step;
        when OP_RESET_MID => reset_mid;
        when OP_NONE => null;
      end case;
      ack <= not ack;
    end loop;
  end process p_drv;

  -- Monitor (falling edge)
  p_mon : process (clk)
  begin
    if falling_edge(clk) and rst_n = '1' then
      sb.sb_cycle(n_wr, n_rd);
      if is_x(PREADY) or is_x(PSLVERR) then sb.fail("PREADY / PSLVERR unknown"); end if;
      if PREADY /= '1' then sb.fail("PREADY low (zero wait states expected)"); end if;
      if PSLVERR = '1' and not (PSEL = '1' and PENABLE = '1') then
        sb.fail("PSLVERR outside ACCESS");
      end if;
      if PSLVERR /= '0' then sb.set_err_seen; end if;
      if not sb.err_seen then
        sb.count_cmp;
        if o_PREADY /= PREADY or o_PSLVERR /= PSLVERR or o_wr_en /= wr_en or o_rd_en /= rd_en or
           o_PRDATA /= PRDATA or o_wr_addr /= wr_addr or o_rd_addr /= rd_addr or
           o_wr_data /= wr_data or o_wr_strb /= wr_strb then
          sb.fail("old / new bridge outputs differ with no error response");
        end if;
      end if;
      if PSEL = '1' and PENABLE = '1' and PREADY = '1' then
        if PWRITE = '0' and is_x(PRDATA) then sb.fail("PRDATA unknown"); end if;
        sb.sb_check(PWRITE, to_integer(unsigned(PADDR(ADDR_W + 1 downto 2))), to_word(PWDATA),
                    to_strb(PSTRB), to_word(PRDATA), PSLVERR);
      end if;
    end if;
  end process p_mon;

end architecture sim;
