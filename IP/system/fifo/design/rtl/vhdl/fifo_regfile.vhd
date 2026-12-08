-- fifo_regfile.vhd - Register file of the FIFO register IP (fifo_sync_<proto>), VHDL-2008.
--
-- VHDL-2008 twin of fifo_regfile.sv: same generics, ports and behaviour; the full
-- description (DATA pops, access errors, W1C / set-wins, interrupts, debug freeze peeks,
-- CLEAR / SOFT_RST, ECC counters) is in the SV header. The standard block (0xFC0-0xFFF)
-- is the shared claude_std_regs (IP/common).
-- Layout: design/systemrdl/fifo.rdl (constants in fifo_reg_pkg, generated).
-- Spec: .agents/IP_SPEC_fifo.md v1.2, .agents/IP_SPEC_sideband.md.
--
-- Design Compiler subset (VHDL2008CodingStyle.md): separate if-generates, no unary
-- reductions, no out-port reads.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.fifo_reg_pkg.all;

entity fifo_regfile is
  generic (
    DATA_W    : positive := 32;  -- bus width (32 or 64)
    ADDR_W    : positive := 10;  -- regfile word-address width (must be 10)
    DEPTH     : positive := 16;  -- entries (CONFIG, THRESH reset)
    BUS_SIDE  : natural  := 0;   -- 0 both, 1 push, 2 pop
    FWFT      : natural  := 0;   -- native read port (CONFIG, STD_ID)
    MEM_STYLE : natural  := 0;   -- storage style (CONFIG, STD_ID)
    ECC_EN    : natural  := 0;   -- 1 = SECDED per entry
    HAS_DMA   : natural  := 0    -- 1 = DMA registers present
  );
  port (
    clk             : in  std_ulogic;                                 -- clock
    rst_n           : in  std_ulogic;                                 -- sync active-low reset

    -- Regbus write channel
    wr_en           : in  std_ulogic;                                 -- write enable (pulse)
    wr_addr         : in  std_ulogic_vector(ADDR_W - 1 downto 0);     -- word address
    wr_data         : in  std_ulogic_vector(DATA_W - 1 downto 0);     -- write data
    wr_strb         : in  std_ulogic_vector(DATA_W / 8 - 1 downto 0); -- byte write enables

    -- Regbus read channel
    rd_en           : in  std_ulogic;                                 -- read enable (pulse)
    rd_addr         : in  std_ulogic_vector(ADDR_W - 1 downto 0);     -- word address
    rd_data         : out std_ulogic_vector(DATA_W - 1 downto 0);     -- read data (next cycle)
    rd_peek         : in  std_ulogic;                                 -- read without side effects

    -- Regbus error outputs
    wr_err          : out std_ulogic;                                 -- write is an error
    rd_err          : out std_ulogic;                                 -- read is an error

    -- To the core
    bus_push        : out std_ulogic;                                 -- push wr_data
    bus_push_data   : out std_ulogic_vector(DATA_W - 1 downto 0);     -- entry to push
    bus_pop         : out std_ulogic;                                 -- pop the head
    bus_act         : out std_ulogic;                                 -- any register access
    clr_req         : out std_ulogic;                                 -- flush (pulse)
    af_thresh       : out std_ulogic_vector(15 downto 0);             -- THRESH.AF_THRESH
    ae_thresh       : out std_ulogic_vector(15 downto 0);             -- THRESH.AE_THRESH
    ecc_inj         : out std_ulogic_vector(1 downto 0);              -- ECC injection (pulse)
    dma_tx_en       : out std_ulogic;                                 -- DMA_CTRL.TX_EN
    dma_rx_en       : out std_ulogic;                                 -- DMA_CTRL.RX_EN
    dma_burst       : out std_ulogic_vector(1 downto 0);              -- DMA_CTRL.BURST
    dma_tx_wm       : out std_ulogic_vector(11 downto 0);             -- DMA_CTRL.TX_WM
    dma_rx_wm       : out std_ulogic_vector(11 downto 0);             -- DMA_CTRL.RX_WM

    -- From the core
    head_data       : in  std_ulogic_vector(DATA_W - 1 downto 0);     -- head entry
    st_empty        : in  std_ulogic;                                 -- FIFO empty
    st_full         : in  std_ulogic;                                 -- FIFO full
    st_almost_empty : in  std_ulogic;                                 -- level <= AE threshold
    st_almost_full  : in  std_ulogic;                                 -- level >= AF threshold
    st_level        : in  std_ulogic_vector(15 downto 0);             -- fill level
    ev_overflow     : in  std_ulogic;                                 -- push refused
    ev_underflow    : in  std_ulogic;                                 -- pop refused
    ev_ecc_corr     : in  std_ulogic;                                 -- corrected entry
    ev_ecc_uncorr   : in  std_ulogic;                                 -- uncorrectable entry
    ev_tx_ack_err   : in  std_ulogic;                                 -- TX ack, no request
    ev_rx_ack_err   : in  std_ulogic;                                 -- RX ack, no request

    -- Side-band
    irq_o           : out std_ulogic;                                 -- interrupt (registered)
    dbg_freeze_i    : in  std_ulogic;                                 -- debug freeze
    test_mode_i     : in  std_ulogic                                  -- DFT: gates soft reset
  );
end entity fifo_regfile;

architecture rtl of fifo_regfile is

  function b2u(b : boolean) return std_ulogic is
  begin
    if b then
      return '1';
    end if;
    return '0';
  end function b2u;

  function n2v(n : natural; w : positive) return std_ulogic_vector is
  begin
    return std_ulogic_vector(to_unsigned(n, w));
  end function n2v;

  constant BUS_PUSHES_C : boolean := BUS_SIDE /= 2;   -- DATA writable
  constant BUS_POPS_C   : boolean := BUS_SIDE /= 1;   -- DATA readable
  constant NIRQ_C       : positive := FIFO_IRQ_N;     -- 7 causes: (2:0) level, (6:3) sticky

  constant CONFIG_C   : std_ulogic_vector(31 downto 0) :=
    "0000000000" & n2v(ECC_EN, 1) & n2v(MEM_STYLE, 2) & n2v(FWFT, 1) & n2v(BUS_SIDE, 2) &
    n2v(DEPTH, 16);
  constant STD_ID_C   : std_ulogic_vector(31 downto 0) :=
    FIFO_TYPE_CODE & x"00" & n2v(HAS_DMA, 1) & b2u(DATA_W = 64) & n2v(ECC_EN, 1) &
    n2v(MEM_STYLE, 2) & n2v(FWFT, 1) & n2v(BUS_SIDE, 2);
  constant STD_VER_C  : std_ulogic_vector(31 downto 0) :=
    x"00" & FIFO_VERSION_MAJOR & FIFO_VERSION_MINOR & FIFO_VERSION_PATCH;
  constant STD_PAR_C  : std_ulogic_vector(31 downto 0) :=
    x"0000" & x"01" & "0000000" & n2v(HAS_DMA, 1);   -- IRQ_W = 1

  -- Access map. FIFO registers here; inside the standard block (0x3F0-0x3FF)
  -- claude_std_regs reports the errors (writes to STD_ID / VERSION / PARAMS, reads of
  -- IRQ_SET).
  function wr_ok(a : std_ulogic_vector) return boolean is
  begin
    return (a = FIFO_DATA_OFFSET and BUS_PUSHES_C) or
           a = FIFO_STATUS_OFFSET or a = FIFO_CTRL_OFFSET or
           a = FIFO_THRESH_OFFSET or a = FIFO_ECC_CNT_OFFSET or
           unsigned(a) >= unsigned(FIFO_STD_ID_OFFSET);     -- standard block
  end function wr_ok;

  function rd_ok(a : std_ulogic_vector) return boolean is
  begin
    return (a = FIFO_DATA_OFFSET and BUS_POPS_C) or
           (unsigned(a) >= unsigned(FIFO_STATUS_OFFSET) and
            unsigned(a) <= unsigned(FIFO_ECC_CNT_OFFSET)) or
           unsigned(a) >= unsigned(FIFO_STD_ID_OFFSET);     -- standard block
  end function rd_ok;

  signal std_wr_bad, std_rd_bad   : std_ulogic;                      -- standard block errors
  signal wr_bad, rd_bad, we, peek : std_ulogic;
  signal wd, wm                   : std_ulogic_vector(31 downto 0);  -- data / strobe mask
  signal freeze, err_en, soft_rst : std_ulogic;                      -- from claude_std_regs
  signal reg_err                  : std_ulogic;                      -- any access error

  signal w_status, w_ctrl, w_thresh, w_ecc_cnt : std_ulogic;

  signal clr_q      : std_ulogic;                           -- CTRL.CLEAR pulse
  signal inj_q      : std_ulogic_vector(1 downto 0);        -- ECC injection pulse
  signal ae_q, af_q : std_ulogic_vector(15 downto 0);       -- THRESH

  signal stk_q, stk_set, stk_clr : std_ulogic_vector(3 downto 0);  -- STATUS sticky

  signal corr_q, uncorr_q : std_ulogic_vector(15 downto 0);      -- ECC_CNT

  signal std_rval             : std_ulogic_vector(31 downto 0);   -- standard block value
  signal irq_level, irq_event : std_ulogic_vector(NIRQ_C - 1 downto 0);
  signal std_frz_act_unused   : std_ulogic_vector(1 downto 0);    -- features not used
  signal std_halt_unused      : std_ulogic;
  signal std_abort_unused     : std_ulogic;
  signal std_evt_unused       : std_ulogic_vector(31 downto 0);

  signal rval     : std_ulogic_vector(31 downto 0);              -- 32-bit register value
  signal rd_d     : std_ulogic_vector(DATA_W - 1 downto 0);      -- read data to register
  signal rd_q     : std_ulogic_vector(DATA_W - 1 downto 0);      -- registered read data
  signal rd_err_q : std_ulogic;                                  -- registered read error

begin

  -----------------------------------------------------------------------------
  -- Parameter checks (rtl.md 4f); the others are checked in fifo_core
  -----------------------------------------------------------------------------
  assert ADDR_W = 10
    report "fifo_regfile: ADDR_W = " & integer'image(ADDR_W) & " out of range {10}"
    severity failure;

  -----------------------------------------------------------------------------
  -- Decode
  -----------------------------------------------------------------------------
  wr_bad  <= not b2u(wr_ok(wr_addr)) or std_wr_bad;
  rd_bad  <= not b2u(rd_ok(rd_addr)) or std_rd_bad;
  we      <= wr_en and not wr_bad;
  wd      <= wr_data(31 downto 0);
  gen_wm : for i in 0 to 3 generate
    wm(8 * i + 7 downto 8 * i) <= (others => wr_strb(i));
  end generate gen_wm;

  peek    <= rd_peek or freeze;
  wr_err  <= wr_bad and err_en;
  reg_err <= (wr_en and wr_bad) or (rd_en and rd_bad);

  w_status  <= we and b2u(wr_addr = FIFO_STATUS_OFFSET);
  w_ctrl    <= we and b2u(wr_addr = FIFO_CTRL_OFFSET);
  w_thresh  <= we and b2u(wr_addr = FIFO_THRESH_OFFSET);
  w_ecc_cnt <= we and b2u(wr_addr = FIFO_ECC_CNT_OFFSET);

  -----------------------------------------------------------------------------
  -- FIFO data path
  -----------------------------------------------------------------------------
  bus_push      <= wr_en and b2u(wr_addr = FIFO_DATA_OFFSET and BUS_PUSHES_C);
  bus_push_data <= wr_data;
  bus_pop       <= rd_en and b2u(rd_addr = FIFO_DATA_OFFSET and BUS_POPS_C) and not peek;
  bus_act       <= wr_en or rd_en;

  -----------------------------------------------------------------------------
  -- Command pulses: flush, ECC injection (registered)
  -----------------------------------------------------------------------------
  p_cmd : process (clk)
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        clr_q <= '0';
        inj_q <= "00";
      else
        clr_q <= w_ctrl and wm(FIFO_CTRL_CLEAR_LSB) and wd(FIFO_CTRL_CLEAR_LSB);
        if ECC_EN /= 0 then
          inj_q <= (w_ctrl and wm(FIFO_CTRL_ECC_INJ2_LSB) and wd(FIFO_CTRL_ECC_INJ2_LSB)) &
                   (w_ctrl and wm(FIFO_CTRL_ECC_INJ1_LSB) and wd(FIFO_CTRL_ECC_INJ1_LSB));
        else
          inj_q <= "00";
        end if;
      end if;
    end if;
  end process p_cmd;

  clr_req <= clr_q or soft_rst;               -- the same cycle for CLEAR and SOFT_RST
  ecc_inj <= inj_q;

  -----------------------------------------------------------------------------
  -- THRESH (configuration, kept by SOFT_RST)
  -----------------------------------------------------------------------------
  p_cfg : process (clk)
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        ae_q <= (others => '0');
        af_q <= n2v(DEPTH, 16);
      elsif w_thresh = '1' then
        ae_q <= (ae_q and not wm(15 downto 0))  or (wd(15 downto 0)  and wm(15 downto 0));
        af_q <= (af_q and not wm(31 downto 16)) or (wd(31 downto 16) and wm(31 downto 16));
      end if;
    end if;
  end process p_cfg;

  ae_thresh <= ae_q;
  af_thresh <= af_q;

  -----------------------------------------------------------------------------
  -- STATUS sticky flags (11:8): OVERFLOW, UNDERFLOW, ECC_CORR, ECC_UNCORR
  -----------------------------------------------------------------------------
  stk_set <= ev_ecc_uncorr & ev_ecc_corr & ev_underflow & ev_overflow;
  stk_clr <= wd(11 downto 8) and wm(11 downto 8) when w_status = '1' else "0000";

  -- STATUS sticky flags: set wins, SOFT_RST clears
  p_status : process (clk)
  begin
    if rising_edge(clk) then
      if rst_n = '0' or soft_rst = '1' then
        stk_q <= "0000";
      elsif (stk_set or stk_clr) /= "0000" then
        stk_q <= (stk_q and not stk_clr) or stk_set;
      end if;
    end if;
  end process p_status;

  -----------------------------------------------------------------------------
  -- ECC_CNT: saturating counters (ECC_EN = 1)
  -----------------------------------------------------------------------------
  gen_ecc_cnt : if ECC_EN /= 0 generate
    signal corr_clr, uncorr_clr : std_ulogic_vector(15 downto 0);  -- bits cleared
    signal corr_m, uncorr_m     : unsigned(15 downto 0);           -- after the clear
  begin
    corr_clr   <= wd(15 downto 0)  and wm(15 downto 0)  when w_ecc_cnt = '1' else x"0000";
    uncorr_clr <= wd(31 downto 16) and wm(31 downto 16) when w_ecc_cnt = '1' else x"0000";
    corr_m     <= unsigned(corr_q and not corr_clr);
    uncorr_m   <= unsigned(uncorr_q and not uncorr_clr);

    -- Counters: clear bits written with 1, then count (saturating); SOFT_RST clears
    p_ecc_cnt : process (clk)
    begin
      if rising_edge(clk) then
        if rst_n = '0' or soft_rst = '1' then
          corr_q   <= (others => '0');
          uncorr_q <= (others => '0');
        else
          if w_ecc_cnt = '1' or ev_ecc_corr = '1' then
            if corr_m = x"FFFF" or ev_ecc_corr = '0' then
              corr_q <= std_ulogic_vector(corr_m);
            else
              corr_q <= std_ulogic_vector(corr_m + 1);
            end if;
          end if;
          if w_ecc_cnt = '1' or ev_ecc_uncorr = '1' then
            if uncorr_m = x"FFFF" or ev_ecc_uncorr = '0' then
              uncorr_q <= std_ulogic_vector(uncorr_m);
            else
              uncorr_q <= std_ulogic_vector(uncorr_m + 1);
            end if;
          end if;
        end if;
      end if;
    end process p_ecc_cnt;
  end generate gen_ecc_cnt;

  gen_no_ecc_cnt : if ECC_EN = 0 generate
    corr_q   <= (others => '0');
    uncorr_q <= (others => '0');
  end generate gen_no_ecc_cnt;

  -----------------------------------------------------------------------------
  -- Standard block (0xFC0-0xFFF): claude_std_regs
  -----------------------------------------------------------------------------
  irq_level <= "0000" & st_almost_empty & st_almost_full & (not st_empty);
  irq_event <= ev_ecc_uncorr & ev_ecc_corr & ev_underflow & ev_overflow & "000";

  u_std : entity work.claude_std_regs
    generic map (
      STD_ID         => STD_ID_C,
      STD_VERSION    => STD_VER_C,
      STD_PARAMS     => STD_PAR_C,
      IRQ_N          => NIRQ_C,
      IRQ_STICKY     => FIFO_IRQ_STICKY_MASK,
      HAS_DMA        => HAS_DMA,
      HAS_FREEZE_ACT => 0,
      HAS_HALT       => 0,
      HAS_FRAME_ERR  => 0,
      EVT_N          => 0,
      EVT_MISS_MASK  => x"00000000"
    )
    port map (
      clk              => clk,
      rst_n            => rst_n,
      test_mode_i      => test_mode_i,
      wr_en            => wr_en,
      wr_addr          => wr_addr,
      wr_data          => wd,
      wr_strb          => wr_strb(3 downto 0),
      rd_addr          => rd_addr,
      rd_val           => std_rval,
      wr_bad           => std_wr_bad,
      rd_bad           => std_rd_bad,
      reg_err_i        => reg_err,
      dbg_freeze_i     => dbg_freeze_i,
      freeze_o         => freeze,
      err_en_o         => err_en,
      freeze_action_o  => std_frz_act_unused,
      soft_rst_o       => soft_rst,
      soft_busy_i      => '0',
      halt_req_o       => std_halt_unused,
      abort_o          => std_abort_unused,
      halted_i         => '0',
      frame_err_i      => '0',
      irq_level_i      => irq_level,
      irq_event_i      => irq_event,
      irq_o            => irq_o,
      evt_en_o         => std_evt_unused,
      evt_miss_i       => x"00000000",
      dma_tx_en_o      => dma_tx_en,
      dma_rx_en_o      => dma_rx_en,
      dma_burst_o      => dma_burst,
      dma_tx_wm_o      => dma_tx_wm,
      dma_rx_wm_o      => dma_rx_wm,
      dma_tx_ack_err_i => ev_tx_ack_err,
      dma_rx_ack_err_i => ev_rx_ack_err,
      dma_level_i      => st_level
    );

  -----------------------------------------------------------------------------
  -- Read path (registered, one cycle after rd_en)
  -----------------------------------------------------------------------------
  -- Register read mux (32-bit layout)
  p_rmux : process (all)
  begin
    rval <= std_rval;                         -- standard block; 0 elsewhere (CTRL, unmapped)
    if rd_addr = FIFO_STATUS_OFFSET then
      rval <= x"00000" & stk_q & "0000" & st_almost_full & st_almost_empty & st_full & st_empty;
    elsif rd_addr = FIFO_LEVEL_OFFSET then
      rval <= x"0000" & st_level;
    elsif rd_addr = FIFO_THRESH_OFFSET then
      rval <= af_q & ae_q;
    elsif rd_addr = FIFO_CONFIG_OFFSET then
      rval <= CONFIG_C;
    elsif rd_addr = FIFO_ECC_CNT_OFFSET then
      rval <= uncorr_q & corr_q;
    end if;
  end process p_rmux;

  p_rdata : process (all)
  begin
    rd_d <= (others => '0');
    if rd_bad = '0' then
      if rd_addr = FIFO_DATA_OFFSET or rd_addr = FIFO_PEEK_OFFSET then
        rd_d <= head_data;
      else
        rd_d(31 downto 0) <= rval;            -- 32-bit layout, upper bits 0 (D-F9)
      end if;
    end if;
  end process p_rdata;

  -- Registered read data and read error
  p_rd : process (clk)
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        rd_q     <= (others => '0');
        rd_err_q <= '0';
      elsif rd_en = '1' then
        rd_q     <= rd_d;
        rd_err_q <= rd_bad and err_en;
      end if;
    end if;
  end process p_rd;

  rd_data <= rd_q;
  rd_err  <= rd_err_q;

end architecture rtl;
