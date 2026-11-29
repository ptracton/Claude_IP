-- tb_claude_skid_buffer.vhd - pure-VHDL test bench for claude_skid_buffer.
--
-- VHDL twin of tb_claude_skid_buffer.sv (GHDL on the standard hosts, VCS-MX on
-- csun.edu): the same tests, the same contract monitor, the same beat
-- sequences (claude_stream_bfm_pkg, bit-identical with tasks_stream.sv).
--
--   stream source BFM -> claude_skid_buffer (DUT) -> stream sink BFM
--
-- Contract monitor (.agents/IP_SPEC_skid_buffer.md), every clock edge, from the
-- number of beats the DUT holds (accepted minus delivered at earlier edges):
--   REG = 1: s_data_tready = (held < 2), m_data_tvalid = (held > 0), held <= 2;
--            in reset (from its second edge) m_data_tvalid = 0 and
--            s_data_tready = 0; the first edge after reset is not checked.
--   REG = 0: the outputs equal the inputs (wires).
--
-- Tests: full_rate, fill_drain, ready_toggle, valid_gaps, random (three seeds),
-- sideband (walking patterns), reset_mid (reset while holding 0, 1, 2 beats).
-- With VEC_IN set the bench instead sends that vector file (random gaps and
-- stalls) and writes the delivered beats to VEC_OUT (if set).
--
-- Generics: DW, UW, IW, HAS_KEEP, REG (as the DUT), SEED, N (beats per random
-- pass), VEC_IN, VEC_OUT (vector files, "" = none).

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use std.env.all;
use work.claude_stream_bfm_pkg.all;

entity tb_claude_skid_buffer is
  generic (
    DW       : positive := 16;
    UW       : natural  := 2;
    IW       : natural  := 0;
    HAS_KEEP : natural  := 0;
    REG      : natural  := 1;
    SEED     : natural  := 1;
    N        : natural  := 2000;
    VEC_IN   : string   := "";
    VEC_OUT  : string   := ""
  );
end entity tb_claude_skid_buffer;

architecture sim of tb_claude_skid_buffer is

  constant CLK_PERIOD_C : time    := 10 ns;
  constant UWP_C        : natural := pad1(UW);
  constant IWP_C        : natural := pad1(IW);
  constant KWP_C        : natural := pad1(keep_w(DW, HAS_KEEP));
  constant BW_C         : natural := beat_w(DW, UW, IW, HAS_KEEP);
  constant CAP_C        : natural := 2 * REG;           -- beats the DUT can hold
  constant VEC_MAX_C    : natural := 4096;

  signal clk   : std_ulogic := '0';
  signal rst_n : std_ulogic := '0';

  signal src_tvalid, src_tready, src_tlast : std_ulogic;
  signal src_tdata  : std_ulogic_vector(DW - 1 downto 0);
  signal src_tuser  : std_ulogic_vector(UWP_C - 1 downto 0);
  signal src_tid    : std_ulogic_vector(IWP_C - 1 downto 0);
  signal src_tkeep  : std_ulogic_vector(KWP_C - 1 downto 0);
  signal snk_tvalid, snk_tready, snk_tlast : std_ulogic;
  signal snk_tdata  : std_ulogic_vector(DW - 1 downto 0);
  signal snk_tuser  : std_ulogic_vector(UWP_C - 1 downto 0);
  signal snk_tid    : std_ulogic_vector(IWP_C - 1 downto 0);
  signal snk_tkeep  : std_ulogic_vector(KWP_C - 1 downto 0);

  -- Monitor results and the timing probe of test_full_rate.
  signal mon_errors    : natural := 0;
  signal mon_total     : natural := 0;
  signal mon_track     : boolean := false;
  signal mon_first_acc : natural := 0;
  signal mon_first_del : natural := 0;
  signal mon_last_del  : natural := 0;
  signal done          : boolean := false;

begin

  clk <= not clk after CLK_PERIOD_C / 2 when not done else clk;

  u_dut : entity work.claude_skid_buffer
    generic map (
      DW       => DW,
      UW       => UW,
      IW       => IW,
      HAS_KEEP => HAS_KEEP,
      REG      => REG
    )
    port map (
      clk           => clk,
      rst_n         => rst_n,
      s_data_tvalid => src_tvalid,
      s_data_tready => src_tready,
      s_data_tdata  => src_tdata,
      s_data_tlast  => src_tlast,
      s_data_tuser  => src_tuser,
      s_data_tid    => src_tid,
      s_data_tkeep  => src_tkeep,
      m_data_tvalid => snk_tvalid,
      m_data_tready => snk_tready,
      m_data_tdata  => snk_tdata,
      m_data_tlast  => snk_tlast,
      m_data_tuser  => snk_tuser,
      m_data_tid    => snk_tid,
      m_data_tkeep  => snk_tkeep
    );

  ---------------------------------------------------------------------------
  -- Contract monitor
  ---------------------------------------------------------------------------
  p_monitor : process (clk) is
    variable acc, del, held, errs, total, cyc : natural := 0;
    variable rst_q                            : boolean := true;  -- no edge yet
    variable first_acc, first_del, last_del   : natural := 0;
    variable track_q                          : boolean := false;
  begin
    if rising_edge(clk) then
      held := acc - del;
      if mon_track and not track_q then
        first_acc := 0;
        first_del := 0;
        last_del  := 0;
      end if;
      track_q := mon_track;
      if rst_n = '0' then
        if not rst_q and REG /= 0 and (snk_tvalid /= '0' or src_tready /= '0') then
          report "FAIL [monitor] in reset m_data_tvalid or s_data_tready not 0" severity error;
          errs := errs + 1;
        end if;
        acc := 0;
        del := 0;
      else
        if REG /= 0 and rst_q then
          if (src_tready = '1') /= (held < 2) or (snk_tvalid = '1') /= (held > 0) then
            report "FAIL [monitor] " & integer'image(held) & " beats held, s_data_tready = " &
                   std_ulogic'image(src_tready) & ", m_data_tvalid = " &
                   std_ulogic'image(snk_tvalid) severity error;
            errs := errs + 1;
          end if;
        end if;
        if REG = 0 then
          if src_tready /= snk_tready or snk_tvalid /= src_tvalid or snk_tdata /= src_tdata or
             snk_tlast /= src_tlast or
             (UW > 0 and snk_tuser /= src_tuser) or (UW = 0 and snk_tuser /= "0") or
             (IW > 0 and snk_tid /= src_tid) or (IW = 0 and snk_tid /= "0") or
             (HAS_KEEP /= 0 and snk_tkeep /= src_tkeep) or (HAS_KEEP = 0 and snk_tkeep /= "0")
          then
            report "FAIL [monitor] REG = 0 output differs from the input" severity error;
            errs := errs + 1;
          end if;
        end if;
        if src_tvalid = '1' and src_tready = '1' then
          if mon_track and first_acc = 0 then
            first_acc := cyc;
          end if;
          acc := acc + 1;
        end if;
        if snk_tvalid = '1' and snk_tready = '1' then
          if mon_track and first_del = 0 then
            first_del := cyc;
          end if;
          if mon_track then
            last_del := cyc;
          end if;
          del   := del + 1;
          total := total + 1;
        end if;
        if del > acc or acc - del > CAP_C then
          report "FAIL [monitor] " & integer'image(acc) & " accepted, " & integer'image(del) &
                 " delivered" severity error;
          errs := errs + 1;
        end if;
      end if;
      rst_q         := rst_n = '1';
      cyc           := cyc + 1;
      mon_errors    <= errs;
      mon_total     <= total;
      mon_first_acc <= first_acc;
      mon_first_del <= first_del;
      mon_last_del  <= last_del;
    end if;
  end process p_monitor;

  ---------------------------------------------------------------------------
  -- Stimulus: owns the BFM, stepped after every rising edge
  ---------------------------------------------------------------------------
  p_stim : process is
    variable st        : stream_bfm_t := stream_init(SEED);
    variable hold_beat : std_ulogic_vector(BW_C - 1 downto 0) := (others => '0');
    variable vec       : slv_array_t(0 to VEC_MAX_C - 1)(BW_C - 1 downto 0);
    variable vec_n     : natural := 0;
    variable tests     : natural := 0;
    variable tb_errs   : natural := 0;
    variable write_out : boolean := false;
    file     fout      : text;
    variable fst       : file_open_status;

    procedure tick is
    begin
      wait until rising_edge(clk);
      stream_step(rst_n, src_tvalid, src_tready, src_tdata, src_tlast, src_tuser, src_tid,
                  src_tkeep, snk_tvalid, snk_tready, snk_tdata, snk_tlast, snk_tuser, snk_tid,
                  snk_tkeep, DW, UW, IW, HAS_KEEP, st, hold_beat, vec, vec_n, fout, write_out);
    end procedure tick;

    procedure ticks(n : natural) is
    begin
      for c in 1 to n loop
        tick;
      end loop;
    end procedure ticks;

    procedure check(cond : boolean; what : string) is
    begin
      if not cond then
        report "FAIL [tb] " & what severity error;
        tb_errs := tb_errs + 1;
      end if;
    end procedure check;

    procedure set_bfm(gap, stall, mode : natural) is
    begin
      st.src_gap_pct   := gap;
      st.snk_stall_pct := stall;
      st.snk_mode      := mode;
    end procedure set_bfm;

    -- Queue n more beats and wait until the sink has them all.
    procedure run(n, timeout : natural) is
      variable c : natural := 0;
    begin
      st.src_total := st.src_total + n;
      while st.snk_recv < st.src_total loop
        tick;
        c := c + 1;
        if c > timeout then
          report "FAIL [tb] timeout: " & integer'image(st.snk_recv) & " of " &
                 integer'image(st.src_total) & " beats received" severity error;
          tb_errs := tb_errs + 1;
          return;
        end if;
      end loop;
    end procedure run;

    procedure do_reset(cycles : natural) is
      variable base : natural;
    begin
      rst_n <= '0';
      ticks(cycles + 1);
      -- The beats the DUT held are lost; number the next ones from a fresh base.
      base := st.src_total + 1000;
      st.src_next  := base;
      st.src_sent  := base;
      st.src_total := base;
      st.snk_recv  := base;
      rst_n <= '1';
    end procedure do_reset;

    procedure test_full_rate is
      constant NB : natural := 200;
    begin
      set_bfm(0, 0, 0);
      ticks(2);
      mon_track <= true;
      tick;
      run(NB, 10 * NB);
      ticks(1);
      wait until falling_edge(clk);
      mon_track <= false;
      check(mon_last_del - mon_first_del = NB - 1, "full_rate: not one beat per clock");
      check(mon_first_del - mon_first_acc = REG, "full_rate: latency is not REG cycles");
      tests := tests + 1;
    end procedure test_full_rate;

    procedure test_fill_drain is
    begin
      set_bfm(0, 100, 0);
      st.src_total := st.src_total + 10;
      ticks(12);
      check(st.src_sent - st.snk_recv = CAP_C, "fill_drain: DUT did not fill to its capacity");
      check(src_tready = '0', "fill_drain: s_data_tready high while full");
      set_bfm(0, 0, 0);
      run(0, 200);
      tests := tests + 1;
    end procedure test_fill_drain;

    procedure test_ready_toggle is
    begin
      set_bfm(0, 0, 1);
      run(200, 2000);
      tests := tests + 1;
    end procedure test_ready_toggle;

    procedure test_valid_gaps is
    begin
      set_bfm(50, 0, 0);
      run(300, 3000);
      tests := tests + 1;
    end procedure test_valid_gaps;

    procedure test_random(nb : natural) is
      variable sd : unsigned(31 downto 0);
    begin
      for s in 0 to 2 loop
        set_bfm(30, 30, 0);
        sd := resize(to_unsigned(SEED, 32) * to_unsigned(16#10003#, 32) +
                     to_unsigned(s, 32) * unsigned'(x"2545f491"), 32);
        st.seed := sd or x"00000001";
        run(nb, 20 * nb);
      end loop;
      tests := tests + 1;
    end procedure test_random;

    procedure test_sideband is
      variable w : natural;
    begin
      w := DW;
      if UW > w then
        w := UW;
      end if;
      if IW > w then
        w := IW;
      end if;
      set_bfm(20, 20, 0);
      st.src_mode := 1;
      run(4 * w + 64, 400 * w + 6400);
      st.src_mode := 0;
      tests := tests + 1;
    end procedure test_sideband;

    procedure test_reset_mid is
      variable want : natural;
    begin
      for k in 0 to 2 loop
        set_bfm(0, 100, 0);
        st.src_total := st.src_total + k;
        ticks(6);
        want := k;
        if want > CAP_C then
          want := CAP_C;
        end if;
        check(st.src_sent - st.snk_recv = want, "reset_mid: unexpected fill");
        do_reset(3);
        set_bfm(0, 0, 0);
        run(20, 400);
      end loop;
      tests := tests + 1;
    end procedure test_reset_mid;

    procedure test_vectors is
    begin
      load_vectors(VEC_IN, vec, vec_n, DW, UW, IW, HAS_KEEP, st.errors);
      if VEC_OUT'length > 0 then
        file_open(fst, fout, VEC_OUT, write_mode);
        if fst = open_ok then
          write_vec_header(fout, DW, UW, IW, HAS_KEEP);
          write_out := true;
        else
          check(false, "cannot create " & VEC_OUT);
        end if;
      end if;
      st.src_mode := 2;
      set_bfm(30, 30, 0);
      run(vec_n, 20 * vec_n + 100);
      if write_out then
        file_close(fout);
        write_out := false;
      end if;
      tests := tests + 1;
    end procedure test_vectors;

  begin
    rst_n <= '0';
    ticks(4);
    rst_n <= '1';

    if VEC_IN'length > 0 then
      test_vectors;
    else
      test_full_rate;
      test_fill_drain;
      test_ready_toggle;
      test_valid_gaps;
      test_random(N);
      test_sideband;
      test_reset_mid;
    end if;
    ticks(4);
    wait until falling_edge(clk);

    report "[stream] beats " & integer'image(mon_total) & ", tests " & integer'image(tests) &
           ", errors " & integer'image(st.errors + tb_errs + mon_errors) severity note;
    if st.errors + tb_errs + mon_errors = 0 then
      report "PASS tb_claude_skid_buffer: DW=" & integer'image(DW) & " UW=" & integer'image(UW) &
             " IW=" & integer'image(IW) & " HAS_KEEP=" & integer'image(HAS_KEEP) &
             " REG=" & integer'image(REG) severity note;
    else
      report "FAIL tb_claude_skid_buffer: " & integer'image(st.errors + tb_errs + mon_errors) &
             " errors" severity note;
    end if;
    done <= true;
    stop;
  end process p_stim;

  -- Watchdog.
  p_watchdog : process is
  begin
    wait for 20 ms;
    report "FAIL tb_claude_skid_buffer: watchdog timeout" severity failure;
    wait;
  end process p_watchdog;

end architecture sim;
