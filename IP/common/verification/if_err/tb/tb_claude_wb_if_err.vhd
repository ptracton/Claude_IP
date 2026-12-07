-- tb_claude_wb_if_err.vhd - Pure-VHDL bench of claude_wb_if_err (spec .agents/IP_SPEC_if_err.md).
--
--   if_err_seq (tests) -> driver (below) -- Wishbone B4 --+--> claude_wb_if_err (DUT) --> claude_regfile_model
--                                                         +--> claude_wb_if (old bridge, same bus)
--
-- Twin of tb_claude_wb_if_err.sv: classic single cycles held until ACK_O / ERR_O, back to back
-- keeps STB_I high; same tests, scoreboard and checks (ACK_O / ERR_O exclusive, only inside
-- CYC_I & STB_I, never X; old / new outputs equal until the first error response since
-- reset).
-- Generics: DATA_W (8 / 16 / 32 / 64), ADDR_W (1..10).

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.if_err_tb_pkg.all;
use work.if_err_sb_pkg.all;

entity tb_claude_wb_if_err is
  generic (
    DATA_W : positive := 32;
    ADDR_W : positive := 4
  );
end entity tb_claude_wb_if_err;

architecture sim of tb_claude_wb_if_err is

  constant SW    : positive := DATA_W / 8;
  constant WORDS : positive := 2 ** ADDR_W;

  signal clk   : std_ulogic := '0';
  signal rst_n : std_ulogic := '0';
  signal rst   : std_ulogic;

  signal CYC, STB, WE : std_ulogic := '0';
  signal ADR   : std_ulogic_vector(11 downto 0) := (others => '0');
  signal DAT_W : std_ulogic_vector(DATA_W - 1 downto 0) := (others => '0');
  signal SEL   : std_ulogic_vector(SW - 1 downto 0) := (others => '0');

  signal DAT_O, o_DAT_O           : std_ulogic_vector(DATA_W - 1 downto 0);
  signal ACK_O, ERR_O, o_ACK_O    : std_ulogic;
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
  rst <= not rst_n;

  u_dut : entity work.claude_wb_if_err
    generic map (DATA_W => DATA_W, ADDR_W => ADDR_W)
    port map (CLK_I => clk, RST_I => rst, CYC_I => CYC, STB_I => STB, WE_I => WE, ADR_I => ADR,
              DAT_I => DAT_W, SEL_I => SEL, DAT_O => DAT_O, ACK_O => ACK_O, ERR_O => ERR_O,
              wr_en => wr_en, wr_addr => wr_addr, wr_data => wr_data, wr_strb => wr_strb,
              rd_en => rd_en, rd_addr => rd_addr, rd_data => rd_data, wr_err => wr_err,
              rd_err => rd_err);

  u_old : entity work.claude_wb_if
    generic map (DATA_W => DATA_W, ADDR_W => ADDR_W)
    port map (CLK_I => clk, RST_I => rst, CYC_I => CYC, STB_I => STB, WE_I => WE, ADR_I => ADR,
              DAT_I => DAT_W, SEL_I => SEL, DAT_O => o_DAT_O, ACK_O => o_ACK_O,
              wr_en => o_wr_en, wr_addr => o_wr_addr, wr_data => o_wr_data,
              wr_strb => o_wr_strb, rd_en => o_rd_en, rd_addr => o_rd_addr, rd_data => rd_data);

  u_rf : entity work.claude_regfile_model
    generic map (DATA_W => DATA_W, ADDR_W => ADDR_W)
    port map (clk => clk, rst_n => rst_n, wr_en => wr_en, wr_addr => wr_addr,
              wr_data => wr_data, wr_strb => wr_strb, wr_err => wr_err, rd_en => rd_en,
              rd_addr => rd_addr, rd_data => rd_data, rd_err => rd_err, map_i => map_v,
              err_en => err_en_v, reg_err_clr => '0', reg_err => reg_err, n_wr => n_wr,
              n_rd => n_rd, n_wr_bad => n_wr_bad, n_rd_bad => n_rd_bad,
              proto_errors => proto_errors);

  u_seq : entity work.if_err_seq
    generic map (DATA_W => DATA_W, ADDR_W => ADDR_W, TB_NAME => "tb_claude_wb_if_err")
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
      CYC <= '0'; STB <= '0'; WE <= '0'; ADR <= (others => '0');
      DAT_W <= (others => '0'); SEL <= (others => '0');
    end procedure;

    procedure gap is
      variable n : natural;
    begin
      n := sb.rnd_range(sb.gap_max);
      for i in 1 to n loop
        if sb.rnd mod 2 = 1 then CYC <= '1'; else CYC <= '0'; end if;
        STB <= '0';
        if sb.rnd mod 2 = 1 then WE <= '1'; else WE <= '0'; end if;
        ADR <= std_ulogic_vector(to_unsigned(sb.rnd mod 4096, 12));
        step;
      end loop;
    end procedure;

    procedure xfer(we_v : std_ulogic; a : natural; d : word_t; s : strb_t) is
      variable term : boolean;
      variable c    : natural := 0;
    begin
      gap;
      CYC <= '1'; STB <= '1'; WE <= we_v;
      ADR <= std_ulogic_vector(to_unsigned(a * 4, 12));
      if we_v = '1' then
        DAT_W <= d(DATA_W - 1 downto 0); SEL <= s(SW - 1 downto 0);
      else
        DAT_W <= (others => 'X'); SEL <= (others => 'X');
      end if;
      c := 0;
      loop
        wait until falling_edge(clk);
        term := ACK_O = '1' or ERR_O = '1';
        step;
        c := c + 1;
        if c > 1000 then sb.fail("no ACK_O / ERR_O"); term := true; end if;
        exit when term;
      end loop;
      CYC <= '0'; STB <= '0';
    end procedure;

    procedure reset_mid is
    begin
      CYC <= '1'; STB <= '1'; WE <= '1'; ADR <= (others => '0');
      DAT_W <= (others => '1'); SEL <= (others => '1');
      wait for 1 ns;
      if wr_en /= '1' or wr_err /= '1' then sb.fail("reset_mid: no error write in progress"); end if;
      rst_n <= '0';
      step;
      bus_idle;
      step; step;
      if ACK_O /= '0' or ERR_O /= '0' or wr_en /= '0' or rd_en /= '0' then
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
      if is_x(ACK_O) or is_x(ERR_O) then sb.fail("ACK_O / ERR_O unknown"); end if;
      if ACK_O = '1' and ERR_O = '1' then sb.fail("ACK_O and ERR_O together"); end if;
      if (ACK_O = '1' or ERR_O = '1') and not (CYC = '1' and STB = '1') then
        sb.fail("ACK_O / ERR_O outside CYC_I & STB_I");
      end if;
      if ERR_O /= '0' then sb.set_err_seen; end if;
      if not sb.err_seen then
        sb.count_cmp;
        if o_ACK_O /= ACK_O or ERR_O /= '0' or o_wr_en /= wr_en or o_rd_en /= rd_en or
           o_DAT_O /= DAT_O or o_wr_addr /= wr_addr or o_rd_addr /= rd_addr or
           o_wr_data /= wr_data or o_wr_strb /= wr_strb then
          sb.fail("old / new bridge outputs differ with no error response");
        end if;
      end if;
      if CYC = '1' and STB = '1' and (ACK_O = '1' or ERR_O = '1') then
        if WE = '0' and is_x(DAT_O) then sb.fail("DAT_O unknown"); end if;
        sb.sb_check(WE, to_integer(unsigned(ADR(ADDR_W + 1 downto 2))), to_word(DAT_W),
                    to_strb(SEL), to_word(DAT_O), ERR_O);
      end if;
    end if;
  end process p_mon;

end architecture sim;
