-- if_err_tb_pkg.vhd - Shared scoreboard of the pure-VHDL claude_<proto>_if_err benches.
--
-- VHDL-2008 twin of the scoreboard part of if_err_common.svh (spec .agents/IP_SPEC_if_err.md,
-- "Verification plan"). One shared variable, sb (package if_err_sb_pkg at the end of this
-- file, after the protected body), holds the address map, the shadow of the
-- regfile model, err_en, the random generator (xorshift32), the driver knobs (gap_max,
-- bp_max), the completed-transfer counts and the fail count. The tests are in
-- if_err_seq.vhd; each bench's monitor calls sb.sb_cycle and sb.sb_check.
--
-- Data and strobes cross the interface at the widest size (64 / 8 bits, zero-extended);
-- only the low DATA_W bits are compared.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package if_err_tb_pkg is

  constant MAX_W     : positive := 64;
  constant MAX_WORDS : positive := 1024;

  subtype word_t is std_ulogic_vector(MAX_W - 1 downto 0);
  subtype strb_t is std_ulogic_vector(MAX_W / 8 - 1 downto 0);

  constant MAP_RW : natural := 0;
  constant MAP_RO : natural := 1;
  constant MAP_WO : natural := 2;
  constant MAP_UN : natural := 3;

  -- Operations the sequencer hands to a bench's protocol driver.
  type op_kind_t is (OP_NONE, OP_WRITE, OP_READ, OP_FLUSH, OP_RESET, OP_RESET_MID);

  function init_word(a : natural; data_w : positive) return word_t;
  function to_word(v : std_ulogic_vector) return word_t;   -- zero-extend
  function to_strb(v : std_ulogic_vector) return strb_t;   -- zero-extend

  type if_err_sb_t is protected
    procedure setup(data_w : positive; addr_w : positive);
    procedure seed(s : natural);
    impure function rnd return natural;                     -- 31 random bits
    impure function rnd_range(n : natural) return natural;  -- 0 .. n
    impure function rnd_data return word_t;                  -- DATA_W random bits
    procedure set_knobs(g : natural; b : natural);
    impure function gap_max return natural;
    impure function bp_max return natural;
    procedure set_test(name : string);
    procedure fail(msg : string);
    impure function fails return natural;
    procedure map_set(a : natural; m : natural);
    impure function map_get(a : natural) return natural;
    procedure set_err_en(e : std_ulogic);
    impure function err_en return std_ulogic;
    procedure reset_state;
    procedure sb_cycle(n_wr : natural; n_rd : natural);
    procedure sb_check(we : std_ulogic; a : natural; wdata : word_t; strb : strb_t;
                       rdata : word_t; err : std_ulogic);
    procedure set_err_seen;
    impure function err_seen return boolean;
    procedure count_cmp;
    impure function done_w return natural;
    impure function done_r return natural;
    procedure final_report;  -- coverage holes are failures; prints the INFO line
  end protected if_err_sb_t;

end package if_err_tb_pkg;

package body if_err_tb_pkg is

  function init_word(a : natural; data_w : positive) return word_t is
    variable w : word_t := (others => '0');
  begin
    for b in 0 to data_w / 8 - 1 loop
      w(8 * b + 7 downto 8 * b) := std_ulogic_vector(to_unsigned((37 * a + 101 * b + 90) mod 256, 8));
    end loop;
    return w;
  end function;

  function to_word(v : std_ulogic_vector) return word_t is
    variable w : word_t := (others => '0');
    alias va : std_ulogic_vector(v'length - 1 downto 0) is v;
  begin
    w(v'length - 1 downto 0) := va;
    return w;
  end function;

  function to_strb(v : std_ulogic_vector) return strb_t is
    variable s : strb_t := (others => '0');
    alias va : std_ulogic_vector(v'length - 1 downto 0) is v;
  begin
    s(v'length - 1 downto 0) := va;
    return s;
  end function;

  function resp_str(e : std_ulogic) return string is
  begin
    if e = '1' then
      return "ERROR";
    elsif e = '0' then
      return "OKAY";
    end if;
    return "X";
  end function;

  type if_err_sb_t is protected body
    type word_arr_t is array (0 to MAX_WORDS - 1) of word_t;
    type map_arr_t is array (0 to MAX_WORDS - 1) of natural range 0 to 3;
    variable dw       : positive := 32;
    variable words    : positive := 16;
    variable state    : unsigned(31 downto 0) := x"12345678";
    variable gap      : natural := 0;
    variable bp       : natural := 0;
    variable shadow   : word_arr_t;
    variable amap     : map_arr_t := (others => 0);
    variable een      : std_ulogic := '1';
    variable dwc      : natural := 0;
    variable drc      : natural := 0;
    variable eseen    : boolean := false;
    variable nfail    : natural := 0;
    variable tname    : string(1 to 32) := (others => ' ');
    variable tlen     : natural := 0;
    variable c_ok_w, c_ok_r, c_err_w, c_err_r, c_bad_off, c_cmp : natural := 0;

    procedure setup(data_w : positive; addr_w : positive) is
    begin
      dw    := data_w;
      words := 2 ** addr_w;
      reset_state;
    end procedure;

    procedure seed(s : natural) is
    begin
      state := x"9E3779B9" xor to_unsigned(s mod 65536, 32) xor
               shift_left(to_unsigned(s mod 65536, 32), 16);
      if state = 0 then
        state := x"12345678";
      end if;
    end procedure;

    impure function rnd return natural is
      variable x : unsigned(31 downto 0);
    begin
      x := state;
      x := x xor shift_left(x, 13);
      x := x xor shift_right(x, 17);
      x := x xor shift_left(x, 5);
      state := x;
      return to_integer(x(30 downto 0));
    end function;

    impure function rnd_range(n : natural) return natural is
    begin
      if n = 0 then
        return 0;
      end if;
      return rnd mod (n + 1);
    end function;

    impure function rnd_data return word_t is
      variable w : word_t := (others => '0');
    begin
      for i in 0 to MAX_W / 16 - 1 loop
        w(16 * i + 15 downto 16 * i) := std_ulogic_vector(to_unsigned(rnd mod 65536, 16));
      end loop;
      for i in MAX_W - 1 downto dw loop
        w(i) := '0';
      end loop;
      return w;
    end function;

    procedure set_knobs(g : natural; b : natural) is
    begin
      gap := g;
      bp  := b;
    end procedure;

    impure function gap_max return natural is
    begin
      return gap;
    end function;

    impure function bp_max return natural is
    begin
      return bp;
    end function;

    procedure set_test(name : string) is
    begin
      tname := (others => ' ');
      if name'length <= tname'length then
        tname(1 to name'length) := name;
        tlen := name'length;
      else
        tname := name(name'left to name'left + tname'length - 1);
        tlen := tname'length;
      end if;
    end procedure;

    procedure fail(msg : string) is
    begin
      nfail := nfail + 1;
      if nfail <= 20 then
        report "FAIL [" & tname(1 to tlen) & "] " & msg severity error;
      end if;
    end procedure;

    impure function fails return natural is
    begin
      return nfail;
    end function;

    procedure map_set(a : natural; m : natural) is
    begin
      amap(a) := m;
    end procedure;

    impure function map_get(a : natural) return natural is
    begin
      return amap(a);
    end function;

    procedure set_err_en(e : std_ulogic) is
    begin
      een := e;
    end procedure;

    impure function err_en return std_ulogic is
    begin
      return een;
    end function;

    procedure reset_state is
    begin
      for a in 0 to words - 1 loop
        shadow(a) := init_word(a, dw);
      end loop;
      dwc   := 0;
      drc   := 0;
      eseen := false;
    end procedure;

    procedure sb_cycle(n_wr : natural; n_rd : natural) is
    begin
      if n_wr < dwc or n_wr > dwc + 1 then
        fail("wr_en count " & integer'image(n_wr) & " for " & integer'image(dwc) &
             " completed writes");
      end if;
      if n_rd < drc or n_rd > drc + 1 then
        fail("rd_en count " & integer'image(n_rd) & " for " & integer'image(drc) &
             " completed reads");
      end if;
    end procedure;

    procedure sb_check(we : std_ulogic; a : natural; wdata : word_t; strb : strb_t;
                       rdata : word_t; err : std_ulogic) is
      variable m       : natural;
      variable bad     : boolean;
      variable exp_err : std_ulogic;
      variable exp_d   : word_t;
    begin
      m := amap(a);
      if we = '1' then
        dwc := dwc + 1;
        bad := m = MAP_RO or m = MAP_UN;
        exp_err := '0';
        if bad then
          exp_err := een;
        end if;
        if err /= exp_err then
          fail("write word " & integer'image(a) & " (map " & integer'image(m) & "): response " &
               resp_str(err) & ", expected " & resp_str(exp_err));
        end if;
        if not bad then
          for b in 0 to dw / 8 - 1 loop
            if strb(b) = '1' then
              shadow(a)(8 * b + 7 downto 8 * b) := wdata(8 * b + 7 downto 8 * b);
            end if;
          end loop;
        end if;
        if bad and een = '0' then
          c_bad_off := c_bad_off + 1;
        elsif bad then
          c_err_w := c_err_w + 1;
        else
          c_ok_w := c_ok_w + 1;
        end if;
      else
        drc := drc + 1;
        bad := m = MAP_WO or m = MAP_UN;
        exp_err := '0';
        exp_d := shadow(a);
        if bad then
          exp_err := een;
          exp_d := (others => '0');
        end if;
        if err /= exp_err then
          fail("read word " & integer'image(a) & " (map " & integer'image(m) & "): response " &
               resp_str(err) & ", expected " & resp_str(exp_err));
        end if;
        if rdata(dw - 1 downto 0) /= exp_d(dw - 1 downto 0) then
          fail("read word " & integer'image(a) & ": data " & to_hstring(rdata(dw - 1 downto 0)) &
               ", expected " & to_hstring(exp_d(dw - 1 downto 0)));
        end if;
        if bad and een = '0' then
          c_bad_off := c_bad_off + 1;
        elsif bad then
          c_err_r := c_err_r + 1;
        else
          c_ok_r := c_ok_r + 1;
        end if;
      end if;
    end procedure;

    procedure set_err_seen is
    begin
      eseen := true;
    end procedure;

    impure function err_seen return boolean is
    begin
      return eseen;
    end function;

    procedure count_cmp is
    begin
      c_cmp := c_cmp + 1;
    end procedure;

    impure function done_w return natural is
    begin
      return dwc;
    end function;

    impure function done_r return natural is
    begin
      return drc;
    end function;

    procedure final_report is
    begin
      if c_ok_w = 0 or c_ok_r = 0 or c_err_w = 0 or c_err_r = 0 or c_bad_off = 0 or c_cmp = 0 then
        fail("coverage hole");
      end if;
      report "INFO ok_w " & integer'image(c_ok_w) & " ok_r " & integer'image(c_ok_r) &
             " err_w " & integer'image(c_err_w) & " err_r " & integer'image(c_err_r) &
             " bad_off " & integer'image(c_bad_off) & " compared cycles " & integer'image(c_cmp);
    end procedure;
  end protected body if_err_sb_t;

end package body if_err_tb_pkg;

-- The scoreboard instance (a package of its own so it is declared after the protected body).
library work;
use work.if_err_tb_pkg.all;

package if_err_sb_pkg is
  shared variable sb : if_err_sb_t;
end package if_err_sb_pkg;
