-- tb_claude_std_regs.vhd - pure-VHDL bench for claude_std_regs (.agents/IP_SPEC_sideband.md
-- v1.1, standard register block). VHDL-2008 twin of tb_claude_std_regs.sv: same reference
-- model, tests, coverage counters and xorshift32; the DUT is the verification wrapper
-- claude_std_regs_syn (integer generics, fixed STD_ID / VERSION / PARAMS).
--
-- One procedure per clock cycle: drive the inputs at the rising edge, then at the falling
-- edge check every output against the model (state after that rising edge, inputs as
-- applied) and advance the model by the next rising edge. Checked every cycle: rd_val for
-- the current rd_addr, wr_bad, rd_bad, freeze_o, err_en_o, freeze_action_o, soft_rst_o,
-- halt_req_o, abort_o, irq_o, evt_en_o and the DMA outputs. Tests: reset_values, decode,
-- strobes, irq, soft_reset, halt_abort, events, dma, reset_mid, random (3 seeds x 2 mixes).
-- Reports "PASS tb_claude_std_regs: ..." or "FAIL ...".

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_claude_std_regs is
  generic (
    IRQ_N          : positive := 7;
    STICKY_LO      : natural  := 16#0078#;
    STICKY_HI      : natural  := 0;
    HAS_DMA        : natural  := 1;
    HAS_FREEZE_ACT : natural  := 0;
    HAS_HALT       : natural  := 0;
    HAS_FRAME_ERR  : natural  := 0;
    EVT_N          : natural  := 0;
    MISS_LO        : natural  := 0;
    MISS_HI        : natural  := 0
  );
end entity tb_claude_std_regs;

architecture sim of tb_claude_std_regs is

  subtype w32 is std_ulogic_vector(31 downto 0);

  function low_mask(n : natural) return w32 is
    variable m : w32 := (others => '0');
  begin
    for i in 0 to 31 loop
      if i < n then
        m(i) := '1';
      end if;
    end loop;
    return m;
  end function low_mask;

  function v16(n : natural) return std_ulogic_vector is
  begin
    return std_ulogic_vector(to_unsigned(n, 16));
  end function v16;

  constant STD_ID_C  : w32 := x"00FE1234";
  constant STD_VER_C : w32 := x"00010203";
  constant STD_PAR_C : w32 := x"43210100";
  constant IMASK     : w32 := low_mask(IRQ_N);
  constant STICKY    : w32 := (v16(STICKY_HI) & v16(STICKY_LO)) and IMASK;
  constant LEVEL     : w32 := (not STICKY) and IMASK;
  constant EMASK     : w32 := low_mask(EVT_N);
  constant MMASK     : w32 := v16(MISS_HI) & v16(MISS_LO);
  constant ZERO      : w32 := (others => '0');
  constant ONES      : w32 := (others => '1');

  -- Word offsets in the block
  constant O_ID    : natural := 16#0#;
  constant O_VER   : natural := 16#1#;
  constant O_PAR   : natural := 16#2#;
  constant O_CTRL  : natural := 16#3#;
  constant O_IST   : natural := 16#4#;
  constant O_IEN   : natural := 16#5#;
  constant O_ISET  : natural := 16#6#;
  constant O_IOVF  : natural := 16#7#;
  constant O_EEN   : natural := 16#8#;
  constant O_EMISS : natural := 16#9#;
  constant O_DCTL  : natural := 16#A#;
  constant O_DSTAT : natural := 16#B#;
  constant O_OWNER : natural := 16#C#;
  constant O_SSTAT : natural := 16#D#;

  signal clk              : std_ulogic := '0';
  signal done             : boolean    := false;
  signal rst_n            : std_ulogic := '0';
  signal test_mode_i      : std_ulogic := '0';
  signal wr_en            : std_ulogic := '0';
  signal wr_addr          : std_ulogic_vector(9 downto 0) := (others => '0');
  signal wr_data          : w32 := (others => '0');
  signal wr_strb          : std_ulogic_vector(3 downto 0) := (others => '0');
  signal rd_addr          : std_ulogic_vector(9 downto 0) := (others => '0');
  signal rd_val           : w32;
  signal wr_bad           : std_ulogic;
  signal rd_bad           : std_ulogic;
  signal reg_err_i        : std_ulogic := '0';
  signal dbg_freeze_i     : std_ulogic := '0';
  signal freeze_o         : std_ulogic;
  signal err_en_o         : std_ulogic;
  signal freeze_action_o  : std_ulogic_vector(1 downto 0);
  signal soft_rst_o       : std_ulogic;
  signal soft_busy_i      : std_ulogic := '0';
  signal halt_req_o       : std_ulogic;
  signal abort_o          : std_ulogic;
  signal halted_i         : std_ulogic := '0';
  signal frame_err_i      : std_ulogic := '0';
  signal irq_level_i      : std_ulogic_vector(IRQ_N - 1 downto 0) := (others => '0');
  signal irq_event_i      : std_ulogic_vector(IRQ_N - 1 downto 0) := (others => '0');
  signal irq_o            : std_ulogic;
  signal evt_en_o         : w32;
  signal evt_miss_i       : w32 := (others => '0');
  signal dma_tx_en_o      : std_ulogic;
  signal dma_rx_en_o      : std_ulogic;
  signal dma_burst_o      : std_ulogic_vector(1 downto 0);
  signal dma_tx_wm_o      : std_ulogic_vector(11 downto 0);
  signal dma_rx_wm_o      : std_ulogic_vector(11 downto 0);
  signal dma_tx_ack_err_i : std_ulogic := '0';
  signal dma_rx_ack_err_i : std_ulogic := '0';
  signal dma_level_i      : std_ulogic_vector(15 downto 0) := (others => '0');

begin

  clk <= not clk after 5 ns when not done else clk;

  u_dut : entity work.claude_std_regs_syn
    generic map (
      IRQ_N          => IRQ_N,
      STICKY_LO      => STICKY_LO,
      STICKY_HI      => STICKY_HI,
      HAS_DMA        => HAS_DMA,
      HAS_FREEZE_ACT => HAS_FREEZE_ACT,
      HAS_HALT       => HAS_HALT,
      HAS_FRAME_ERR  => HAS_FRAME_ERR,
      EVT_N          => EVT_N,
      MISS_LO        => MISS_LO,
      MISS_HI        => MISS_HI
    )
    port map (
      clk              => clk,
      rst_n            => rst_n,
      test_mode_i      => test_mode_i,
      wr_en            => wr_en,
      wr_addr          => wr_addr,
      wr_data          => wr_data,
      wr_strb          => wr_strb,
      rd_addr          => rd_addr,
      rd_val           => rd_val,
      wr_bad           => wr_bad,
      rd_bad           => rd_bad,
      reg_err_i        => reg_err_i,
      dbg_freeze_i     => dbg_freeze_i,
      freeze_o         => freeze_o,
      err_en_o         => err_en_o,
      freeze_action_o  => freeze_action_o,
      soft_rst_o       => soft_rst_o,
      soft_busy_i      => soft_busy_i,
      halt_req_o       => halt_req_o,
      abort_o          => abort_o,
      halted_i         => halted_i,
      frame_err_i      => frame_err_i,
      irq_level_i      => irq_level_i,
      irq_event_i      => irq_event_i,
      irq_o            => irq_o,
      evt_en_o         => evt_en_o,
      evt_miss_i       => evt_miss_i,
      dma_tx_en_o      => dma_tx_en_o,
      dma_rx_en_o      => dma_rx_en_o,
      dma_burst_o      => dma_burst_o,
      dma_tx_wm_o      => dma_tx_wm_o,
      dma_rx_wm_o      => dma_rx_wm_o,
      dma_tx_ack_err_i => dma_tx_ack_err_i,
      dma_rx_ack_err_i => dma_rx_ack_err_i,
      dma_level_i      => dma_level_i
    );

  p_main : process

    variable rng      : unsigned(31 downto 0) := x"9E3779B9";
    variable errors   : natural := 0;
    variable in_reset : boolean := true;

    -- Model state
    variable m_frz_en, m_err_en, m_halt, m_soft_q, m_abort_q, m_irq_q : std_ulogic;
    variable m_fe, m_re                       : std_ulogic;
    variable m_act                            : std_ulogic_vector(1 downto 0);
    variable m_ien, m_stk, m_ovf, m_een, m_miss : w32;
    variable m_dctl                           : std_ulogic_vector(27 downto 0);
    variable m_ack                            : std_ulogic_vector(1 downto 0);

    -- Inputs for the next cycle
    variable nx_rst, nx_tm, nx_we, nx_rerr, nx_frz, nx_busy, nx_halted : std_ulogic := '0';
    variable nx_fe, nx_txe, nx_rxe            : std_ulogic := '0';
    variable nx_wa, nx_ra                     : std_ulogic_vector(9 downto 0) := (others => '0');
    variable nx_wd, nx_miss                   : w32 := (others => '0');
    variable nx_ws                            : std_ulogic_vector(3 downto 0) := (others => '0');
    variable nx_lvl, nx_evt                   : std_ulogic_vector(IRQ_N - 1 downto 0) :=
                                                (others => '0');
    variable nx_dlev                          : std_ulogic_vector(15 downto 0) := (others => '0');

    -- Coverage counters
    variable n_wr, n_wr_bad, n_rd_bad, n_partial, n_setwins, n_ovf, n_swset : natural := 0;
    variable n_irq_rise, n_soft, n_soft_tm, n_abort, n_miss, n_miss_win   : natural := 0;
    variable n_fe, n_re, n_ack, n_outside, n_level                        : natural := 0;

    variable v : w32;

    procedure xs32 is
    begin
      rng := rng xor shift_left(rng, 13);
      rng := rng xor shift_right(rng, 17);
      rng := rng xor shift_left(rng, 5);
    end procedure xs32;

    impure function rnd return w32 is
    begin
      xs32;
      return std_ulogic_vector(rng);
    end function rnd;

    procedure fail(what : string) is
    begin
      errors := errors + 1;
      if errors <= 12 then
        report "FAIL [tb] " & what severity error;
      end if;
    end procedure fail;

    function hex(x : std_ulogic_vector) return string is
    begin
      return to_hstring(x);
    end function hex;

    function nz(x : std_ulogic_vector) return boolean is
    begin
      return unsigned(x) /= 0;
    end function nz;

    function b2u(b : boolean) return std_ulogic is
    begin
      if b then
        return '1';
      end if;
      return '0';
    end function b2u;

    function mask_of(s : std_ulogic_vector(3 downto 0)) return w32 is
      variable m : w32;
    begin
      for i in 0 to 3 loop
        m(8 * i + 7 downto 8 * i) := (others => s(i));
      end loop;
      return m;
    end function mask_of;

    function blk(o : natural) return std_ulogic_vector is
    begin
      return "111111" & std_ulogic_vector(to_unsigned(o, 4));
    end function blk;

    procedure model_reset is
    begin
      m_frz_en  := '1';
      m_err_en  := '1';
      m_act     := "00";
      m_halt    := '0';
      m_soft_q  := '0';
      m_abort_q := '0';
      m_irq_q   := '0';
      m_ien     := ZERO;
      m_stk     := ZERO;
      m_ovf     := ZERO;
      m_een     := ZERO;
      m_miss    := ZERO;
      m_dctl    := (others => '0');
      m_ack     := "00";
      m_fe      := '0';
      m_re      := '0';
    end procedure model_reset;

    impure function lvl32 return w32 is
    begin
      return std_ulogic_vector(resize(unsigned(irq_level_i), 32));
    end function lvl32;

    impure function status_now return w32 is
    begin
      return (m_stk and STICKY) or (lvl32 and LEVEL);
    end function status_now;

    impure function exp_rd(a : std_ulogic_vector(9 downto 0)) return w32 is
      variable r : w32 := ZERO;
    begin
      if a(9 downto 4) = "111111" then
        case to_integer(unsigned(a(3 downto 0))) is
          when O_ID    => r := STD_ID_C;
          when O_VER   => r := STD_VER_C;
          when O_PAR   => r := STD_PAR_C;
          when O_CTRL  => r(0) := m_frz_en;
                          r(2 downto 1) := m_act;
                          r(3) := m_err_en;
                          r(9) := m_halt;
          when O_IST   => r := status_now;
          when O_IEN   => r := m_ien;
          when O_IOVF  => r := m_ovf;
          when O_EEN   => r := m_een;
          when O_EMISS => r := m_miss;
          when O_DCTL  => if HAS_DMA /= 0 then r := "0000" & m_dctl; end if;
          when O_DSTAT => if HAS_DMA /= 0 then
                            r := dma_level_i & "00000000000000" & m_ack;
                          end if;
          when O_SSTAT => r(3) := m_re;
                          r(2) := m_fe;
                          r(1) := (m_soft_q and not test_mode_i) or soft_busy_i;
                          r(0) := b2u(HAS_HALT /= 0) and halted_i;
          when others  => null;     -- IRQ_SET (write-only), OWNER, 0xFF8, 0xFFC
        end case;
      end if;
      return r;
    end function exp_rd;

    function exp_wr_bad(a : std_ulogic_vector(9 downto 0)) return boolean is
    begin
      return a(9 downto 4) = "111111" and unsigned(a(3 downto 0)) <= O_PAR;
    end function exp_wr_bad;

    procedure check_outputs is
      variable e : w32;
    begin
      e := exp_rd(rd_addr);
      if rd_val /= e then
        fail("rd_val @" & hex(rd_addr) & " = " & hex(rd_val) & ", model " & hex(e));
      end if;
      if wr_bad /= b2u(exp_wr_bad(wr_addr)) then fail("wr_bad @" & hex(wr_addr)); end if;
      if rd_bad /= b2u(rd_addr = "1111110110") then fail("rd_bad @" & hex(rd_addr)); end if;
      if freeze_o /= (dbg_freeze_i and m_frz_en) then fail("freeze_o"); end if;
      if err_en_o /= m_err_en then fail("err_en_o"); end if;
      if freeze_action_o /= m_act then fail("freeze_action_o"); end if;
      if soft_rst_o /= (m_soft_q and not test_mode_i) then fail("soft_rst_o"); end if;
      if halt_req_o /= m_halt then fail("halt_req_o"); end if;
      if abort_o /= (m_abort_q and not test_mode_i) then fail("abort_o"); end if;
      if irq_o /= m_irq_q then fail("irq_o " & std_ulogic'image(irq_o)); end if;
      if evt_en_o /= m_een then fail("evt_en_o " & hex(evt_en_o) & ", model " & hex(m_een)); end if;
      if HAS_DMA /= 0 then
        if dma_tx_en_o /= m_dctl(0) or dma_rx_en_o /= m_dctl(1) or
           dma_burst_o /= m_dctl(3 downto 2) or dma_tx_wm_o /= m_dctl(15 downto 4) or
           dma_rx_wm_o /= m_dctl(27 downto 16) then
          fail("DMA control outputs");
        end if;
      elsif dma_tx_en_o /= '0' or dma_rx_en_o /= '0' or nz(dma_burst_o) or nz(dma_tx_wm_o) or
            nz(dma_rx_wm_o) then
        fail("DMA control outputs without HAS_DMA");
      end if;
    end procedure check_outputs;

    procedure model_edge is
      variable sft, wsel, we                     : boolean;
      variable off                               : natural;
      variable wm, w1, hw, swset, w1c, ow1c, mset, mclr, st : w32;
      variable aset, aclr                        : std_ulogic_vector(1 downto 0);
      variable fe_set, fe_clr, re_clr            : std_ulogic;
    begin
      sft  := (m_soft_q and not test_mode_i) = '1';
      wsel := wr_addr(9 downto 4) = "111111";
      off  := to_integer(unsigned(wr_addr(3 downto 0)));
      we   := wr_en = '1' and wsel and not exp_wr_bad(wr_addr);
      wm   := mask_of(wr_strb);
      w1   := wr_data and wm;
      st   := status_now;

      if wr_en = '1' then
        n_wr := n_wr + 1;
        if exp_wr_bad(wr_addr) then n_wr_bad := n_wr_bad + 1; end if;
        if not wsel then n_outside := n_outside + 1; end if;
        if we and wr_strb /= "1111" and wr_strb /= "0000" then n_partial := n_partial + 1; end if;
      end if;
      if rd_addr = "1111110110" then n_rd_bad := n_rd_bad + 1; end if;
      if nz(lvl32 and LEVEL and m_ien) then n_level := n_level + 1; end if;

      if nz(st and m_ien) and m_irq_q = '0' then n_irq_rise := n_irq_rise + 1; end if;
      m_irq_q := b2u(nz(st and m_ien));

      hw    := std_ulogic_vector(resize(unsigned(irq_event_i), 32)) and STICKY;
      swset := ZERO;
      w1c   := ZERO;
      ow1c  := ZERO;
      if we and off = O_ISET then swset := w1 and STICKY; end if;
      if we and off = O_IST  then w1c   := w1 and STICKY; end if;
      if we and off = O_IOVF then ow1c  := w1 and STICKY; end if;
      if sft then
        m_stk := ZERO;
        m_ovf := ZERO;
      else
        if nz(hw and w1c) then n_setwins := n_setwins + 1; end if;
        if nz(hw and m_stk) then n_ovf := n_ovf + 1; end if;
        if nz(swset) then n_swset := n_swset + 1; end if;
        m_ovf := (m_ovf and not ow1c) or (hw and m_stk);
        m_stk := (m_stk and not w1c) or hw or swset;
      end if;
      if we and off = O_IEN then m_ien := ((m_ien and not wm) or w1) and IMASK; end if;

      if we and off = O_CTRL then
        if wr_strb(0) = '1' then
          m_frz_en := wr_data(0);
          if HAS_FREEZE_ACT /= 0 then m_act := wr_data(2 downto 1); end if;
          m_err_en := wr_data(3);
        end if;
        if wr_strb(1) = '1' and HAS_HALT /= 0 then m_halt := wr_data(9); end if;
      end if;
      m_soft_q  := b2u(we and off = O_CTRL and w1(8) = '1');
      m_abort_q := b2u(we and off = O_CTRL and w1(10) = '1' and HAS_HALT /= 0);
      if sft then n_soft := n_soft + 1; end if;
      if m_soft_q = '1' and test_mode_i = '1' then n_soft_tm := n_soft_tm + 1; end if;
      if m_abort_q = '1' then n_abort := n_abort + 1; end if;

      if we and off = O_EEN then m_een := ((m_een and not wm) or w1) and EMASK; end if;
      mset := evt_miss_i and MMASK;
      mclr := ZERO;
      if we and off = O_EMISS then mclr := w1 and MMASK; end if;
      if sft then
        m_miss := ZERO;
      else
        if nz(mset) then n_miss := n_miss + 1; end if;
        if nz(mset and mclr) then n_miss_win := n_miss_win + 1; end if;
        m_miss := (m_miss and not mclr) or mset;
      end if;

      if HAS_DMA /= 0 then
        if we and off = O_DCTL then
          m_dctl := (m_dctl and not wm(27 downto 0)) or w1(27 downto 0);
        end if;
        aset := dma_rx_ack_err_i & dma_tx_ack_err_i;
        aclr := "00";
        if we and off = O_DSTAT then aclr := w1(1 downto 0); end if;
        if sft then
          m_ack := "00";
        else
          if nz(aset) then n_ack := n_ack + 1; end if;
          m_ack := (m_ack and not aclr) or aset;
        end if;
      end if;

      fe_set := b2u(HAS_FRAME_ERR /= 0) and frame_err_i;
      fe_clr := b2u(we and off = O_SSTAT and w1(2) = '1');
      re_clr := b2u(we and off = O_SSTAT and w1(3) = '1');
      if sft then
        m_fe := '0';
        m_re := '0';
      else
        if fe_set = '1' then n_fe := n_fe + 1; end if;
        if reg_err_i = '1' then n_re := n_re + 1; end if;
        m_fe := fe_set or (m_fe and not fe_clr);
        m_re := reg_err_i or (m_re and not re_clr);
      end if;
    end procedure model_edge;

    -- One clock cycle: apply the nx_* inputs at the rising edge; at the falling edge check
    -- the outputs and advance the model by the next rising edge.
    procedure cycle is
    begin
      wait until rising_edge(clk);
      rst_n            <= nx_rst;
      test_mode_i      <= nx_tm;
      wr_en            <= nx_we;
      wr_addr          <= nx_wa;
      wr_data          <= nx_wd;
      wr_strb          <= nx_ws;
      rd_addr          <= nx_ra;
      reg_err_i        <= nx_rerr;
      dbg_freeze_i     <= nx_frz;
      soft_busy_i      <= nx_busy;
      halted_i         <= nx_halted;
      frame_err_i      <= nx_fe;
      irq_level_i      <= nx_lvl;
      irq_event_i      <= nx_evt;
      evt_miss_i       <= nx_miss;
      dma_tx_ack_err_i <= nx_txe;
      dma_rx_ack_err_i <= nx_rxe;
      dma_level_i      <= nx_dlev;
      wait until falling_edge(clk);
      if rst_n = '1' then
        if not in_reset then
          check_outputs;
        end if;
        in_reset := false;
        model_edge;
      else
        model_reset;
        in_reset := true;
      end if;
    end procedure cycle;

    procedure quiet is
    begin
      nx_we     := '0';
      nx_rerr   := '0';
      nx_frz    := '0';
      nx_busy   := '0';
      nx_halted := '0';
      nx_fe     := '0';
      nx_lvl    := (others => '0');
      nx_evt    := (others => '0');
      nx_miss   := ZERO;
      nx_txe    := '0';
      nx_rxe    := '0';
      nx_dlev   := (others => '0');
      nx_tm     := '0';
    end procedure quiet;

    procedure idle(k : natural) is
    begin
      nx_we := '0';
      for i in 1 to k loop
        cycle;
      end loop;
    end procedure idle;

    -- A write is applied for one cycle (taken at the next rising edge); wr_en is low again
    -- from the following cycle on.
    procedure wr(o : natural; d : w32; s : std_ulogic_vector(3 downto 0)) is
    begin
      nx_we := '1';
      nx_wa := blk(o);
      nx_wd := d;
      nx_ws := s;
      cycle;
      nx_we := '0';
    end procedure wr;

    -- Read a block offset: rd_val (combinational) in the cycle rd_addr is applied
    procedure rd(o : natural; r : out w32) is
    begin
      nx_ra := blk(o);
      cycle;
      r := rd_val;
    end procedure rd;

    procedure expect_eq(what : string; got, exp : std_ulogic_vector) is
    begin
      if got /= exp then
        fail(what & ": " & hex(got) & ", expected " & hex(exp));
      end if;
    end procedure expect_eq;

    procedure do_reset(k : natural) is
    begin
      nx_rst := '0';
      quiet;
      for i in 1 to k loop
        cycle;
      end loop;
      nx_rst := '1';
      cycle;
    end procedure do_reset;

    function first_of(m : w32) return integer is
    begin
      for i in 0 to 31 loop
        if m(i) = '1' then
          return i;
        end if;
      end loop;
      return -1;
    end function first_of;

    function bit_at(i : natural) return w32 is
      variable r : w32 := ZERO;
    begin
      r(i) := '1';
      return r;
    end function bit_at;

    function ibit(i : natural) return std_ulogic_vector is
      variable r : std_ulogic_vector(IRQ_N - 1 downto 0) := (others => '0');
    begin
      r(i) := '1';
      return r;
    end function ibit;

    -------------------------------------------------------------------------
    -- Tests
    -------------------------------------------------------------------------
    procedure t_reset_values is
    begin
      do_reset(3);
      rd(O_ID, v);    expect_eq("STD_ID", v, STD_ID_C);
      rd(O_VER, v);   expect_eq("STD_VERSION", v, STD_VER_C);
      rd(O_PAR, v);   expect_eq("STD_PARAMS", v, STD_PAR_C);
      rd(O_CTRL, v);  expect_eq("STD_CTRL reset", v, x"00000009");
      rd(O_IST, v);   expect_eq("IRQ_STATUS reset", v, ZERO);
      rd(O_IEN, v);   expect_eq("IRQ_ENABLE reset", v, ZERO);
      rd(O_IOVF, v);  expect_eq("IRQ_OVF reset", v, ZERO);
      rd(O_EEN, v);   expect_eq("EVT_EN reset", v, ZERO);
      rd(O_EMISS, v); expect_eq("EVT_MISS reset", v, ZERO);
      rd(O_DCTL, v);  expect_eq("DMA_CTRL reset", v, ZERO);
      rd(O_DSTAT, v); expect_eq("DMA_STAT reset", v, ZERO);
      rd(O_SSTAT, v); expect_eq("STD_STAT reset", v, ZERO);
      if irq_o /= '0' or err_en_o /= '1' or soft_rst_o /= '0' then
        fail("reset outputs");
      end if;
    end procedure t_reset_values;

    procedure t_decode is
      type snap_t is array (0 to 15) of w32;
      variable snap : snap_t;
    begin
      for o in 0 to 15 loop
        rd(o, snap(o));
      end loop;
      wr(O_ID, ONES, "1111");
      wr(O_VER, ONES, "1111");
      wr(O_PAR, ONES, "1111");
      wr(O_OWNER, ONES, "1111");
      wr(16#E#, ONES, "1111");
      wr(16#F#, ONES, "1111");
      for o in 0 to 15 loop
        nx_we := '1';
        nx_wa := std_ulogic_vector(to_unsigned(o * 3 + 1, 6)) & std_ulogic_vector(to_unsigned(o, 4));
        nx_wd := ONES;
        nx_ws := "1111";
        cycle;
      end loop;
      nx_we := '0';
      for o in 0 to 15 loop
        rd(o, v);
        expect_eq("offset " & integer'image(o) & " unchanged", v, snap(o));
      end loop;
      nx_ra := "1111110110";
      nx_wa := "1111110001";
      cycle;
      if rd_bad /= '1' or rd_val /= ZERO then fail("IRQ_SET read"); end if;
      if wr_bad /= '1' then fail("STD_VERSION write not flagged"); end if;
      nx_ra := "0111110110";
      nx_wa := "0011110001";
      cycle;
      if rd_bad /= '0' or rd_val /= ZERO then fail("outside-block read"); end if;
      if wr_bad /= '0' then fail("outside-block write flagged"); end if;
    end procedure t_decode;

    procedure t_strobes is
      variable e : w32 := ZERO;
    begin
      for b in 0 to 3 loop
        wr(O_IEN, ONES, std_ulogic_vector(to_unsigned(2 ** b, 4)));
        e(8 * b + 7 downto 8 * b) := x"FF";
        rd(O_IEN, v);
        expect_eq("IRQ_ENABLE byte " & integer'image(b), v, e and IMASK);
      end loop;
      wr(O_IEN, ZERO, "0101");
      rd(O_IEN, v);
      expect_eq("IRQ_ENABLE bytes 0, 2 cleared", v, x"FF00FF00" and IMASK);
      wr(O_IEN, ZERO, "1111");
      if HAS_DMA /= 0 then
        wr(O_DCTL, ONES, "0010");
        rd(O_DCTL, v);
        expect_eq("DMA_CTRL byte 1", v, x"0000FF00");
        wr(O_DCTL, ZERO, "1111");
      end if;
      wr(O_CTRL, ZERO, "1110");
      rd(O_CTRL, v);
      expect_eq("STD_CTRL untouched by other bytes", v, x"00000009");
    end procedure t_strobes;

    procedure t_irq is
      variable s, l : integer;
    begin
      s := first_of(STICKY);
      l := first_of(LEVEL);
      wr(O_IEN, ONES, "1111");
      if s >= 0 then
        nx_evt := ibit(s);
        cycle;
        nx_evt := (others => '0');
        cycle;
        if irq_o /= '0' then fail("irq_o one cycle early"); end if;
        cycle;
        if irq_o /= '1' then fail("irq_o not set two edges after the event"); end if;
        nx_evt := ibit(s);
        cycle;
        nx_evt := (others => '0');
        rd(O_IOVF, v);
        expect_eq("IRQ_OVF", v, bit_at(s));
        nx_evt := ibit(s);
        nx_we  := '1';
        nx_wa  := blk(O_IST);
        nx_wd  := bit_at(s);
        nx_ws  := "1111";
        cycle;
        nx_evt := (others => '0');
        nx_we  := '0';
        rd(O_IST, v);
        expect_eq("set wins over W1C", v and bit_at(s), bit_at(s));
        wr(O_IST, ONES, "1111");
        wr(O_IOVF, ONES, "1111");
        rd(O_IST, v);
        expect_eq("W1C cleared", v and STICKY, ZERO);
        wr(O_ISET, ONES, "1111");
        rd(O_IST, v);
        expect_eq("IRQ_SET", v, STICKY);
        wr(O_IST, ONES, "1111");
      end if;
      if l >= 0 then
        nx_lvl := ibit(l);
        rd(O_IST, v);
        expect_eq("level cause high", v, bit_at(l));
        wr(O_IST, ONES, "1111");
        rd(O_IST, v);
        expect_eq("level cause not cleared by W1C", v, bit_at(l));
        nx_lvl := (others => '0');
        rd(O_IST, v);
        expect_eq("level cause low", v, ZERO);
      end if;
      idle(3);
      if irq_o /= '0' then fail("irq_o stuck"); end if;
      wr(O_IEN, ZERO, "1111");
    end procedure t_irq;

    procedure t_soft_reset is
      variable e : w32;
    begin
      wr(O_IEN, ONES, "1111");
      wr(O_ISET, ONES, "1111");
      if HAS_DMA /= 0 then wr(O_DCTL, x"0ABCDEF7", "1111"); end if;
      if EVT_N /= 0 then wr(O_EEN, ONES, "1111"); end if;
      nx_rerr := '1';
      nx_miss := ONES;
      nx_fe   := '1';
      nx_txe  := '1';
      nx_rxe  := '1';
      cycle;
      quiet;
      nx_tm := '1';
      wr(O_CTRL, x"00000109", "1111");
      cycle;
      if soft_rst_o /= '0' then fail("soft reset pulse in test mode"); end if;
      nx_tm := '0';
      rd(O_SSTAT, v);
      if v(3) /= '1' then fail("REG_ERR kept (test mode)"); end if;
      wr(O_CTRL, x"00000109", "1111");
      nx_ra := blk(O_SSTAT);
      cycle;
      if soft_rst_o /= '1' then fail("soft reset pulse missing"); end if;
      if rd_val(1) /= '1' then fail("SOFT_RST_BUSY not shown during the pulse"); end if;
      rd(O_IST, v);   expect_eq("IRQ_STATUS cleared", v and STICKY, ZERO);
      rd(O_IOVF, v);  expect_eq("IRQ_OVF cleared", v, ZERO);
      rd(O_EMISS, v); expect_eq("EVT_MISS cleared", v, ZERO);
      rd(O_SSTAT, v); expect_eq("STD_STAT cleared", v, ZERO);
      rd(O_DSTAT, v); expect_eq("DMA_STAT cleared", v, ZERO);
      rd(O_IEN, v);   expect_eq("IRQ_ENABLE kept", v, IMASK);
      rd(O_CTRL, v);  expect_eq("STD_CTRL kept", v, x"00000009");
      e := ZERO;
      if HAS_DMA /= 0 then e := x"0ABCDEF7"; end if;
      rd(O_DCTL, v);  expect_eq("DMA_CTRL kept", v, e);
      rd(O_EEN, v);   expect_eq("EVT_EN kept", v, EMASK);
      wr(O_IEN, ZERO, "1111");
      wr(O_EEN, ZERO, "1111");
      wr(O_DCTL, ZERO, "1111");
    end procedure t_soft_reset;

    procedure t_halt_abort is
      variable e : w32;
    begin
      wr(O_CTRL, x"0000060F", "1111");
      cycle;
      if abort_o /= b2u(HAS_HALT /= 0) then fail("abort pulse"); end if;
      e := x"00000009";
      if HAS_HALT /= 0 then e(9) := '1'; end if;
      if HAS_FREEZE_ACT /= 0 then e(2 downto 1) := "11"; end if;
      rd(O_CTRL, v);
      expect_eq("STD_CTRL halt / freeze action", v, e);
      nx_halted := '1';
      rd(O_SSTAT, v);
      if v(0) /= b2u(HAS_HALT /= 0) then fail("HALTED"); end if;
      nx_halted := '0';
      wr(O_CTRL, x"00000008", "1111");
      nx_frz := '1';
      cycle;
      if freeze_o /= '0' then fail("freeze_o with DBG_FREEZE_EN = 0"); end if;
      if err_en_o /= '1' then fail("err_en_o"); end if;
      wr(O_CTRL, x"00000001", "1111");
      cycle;
      if err_en_o /= '0' or freeze_o /= '1' then fail("err_en_o off / freeze_o on"); end if;
      nx_frz := '0';
      wr(O_CTRL, x"00000009", "1111");
    end procedure t_halt_abort;

    procedure t_events is
    begin
      wr(O_EEN, ONES, "1111");
      rd(O_EEN, v);
      expect_eq("EVT_EN mask", v, EMASK);
      nx_miss := ONES;
      cycle;
      nx_we := '1';
      nx_wa := blk(O_EMISS);
      nx_wd := ONES;
      nx_ws := "1111";
      cycle;
      nx_miss := ZERO;
      nx_we   := '0';
      rd(O_EMISS, v);
      expect_eq("EVT_MISS set wins", v, MMASK);
      wr(O_EMISS, ONES, "1111");
      rd(O_EMISS, v);
      expect_eq("EVT_MISS W1C", v, ZERO);
      wr(O_EEN, ZERO, "1111");
    end procedure t_events;

    procedure t_dma is
      variable e : w32;
    begin
      wr(O_DCTL, ONES, "1111");
      rd(O_DCTL, v);
      e := ZERO;
      if HAS_DMA /= 0 then e := x"0FFFFFFF"; end if;
      expect_eq("DMA_CTRL", v, e);
      nx_dlev := x"BEEF";
      nx_rxe  := '1';
      cycle;
      nx_rxe := '0';
      rd(O_DSTAT, v);
      e := ZERO;
      if HAS_DMA /= 0 then e := x"BEEF0002"; end if;
      expect_eq("DMA_STAT", v, e);
      wr(O_DSTAT, x"00000002", "1111");
      rd(O_DSTAT, v);
      e := ZERO;
      if HAS_DMA /= 0 then e := x"BEEF0000"; end if;
      expect_eq("DMA_STAT W1C", v, e);
      wr(O_DCTL, ZERO, "1111");
      nx_dlev := (others => '0');
    end procedure t_dma;

    procedure t_random(cycles, pw : natural) is
      variable x, y, z : w32;
    begin
      for i in 1 to cycles loop
        x := rnd;
        nx_we := b2u(to_integer(unsigned(x) mod 100) < pw);
        x := rnd;
        if unsigned(x(7 downto 0)) < 230 then
          nx_wa := "111111" & x(11 downto 8);
        else
          nx_wa := x(21 downto 12);
        end if;
        y := rnd;
        case x(25 downto 24) is
          when "00"   => nx_wd := y;
          when "01"   => nx_wd := ONES;
          when "10"   => nx_wd := bit_at(to_integer(unsigned(y(4 downto 0))));
          when others => nx_wd := y and x"00000109";
        end case;
        if x(27) = '1' then
          nx_ws := "1111";
        else
          nx_ws := y(31 downto 28);
        end if;
        z := rnd;
        if unsigned(z(7 downto 0)) < 230 then
          nx_ra := "111111" & z(11 downto 8);
        else
          nx_ra := z(21 downto 12);
        end if;
        x := rnd;
        y := rnd;
        if x(30) = '1' then
          nx_lvl := y(IRQ_N - 1 downto 0);
        end if;
        z := rnd;
        nx_evt  := (y(IRQ_N - 1 downto 0) and z(IRQ_N - 1 downto 0) and x(IRQ_N - 1 downto 0));
        nx_miss := x and z and (y(15 downto 0) & y(31 downto 16));
        x := rnd;
        nx_rerr   := b2u(x(3 downto 0) = "0000");
        nx_fe     := b2u(x(7 downto 4) = "0000");
        nx_txe    := b2u(x(11 downto 8) = "0000");
        nx_rxe    := b2u(x(15 downto 12) = "0000");
        nx_busy   := b2u(x(19 downto 16) = "0000");
        nx_halted := x(20);
        nx_frz    := x(21);
        nx_tm     := b2u(x(29 downto 24) = "000000");
        y := rnd;
        nx_dlev   := y(15 downto 0);
        cycle;
      end loop;
      quiet;
      cycle;
    end procedure t_random;

    procedure t_reset_mid is
    begin
      wr(O_IEN, ONES, "1111");
      wr(O_ISET, ONES, "1111");
      t_random(40, 50);
      do_reset(2);
      t_reset_values;
    end procedure t_reset_mid;

  begin
    model_reset;
    t_reset_values;
    t_decode;
    t_strobes;
    t_irq;
    t_soft_reset;
    t_halt_abort;
    t_events;
    t_dma;
    t_reset_mid;
    for s in 0 to 2 loop
      rng := x"13579BDF" + to_unsigned(s * 16#01010101#, 32);
      t_random(2000, 30);
      t_random(2000, 80);
    end loop;
    idle(4);

    if n_wr_bad = 0 or n_rd_bad = 0 or n_partial = 0 or n_outside = 0 or n_re = 0 or
       n_soft = 0 or n_soft_tm = 0 or n_irq_rise = 0 then
      fail("coverage: basic access / error / soft-reset cases not reached");
    end if;
    if nz(STICKY) and (n_setwins = 0 or n_ovf = 0 or n_swset = 0) then
      fail("coverage: sticky interrupt cases not reached");
    end if;
    if nz(LEVEL) and n_level = 0 then fail("coverage: level interrupt causes not reached"); end if;
    if nz(MMASK) and (n_miss = 0 or n_miss_win = 0) then fail("coverage: EVT_MISS not reached"); end if;
    if HAS_HALT /= 0 and n_abort = 0 then fail("coverage: ABORT not reached"); end if;
    if HAS_FRAME_ERR /= 0 and n_fe = 0 then fail("coverage: FRAME_ERR not reached"); end if;
    if HAS_DMA /= 0 and n_ack = 0 then fail("coverage: DMA ack errors not reached"); end if;

    if errors = 0 then
      report "PASS tb_claude_std_regs: IRQ_N=" & integer'image(IRQ_N) & " STICKY=" &
             hex(STICKY) & " DMA=" & integer'image(HAS_DMA) & " FA=" &
             integer'image(HAS_FREEZE_ACT) & " HALT=" & integer'image(HAS_HALT) & " FE=" &
             integer'image(HAS_FRAME_ERR) & " EVT_N=" & integer'image(EVT_N) & " MISS=" &
             hex(MMASK) & " (writes " & integer'image(n_wr) & ", set-wins " &
             integer'image(n_setwins) & ", ovf " & integer'image(n_ovf) & ", soft " &
             integer'image(n_soft) & ")";
    else
      report "FAIL tb_claude_std_regs: " & integer'image(errors) & " errors" severity error;
    end if;
    done <= true;
    wait;
  end process p_main;

end architecture sim;
