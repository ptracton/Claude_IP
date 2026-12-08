-- fifo_sync_axi4l.vhd - AXI4-Lite top of the FIFO register IP (VHDL-2008).
--
-- VHDL-2008 twin of fifo_sync_axi4l.sv: same generics and ports. Spec: .agents/IP_SPEC_fifo.md
-- v1.2 ("Bus versions"). Instantiates claude_axi4l_if_err (IP/common), fifo_regfile and
-- fifo_core. Contains no logic: port declarations and wiring only.
-- Generics and their ranges: see fifo_sync_axi4l.sv.

library ieee;
use ieee.std_logic_1164.all;

entity fifo_sync_axi4l is
  generic (
    DATA_W    : positive := 32;  -- bus width = entry width (32 or 64)
    DEPTH     : positive := 16;  -- entries
    BUS_SIDE  : natural  := 0;   -- 0 both, 1 push, 2 pop
    FWFT      : natural  := 0;   -- native read port (BUS_SIDE 1)
    MEM_STYLE : natural  := 0;   -- 0 flops, 1 RAM, 2 sram macro
    TECH      : natural  := 0;   -- sram technology (MEM_STYLE 2)
    ECC_EN    : natural  := 0;   -- 1 = SECDED per entry
    HAS_DMA   : natural  := 0;   -- 1 = DMA request / ack
    RST_POL   : natural  := 0    -- 0 = active-low; polarity carried by the bus reset pin
  );
  port (
    -- AXI4-Lite bus
    ACLK            : in  std_ulogic;                                  -- AXI clock
    ARESETn         : in  std_ulogic;                                  -- AXI active-low reset
    AWVALID         : in  std_ulogic;                                  -- write address valid
    AWREADY         : out std_ulogic;                                  -- write address ready
    AWADDR          : in  std_ulogic_vector(11 downto 0);              -- write byte address
    WVALID          : in  std_ulogic;                                  -- write data valid
    WREADY          : out std_ulogic;                                  -- write data ready
    WDATA           : in  std_ulogic_vector(DATA_W - 1 downto 0);      -- write data
    WSTRB           : in  std_ulogic_vector(DATA_W / 8 - 1 downto 0);  -- byte write enables
    BVALID          : out std_ulogic;                                  -- write response valid
    BREADY          : in  std_ulogic;                                  -- write response ready
    BRESP           : out std_ulogic_vector(1 downto 0);               -- write response (OKAY / SLVERR)
    ARVALID         : in  std_ulogic;                                  -- read address valid
    ARREADY         : out std_ulogic;                                  -- read address ready
    ARADDR          : in  std_ulogic_vector(11 downto 0);              -- read byte address
    RVALID          : out std_ulogic;                                  -- read data valid
    RREADY          : in  std_ulogic;                                  -- read data ready
    RDATA           : out std_ulogic_vector(DATA_W - 1 downto 0);      -- read data
    RRESP           : out std_ulogic_vector(1 downto 0);               -- read response (OKAY / SLVERR)

    -- Native FIFO ports (inputs the mode does not use are ignored, outputs 0)
    fifo_wr_en      : in  std_ulogic;                                  -- native push (BUS_SIDE 2)
    fifo_wr_data    : in  std_ulogic_vector(DATA_W - 1 downto 0);      -- native entry to push (BUS_SIDE 2)
    fifo_full       : out std_ulogic;                                  -- FIFO full (every mode)
    fifo_rd_en      : in  std_ulogic;                                  -- native pop (BUS_SIDE 1)
    fifo_rd_data    : out std_ulogic_vector(DATA_W - 1 downto 0);      -- native popped entry / head (BUS_SIDE 1)
    fifo_empty      : out std_ulogic;                                  -- FIFO empty (every mode)
    fifo_ecc_uncorr : out std_ulogic;                                  -- pulse with fifo_rd_data: uncorrectable (BUS_SIDE 1, ECC_EN 1)

    -- Side-band (IP_SPEC_sideband.md)
    irq_o           : out std_ulogic;                                  -- interrupt, level (IRQ_STATUS & IRQ_ENABLE)
    dbg_freeze_i    : in  std_ulogic;                                  -- debug freeze: DATA reads do not pop
    idle_o          : out std_ulogic;                                  -- no clock edges needed (registered)

    -- DMA request / acknowledge
    dma_tx_req_o    : out std_ulogic;                                  -- DMA: room for a unit (HAS_DMA 1)
    dma_tx_ack_i    : in  std_ulogic;                                  -- DMA: TX unit done (pulse)
    dma_rx_req_o    : out std_ulogic;                                  -- DMA: a unit to read (HAS_DMA 1)
    dma_rx_ack_i    : in  std_ulogic;                                  -- DMA: RX unit done (pulse)

    -- DFT
    test_mode_i     : in  std_ulogic;                                  -- scan test mode (0 in functional use)
    scan_en_i       : in  std_ulogic                                   -- scan shift enable (0 in functional use)
  );
end entity fifo_sync_axi4l;

architecture rtl of fifo_sync_axi4l is

  constant ADDR_W_C : positive := 10;  -- regfile word address: the whole 4 KiB window

  signal if_wr_en   : std_ulogic;                                  -- regbus write enable
  signal if_wr_addr : std_ulogic_vector(ADDR_W_C - 1 downto 0);    -- regbus write address
  signal if_wr_data : std_ulogic_vector(DATA_W - 1 downto 0);      -- regbus write data
  signal if_wr_strb : std_ulogic_vector(DATA_W / 8 - 1 downto 0);  -- regbus byte strobes
  signal if_rd_en   : std_ulogic;                                  -- regbus read enable
  signal if_rd_addr : std_ulogic_vector(ADDR_W_C - 1 downto 0);    -- regbus read address
  signal if_rd_data : std_ulogic_vector(DATA_W - 1 downto 0);      -- regbus read data
  signal if_wr_err  : std_ulogic;                                  -- regbus write error
  signal if_rd_err  : std_ulogic;                                  -- regbus read error
  signal bus_push        : std_ulogic;
  signal bus_push_data   : std_ulogic_vector(DATA_W - 1 downto 0);
  signal bus_pop         : std_ulogic;
  signal bus_act         : std_ulogic;
  signal clr_req         : std_ulogic;
  signal af_thresh       : std_ulogic_vector(15 downto 0);
  signal ae_thresh       : std_ulogic_vector(15 downto 0);
  signal ecc_inj         : std_ulogic_vector(1 downto 0);
  signal dma_tx_en       : std_ulogic;
  signal dma_rx_en       : std_ulogic;
  signal dma_burst       : std_ulogic_vector(1 downto 0);
  signal dma_tx_wm       : std_ulogic_vector(11 downto 0);
  signal dma_rx_wm       : std_ulogic_vector(11 downto 0);
  signal head_data       : std_ulogic_vector(DATA_W - 1 downto 0);
  signal st_empty        : std_ulogic;
  signal st_full         : std_ulogic;
  signal st_almost_empty : std_ulogic;
  signal st_almost_full  : std_ulogic;
  signal st_level        : std_ulogic_vector(15 downto 0);
  signal ev_overflow     : std_ulogic;
  signal ev_underflow    : std_ulogic;
  signal ev_ecc_corr     : std_ulogic;
  signal ev_ecc_uncorr   : std_ulogic;
  signal ev_tx_ack_err   : std_ulogic;
  signal ev_rx_ack_err   : std_ulogic;

begin

  -- Bus bridge (error-capable, IP_SPEC_if_err.md)
  u_bus_if : entity work.claude_axi4l_if_err
    generic map (
      DATA_W => DATA_W,
      ADDR_W => ADDR_W_C
    )
    port map (
      ACLK     => ACLK,
      ARESETn  => ARESETn,
      AWVALID  => AWVALID,
      AWREADY  => AWREADY,
      AWADDR   => AWADDR,
      WVALID   => WVALID,
      WREADY   => WREADY,
      WDATA    => WDATA,
      WSTRB    => WSTRB,
      BVALID   => BVALID,
      BREADY   => BREADY,
      BRESP    => BRESP,
      ARVALID  => ARVALID,
      ARREADY  => ARREADY,
      ARADDR   => ARADDR,
      RVALID   => RVALID,
      RREADY   => RREADY,
      RDATA    => RDATA,
      RRESP    => RRESP,
      wr_en    => if_wr_en,
      wr_addr  => if_wr_addr,
      wr_data  => if_wr_data,
      wr_strb  => if_wr_strb,
      rd_en    => if_rd_en,
      rd_addr  => if_rd_addr,
      rd_data  => if_rd_data,
      wr_err   => if_wr_err,
      rd_err   => if_rd_err
    );

  -- Register file
  u_regfile : entity work.fifo_regfile
    generic map (
      DATA_W    => DATA_W,
      DEPTH     => DEPTH,
      BUS_SIDE  => BUS_SIDE,
      FWFT      => FWFT,
      MEM_STYLE => MEM_STYLE,
      ECC_EN    => ECC_EN,
      HAS_DMA   => HAS_DMA,
      ADDR_W    => ADDR_W_C
    )
    port map (
      clk             => ACLK,
      rst_n           => ARESETn,
      wr_en           => if_wr_en,
      wr_addr         => if_wr_addr,
      wr_data         => if_wr_data,
      wr_strb         => if_wr_strb,
      rd_en           => if_rd_en,
      rd_addr         => if_rd_addr,
      rd_data         => if_rd_data,
      rd_peek         => '0',  -- no control-stream port (CTL_PORT is not offered)
      wr_err          => if_wr_err,
      rd_err          => if_rd_err,
      bus_push        => bus_push,
      bus_push_data   => bus_push_data,
      bus_pop         => bus_pop,
      bus_act         => bus_act,
      clr_req         => clr_req,
      af_thresh       => af_thresh,
      ae_thresh       => ae_thresh,
      ecc_inj         => ecc_inj,
      dma_tx_en       => dma_tx_en,
      dma_rx_en       => dma_rx_en,
      dma_burst       => dma_burst,
      dma_tx_wm       => dma_tx_wm,
      dma_rx_wm       => dma_rx_wm,
      head_data       => head_data,
      st_empty        => st_empty,
      st_full         => st_full,
      st_almost_empty => st_almost_empty,
      st_almost_full  => st_almost_full,
      st_level        => st_level,
      ev_overflow     => ev_overflow,
      ev_underflow    => ev_underflow,
      ev_ecc_corr     => ev_ecc_corr,
      ev_ecc_uncorr   => ev_ecc_uncorr,
      ev_tx_ack_err   => ev_tx_ack_err,
      ev_rx_ack_err   => ev_rx_ack_err,
      irq_o           => irq_o,
      dbg_freeze_i    => dbg_freeze_i,
      test_mode_i     => test_mode_i
    );

  -- Core
  u_core : entity work.fifo_core
    generic map (
      DATA_W    => DATA_W,
      DEPTH     => DEPTH,
      BUS_SIDE  => BUS_SIDE,
      FWFT      => FWFT,
      MEM_STYLE => MEM_STYLE,
      TECH      => TECH,
      ECC_EN    => ECC_EN,
      HAS_DMA   => HAS_DMA
    )
    port map (
      clk             => ACLK,
      rst_n           => ARESETn,
      bus_push        => bus_push,
      bus_push_data   => bus_push_data,
      bus_pop         => bus_pop,
      bus_act         => bus_act,
      clr_req         => clr_req,
      af_thresh       => af_thresh,
      ae_thresh       => ae_thresh,
      ecc_inj         => ecc_inj,
      dma_tx_en       => dma_tx_en,
      dma_rx_en       => dma_rx_en,
      dma_burst       => dma_burst,
      dma_tx_wm       => dma_tx_wm,
      dma_rx_wm       => dma_rx_wm,
      head_data       => head_data,
      st_empty        => st_empty,
      st_full         => st_full,
      st_almost_empty => st_almost_empty,
      st_almost_full  => st_almost_full,
      st_level        => st_level,
      ev_overflow     => ev_overflow,
      ev_underflow    => ev_underflow,
      ev_ecc_corr     => ev_ecc_corr,
      ev_ecc_uncorr   => ev_ecc_uncorr,
      ev_tx_ack_err   => ev_tx_ack_err,
      ev_rx_ack_err   => ev_rx_ack_err,
      fifo_wr_en      => fifo_wr_en,
      fifo_wr_data    => fifo_wr_data,
      fifo_full       => fifo_full,
      fifo_rd_en      => fifo_rd_en,
      fifo_rd_data    => fifo_rd_data,
      fifo_empty      => fifo_empty,
      fifo_ecc_uncorr => fifo_ecc_uncorr,
      idle_o          => idle_o,
      dma_tx_req_o    => dma_tx_req_o,
      dma_tx_ack_i    => dma_tx_ack_i,
      dma_rx_req_o    => dma_rx_req_o,
      dma_rx_ack_i    => dma_rx_ack_i,
      test_mode_i     => test_mode_i,
      scan_en_i       => scan_en_i
    );

end architecture rtl;
