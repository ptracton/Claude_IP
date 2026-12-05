-- if_err_seq.vhd - Test sequencer of the pure-VHDL claude_<proto>_if_err benches.
--
-- VHDL-2008 twin of the tests in if_err_common.svh (spec .agents/IP_SPEC_if_err.md, test
-- table): okay_rw, err_unmapped, err_ro, err_wo, err_en_off, b2b, random (4 seeds),
-- reset_mid. It owns the address map (map_v, mirrored in sb) and err_en, and hands each bus
-- operation to the bench's protocol driver through a request / acknowledge pair of toggles:
--   op_kind / op_addr / op_data / op_strb, then req toggles; the driver performs the
--   operation and toggles ack when the next operation may start:
--     OP_WRITE / OP_READ  issue the transfer (returns when the next one may start)
--     OP_FLUSH            wait until no transfer is outstanding, then two idle cycles
--     OP_RESET            reset (rst_n low three cycles, bus idle, sb.reset_state)
--     OP_RESET_MID        error access, reset while its error response is pending
-- At the end it checks the model's proto_errors and coverage holes and prints
-- "PASS <TB_NAME>" or "FAIL <TB_NAME>", then stops the simulation.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.if_err_tb_pkg.all;
use work.if_err_sb_pkg.all;

entity if_err_seq is
  generic (
    DATA_W  : positive := 32;
    ADDR_W  : positive := 4;
    TB_NAME : string   := "tb"
  );
  port (
    map_v        : out std_ulogic_vector(2 * (2 ** ADDR_W) - 1 downto 0);
    err_en_v     : out std_ulogic;
    op_kind      : out op_kind_t;
    op_addr      : out natural;
    op_data      : out word_t;
    op_strb      : out strb_t;
    req          : out boolean;
    ack          : in  boolean;
    n_wr         : in  natural;
    n_rd         : in  natural;
    proto_errors : in  natural
  );
end entity if_err_seq;

architecture sim of if_err_seq is
  constant WORDS  : positive := 2 ** ADDR_W;
  constant STRB_W : positive := DATA_W / 8;
begin

  p_seq : process
    variable mv     : std_ulogic_vector(2 * WORDS - 1 downto 0) := (others => '0');
    variable req_v  : boolean := false;
    variable n_rand : natural;

    procedure issue(k : op_kind_t; a : natural; d : word_t; s : strb_t) is
    begin
      op_kind <= k;
      op_addr <= a;
      op_data <= d;
      op_strb <= s;
      req_v   := not req_v;
      req     <= req_v;
      wait on ack;
    end procedure;

    procedure wr(a : natural; d : word_t; s : strb_t) is
    begin
      issue(OP_WRITE, a, d, s);
    end procedure;

    procedure rd(a : natural) is
    begin
      issue(OP_READ, a, (others => '0'), (others => '0'));
    end procedure;

    impure function full_strb return strb_t is
      variable s : strb_t := (others => '0');
    begin
      s(STRB_W - 1 downto 0) := (others => '1');
      return s;
    end function;

    impure function strb_of(v : natural) return strb_t is
      variable s : strb_t := (others => '0');
    begin
      s(STRB_W - 1 downto 0) := std_ulogic_vector(to_unsigned(v mod 2 ** STRB_W, STRB_W));
      return s;
    end function;

    procedure set_map(a : natural; m : natural) is
    begin
      sb.map_set(a, m);
      mv(2 * a + 1 downto 2 * a) := std_ulogic_vector(to_unsigned(m, 2));
      map_v <= mv;
    end procedure;

    procedure map_all(m : natural) is
    begin
      for a in 0 to WORDS - 1 loop
        set_map(a, m);
      end loop;
    end procedure;

    procedure map_random is
    begin
      for a in 0 to WORDS - 1 loop
        set_map(a, sb.rnd mod 4);
      end loop;
    end procedure;

    procedure set_err_en(e : std_ulogic) is
    begin
      sb.set_err_en(e);
      err_en_v <= e;
    end procedure;

    procedure do_reset is
    begin
      issue(OP_RESET, 0, (others => '0'), (others => '0'));
    end procedure;

    procedure flush_check is
    begin
      issue(OP_FLUSH, 0, (others => '0'), (others => '0'));
      if n_wr /= sb.done_w or n_rd /= sb.done_r then
        sb.fail("idle: " & integer'image(n_wr) & " wr_en / " & integer'image(n_rd) &
                " rd_en for " & integer'image(sb.done_w) & " writes / " &
                integer'image(sb.done_r) & " reads");
      end if;
    end procedure;

    procedure test_okay_rw is
    begin
      sb.set_test("okay_rw");
      do_reset;
      map_all(MAP_RW); set_err_en('1'); sb.set_knobs(0, 0);
      for a in 0 to WORDS - 1 loop rd(a); end loop;
      for a in 0 to WORDS - 1 loop wr(a, sb.rnd_data, full_strb); end loop;
      for a in 0 to WORDS - 1 loop rd(a); end loop;
      for s in 0 to 2 ** STRB_W - 1 loop
        wr(0, sb.rnd_data, strb_of(s));
        rd(0);
        wr(WORDS - 1, sb.rnd_data, strb_of(s));
        rd(WORDS - 1);
      end loop;
      flush_check;
    end procedure;

    procedure test_err_class(name : string; m : natural) is
    begin
      sb.set_test(name);
      do_reset;
      set_err_en('1'); sb.set_knobs(1, 1);
      map_all(MAP_RW);
      for a in 0 to WORDS - 1 loop
        if a mod 2 = 1 then set_map(a, m); end if;
      end loop;
      for a in 0 to WORDS - 1 loop rd(a); end loop;
      for a in 0 to WORDS - 1 loop wr(a, sb.rnd_data, full_strb); end loop;
      for a in 0 to WORDS - 1 loop rd(a); end loop;
      flush_check;
      map_all(MAP_RW);
      for a in 0 to WORDS - 1 loop rd(a); end loop;
      flush_check;
    end procedure;

    procedure test_err_en_off is
    begin
      sb.set_test("err_en_off");
      do_reset;
      set_err_en('0'); sb.set_knobs(1, 1);
      for a in 0 to WORDS - 1 loop set_map(a, a mod 4); end loop;
      for a in 0 to WORDS - 1 loop wr(a, sb.rnd_data, full_strb); end loop;
      for a in 0 to WORDS - 1 loop rd(a); end loop;
      flush_check;
      map_all(MAP_RW);
      for a in 0 to WORDS - 1 loop rd(a); end loop;
      flush_check;
      set_err_en('1');
    end procedure;

    procedure test_b2b is
      variable kind : natural;
    begin
      sb.set_test("b2b");
      do_reset;
      set_err_en('1'); sb.set_knobs(0, 0);
      map_all(MAP_RW);
      set_map(WORDS - 1, MAP_UN);
      for k in 0 to 1 loop
        sb.set_knobs(0, k);
        for i in 0 to 3 loop
          for j in 0 to 3 loop
            for n in 0 to 1 loop
              if n = 0 then kind := i; else kind := j; end if;
              case kind is
                when 0      => wr(0, sb.rnd_data, full_strb);
                when 1      => wr(WORDS - 1, sb.rnd_data, full_strb);
                when 2      => rd(0);
                when others => rd(WORDS - 1);
              end case;
            end loop;
          end loop;
        end loop;
      end loop;
      flush_check;
    end procedure;

    procedure test_random(seed : natural; n : natural) is
      variable a : natural;
    begin
      sb.set_test("random seed " & integer'image(seed));
      sb.seed(seed);
      do_reset;
      if seed mod 3 /= 0 then set_err_en('1'); else set_err_en('0'); end if;
      sb.set_knobs(seed mod 4, (seed + 1) mod 4);
      map_random;
      for i in 0 to n - 1 loop
        a := sb.rnd mod WORDS;
        if sb.rnd mod 2 = 1 then
          wr(a, sb.rnd_data, strb_of(sb.rnd));
        else
          rd(a);
        end if;
        if i mod 100 = 99 then
          flush_check;
          map_random;
        end if;
      end loop;
      flush_check;
      set_err_en('1');
    end procedure;

    procedure test_reset_mid is
    begin
      sb.set_test("reset_mid");
      do_reset;
      set_err_en('1'); sb.set_knobs(0, 2);
      map_all(MAP_UN);
      issue(OP_RESET_MID, 0, (others => '1'), full_strb);
      sb.reset_state;
      map_all(MAP_RW);
      wr(0, sb.rnd_data, full_strb);
      rd(0);
      map_all(MAP_UN);
      rd(0);
      flush_check;
    end procedure;

  begin
    sb.setup(DATA_W, ADDR_W);
    map_v    <= mv;
    err_en_v <= '1';
    op_kind  <= OP_NONE;
    op_addr  <= 0;
    op_data  <= (others => '0');
    op_strb  <= (others => '0');
    req      <= req_v;
    wait for 1 ns;
    if WORDS > 64 then n_rand := 600; else n_rand := 300; end if;
    test_okay_rw;
    test_err_class("err_unmapped", MAP_UN);
    test_err_class("err_ro", MAP_RO);
    test_err_class("err_wo", MAP_WO);
    test_err_en_off;
    test_b2b;
    for s in 1 to 4 loop
      test_random(s, n_rand);
    end loop;
    test_reset_mid;
    if proto_errors /= 0 then
      sb.fail(integer'image(proto_errors) &
              " regfile access-bus violations reported by claude_regfile_model");
    end if;
    sb.final_report;
    if sb.fails = 0 then
      report "PASS " & TB_NAME;
    else
      report "FAIL " & TB_NAME & ": " & integer'image(sb.fails) & " errors" severity error;
    end if;
    std.env.finish;
    wait;
  end process p_seq;

end architecture sim;
