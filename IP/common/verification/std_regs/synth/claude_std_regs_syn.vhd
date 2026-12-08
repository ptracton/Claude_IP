-- claude_std_regs_syn.vhd - Verification wrapper of claude_std_regs, VHDL-2008.
--
-- VHDL twin of claude_std_regs_syn.sv: same generics, ports and test patterns. Integer
-- generics become the DUT's vector generics (IRQ_STICKY = STICKY_HI & STICKY_LO,
-- EVT_MISS_MASK = MISS_HI & MISS_LO, 16 bits each); no logic of its own.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity claude_std_regs_syn is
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
  port (
    clk              : in  std_ulogic;
    rst_n            : in  std_ulogic;
    test_mode_i      : in  std_ulogic;
    wr_en            : in  std_ulogic;
    wr_addr          : in  std_ulogic_vector(9 downto 0);
    wr_data          : in  std_ulogic_vector(31 downto 0);
    wr_strb          : in  std_ulogic_vector(3 downto 0);
    rd_addr          : in  std_ulogic_vector(9 downto 0);
    rd_val           : out std_ulogic_vector(31 downto 0);
    wr_bad           : out std_ulogic;
    rd_bad           : out std_ulogic;
    reg_err_i        : in  std_ulogic;
    dbg_freeze_i     : in  std_ulogic;
    freeze_o         : out std_ulogic;
    err_en_o         : out std_ulogic;
    freeze_action_o  : out std_ulogic_vector(1 downto 0);
    soft_rst_o       : out std_ulogic;
    soft_busy_i      : in  std_ulogic;
    halt_req_o       : out std_ulogic;
    abort_o          : out std_ulogic;
    halted_i         : in  std_ulogic;
    frame_err_i      : in  std_ulogic;
    irq_level_i      : in  std_ulogic_vector(IRQ_N - 1 downto 0);
    irq_event_i      : in  std_ulogic_vector(IRQ_N - 1 downto 0);
    irq_o            : out std_ulogic;
    evt_en_o         : out std_ulogic_vector(31 downto 0);
    evt_miss_i       : in  std_ulogic_vector(31 downto 0);
    dma_tx_en_o      : out std_ulogic;
    dma_rx_en_o      : out std_ulogic;
    dma_burst_o      : out std_ulogic_vector(1 downto 0);
    dma_tx_wm_o      : out std_ulogic_vector(11 downto 0);
    dma_rx_wm_o      : out std_ulogic_vector(11 downto 0);
    dma_tx_ack_err_i : in  std_ulogic;
    dma_rx_ack_err_i : in  std_ulogic;
    dma_level_i      : in  std_ulogic_vector(15 downto 0)
  );
end entity claude_std_regs_syn;

architecture rtl of claude_std_regs_syn is

  constant STD_ID_C  : std_ulogic_vector(31 downto 0) := x"00FE1234";  -- CLAUDE_STD_TB_ID
  constant STD_VER_C : std_ulogic_vector(31 downto 0) := x"00010203";  -- CLAUDE_STD_TB_VERSION
  constant STD_PAR_C : std_ulogic_vector(31 downto 0) := x"43210100";  -- CLAUDE_STD_TB_PARAMS
  constant STICKY_C  : std_ulogic_vector(31 downto 0) :=
    std_ulogic_vector(to_unsigned(STICKY_HI, 16)) & std_ulogic_vector(to_unsigned(STICKY_LO, 16));
  constant MISS_C    : std_ulogic_vector(31 downto 0) :=
    std_ulogic_vector(to_unsigned(MISS_HI, 16)) & std_ulogic_vector(to_unsigned(MISS_LO, 16));

begin

  u_std : entity work.claude_std_regs
    generic map (
      STD_ID         => STD_ID_C,
      STD_VERSION    => STD_VER_C,
      STD_PARAMS     => STD_PAR_C,
      IRQ_N          => IRQ_N,
      IRQ_STICKY     => STICKY_C,
      HAS_DMA        => HAS_DMA,
      HAS_FREEZE_ACT => HAS_FREEZE_ACT,
      HAS_HALT       => HAS_HALT,
      HAS_FRAME_ERR  => HAS_FRAME_ERR,
      EVT_N          => EVT_N,
      EVT_MISS_MASK  => MISS_C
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

end architecture rtl;
