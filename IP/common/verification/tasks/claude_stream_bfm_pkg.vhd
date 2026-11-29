-- claude_stream_bfm_pkg.vhd - claude stream source / sink BFM (VHDL-2008).
--
-- VHDL equivalent of tasks_stream.sv: the same beat sequences (bit-identical
-- with the SV BFM for the same seed), the same checks, the same vector files.
-- The stream rules are in .agents/IP_SPEC_stream.md; the BFM is described in
-- .agents/IP_SPEC_skid_buffer.md (verification plan).
--
-- Use: one process owns the BFM. After every rising edge it calls stream_step,
-- which (like the SV engines)
--   source: holds the presented beat until src_tready, then presents beat
--           st.src_next while st.src_next < st.src_total, after an idle cycle
--           with probability st.src_gap_pct %;
--   sink:   drives snk_tready (st.snk_mode 0: ready with probability
--           100 - st.snk_stall_pct %, 1: toggling), compares every received
--           beat with the source beat of the same index, checks handshake
--           rules 3 and 5 and the tkeep packed rule on the DUT output, and
--           optionally writes the received beats to a vector file.
-- Beat content: st.src_mode 0 = pseudo-random (st.seed), 1 = walking ones /
-- zeros, 2 = the beats of a vector file (load_vectors). Absent optional inputs
-- carry random bits, which the DUT must ignore; the sink expects the absent
-- outputs to be 0.
-- Every check that fails prints "FAIL [claude_stream_bfm] ..." and counts in
-- st.errors.
--
-- Packed beat (as the SV BFM): {tkeep, tid, tuser, tlast, tdata} with absent
-- fields 1 bit wide and 0 (IP_SPEC_skid_buffer.md, D-S1).

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

package claude_stream_bfm_pkg is

  type slv_array_t is array (natural range <>) of std_ulogic_vector;

  -- BFM state (one per stream pair).
  type stream_bfm_t is record
    src_next      : natural;               -- index of the next beat to present
    src_sent      : natural;               -- beats accepted by the DUT
    src_total     : natural;               -- the source sends while src_next < src_total
    src_gap_pct   : natural;               -- idle-cycle probability before a new beat
    src_mode      : natural;               -- 0 random, 1 walking, 2 vector file
    src_valid     : boolean;               -- src_tvalid as driven
    snk_recv      : natural;               -- beats received
    snk_mode      : natural;               -- 0 random stall, 1 toggle
    snk_stall_pct : natural;               -- stall probability (snk_mode 0)
    snk_ready     : boolean;               -- snk_tready as driven
    snk_hold      : boolean;               -- last edge: tvalid high, tready low
    rst_q         : boolean;               -- rst_n high at the previous edge (or no edge yet)
    errors        : natural;               -- mismatches and protocol violations
    seed          : unsigned(31 downto 0); -- beat-content seed
    src_rng       : unsigned(31 downto 0); -- gap generator
    snk_rng       : unsigned(31 downto 0); -- stall generator
  end record stream_bfm_t;

  -- Widths of the padded fields.
  function pad1(w : natural) return natural;                       -- max(w, 1)
  function keep_w(dw, has_keep : natural) return natural;          -- tkeep bits (0 if absent)
  function beat_w(dw, uw, iw, has_keep : natural) return natural;  -- packed beat width

  function xs32(x : unsigned(31 downto 0)) return unsigned;
  function b2u(b : boolean) return std_ulogic;                     -- true -> '1'
  function stream_init(seed : natural) return stream_bfm_t;

  -- Beat idx of the source sequence for src_mode 0 / 1 (mode 2: from the vector file).
  function str_beat(idx, mode : natural; seed : unsigned(31 downto 0);
                    dw, uw, iw, has_keep : natural) return std_ulogic_vector;

  procedure stream_step(
    signal   rst_n      : in    std_ulogic;
    signal   src_tvalid : out   std_ulogic;
    signal   src_tready : in    std_ulogic;
    signal   src_tdata  : out   std_ulogic_vector;
    signal   src_tlast  : out   std_ulogic;
    signal   src_tuser  : out   std_ulogic_vector;
    signal   src_tid    : out   std_ulogic_vector;
    signal   src_tkeep  : out   std_ulogic_vector;
    signal   snk_tvalid : in    std_ulogic;
    signal   snk_tready : out   std_ulogic;
    signal   snk_tdata  : in    std_ulogic_vector;
    signal   snk_tlast  : in    std_ulogic;
    signal   snk_tuser  : in    std_ulogic_vector;
    signal   snk_tid    : in    std_ulogic_vector;
    signal   snk_tkeep  : in    std_ulogic_vector;
    constant dw, uw, iw, has_keep : in natural;
    variable st         : inout stream_bfm_t;
    variable hold_beat  : inout std_ulogic_vector;   -- beat_w() bits, BFM scratch
    constant vec        : in    slv_array_t;         -- vector-file beats (src_mode 2)
    constant vec_n      : in    natural;
    file     fout       : text;
    constant write_out  : in    boolean);            -- write received beats to fout

  -- Vector files (# claude stream vectors v1, claude_stream_vec.py).
  procedure load_vectors(path : string; vec : inout slv_array_t; n : out natural;
                         dw, uw, iw, has_keep : natural; errors : inout natural);
  procedure write_vec_header(file f : text; dw, uw, iw, has_keep : natural);
  procedure write_vec_beat(file f : text; b : std_ulogic_vector; dw, uw, iw, has_keep : natural);

end package claude_stream_bfm_pkg;

package body claude_stream_bfm_pkg is

  function pad1(w : natural) return natural is
  begin
    if w > 0 then
      return w;
    end if;
    return 1;
  end function pad1;

  function keep_w(dw, has_keep : natural) return natural is
  begin
    if has_keep /= 0 then
      return dw / 8;
    end if;
    return 0;
  end function keep_w;

  function beat_w(dw, uw, iw, has_keep : natural) return natural is
  begin
    return dw + 1 + pad1(uw) + pad1(iw) + pad1(keep_w(dw, has_keep));
  end function beat_w;

  function xs32(x : unsigned(31 downto 0)) return unsigned is
    variable v : unsigned(31 downto 0);
  begin
    v := x;
    v := v xor shift_left(v, 13);
    v := v xor shift_right(v, 17);
    v := v xor shift_left(v, 5);
    return v;
  end function xs32;

  function b2u(b : boolean) return std_ulogic is
  begin
    if b then
      return '1';
    end if;
    return '0';
  end function b2u;

  function stream_init(seed : natural) return stream_bfm_t is
    variable st : stream_bfm_t;
    variable s  : unsigned(31 downto 0);
  begin
    s := to_unsigned(seed, 32);
    st.src_next      := 0;
    st.src_sent      := 0;
    st.src_total     := 0;
    st.src_gap_pct   := 0;
    st.src_mode      := 0;
    st.src_valid     := false;
    st.snk_recv      := 0;
    st.snk_mode      := 0;
    st.snk_stall_pct := 0;
    st.snk_ready     := false;
    st.snk_hold      := false;
    st.rst_q         := true;
    st.errors        := 0;
    st.seed          := s or x"00000001";
    st.src_rng       := xs32(s xor x"5bd1e995") or x"00000001";
    st.snk_rng       := xs32(s xor x"1b873593") or x"00000001";
    return st;
  end function stream_init;

  function str_beat(idx, mode : natural; seed : unsigned(31 downto 0);
                    dw, uw, iw, has_keep : natural) return std_ulogic_vector is
    constant UWP : natural := pad1(uw);
    constant IWP : natural := pad1(iw);
    constant KW  : natural := keep_w(dw, has_keep);
    constant KWP : natural := pad1(KW);
    variable h     : unsigned(31 downto 0);
    variable m     : unsigned(63 downto 0);
    variable d     : std_ulogic_vector(dw - 1 downto 0);
    variable l     : std_ulogic;
    variable u     : std_ulogic_vector(UWP - 1 downto 0);
    variable i     : std_ulogic_vector(IWP - 1 downto 0);
    variable k     : std_ulogic_vector(KWP - 1 downto 0);
    variable lanes : natural;
    variable odd   : std_ulogic;
  begin
    d := (others => '0');
    u := (others => '0');
    i := (others => '0');
    k := (others => '0');
    if mode = 1 then
      -- Walking one on even beats, walking zero on odd beats, per field.
      odd := b2u(idx mod 2 = 1);
      for n in 0 to dw - 1 loop
        d(n) := b2u(n = (idx / 2) mod dw) xor odd;
      end loop;
      for n in 0 to UWP - 1 loop
        u(n) := b2u(n = (idx / 2) mod UWP) xor odd;
      end loop;
      for n in 0 to IWP - 1 loop
        i(n) := b2u(n = (idx / 2) mod IWP) xor odd;
      end loop;
      l := b2u(idx mod 4 = 3);
      h := to_unsigned(idx, 32);
    else
      m := to_unsigned(idx, 32) * unsigned'(x"9e3779b9");
      h := xs32(xs32((seed xor m(31 downto 0)) or x"00000001"));
      l := b2u(h(2 downto 0) = "000");
      for w in 0 to (dw + 31) / 32 - 1 loop
        h := xs32(h);
        for n in 0 to 31 loop
          if w * 32 + n < dw then
            d(w * 32 + n) := h(n);
          end if;
        end loop;
      end loop;
      h := xs32(h);
      for n in 0 to UWP - 1 loop
        u(n) := h(n mod 32);
      end loop;
      h := xs32(h);
      for n in 0 to IWP - 1 loop
        i(n) := h(n mod 32);
      end loop;
      h := xs32(h);
    end if;
    -- tkeep: all lanes, except a tlast beat (1 .. all lanes, contiguous from 0).
    if KW > 0 then
      if l = '1' then
        lanes := 1 + to_integer(h mod to_unsigned(KW, 32));
      else
        lanes := KW;
      end if;
      for n in 0 to KWP - 1 loop
        k(n) := b2u(n < lanes);
      end loop;
    end if;
    if uw = 0 then
      u := (others => '0');
    end if;
    if iw = 0 then
      i := (others => '0');
    end if;
    return k & i & u & l & d;
  end function str_beat;

  -- Next random 0..99 from a generator.
  procedure pct(rng : inout unsigned(31 downto 0); v : out natural) is
  begin
    rng := xs32(rng);
    v   := to_integer(rng mod 100);
  end procedure pct;

  procedure stream_step(
    signal   rst_n      : in    std_ulogic;
    signal   src_tvalid : out   std_ulogic;
    signal   src_tready : in    std_ulogic;
    signal   src_tdata  : out   std_ulogic_vector;
    signal   src_tlast  : out   std_ulogic;
    signal   src_tuser  : out   std_ulogic_vector;
    signal   src_tid    : out   std_ulogic_vector;
    signal   src_tkeep  : out   std_ulogic_vector;
    signal   snk_tvalid : in    std_ulogic;
    signal   snk_tready : out   std_ulogic;
    signal   snk_tdata  : in    std_ulogic_vector;
    signal   snk_tlast  : in    std_ulogic;
    signal   snk_tuser  : in    std_ulogic_vector;
    signal   snk_tid    : in    std_ulogic_vector;
    signal   snk_tkeep  : in    std_ulogic_vector;
    constant dw, uw, iw, has_keep : in natural;
    variable st         : inout stream_bfm_t;
    variable hold_beat  : inout std_ulogic_vector;
    constant vec        : in    slv_array_t;
    constant vec_n      : in    natural;
    file     fout       : text;
    constant write_out  : in    boolean) is
    constant UWP : natural := pad1(uw);
    constant IWP : natural := pad1(iw);
    constant KW  : natural := keep_w(dw, has_keep);
    constant KWP : natural := pad1(KW);
    constant BW  : natural := beat_w(dw, uw, iw, has_keep);
    variable b    : std_ulogic_vector(BW - 1 downto 0);
    variable got  : std_ulogic_vector(BW - 1 downto 0);
    variable exp  : std_ulogic_vector(BW - 1 downto 0);
    variable r    : natural;
    variable ok   : boolean;
    variable lo   : line;
  begin
    got := snk_tkeep & snk_tid & snk_tuser & snk_tlast & snk_tdata;
    if rst_n = '0' then
      -- Rule 5 on the DUT output, from the second edge in reset on.
      if not st.rst_q and snk_tvalid = '1' then
        report "FAIL [claude_stream_bfm] output tvalid high during reset" severity error;
        st.errors := st.errors + 1;
      end if;
      src_tvalid   <= '0';
      src_tdata    <= (src_tdata'range => '0');
      src_tlast    <= '0';
      src_tuser    <= (src_tuser'range => '0');
      src_tid      <= (src_tid'range => '0');
      src_tkeep    <= (src_tkeep'range => '0');
      snk_tready   <= '0';
      st.src_valid := false;
      st.snk_ready := false;
      st.snk_hold  := false;
      st.rst_q     := false;
      return;
    end if;
    st.rst_q := true;

    -- Source.
    if st.src_valid and src_tready = '1' then
      st.src_sent := st.src_sent + 1;
    end if;
    if not st.src_valid or src_tready = '1' then
      pct(st.src_rng, r);
      if st.src_next < st.src_total and r >= st.src_gap_pct then
        if st.src_mode = 2 then
          if st.src_next < vec_n then
            b := vec(st.src_next);
          else
            b := (others => '0');
          end if;
        else
          b := str_beat(st.src_next, st.src_mode, st.seed, dw, uw, iw, has_keep);
        end if;
        src_tdata    <= b(dw - 1 downto 0);
        src_tlast    <= b(dw);
        src_tuser    <= b(dw + UWP downto dw + 1);
        src_tid      <= b(dw + UWP + IWP downto dw + UWP + 1);
        src_tkeep    <= b(BW - 1 downto BW - KWP);
        -- Absent optional inputs carry random bits: the DUT must ignore them (D-S1).
        if uw = 0 then
          src_tuser <= (src_tuser'range => st.src_rng(8));
        end if;
        if iw = 0 then
          src_tid <= (src_tid'range => st.src_rng(9));
        end if;
        if KW = 0 then
          src_tkeep <= (src_tkeep'range => st.src_rng(10));
        end if;
        src_tvalid   <= '1';
        st.src_valid := true;
        st.src_next  := st.src_next + 1;
      else
        src_tvalid   <= '0';
        st.src_valid := false;
      end if;
    end if;

    -- Sink: rule 3 (stable until accepted), then the received beat.
    if st.snk_hold and (snk_tvalid /= '1' or got /= hold_beat) then
      report "FAIL [claude_stream_bfm] output beat " & integer'image(st.snk_recv) &
             " changed or dropped before tready" severity error;
      st.errors := st.errors + 1;
    end if;
    if snk_tvalid = '1' and st.snk_ready then
      if st.src_mode = 2 then
        if st.snk_recv < vec_n then
          exp := vec(st.snk_recv);
        else
          exp := (others => '0');
        end if;
      else
        exp := str_beat(st.snk_recv, st.src_mode, st.seed, dw, uw, iw, has_keep);
      end if;
      if got /= exp then
        report "FAIL [claude_stream_bfm] beat " & integer'image(st.snk_recv) & " got 0x" &
               to_hstring(got) & ", expected 0x" & to_hstring(exp) severity error;
        st.errors := st.errors + 1;
      end if;
      if KW > 0 and snk_tlast /= '1' and snk_tkeep /= (snk_tkeep'range => '1') then
        report "FAIL [claude_stream_bfm] beat " & integer'image(st.snk_recv) &
               " partial tkeep without tlast" severity error;
        st.errors := st.errors + 1;
      end if;
      if write_out then
        write_vec_beat(fout, got, dw, uw, iw, has_keep);
      end if;
      st.snk_recv := st.snk_recv + 1;
    end if;
    st.snk_hold := snk_tvalid = '1' and not st.snk_ready;
    hold_beat   := got;
    pct(st.snk_rng, r);
    if st.snk_mode = 1 then
      st.snk_ready := not st.snk_ready;
    else
      st.snk_ready := r >= st.snk_stall_pct;
    end if;
    snk_tready <= b2u(st.snk_ready);
  end procedure stream_step;

  -- Next blank-separated token of l (tok(1 to len)); len = 0 at the end of the line.
  procedure next_token(l : inout line; tok : out string; len : out natural) is
    variable c    : character;
    variable good : boolean;
    variable n    : natural;
  begin
    n := 0;
    tok := (tok'range => ' ');
    -- skip blanks
    loop
      exit when l = null or l'length = 0;
      c := l(l'left);
      exit when c /= ' ' and c /= HT;
      read(l, c, good);
    end loop;
    loop
      exit when l = null or l'length = 0;
      c := l(l'left);
      exit when c = ' ' or c = HT;
      read(l, c, good);
      if n < tok'length then
        n := n + 1;
        tok(tok'left + n - 1) := c;
      end if;
    end loop;
    len := n;
  end procedure next_token;

  -- Hex digits s(1 to len) as a width-bit vector (ok = false on a bad digit).
  procedure hex_slv(s : string; len, width : natural; v : out std_ulogic_vector;
                    ok : out boolean) is
    variable acc : unsigned(4 * len + width downto 0);
    variable dg  : natural;
    variable c   : character;
  begin
    acc := (others => '0');
    ok  := len > 0;
    for n in 1 to len loop
      c := s(s'left + n - 1);
      if c >= '0' and c <= '9' then
        dg := character'pos(c) - character'pos('0');
      elsif c >= 'a' and c <= 'f' then
        dg := character'pos(c) - character'pos('a') + 10;
      elsif c >= 'A' and c <= 'F' then
        dg := character'pos(c) - character'pos('A') + 10;
      else
        dg := 0;
        ok := false;
      end if;
      acc := shift_left(acc, 4) + to_unsigned(dg, acc'length);
    end loop;
    v := std_ulogic_vector(acc(width - 1 downto 0));
  end procedure hex_slv;

  -- Integer value of "KEY=VAL" if tok starts with key & "=", else -1.
  function key_value(tok : string; len : natural; key : string) return integer is
    variable v : integer;
  begin
    if len <= key'length or tok(tok'left to tok'left + key'length) /= key & "=" then
      return -1;
    end if;
    v := 0;
    for n in tok'left + key'length + 1 to tok'left + len - 1 loop
      v := v * 10 + character'pos(tok(n)) - character'pos('0');
    end loop;
    return v;
  end function key_value;

  procedure load_vectors(path : string; vec : inout slv_array_t; n : out natural;
                         dw, uw, iw, has_keep : natural; errors : inout natural) is
    constant UWP  : natural := pad1(uw);
    constant IWP  : natural := pad1(iw);
    constant KW   : natural := keep_w(dw, has_keep);
    constant KWP  : natural := pad1(KW);
    file     fin  : text;
    variable st   : file_open_status;
    variable l    : line;
    variable tok  : string(1 to 1100);
    variable len  : natural;
    variable cnt  : natural;
    variable hdr  : boolean;
    variable v    : integer;
    variable got  : natural;
    variable ok   : boolean;
    variable d    : std_ulogic_vector(dw - 1 downto 0);
    variable lb   : std_ulogic_vector(0 downto 0);
    variable u    : std_ulogic_vector(UWP - 1 downto 0);
    variable i    : std_ulogic_vector(IWP - 1 downto 0);
    variable k    : std_ulogic_vector(KWP - 1 downto 0);
    variable want : natural;
    variable fdw, fuw, fiw, fkp : integer;
  begin
    n := 0;
    file_open(st, fin, path, read_mode);
    if st /= open_ok then
      report "FAIL [claude_stream_bfm] cannot open vector file " & path severity error;
      errors := errors + 1;
      return;
    end if;
    cnt  := 0;
    hdr  := false;
    want := 2;
    if uw > 0 then
      want := want + 1;
    end if;
    if iw > 0 then
      want := want + 1;
    end if;
    if has_keep /= 0 then
      want := want + 1;
    end if;
    readline(fin, l);
    if l = null or l.all /= "# claude stream vectors v1" then
      report "FAIL [claude_stream_bfm] " & path & ": not a claude stream vector file"
        severity error;
      errors := errors + 1;
    end if;
    while not endfile(fin) loop
      readline(fin, l);
      next when l = null or l'length = 0;
      if l(l'left) = '#' then
        next_token(l, tok, len);                    -- "#"
        next_token(l, tok, len);
        if len > 4 and tok(1 to 4) = "FMT=" then
          fdw := -1;
          fuw := -1;
          fiw := -1;
          fkp := -1;
          loop
            next_token(l, tok, len);
            exit when len = 0;
            v := key_value(tok, len, "DW");
            if v >= 0 then
              fdw := v;
            end if;
            v := key_value(tok, len, "UW");
            if v >= 0 then
              fuw := v;
            end if;
            v := key_value(tok, len, "IW");
            if v >= 0 then
              fiw := v;
            end if;
            v := key_value(tok, len, "HAS_KEEP");
            if v >= 0 then
              fkp := v;
            end if;
          end loop;
          hdr := true;
          if fdw /= dw or fuw /= uw or fiw /= iw or fkp /= has_keep then
            report "FAIL [claude_stream_bfm] " & path & ": header DW/UW/IW/HAS_KEEP differ " &
                   "from the bench" severity error;
            errors := errors + 1;
          end if;
        end if;
        next;
      end if;
      if not hdr or cnt > vec'high then
        report "FAIL [claude_stream_bfm] " & path & ": beat before the header, or too many beats"
          severity error;
        errors := errors + 1;
        next;
      end if;
      u := (others => '0');
      i := (others => '0');
      k := (others => '0');
      got := 0;
      next_token(l, tok, len);
      hex_slv(tok, len, dw, d, ok);
      if len > 0 then
        got := got + 1;
      end if;
      next_token(l, tok, len);
      hex_slv(tok, len, 1, lb, ok);
      if len > 0 then
        got := got + 1;
      end if;
      if uw > 0 then
        next_token(l, tok, len);
        hex_slv(tok, len, uw, u, ok);
        if len > 0 then
          got := got + 1;
        end if;
      end if;
      if iw > 0 then
        next_token(l, tok, len);
        hex_slv(tok, len, iw, i, ok);
        if len > 0 then
          got := got + 1;
        end if;
      end if;
      if has_keep /= 0 then
        next_token(l, tok, len);
        hex_slv(tok, len, KW, k, ok);
        if len > 0 then
          got := got + 1;
        end if;
      end if;
      if got /= want or not ok then
        report "FAIL [claude_stream_bfm] " & path & ": bad beat line " & integer'image(cnt)
          severity error;
        errors := errors + 1;
      end if;
      vec(cnt) := k & i & u & lb & d;
      cnt := cnt + 1;
    end loop;
    file_close(fin);
    if not hdr then
      report "FAIL [claude_stream_bfm] " & path & ": no format header line" severity error;
      errors := errors + 1;
    end if;
    n := cnt;
  end procedure load_vectors;

  procedure write_vec_header(file f : text; dw, uw, iw, has_keep : natural) is
    variable l : line;
  begin
    write(l, string'("# claude stream vectors v1"));
    writeline(f, l);
    write(l, string'("# fields: tdata tlast tuser tid tkeep   (hex, no 0x; ") &
             string'("tuser/tid/tkeep only if present)"));
    writeline(f, l);
    write(l, "# FMT=FIXED W=" & integer'image(dw) & " FRAC_W=0 SIGNED=0 CPLX=0 LANES=1 DW=" &
             integer'image(dw) & " UW=" & integer'image(uw) & " IW=" & integer'image(iw) &
             " HAS_KEEP=" & integer'image(has_keep));
    writeline(f, l);
  end procedure write_vec_header;

  procedure write_vec_beat(file f : text; b : std_ulogic_vector; dw, uw, iw, has_keep : natural) is
    constant UWP : natural := pad1(uw);
    constant IWP : natural := pad1(iw);
    constant KW  : natural := keep_w(dw, has_keep);
    constant BW  : natural := beat_w(dw, uw, iw, has_keep);
    variable bb  : std_ulogic_vector(BW - 1 downto 0);
    variable l   : line;
  begin
    bb := b;
    write(l, to_hstring(bb(dw - 1 downto 0)) & " " & to_hstring(bb(dw downto dw)));
    if uw > 0 then
      write(l, " " & to_hstring(bb(dw + uw downto dw + 1)));
    end if;
    if iw > 0 then
      write(l, " " & to_hstring(bb(dw + UWP + iw downto dw + UWP + 1)));
    end if;
    if has_keep /= 0 then
      write(l, " " & to_hstring(bb(dw + UWP + IWP + KW downto dw + UWP + IWP + 1)));
    end if;
    writeline(f, l);
  end procedure write_vec_beat;

end package body claude_stream_bfm_pkg;
