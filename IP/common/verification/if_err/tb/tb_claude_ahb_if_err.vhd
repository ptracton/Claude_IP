-- tb_claude_ahb_if_err.vhd - Pure-VHDL bench of claude_ahb_if_err (spec .agents/IP_SPEC_if_err.md).
--
--   if_err_seq (tests) -> driver (below) -- AHB-Lite --+--> claude_ahb_if_err (DUT) --> claude_regfile_model
--                                                      +--> claude_ahb_if (old bridge, same bus)
--
-- Twin of tb_claude_ahb_if_err.sv: pipelined master (next address phase during the current
-- data phase; continues after ERROR); same tests, scoreboard and checks (data-phase length
-- per the spec table, two-cycle ERROR shape, OKAY / HREADY = 1 outside a data phase, error
-- read data 0 in the first ERROR cycle, outputs never X, old / new outputs equal until the
-- first error response since reset).
-- Generics: DATA_W (8 / 16 / 32 / 64), ADDR_W (1..10).

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.if_err_tb_pkg.all;
use work.if_err_sb_pkg.all;

entity tb_claude_ahb_if_err is
  generic (
    DATA_W : positive := 32;
    ADDR_W : positive := 4
  );
end entity tb_claude_ahb_if_err;

architecture sim of tb_claude_ahb_if_err is

  constant SW     : positive := DATA_W / 8;
  constant WORDS  : positive := 2 ** ADDR_W;
  constant IDLE   : std_ulogic_vector(1 downto 0) := "00";
  constant NONSEQ : std_ulogic_vector(1 downto 0) := "10";

  signal clk   : std_ulogic := '0';
  signal rst_n : std_ulogic := '0';

  signal HSEL, HWRITE : std_ulogic := '0';
  signal HTRANS : std_ulogic_vector(1 downto 0) := IDLE;
  signal HADDR  : std_ulogic_vector(11 downto 0) := (others => '0');
  signal HWDATA : std_ulogic_vector(DATA_W - 1 downto 0) := (others => '0');
  signal HWSTRB : std_ulogic_vector(SW - 1 downto 0) := (others => '0');

  signal HRDATA, o_HRDATA         : std_ulogic_vector(DATA_W - 1 downto 0);
  signal HREADY, HRESP            : std_ulogic;
  signal o_HREADY, o_HRESP        : std_ulogic;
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

  signal dp_valid_s : std_ulogic := '0';  -- data phase in the current cycle (monitor)

begin

  clk <= not clk after 5 ns;

  u_dut : entity work.claude_ahb_if_err
    generic map (DATA_W => DATA_W, ADDR_W => ADDR_W)
    port map (HCLK => clk, HRESETn => rst_n, HSEL => HSEL, HADDR => HADDR, HTRANS => HTRANS,
              HWRITE => HWRITE, HWDATA => HWDATA, HWSTRB => HWSTRB, HRDATA => HRDATA,
              HREADY => HREADY, HRESP => HRESP, wr_en => wr_en, wr_addr => wr_addr,
              wr_data => wr_data, wr_strb => wr_strb, rd_en => rd_en, rd_addr => rd_addr,
              rd_data => rd_data, wr_err => wr_err, rd_err => rd_err);

  u_old : entity work.claude_ahb_if
    generic map (DATA_W => DATA_W, ADDR_W => ADDR_W)
    port map (HCLK => clk, HRESETn => rst_n, HSEL => HSEL, HADDR => HADDR, HTRANS => HTRANS,
              HWRITE => HWRITE, HWDATA => HWDATA, HWSTRB => HWSTRB, HRDATA => o_HRDATA,
              HREADY => o_HREADY, HRESP => o_HRESP, wr_en => o_wr_en, wr_addr => o_wr_addr,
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
    generic map (DATA_W => DATA_W, ADDR_W => ADDR_W, TB_NAME => "tb_claude_ahb_if_err")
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
      HSEL <= '0'; HTRANS <= IDLE; HWRITE <= '0'; HADDR <= (others => '0');
      HWDATA <= (others => '0'); HWSTRB <= (others => '0');
    end procedure;

    procedure idle_cycle is
    begin
      if sb.rnd mod 2 = 1 then
        HSEL <= '0'; HTRANS <= NONSEQ;
      else
        HSEL <= '1'; HTRANS <= IDLE;
      end if;
      if sb.rnd mod 2 = 1 then HWRITE <= '1'; else HWRITE <= '0'; end if;
      HADDR <= std_ulogic_vector(to_unsigned(sb.rnd mod 4096, 12));
    end procedure;

    procedure gap is
      variable n : natural;
    begin
      n := sb.rnd_range(sb.gap_max);
      for i in 1 to n loop
        idle_cycle;
        step;
      end loop;
    end procedure;

    procedure xfer(we : std_ulogic; a : natural; d : word_t; s : strb_t) is
      variable rdy : std_ulogic;
    begin
      gap;
      HSEL <= '1'; HTRANS <= NONSEQ; HWRITE <= we;
      HADDR <= std_ulogic_vector(to_unsigned(a * 4, 12));
      loop
        wait until falling_edge(clk);
        rdy := HREADY;
        step;
        exit when rdy = '1';
      end loop;
      if we = '1' then
        HWDATA <= d(DATA_W - 1 downto 0); HWSTRB <= s(SW - 1 downto 0);
      else
        HWDATA <= (others => 'X'); HWSTRB <= (others => '0');
      end if;
      HSEL <= '0'; HTRANS <= IDLE;
    end procedure;

    procedure reset_mid is
      variable n : natural := 0;
    begin
      xfer('0', 0, (others => '0'), (others => '0'));
      wait for 0 ns;
      while not (HRESP = '1' and HREADY = '0') and n < 10 loop
        step;
        n := n + 1;
      end loop;
      if n = 10 then sb.fail("reset_mid: no first ERROR cycle"); end if;
      rst_n <= '0';
      step;
      bus_idle;
      step; step;
      if HRESP /= '0' or HREADY /= '1' or wr_en /= '0' or rd_en /= '0' then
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
        when OP_FLUSH =>
          while dp_valid_s = '1' loop step; end loop;
          step; step;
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
    variable dp_valid : boolean := false;
    variable dp_write : std_ulogic := '0';
    variable dp_addr  : natural := 0;
    variable dp_len   : natural := 0;
    variable dp_err1  : boolean := false;
    variable dp_rdata : word_t := (others => '0');
    variable exp_len  : natural;
    variable rd_d     : word_t;
  begin
    if falling_edge(clk) then
      if rst_n /= '1' then
        dp_valid := false;
        dp_len   := 0;
        dp_err1  := false;
      else
        sb.sb_cycle(n_wr, n_rd);
        if is_x(HREADY) or is_x(HRESP) then sb.fail("HREADY / HRESP unknown"); end if;
        if HRESP /= '0' then sb.set_err_seen; end if;
        if not sb.err_seen then
          sb.count_cmp;
          if o_HREADY /= HREADY or o_HRESP /= HRESP or o_wr_en /= wr_en or o_rd_en /= rd_en or
             o_HRDATA /= HRDATA or o_wr_addr /= wr_addr or o_rd_addr /= rd_addr or
             o_wr_data /= wr_data or o_wr_strb /= wr_strb then
            sb.fail("old / new bridge outputs differ with no error response");
          end if;
        end if;
        if dp_err1 and not (HRESP = '1' and HREADY = '1') then
          sb.fail("ERROR response: first cycle (HREADY = 0) not followed by HRESP = 1, HREADY = 1");
        end if;
        if not dp_err1 and HRESP = '1' and HREADY = '1' then
          sb.fail("ERROR response: HRESP = 1 with HREADY = 1 without the HREADY = 0 cycle");
        end if;
        dp_err1 := HRESP = '1' and HREADY = '0';
        if not dp_valid then
          if HRESP /= '0' or HREADY /= '1' then
            sb.fail("HRESP / HREADY not OKAY / 1 outside a data phase");
          end if;
        else
          dp_len := dp_len + 1;
          if dp_write = '0' and dp_len = 2 then
            dp_rdata := to_word(HRDATA);
            if HRESP = '1' and HRDATA /= (HRDATA'range => '0') then
              sb.fail("error read: data " & to_hstring(HRDATA) & " in the first ERROR cycle, expected 0");
            end if;
          end if;
          if HREADY = '1' then
            exp_len := 1;
            if dp_write = '0' then exp_len := 2; end if;
            if HRESP = '1' then exp_len := exp_len + 1; end if;
            if dp_len /= exp_len then
              sb.fail("data phase " & integer'image(dp_len) & " cycles, expected " &
                      integer'image(exp_len));
            end if;
            rd_d := dp_rdata;
            if dp_write = '1' then rd_d := (others => 'X'); end if;
            sb.sb_check(dp_write, dp_addr, to_word(HWDATA), to_strb(HWSTRB), rd_d, HRESP);
          end if;
        end if;
        if HREADY = '1' then
          dp_valid := HSEL = '1' and HTRANS = NONSEQ;
          dp_write := HWRITE;
          dp_addr  := to_integer(unsigned(HADDR(ADDR_W + 1 downto 2)));
          dp_len   := 0;
        end if;
      end if;
      if dp_valid then dp_valid_s <= '1'; else dp_valid_s <= '0'; end if;
    end if;
  end process p_mon;

end architecture sim;
