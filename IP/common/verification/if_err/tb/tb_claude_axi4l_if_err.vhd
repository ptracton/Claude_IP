-- tb_claude_axi4l_if_err.vhd - Pure-VHDL bench of claude_axi4l_if_err (spec .agents/IP_SPEC_if_err.md).
--
--   if_err_seq (tests) -> driver (below) -- AXI4-Lite --+--> claude_axi4l_if_err (DUT) --> claude_regfile_model
--                                                       +--> claude_axi4l_if (old bridge, same bus)
--
-- Twin of tb_claude_axi4l_if_err.sv: one transfer at a time; AWVALID / WVALID each after a
-- random delay 0..bp_max, held until READY; BREADY / RREADY random when bp_max > 0. Same
-- tests, scoreboard and checks (BRESP / RRESP only OKAY / SLVERR, VALID held and payload
-- stable until the handshake, no response without a request, outputs never X, old / new
-- outputs equal until the first error response since reset).
-- Generics: DATA_W (8 / 16 / 32 / 64), ADDR_W (1..10).

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.if_err_tb_pkg.all;
use work.if_err_sb_pkg.all;

entity tb_claude_axi4l_if_err is
  generic (
    DATA_W : positive := 32;
    ADDR_W : positive := 4
  );
end entity tb_claude_axi4l_if_err;

architecture sim of tb_claude_axi4l_if_err is

  constant SW    : positive := DATA_W / 8;
  constant WORDS : positive := 2 ** ADDR_W;

  signal clk   : std_ulogic := '0';
  signal rst_n : std_ulogic := '0';

  signal AWVALID, WVALID, BREADY, ARVALID, RREADY : std_ulogic := '0';
  signal AWADDR, ARADDR : std_ulogic_vector(11 downto 0) := (others => '0');
  signal WDATA  : std_ulogic_vector(DATA_W - 1 downto 0) := (others => '0');
  signal WSTRB  : std_ulogic_vector(SW - 1 downto 0) := (others => '0');

  signal AWREADY, WREADY, BVALID, ARREADY, RVALID : std_ulogic;
  signal o_AWREADY, o_WREADY, o_BVALID, o_ARREADY, o_RVALID : std_ulogic;
  signal BRESP, RRESP, o_BRESP, o_RRESP : std_ulogic_vector(1 downto 0);
  signal RDATA, o_RDATA           : std_ulogic_vector(DATA_W - 1 downto 0);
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

  u_dut : entity work.claude_axi4l_if_err
    generic map (DATA_W => DATA_W, ADDR_W => ADDR_W)
    port map (ACLK => clk, ARESETn => rst_n,
              AWVALID => AWVALID, AWREADY => AWREADY, AWADDR => AWADDR,
              WVALID => WVALID, WREADY => WREADY, WDATA => WDATA, WSTRB => WSTRB,
              BVALID => BVALID, BREADY => BREADY, BRESP => BRESP,
              ARVALID => ARVALID, ARREADY => ARREADY, ARADDR => ARADDR,
              RVALID => RVALID, RREADY => RREADY, RDATA => RDATA, RRESP => RRESP,
              wr_en => wr_en, wr_addr => wr_addr, wr_data => wr_data, wr_strb => wr_strb,
              rd_en => rd_en, rd_addr => rd_addr, rd_data => rd_data, wr_err => wr_err,
              rd_err => rd_err);

  u_old : entity work.claude_axi4l_if
    generic map (DATA_W => DATA_W, ADDR_W => ADDR_W)
    port map (ACLK => clk, ARESETn => rst_n,
              AWVALID => AWVALID, AWREADY => o_AWREADY, AWADDR => AWADDR,
              WVALID => WVALID, WREADY => o_WREADY, WDATA => WDATA, WSTRB => WSTRB,
              BVALID => o_BVALID, BREADY => BREADY, BRESP => o_BRESP,
              ARVALID => ARVALID, ARREADY => o_ARREADY, ARADDR => ARADDR,
              RVALID => o_RVALID, RREADY => RREADY, RDATA => o_RDATA, RRESP => o_RRESP,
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
    generic map (DATA_W => DATA_W, ADDR_W => ADDR_W, TB_NAME => "tb_claude_axi4l_if_err")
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

    impure function rnd_ready return std_ulogic is
    begin
      if sb.bp_max = 0 or sb.rnd mod 2 = 0 then
        return '1';
      end if;
      return '0';
    end function;

    procedure bus_idle is
    begin
      AWVALID <= '0'; WVALID <= '0'; BREADY <= '0'; ARVALID <= '0'; RREADY <= '0';
      AWADDR <= (others => '0'); ARADDR <= (others => '0');
      WDATA <= (others => '0'); WSTRB <= (others => '0');
    end procedure;

    procedure gap is
      variable n : natural;
    begin
      n := sb.rnd_range(sb.gap_max);
      for i in 1 to n loop
        BREADY <= rnd_ready; RREADY <= rnd_ready;
        step;
      end loop;
    end procedure;

    procedure write(a : natural; d : word_t; s : strb_t) is
      variable aw_dly, w_dly, c : natural;
      variable aw_done, w_done, b_done : boolean := false;
      variable aw_v, w_v : boolean;
      variable aw_hs, w_hs, b_hs : boolean;
    begin
      gap;
      aw_dly := sb.rnd_range(sb.bp_max); w_dly := sb.rnd_range(sb.bp_max);
      aw_done := false; w_done := false; b_done := false; c := 0;
      while not b_done loop
        aw_v := not aw_done and c >= aw_dly;
        w_v  := not w_done and c >= w_dly;
        if aw_v then
          AWVALID <= '1'; AWADDR <= std_ulogic_vector(to_unsigned(a * 4, 12));
        else
          AWVALID <= '0'; AWADDR <= std_ulogic_vector(to_unsigned(sb.rnd mod 4096, 12));
        end if;
        if w_v then
          WVALID <= '1'; WDATA <= d(DATA_W - 1 downto 0); WSTRB <= s(SW - 1 downto 0);
        else
          WVALID <= '0'; WDATA <= (others => 'X'); WSTRB <= (others => 'X');
        end if;
        BREADY <= rnd_ready;
        wait until falling_edge(clk);
        aw_hs := AWVALID = '1' and AWREADY = '1';
        w_hs  := WVALID = '1' and WREADY = '1';
        b_hs  := BVALID = '1' and BREADY = '1';
        step;
        if aw_hs then aw_done := true; end if;
        if w_hs then w_done := true; end if;
        if b_hs then b_done := true; end if;
        c := c + 1;
        if c > 1000 then sb.fail("write: no response"); b_done := true; end if;
      end loop;
      AWVALID <= '0'; WVALID <= '0';
    end procedure;

    procedure read(a : natural) is
      variable ar_dly, c : natural;
      variable ar_done, r_done : boolean := false;
      variable ar_hs, r_hs : boolean;
    begin
      gap;
      ar_dly := sb.rnd_range(sb.bp_max);
      ar_done := false; r_done := false; c := 0;
      while not r_done loop
        if not ar_done and c >= ar_dly then
          ARVALID <= '1'; ARADDR <= std_ulogic_vector(to_unsigned(a * 4, 12));
        else
          ARVALID <= '0'; ARADDR <= std_ulogic_vector(to_unsigned(sb.rnd mod 4096, 12));
        end if;
        RREADY <= rnd_ready;
        wait until falling_edge(clk);
        ar_hs := ARVALID = '1' and ARREADY = '1';
        r_hs  := RVALID = '1' and RREADY = '1';
        step;
        if ar_hs then ar_done := true; end if;
        if r_hs then r_done := true; end if;
        c := c + 1;
        if c > 1000 then sb.fail("read: no response"); r_done := true; end if;
      end loop;
      ARVALID <= '0';
    end procedure;

    procedure reset_mid is
      variable n : natural := 0;
    begin
      AWVALID <= '1'; AWADDR <= (others => '0'); WVALID <= '1'; WDATA <= (others => '1');
      WSTRB <= (others => '1'); BREADY <= '0';
      step;
      AWVALID <= '0'; WVALID <= '0';
      while BVALID /= '1' and n < 10 loop step; n := n + 1; end loop;
      if n = 10 or BRESP /= "10" then sb.fail("reset_mid: no SLVERR write response pending"); end if;
      step;
      rst_n <= '0';
      step;
      bus_idle;
      step; step;
      if BVALID /= '0' or RVALID /= '0' or wr_en /= '0' or rd_en /= '0' then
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
        when OP_WRITE => write(op_addr, op_data, op_strb);
        when OP_READ  => read(op_addr);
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
    variable m_aw, m_w, m_ar : boolean := false;
    variable m_aw_addr, m_ar_addr : natural := 0;
    variable m_wdata : word_t;
    variable m_wstrb : strb_t;
    variable p_bvalid, p_bready, p_rvalid, p_rready : std_ulogic := '0';
    variable p_bresp, p_rresp : std_ulogic_vector(1 downto 0);
    variable p_rdata : std_ulogic_vector(DATA_W - 1 downto 0);
  begin
    if falling_edge(clk) then
      if rst_n /= '1' then
        m_aw := false; m_w := false; m_ar := false;
        p_bvalid := '0'; p_rvalid := '0';
      else
        sb.sb_cycle(n_wr, n_rd);
        if is_x(AWREADY) or is_x(WREADY) or is_x(BVALID) or is_x(ARREADY) or is_x(RVALID) then
          sb.fail("handshake output unknown");
        end if;
        if BVALID = '1' and BRESP /= "00" and BRESP /= "10" then
          sb.fail("BRESP " & to_string(BRESP) & " (only OKAY / SLVERR)");
        end if;
        if RVALID = '1' and RRESP /= "00" and RRESP /= "10" then
          sb.fail("RRESP " & to_string(RRESP) & " (only OKAY / SLVERR)");
        end if;
        if RVALID = '1' and is_x(RDATA) then sb.fail("RDATA unknown"); end if;
        if p_bvalid = '1' and p_bready = '0' and (BVALID /= '1' or BRESP /= p_bresp) then
          sb.fail("BVALID dropped or BRESP changed before BREADY");
        end if;
        if p_rvalid = '1' and p_rready = '0' and
           (RVALID /= '1' or RRESP /= p_rresp or RDATA /= p_rdata) then
          sb.fail("RVALID dropped or RRESP / RDATA changed before RREADY");
        end if;
        if (BVALID = '1' and BRESP(1) /= '0') or (RVALID = '1' and RRESP(1) /= '0') then
          sb.set_err_seen;
        end if;
        if not sb.err_seen then
          sb.count_cmp;
          if o_AWREADY /= AWREADY or o_WREADY /= WREADY or o_BVALID /= BVALID or
             o_ARREADY /= ARREADY or o_RVALID /= RVALID or o_wr_en /= wr_en or
             o_rd_en /= rd_en or o_BRESP /= BRESP or o_RRESP /= RRESP or o_RDATA /= RDATA or
             o_wr_addr /= wr_addr or o_rd_addr /= rd_addr or o_wr_data /= wr_data or
             o_wr_strb /= wr_strb then
            sb.fail("old / new bridge outputs differ with no error response");
          end if;
        end if;
        if AWVALID = '1' and AWREADY = '1' then
          if m_aw then sb.fail("second write address before the response"); end if;
          m_aw := true; m_aw_addr := to_integer(unsigned(AWADDR(ADDR_W + 1 downto 2)));
        end if;
        if WVALID = '1' and WREADY = '1' then
          if m_w then sb.fail("second write data before the response"); end if;
          m_w := true; m_wdata := to_word(WDATA); m_wstrb := to_strb(WSTRB);
        end if;
        if ARVALID = '1' and ARREADY = '1' then
          if m_ar then sb.fail("second read address before the response"); end if;
          m_ar := true; m_ar_addr := to_integer(unsigned(ARADDR(ADDR_W + 1 downto 2)));
        end if;
        if BVALID = '1' and p_bvalid /= '1' and not (m_aw and m_w) then
          sb.fail("write response without a complete write request");
        end if;
        if RVALID = '1' and p_rvalid /= '1' and not m_ar then
          sb.fail("read response without a read request");
        end if;
        if BVALID = '1' and BREADY = '1' then
          sb.sb_check('1', m_aw_addr, m_wdata, m_wstrb, (others => 'X'), BRESP(1));
          m_aw := false; m_w := false;
        end if;
        if RVALID = '1' and RREADY = '1' then
          sb.sb_check('0', m_ar_addr, (others => 'X'), (others => 'X'), to_word(RDATA), RRESP(1));
          m_ar := false;
        end if;
        p_bvalid := BVALID; p_bready := BREADY; p_bresp := BRESP;
        p_rvalid := RVALID; p_rready := RREADY; p_rresp := RRESP; p_rdata := RDATA;
      end if;
    end if;
  end process p_mon;

end architecture sim;
