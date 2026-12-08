-- fifo_core.vhd - Core of the FIFO register IP (fifo_sync_<proto>), VHDL-2008.
--
-- VHDL-2008 twin of fifo_core.sv: same generics, ports and behaviour; the full
-- description is in the SV header. Spec: .agents/IP_SPEC_fifo.md v1.2.
--
--   - claude_fifo_sync with W = DATA_W; FWFT = 1 when the bus pops (BUS_SIDE 0 / 2).
--   - BUS_SIDE routing; unused native inputs ignored, outputs 0; fifo_full / fifo_empty
--     driven in every mode.
--   - Refused push / pop events; thresholds clipped to DEPTH.
--   - DMA requests (HAS_DMA = 1), registered; ready count = count minus the accepted
--     pushes of the last 4 cycles; ack with no request outstanding -> ev_*_ack_err.
--   - idle_o (BUS_SIDE 0 only) after 8 quiet cycles at any fill level, 0 in test mode;
--     0 with BUS_SIDE 1 / 2 (native port, no wake path). Reasons in the SV header.
--   - Flush (clr_req) gated by test_mode_i (DFT rule 2).
--
-- Design Compiler subset (VHDL2008CodingStyle.md): separate if-generates (no else
-- generate), no unary reductions, no out-port reads.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.claude_fifo_pkg.all;

entity fifo_core is
  generic (
    DATA_W    : positive := 32;  -- bus width = entry width (32 or 64)
    DEPTH     : positive := 16;  -- entries
    BUS_SIDE  : natural  := 0;   -- 0 both, 1 push, 2 pop
    FWFT      : natural  := 0;   -- native read port (BUS_SIDE 1)
    MEM_STYLE : natural  := 0;   -- 0 flops, 1 RAM, 2 sram macro
    TECH      : natural  := 0;   -- sram technology (MEM_STYLE 2)
    ECC_EN    : natural  := 0;   -- 1 = SECDED per entry
    HAS_DMA   : natural  := 0    -- 1 = DMA request / ack
  );
  port (
    clk             : in  std_ulogic;                              -- clock
    rst_n           : in  std_ulogic;                              -- sync active-low reset

    -- From the register file
    bus_push        : in  std_ulogic;                              -- bus write of DATA (push)
    bus_push_data   : in  std_ulogic_vector(DATA_W - 1 downto 0);  -- entry pushed by the bus
    bus_pop         : in  std_ulogic;                              -- bus read of DATA (pop)
    bus_act         : in  std_ulogic;                              -- any register access
    clr_req         : in  std_ulogic;                              -- flush request (pulse)
    af_thresh       : in  std_ulogic_vector(15 downto 0);          -- THRESH.AF_THRESH
    ae_thresh       : in  std_ulogic_vector(15 downto 0);          -- THRESH.AE_THRESH
    ecc_inj         : in  std_ulogic_vector(1 downto 0);           -- arm 1-bit (0) / 2-bit (1) error
    dma_tx_en       : in  std_ulogic;                              -- DMA_CTRL.TX_EN
    dma_rx_en       : in  std_ulogic;                              -- DMA_CTRL.RX_EN
    dma_burst       : in  std_ulogic_vector(1 downto 0);           -- DMA_CTRL.BURST
    dma_tx_wm       : in  std_ulogic_vector(11 downto 0);          -- DMA_CTRL.TX_WM
    dma_rx_wm       : in  std_ulogic_vector(11 downto 0);          -- DMA_CTRL.RX_WM

    -- To the register file
    head_data       : out std_ulogic_vector(DATA_W - 1 downto 0);  -- head entry (0 if none)
    st_empty        : out std_ulogic;                              -- no entry can be read
    st_full         : out std_ulogic;                              -- no room
    st_almost_empty : out std_ulogic;                              -- level <= ae threshold
    st_almost_full  : out std_ulogic;                              -- level >= af threshold
    st_level        : out std_ulogic_vector(15 downto 0);          -- fill level
    ev_overflow     : out std_ulogic;                              -- pulse: push refused
    ev_underflow    : out std_ulogic;                              -- pulse: pop refused
    ev_ecc_corr     : out std_ulogic;                              -- pulse: corrected entry
    ev_ecc_uncorr   : out std_ulogic;                              -- pulse: uncorrectable entry
    ev_tx_ack_err   : out std_ulogic;                              -- pulse: TX ack, no request
    ev_rx_ack_err   : out std_ulogic;                              -- pulse: RX ack, no request

    -- Native FIFO ports
    fifo_wr_en      : in  std_ulogic;                              -- push (BUS_SIDE 2)
    fifo_wr_data    : in  std_ulogic_vector(DATA_W - 1 downto 0);  -- entry to push (BUS_SIDE 2)
    fifo_full       : out std_ulogic;                              -- no room (every mode)
    fifo_rd_en      : in  std_ulogic;                              -- pop (BUS_SIDE 1)
    fifo_rd_data    : out std_ulogic_vector(DATA_W - 1 downto 0);  -- popped entry (BUS_SIDE 1)
    fifo_empty      : out std_ulogic;                              -- nothing to read (every mode)
    fifo_ecc_uncorr : out std_ulogic;                              -- pulse with fifo_rd_data

    -- Side-band
    idle_o          : out std_ulogic;                              -- no clock needed (registered)
    dma_tx_req_o    : out std_ulogic;                              -- room for a DMA unit
    dma_tx_ack_i    : in  std_ulogic;                              -- DMA TX unit done (pulse)
    dma_rx_req_o    : out std_ulogic;                              -- a DMA unit to read
    dma_rx_ack_i    : in  std_ulogic;                              -- DMA RX unit done (pulse)

    -- DFT
    test_mode_i     : in  std_ulogic;                              -- test mode: gates the flush
    scan_en_i       : in  std_ulogic                               -- scan shift enable
  );
end entity fifo_core;

architecture rtl of fifo_core is

  -- Derived constants (as the SV localparams)
  function core_fwft(bs : natural; fwft_g : natural) return natural is
  begin
    if bs = 1 then
      return fwft_g;
    end if;
    return 1;                                  -- the bus pops: FWFT head
  end function core_fwft;

  constant CW_C        : positive := fifo_cw(DEPTH);                -- count width
  constant CORE_FWFT_C : natural  := core_fwft(BUS_SIDE, FWFT);
  constant DEPTH17_C   : unsigned(16 downto 0) := to_unsigned(DEPTH, 17);

  signal core_wr_en      : std_ulogic;                              -- push into the FIFO
  signal core_wr_data    : std_ulogic_vector(DATA_W - 1 downto 0);  -- entry pushed
  signal core_rd_en      : std_ulogic;                              -- pop from the FIFO
  signal core_rd_data    : std_ulogic_vector(DATA_W - 1 downto 0);  -- popped entry / head
  signal core_full       : std_ulogic;                              -- FIFO full
  signal core_empty      : std_ulogic;                              -- FIFO empty
  signal core_ecc_corr   : std_ulogic;                              -- corrected entry
  signal core_ecc_uncorr : std_ulogic;                              -- uncorrectable entry
  signal clr             : std_ulogic;                              -- flush, gated in test mode
  signal count           : std_ulogic_vector(CW_C - 1 downto 0);    -- fill level
  signal af_core         : std_ulogic_vector(CW_C - 1 downto 0);    -- clipped thresholds
  signal ae_core         : std_ulogic_vector(CW_C - 1 downto 0);
  signal unused_ovf      : std_ulogic;                              -- core sticky flags (unused)
  signal unused_unf      : std_ulogic;
  signal dma_act         : std_ulogic;                              -- DMA request or ack

begin

  -----------------------------------------------------------------------------
  -- Parameter checks (rtl.md 4f); FWFT here (with BUS_SIDE 0 / 2 the core gets
  -- FWFT = 1); DEPTH, MEM_STYLE, TECH and ECC_EN in claude_fifo_sync
  -----------------------------------------------------------------------------
  assert DATA_W = 32 or DATA_W = 64
    report "fifo_core: DATA_W = " & integer'image(DATA_W) & " out of range {32, 64}"
    severity failure;
  assert BUS_SIDE <= 2
    report "fifo_core: BUS_SIDE = " & integer'image(BUS_SIDE) & " out of range [0, 2]"
    severity failure;
  assert FWFT <= 1
    report "fifo_core: FWFT = " & integer'image(FWFT) & " out of range [0, 1]"
    severity failure;
  assert HAS_DMA <= 1
    report "fifo_core: HAS_DMA = " & integer'image(HAS_DMA) & " out of range [0, 1]"
    severity failure;

  clr <= clr_req and not test_mode_i;

  -----------------------------------------------------------------------------
  -- BUS_SIDE routing (separate if-generates: DC rejects else-generate)
  -----------------------------------------------------------------------------
  gen_wr_native : if BUS_SIDE = 2 generate
    core_wr_en   <= fifo_wr_en;
    core_wr_data <= fifo_wr_data;
  end generate gen_wr_native;
  gen_wr_bus : if BUS_SIDE /= 2 generate
    core_wr_en   <= bus_push;
    core_wr_data <= bus_push_data;
  end generate gen_wr_bus;

  gen_rd_native : if BUS_SIDE = 1 generate
    core_rd_en      <= fifo_rd_en;
    fifo_rd_data    <= core_rd_data;
    fifo_ecc_uncorr <= core_ecc_uncorr;
  end generate gen_rd_native;
  gen_rd_bus : if BUS_SIDE /= 1 generate
    core_rd_en      <= bus_pop;
    fifo_rd_data    <= (others => '0');
    fifo_ecc_uncorr <= '0';
  end generate gen_rd_bus;

  gen_head : if CORE_FWFT_C = 1 generate
    head_data <= core_rd_data;
  end generate gen_head;
  gen_no_head : if CORE_FWFT_C /= 1 generate
    head_data <= (others => '0');            -- BUS_SIDE 1, FWFT 0: no visible head
  end generate gen_no_head;

  -----------------------------------------------------------------------------
  -- Thresholds clipped to DEPTH
  -----------------------------------------------------------------------------
  af_core <= std_ulogic_vector(DEPTH17_C(CW_C - 1 downto 0))
             when unsigned('0' & af_thresh) > DEPTH17_C else af_thresh(CW_C - 1 downto 0);
  ae_core <= std_ulogic_vector(DEPTH17_C(CW_C - 1 downto 0))
             when unsigned('0' & ae_thresh) > DEPTH17_C else ae_thresh(CW_C - 1 downto 0);

  -----------------------------------------------------------------------------
  -- FIFO
  -----------------------------------------------------------------------------
  u_fifo : entity work.claude_fifo_sync
    generic map (
      W         => DATA_W,
      DEPTH     => DEPTH,
      FWFT      => CORE_FWFT_C,
      MEM_STYLE => MEM_STYLE,
      TECH      => TECH,
      ECC_EN    => ECC_EN
    )
    port map (
      clk          => clk,
      rst_n        => rst_n,
      clr          => clr,
      wr_en        => core_wr_en,
      wr_data      => core_wr_data,
      full         => core_full,
      rd_en        => core_rd_en,
      rd_data      => core_rd_data,
      empty        => core_empty,
      count        => count,
      af_thresh    => af_core,
      ae_thresh    => ae_core,
      almost_full  => st_almost_full,
      almost_empty => st_almost_empty,
      overflow     => unused_ovf,
      underflow    => unused_unf,
      ecc_inj      => ecc_inj,
      ecc_corr     => core_ecc_corr,
      ecc_uncorr   => core_ecc_uncorr,
      test_mode_i  => test_mode_i,
      scan_en_i    => scan_en_i
    );

  st_full       <= core_full;
  st_empty      <= core_empty;
  fifo_full     <= core_full;
  fifo_empty    <= core_empty;
  st_level      <= std_ulogic_vector(resize(unsigned(count), 16));
  ev_ecc_corr   <= core_ecc_corr;
  ev_ecc_uncorr <= core_ecc_uncorr;

  -- Refused accesses (the core ignores wr_en / rd_en during a flush)
  ev_overflow  <= core_wr_en and core_full and not clr;
  ev_underflow <= core_rd_en and core_empty and not clr;

  -----------------------------------------------------------------------------
  -- DMA requests
  -----------------------------------------------------------------------------
  gen_dma : if HAS_DMA = 1 generate
    signal push_hist_q : std_ulogic_vector(3 downto 0);   -- accepted pushes, last 4 cycles
    signal push_acc    : std_ulogic;                      -- accepted push
    signal push_pend   : unsigned(16 downto 0);           -- number of them
    signal free_e      : unsigned(16 downto 0);           -- free entries
    signal ready_e     : unsigned(16 downto 0);           -- entries at the read port
    signal unit        : unsigned(16 downto 0);           -- DMA unit, 1 << BURST
    signal tx_thr      : unsigned(16 downto 0);           -- max(unit, TX_WM)
    signal rx_thr      : unsigned(16 downto 0);           -- max(unit, RX_WM)
    signal cnt17       : unsigned(16 downto 0);           -- count, 17 bits
    signal tx_req_d    : std_ulogic;
    signal rx_req_d    : std_ulogic;
    signal tx_req_q    : std_ulogic;
    signal rx_req_q    : std_ulogic;
    signal tx_out_q    : std_ulogic;                      -- request raised, not yet acked
    signal rx_out_q    : std_ulogic;
  begin
    push_acc  <= core_wr_en and not core_full and not clr;
    push_pend <= resize(unsigned'("" & push_hist_q(0)), 17) +
                 resize(unsigned'("" & push_hist_q(1)), 17) +
                 resize(unsigned'("" & push_hist_q(2)), 17) +
                 resize(unsigned'("" & push_hist_q(3)), 17);
    cnt17     <= resize(unsigned(count), 17);
    free_e    <= DEPTH17_C - cnt17;
    ready_e   <= cnt17 - push_pend when cnt17 > push_pend else (others => '0');
    unit      <= shift_left(to_unsigned(1, 17), to_integer(unsigned(dma_burst)));
    tx_thr    <= resize(unsigned(dma_tx_wm), 17) when resize(unsigned(dma_tx_wm), 17) > unit
                 else unit;
    rx_thr    <= resize(unsigned(dma_rx_wm), 17) when resize(unsigned(dma_rx_wm), 17) > unit
                 else unit;
    tx_req_d  <= dma_tx_en when BUS_SIDE /= 2 and free_e >= tx_thr else '0';
    rx_req_d  <= dma_rx_en when BUS_SIDE /= 1 and ready_e >= rx_thr else '0';

    -- Push history for the ready count
    p_push_hist : process (clk)
    begin
      if rising_edge(clk) then
        if rst_n = '0' then
          push_hist_q <= (others => '0');
        else
          push_hist_q <= push_hist_q(2 downto 0) & push_acc;
        end if;
      end if;
    end process p_push_hist;

    -- Registered requests and outstanding flags (an ack clears the flag)
    p_dma_req : process (clk)
    begin
      if rising_edge(clk) then
        if rst_n = '0' then
          tx_req_q <= '0';
          rx_req_q <= '0';
          tx_out_q <= '0';
          rx_out_q <= '0';
        else
          tx_req_q <= tx_req_d;
          rx_req_q <= rx_req_d;
          if dma_tx_ack_i = '1' then
            tx_out_q <= '0';
          else
            tx_out_q <= tx_out_q or tx_req_q;
          end if;
          if dma_rx_ack_i = '1' then
            rx_out_q <= '0';
          else
            rx_out_q <= rx_out_q or rx_req_q;
          end if;
        end if;
      end if;
    end process p_dma_req;

    dma_tx_req_o  <= tx_req_q;
    dma_rx_req_o  <= rx_req_q;
    ev_tx_ack_err <= dma_tx_ack_i and not (tx_out_q or tx_req_q);
    ev_rx_ack_err <= dma_rx_ack_i and not (rx_out_q or rx_req_q);
    dma_act       <= tx_req_q or rx_req_q or dma_tx_ack_i or dma_rx_ack_i;
  end generate gen_dma;

  gen_no_dma : if HAS_DMA /= 1 generate
    dma_tx_req_o  <= '0';
    dma_rx_req_o  <= '0';
    ev_tx_ack_err <= '0';
    ev_rx_ack_err <= '0';
    dma_act       <= '0';
  end generate gen_no_dma;

  -----------------------------------------------------------------------------
  -- idle_o
  -----------------------------------------------------------------------------
  gen_idle : if BUS_SIDE = 0 generate
    signal quiet   : std_ulogic;                     -- no access, DMA activity or flush
    signal quiet_q : std_ulogic_vector(6 downto 0);  -- previous seven cycles
    signal idle_q  : std_ulogic;                     -- registered idle_o
  begin
    quiet <= not bus_act and not dma_act and not clr_req;

    -- Quiet-cycle history and the registered idle output (0 in test mode)
    p_idle : process (clk)
    begin
      if rising_edge(clk) then
        if rst_n = '0' then
          quiet_q <= (others => '0');
          idle_q  <= '0';
        else
          quiet_q <= quiet_q(5 downto 0) & quiet;
          if quiet = '1' and quiet_q = "1111111" and test_mode_i = '0' then
            idle_q <= '1';
          else
            idle_q <= '0';
          end if;
        end if;
      end if;
    end process p_idle;

    idle_o <= idle_q;
  end generate gen_idle;

  gen_no_idle : if BUS_SIDE /= 0 generate
    idle_o <= '0';                           -- native port, no wake path: never idle
  end generate gen_no_idle;

end architecture rtl;
