-- claude_regfile_model.vhd - Behavioral register file behind a claude_<proto>_if_err bridge.
--
-- Testbench only (not synthesizable). VHDL-2008 twin of claude_regfile_model.sv for the
-- pure-VHDL benches: same ports (counters as natural), same behaviour. Specified in
-- .agents/IP_SPEC_if_err.md (verification plan, "regfile model"); error rules in
-- IP_SPEC_sideband.md, "Register access errors".
--
-- Behaviour (see the SV twin for the full text):
--   - WORDS = 2**ADDR_W words, word a reset (rst_n = '0') to init_word(a):
--       byte b of word a = (37 * a + 101 * b + 90) mod 256
--   - map_i: 2 bits per word, word a at map_i(2a+1 downto 2a): "00" RW, "01" RO (write is an
--     error), "10" WO (read is an error), "11" unmapped (both are errors).
--   - Write (wr_en = '1'): RW / WO words merge the wr_strb lanes; RO / unmapped ("bad")
--     writes change nothing; wr_err = err_en and bad, combinational in the wr_en cycle.
--   - Read (rd_en = '1'): next cycle rd_data = the word (value before a same-cycle write), or
--     0 for a bad read (WO / unmapped) whatever err_en is; rd_err = err_en (at rd_en) and bad.
--   - Outside their valid cycles wr_err, rd_err and rd_data are 'X' when XPROP = true.
--   - reg_err sticky on every bad access (whatever err_en), cleared by reset or reg_err_clr.
--   - Counters n_wr, n_rd, n_wr_bad, n_rd_bad, proto_errors; checks: wr_en / rd_en known out
--     of reset; wr_addr, wr_strb and the strobed wr_data bytes known with wr_en; rd_addr known
--     with rd_en.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity claude_regfile_model is
  generic (
    DATA_W : positive := 32;    -- 8 / 16 / 32 / 64
    ADDR_W : positive := 4;     -- 1..10
    XPROP  : boolean  := true   -- 'X' outside the valid cycles
  );
  port (
    clk          : in  std_ulogic;
    rst_n        : in  std_ulogic;  -- active-low, synchronous
    wr_en        : in  std_ulogic;
    wr_addr      : in  std_ulogic_vector(ADDR_W - 1 downto 0);
    wr_data      : in  std_ulogic_vector(DATA_W - 1 downto 0);
    wr_strb      : in  std_ulogic_vector(DATA_W / 8 - 1 downto 0);
    wr_err       : out std_ulogic;
    rd_en        : in  std_ulogic;
    rd_addr      : in  std_ulogic_vector(ADDR_W - 1 downto 0);
    rd_data      : out std_ulogic_vector(DATA_W - 1 downto 0);
    rd_err       : out std_ulogic;
    map_i        : in  std_ulogic_vector(2 * (2 ** ADDR_W) - 1 downto 0);
    err_en       : in  std_ulogic;
    reg_err_clr  : in  std_ulogic;
    reg_err      : out std_ulogic;
    n_wr         : out natural;
    n_rd         : out natural;
    n_wr_bad     : out natural;
    n_rd_bad     : out natural;
    proto_errors : out natural
  );
end entity claude_regfile_model;

architecture sim of claude_regfile_model is

  constant WORDS  : positive := 2 ** ADDR_W;
  constant STRB_W : positive := DATA_W / 8;

  constant MAP_RO : std_ulogic_vector(1 downto 0) := "01";
  constant MAP_WO : std_ulogic_vector(1 downto 0) := "10";
  constant MAP_UN : std_ulogic_vector(1 downto 0) := "11";

  type mem_t is array (0 to WORDS - 1) of std_ulogic_vector(DATA_W - 1 downto 0);

  signal rd_valid_q : std_ulogic := '0';
  signal rd_data_q  : std_ulogic_vector(DATA_W - 1 downto 0) := (others => '0');
  signal rd_err_q   : std_ulogic := '0';

  function init_word(a : natural) return std_ulogic_vector is
    variable w : std_ulogic_vector(DATA_W - 1 downto 0);
  begin
    for b in 0 to STRB_W - 1 loop
      w(8 * b + 7 downto 8 * b) := std_ulogic_vector(to_unsigned((37 * a + 101 * b + 90) mod 256, 8));
    end loop;
    return w;
  end function;

  function map_of(m : std_ulogic_vector; a : natural) return std_ulogic_vector is
    variable r : std_ulogic_vector(1 downto 0);
  begin
    r := m(m'low + 2 * a + 1 downto m'low + 2 * a);
    return r;
  end function;

  function is_bad_wr(m : std_ulogic_vector(1 downto 0)) return boolean is
  begin
    return m = MAP_RO or m = MAP_UN;
  end function;

  function is_bad_rd(m : std_ulogic_vector(1 downto 0)) return boolean is
  begin
    return m = MAP_WO or m = MAP_UN;
  end function;

  function xval return std_ulogic is
  begin
    if XPROP then
      return 'X';
    end if;
    return '0';
  end function;

begin

  -- Write error: combinational decode in the wr_en cycle.
  p_wr_err : process (all)
  begin
    if wr_en = '1' then
      if is_x(wr_addr) then
        wr_err <= 'X';
      elsif is_bad_wr(map_of(map_i, to_integer(unsigned(wr_addr)))) then
        wr_err <= err_en;
      else
        wr_err <= '0';
      end if;
    else
      wr_err <= xval;
    end if;
  end process p_wr_err;

  rd_data <= rd_data_q when rd_valid_q = '1' or not XPROP else (others => 'X');
  rd_err  <= rd_err_q when rd_valid_q = '1' else xval;

  p_regs : process (clk)
    variable mem : mem_t;
    variable a   : natural;
    variable cw, cr, cwb, crb : natural := 0;
  begin
    if rising_edge(clk) then
      if rst_n /= '1' then
        for i in 0 to WORDS - 1 loop
          mem(i) := init_word(i);
        end loop;
        rd_valid_q <= '0';
        rd_data_q  <= (others => '0');
        rd_err_q   <= '0';
        reg_err    <= '0';
        cw := 0; cr := 0; cwb := 0; crb := 0;
      else
        rd_valid_q <= '0';
        if reg_err_clr = '1' then
          reg_err <= '0';
        end if;
        -- read first: returns the value before a write in the same cycle
        if rd_en = '1' and not is_x(rd_addr) then
          a := to_integer(unsigned(rd_addr));
          cr := cr + 1;
          rd_valid_q <= '1';
          if is_bad_rd(map_of(map_i, a)) then
            crb := crb + 1;
            rd_data_q <= (others => '0');
            rd_err_q  <= err_en;
            reg_err   <= '1';
          else
            rd_data_q <= mem(a);
            rd_err_q  <= '0';
          end if;
        end if;
        if wr_en = '1' and not is_x(wr_addr) then
          a := to_integer(unsigned(wr_addr));
          cw := cw + 1;
          if is_bad_wr(map_of(map_i, a)) then
            cwb := cwb + 1;
            reg_err <= '1';
          else
            for b in 0 to STRB_W - 1 loop
              if wr_strb(b) = '1' then
                mem(a)(8 * b + 7 downto 8 * b) := wr_data(8 * b + 7 downto 8 * b);
              end if;
            end loop;
          end if;
        end if;
      end if;
      n_wr     <= cw;
      n_rd     <= cr;
      n_wr_bad <= cwb;
      n_rd_bad <= crb;
    end if;
  end process p_regs;

  -- Checks on the bridge.
  p_check : process (clk)
    variable perr   : natural := 0;
    variable data_x : boolean;
  begin
    if rising_edge(clk) then
      if rst_n = '1' then
        if is_x(wr_en) or is_x(rd_en) then
          perr := perr + 1;
          report "claude_regfile_model: wr_en / rd_en unknown" severity error;
        end if;
        if wr_en = '1' then
          data_x := false;
          for b in 0 to STRB_W - 1 loop
            if wr_strb(b) = '1' and is_x(wr_data(8 * b + 7 downto 8 * b)) then
              data_x := true;
            end if;
          end loop;
          if is_x(wr_addr) or is_x(wr_strb) or data_x then
            perr := perr + 1;
            report "claude_regfile_model: write with unknown addr / strb / data" severity error;
          end if;
        end if;
        if rd_en = '1' and is_x(rd_addr) then
          perr := perr + 1;
          report "claude_regfile_model: read with unknown addr" severity error;
        end if;
      end if;
      proto_errors <= perr;
    end if;
  end process p_check;

end architecture sim;
