-- sram_regfile.vhd - Register port of the sram IP (sram_<proto>[_dp]).
--
-- VHDL-2008 twin of sram_regfile.sv (see it for the full description). Layout from
-- design/systemrdl/sram.rdl (constants in sram_reg_pkg). Added with the side-band
-- retrofit (2026-12-16).
--
--   - CTRL (0x000): CLR, BIST_START, ECC_INJ1, ECC_INJ2 are registered one-cycle pulses
--     to the core; CTRL reads 0. bist_start_i is ORed into the core's BIST start.
--   - STATUS (BUSY, BIST_FAIL, ECC_ARMED), PWR_ACK, BIST_FAIL_ADDR: registered copies
--     of the core outputs, read-only.
--   - Access errors: unmapped addresses, writes to read-only registers, and the
--     standard block's own cases; wr_err / rd_err only with STD_CTRL.ERR_EN = 1.
--   - Interrupt causes (sticky): 0 BUS_ERR, 1 ECC_CORR, 2 ECC_UNCORR, 3 CLR_DONE,
--     4 BIST_DONE. Events evt_o(3:0) = core pulse and EVT_EN, registered.
--   - SOFT_RST clears the standard block's status and the event outputs only (the core
--     is not reset). Debug freeze has no effect. idle_o: three quiet cycles in a row,
--     registered, 0 in test mode.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.sram_reg_pkg.all;

entity sram_regfile is
  generic (
    NPD   : positive := 1;   -- power domains (2 bits each in PWR_ACK, <= 16)
    IDX_W : positive := 10   -- BIST_FAIL_ADDR width (log2 DEPTH, <= 32)
  );
  port (
    clk              : in  std_ulogic;                              -- clock (port A)
    rst_n            : in  std_ulogic;                              -- sync active-low reset

    -- Regbus write channel
    wr_en            : in  std_ulogic;                              -- write enable (pulse)
    wr_addr          : in  std_ulogic_vector(9 downto 0);           -- word address
    wr_data          : in  std_ulogic_vector(31 downto 0);          -- write data
    wr_strb          : in  std_ulogic_vector(3 downto 0);           -- byte write enables

    -- Regbus read channel
    rd_en            : in  std_ulogic;                              -- read enable (pulse)
    rd_addr          : in  std_ulogic_vector(9 downto 0);           -- word address
    rd_data          : out std_ulogic_vector(31 downto 0);          -- read data (registered)

    -- Regbus error outputs (claude_<proto>_if_err)
    wr_err           : out std_ulogic;                              -- write is an error
    rd_err           : out std_ulogic;                              -- read is an error

    -- To the core
    clr_req_o        : out std_ulogic;                              -- clear the array (pulse)
    bist_start_o     : out std_ulogic;                              -- start March C- (pulse)
    ecc_inj_o        : out std_ulogic_vector(1 downto 0);           -- arm 1-bit / 2-bit error

    -- From the core
    core_busy_i      : in  std_ulogic;                              -- STATUS.BUSY source
    core_quiet_i     : in  std_ulogic;                              -- nothing in flight
    bist_fail_i      : in  std_ulogic;                              -- BIST: a word failed
    bist_fail_addr_i : in  std_ulogic_vector(IDX_W - 1 downto 0);   -- BIST: first failing word
    ecc_armed_i      : in  std_ulogic_vector(1 downto 0);           -- injection armed
    pwr_mode_ack_i   : in  std_ulogic_vector(2 * NPD - 1 downto 0); -- mode in effect
    ev_bus_err_i     : in  std_ulogic;                              -- error response (pulse)
    ev_ecc_corr_i    : in  std_ulogic;                              -- corrected error (pulse)
    ev_ecc_uncorr_i  : in  std_ulogic;                              -- uncorrectable (pulse)
    ev_clr_done_i    : in  std_ulogic;                              -- clear done (pulse)
    ev_bist_done_i   : in  std_ulogic;                              -- BIST done (pulse)

    -- Side-band
    pwr_mode_req_i   : in  std_ulogic_vector(2 * NPD - 1 downto 0); -- requested mode
    bist_start_i     : in  std_ulogic;                              -- BIST start pin (pulse)
    irq_o            : out std_ulogic;                              -- interrupt (registered)
    dbg_freeze_i     : in  std_ulogic;                              -- debug freeze (no effect)
    idle_o           : out std_ulogic;                              -- no clock edges needed
    evt_o            : out std_ulogic_vector(3 downto 0);           -- events
    test_mode_i      : in  std_ulogic                               -- DFT
  );
end entity sram_regfile;

architecture rtl of sram_regfile is

  function b2u(b : boolean) return std_ulogic is
  begin
    if b then
      return '1';
    end if;
    return '0';
  end function b2u;

  constant STD_ID_C  : std_ulogic_vector(31 downto 0) := SRAM_TYPE_CODE & x"0000";
  constant STD_VER_C : std_ulogic_vector(31 downto 0) :=
    x"00" & SRAM_VERSION_MAJOR & SRAM_VERSION_MINOR & SRAM_VERSION_PATCH;
  -- STD_PARAMS: 4 event outputs, IRQ_W 1; PWR_GATE (Q-channel ports) 0
  constant STD_PAR_C : std_ulogic_vector(31 downto 0) := x"00040100";

  -- Access map. sram registers here; inside the standard block (0x3F0-0x3FF)
  -- claude_std_regs reports the errors.
  function wr_ok(a : std_ulogic_vector) return boolean is
  begin
    return a = SRAM_CTRL_OFFSET or
           unsigned(a) >= unsigned(SRAM_STD_ID_OFFSET);   -- standard block
  end function wr_ok;

  function rd_ok(a : std_ulogic_vector) return boolean is
  begin
    return unsigned(a) <= unsigned(SRAM_BIST_FAIL_ADDR_OFFSET) or
           unsigned(a) >= unsigned(SRAM_STD_ID_OFFSET);   -- standard block
  end function rd_ok;

  signal std_wr_bad, std_rd_bad : std_ulogic;                      -- standard block errors
  signal wr_bad, rd_bad, we     : std_ulogic;
  signal wm                     : std_ulogic_vector(31 downto 0);  -- strobe mask
  signal err_en, reg_err        : std_ulogic;
  signal w_ctrl                 : std_ulogic;

  signal clr_q, bist_q          : std_ulogic;                      -- command pulses
  signal inj_q                  : std_ulogic_vector(1 downto 0);   -- ECC_INJ2 / ECC_INJ1

  signal busy_q, fail_q         : std_ulogic;                      -- STATUS copies
  signal armed_q                : std_ulogic_vector(1 downto 0);   -- STATUS.ECC_ARMED
  signal pwr_ack_q              : std_ulogic_vector(2 * NPD - 1 downto 0); -- PWR_ACK
  signal fail_addr_q            : std_ulogic_vector(IDX_W - 1 downto 0);   -- BIST_FAIL_ADDR

  signal std_rval               : std_ulogic_vector(31 downto 0);  -- standard block value
  signal irq_level, irq_event   : std_ulogic_vector(SRAM_IRQ_N - 1 downto 0);
  signal evt_en_all             : std_ulogic_vector(31 downto 0);  -- EVT_EN
  signal soft_rst               : std_ulogic;                      -- soft reset pulse
  signal freeze_unused          : std_ulogic;                      -- features not used
  signal std_frz_act_unused     : std_ulogic_vector(1 downto 0);
  signal std_halt_unused        : std_ulogic;
  signal std_abort_unused       : std_ulogic;
  signal std_dma_tx_unused      : std_ulogic;
  signal std_dma_rx_unused      : std_ulogic;
  signal std_dma_burst_unused   : std_ulogic_vector(1 downto 0);
  signal std_dma_tx_wm_unused   : std_ulogic_vector(11 downto 0);
  signal std_dma_rx_wm_unused   : std_ulogic_vector(11 downto 0);

  signal evt_q                  : std_ulogic_vector(3 downto 0);   -- event outputs
  signal quiet                  : std_ulogic;                      -- nothing in flight
  signal quiet_q                : std_ulogic_vector(1 downto 0);   -- two cycles before
  signal idle_q                 : std_ulogic;                      -- idle_o

  signal rval                   : std_ulogic_vector(31 downto 0);  -- register value
  signal rd_q                   : std_ulogic_vector(31 downto 0);  -- registered read data
  signal rd_err_q               : std_ulogic;                      -- registered read error

begin

  -----------------------------------------------------------------------------
  -- Parameter checks (IP_SPEC_sideband.md rule 6)
  -----------------------------------------------------------------------------
  assert NPD <= 16
    report "sram: NUM_BANKS = " & integer'image(NPD) &
           " (power domains) out of range 1-16 with BANK_PG = 1"
    severity failure;
  assert IDX_W <= 32
    report "sram: log2(DEPTH) = " & integer'image(IDX_W) & " out of range 1-32"
    severity failure;

  -----------------------------------------------------------------------------
  -- Decode
  -----------------------------------------------------------------------------
  wr_bad <= not b2u(wr_ok(wr_addr)) or std_wr_bad;
  rd_bad <= not b2u(rd_ok(rd_addr)) or std_rd_bad;
  we     <= wr_en and not wr_bad;
  gen_wm : for i in 0 to 3 generate
    wm(8 * i + 7 downto 8 * i) <= (others => wr_strb(i));
  end generate gen_wm;

  wr_err  <= wr_bad and err_en;
  reg_err <= (wr_en and wr_bad) or (rd_en and rd_bad);
  w_ctrl  <= we and b2u(wr_addr = SRAM_CTRL_OFFSET);

  -----------------------------------------------------------------------------
  -- CTRL command pulses, the cycle after the write
  -----------------------------------------------------------------------------
  p_cmd : process(clk) is
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        clr_q  <= '0';
        bist_q <= '0';
        inj_q  <= "00";
      else
        clr_q    <= w_ctrl and wm(SRAM_CTRL_CLR_LSB) and wr_data(SRAM_CTRL_CLR_LSB);
        bist_q   <= w_ctrl and wm(SRAM_CTRL_BIST_START_LSB) and
                    wr_data(SRAM_CTRL_BIST_START_LSB);
        inj_q(0) <= w_ctrl and wm(SRAM_CTRL_ECC_INJ1_LSB) and wr_data(SRAM_CTRL_ECC_INJ1_LSB);
        inj_q(1) <= w_ctrl and wm(SRAM_CTRL_ECC_INJ2_LSB) and wr_data(SRAM_CTRL_ECC_INJ2_LSB);
      end if;
    end if;
  end process p_cmd;

  clr_req_o    <= clr_q;
  bist_start_o <= bist_q or bist_start_i;
  ecc_inj_o    <= inj_q;

  -----------------------------------------------------------------------------
  -- Hardware-updated copies: STATUS, PWR_ACK, BIST_FAIL_ADDR
  -----------------------------------------------------------------------------
  p_hw : process(clk) is
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        busy_q      <= '0';
        fail_q      <= '0';
        armed_q     <= "00";
        pwr_ack_q   <= (others => '0');
        fail_addr_q <= (others => '0');
      else
        busy_q      <= core_busy_i;
        fail_q      <= bist_fail_i;
        armed_q     <= ecc_armed_i;
        pwr_ack_q   <= pwr_mode_ack_i;
        fail_addr_q <= bist_fail_addr_i;
      end if;
    end if;
  end process p_hw;

  -----------------------------------------------------------------------------
  -- Standard block (0xFC0-0xFFF): claude_std_regs
  -----------------------------------------------------------------------------
  irq_level <= (others => '0');
  irq_event <= ev_bist_done_i & ev_clr_done_i & ev_ecc_uncorr_i & ev_ecc_corr_i &
               ev_bus_err_i;

  u_std : entity work.claude_std_regs
    generic map (
      STD_ID         => STD_ID_C,
      STD_VERSION    => STD_VER_C,
      STD_PARAMS     => STD_PAR_C,
      IRQ_N          => SRAM_IRQ_N,
      IRQ_STICKY     => SRAM_IRQ_STICKY_MASK,
      HAS_DMA        => 0,
      HAS_FREEZE_ACT => 0,
      HAS_HALT       => 0,
      HAS_FRAME_ERR  => 0,
      EVT_N          => 4,
      EVT_MISS_MASK  => x"00000000"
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
      rd_val           => std_rval,
      wr_bad           => std_wr_bad,
      rd_bad           => std_rd_bad,
      reg_err_i        => reg_err,
      dbg_freeze_i     => dbg_freeze_i,
      freeze_o         => freeze_unused,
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
      evt_en_o         => evt_en_all,
      evt_miss_i       => x"00000000",
      dma_tx_en_o      => std_dma_tx_unused,
      dma_rx_en_o      => std_dma_rx_unused,
      dma_burst_o      => std_dma_burst_unused,
      dma_tx_wm_o      => std_dma_tx_wm_unused,
      dma_rx_wm_o      => std_dma_rx_wm_unused,
      dma_tx_ack_err_i => '0',
      dma_rx_ack_err_i => '0',
      dma_level_i      => x"0000"
    );

  -----------------------------------------------------------------------------
  -- Event outputs (registered; cleared by the soft reset)
  -----------------------------------------------------------------------------
  p_evt : process(clk) is
  begin
    if rising_edge(clk) then
      if rst_n = '0' or soft_rst = '1' then
        evt_q <= (others => '0');
      else
        evt_q <= (ev_clr_done_i & ev_ecc_uncorr_i & ev_ecc_corr_i & ev_bus_err_i) and
                 evt_en_all(3 downto 0);
      end if;
    end if;
  end process p_evt;

  evt_o <= evt_q;

  -----------------------------------------------------------------------------
  -- idle_o: three quiet cycles in a row, registered; 0 in test mode
  -----------------------------------------------------------------------------
  quiet <= core_quiet_i and not wr_en and not rd_en and not clr_q and not bist_q and
           not inj_q(0) and not inj_q(1) and not bist_start_i and not soft_rst and
           b2u(evt_q = "0000") and not ev_bus_err_i and not ev_ecc_corr_i and
           not ev_ecc_uncorr_i and not ev_clr_done_i and not ev_bist_done_i and
           b2u(pwr_mode_req_i = pwr_mode_ack_i);

  p_idle : process(clk) is
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        quiet_q <= "00";
        idle_q  <= '0';
      else
        quiet_q <= quiet_q(0) & quiet;
        idle_q  <= quiet and quiet_q(1) and quiet_q(0) and not test_mode_i;
      end if;
    end if;
  end process p_idle;

  idle_o <= idle_q;

  -----------------------------------------------------------------------------
  -- Read path (registered, one cycle after rd_en)
  -----------------------------------------------------------------------------
  p_rmux : process(all) is
  begin
    rval <= (others => '0');
    if rd_addr = SRAM_CTRL_OFFSET then
      rval <= (others => '0');   -- command pulses read 0
    elsif rd_addr = SRAM_STATUS_OFFSET then
      rval(SRAM_STATUS_BUSY_LSB)      <= busy_q;
      rval(SRAM_STATUS_BIST_FAIL_LSB) <= fail_q;
      rval(SRAM_STATUS_ECC_ARMED_LSB + 1 downto SRAM_STATUS_ECC_ARMED_LSB) <= armed_q;
    elsif rd_addr = SRAM_PWR_ACK_OFFSET then
      rval(2 * NPD - 1 downto 0) <= pwr_ack_q;
    elsif rd_addr = SRAM_BIST_FAIL_ADDR_OFFSET then
      rval(IDX_W - 1 downto 0) <= fail_addr_q;
    else
      rval <= std_rval;   -- standard block; 0 elsewhere (unmapped)
    end if;
  end process p_rmux;

  p_rd : process(clk) is
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        rd_q     <= (others => '0');
        rd_err_q <= '0';
      elsif rd_en = '1' then
        if rd_bad = '1' then
          rd_q <= (others => '0');
        else
          rd_q <= rval;
        end if;
        rd_err_q <= rd_bad and err_en;
      end if;
    end if;
  end process p_rd;

  rd_data <= rd_q;
  rd_err  <= rd_err_q;

end architecture rtl;
