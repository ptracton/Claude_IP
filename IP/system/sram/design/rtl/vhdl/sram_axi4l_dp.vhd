-- sram_axi4l_dp.vhd — AXI4-Lite dual-port top-level of the sram IP.
--
-- VHDL-2008 twin of sram_axi4l_dp.sv: instantiates claude_axi4l_mem_if (IP/common) per port
-- and claude_axi4l_if_err (IP/common), sram_core and sram_regfile (register port,
-- side-band retrofit 2026-12-16). Contains no logic — only port declarations and submodule
-- wiring. Generics as in sram_axi4l_dp.sv;
-- one-bit options are natural (0 / 1). Side-band ports of disabled options
-- are present; tie their inputs to 0.
-- Dual-port variant: two slave ports (A_*, B_*) on a two-port array (sram_core
-- DUAL_PORT = 1). Port B may be narrower or wider (WIDTH_B, same capacity).
-- Each port has its own clock and reset pins: with COMMON_CLK = 1 drive the
-- B clock from the same clock as the A clock (same-word conflicts complete
-- in the order A then B); with COMMON_CLK = 0 they are unrelated and
-- same-word collisions are undefined. With TECH_SKY130 port B is read-only;
-- TECH_SAED14 needs COMMON_CLK = 1.

library ieee;
use ieee.std_logic_1164.all;
use work.sram_pkg.all;

entity sram_axi4l_dp is
  generic (
    TECH             : natural  := TECH_GENERIC_C; -- technology (TECH_*_C)
    ADDR_W           : positive := 32;             -- bus byte-address width
    WIDTH            : positive := 32;             -- data width (multiple of 8)
    DEPTH            : positive := 1024;           -- words (power of two)
    BYTE_EN          : natural  := 1;              -- byte-lane writes (0 / 1)
    PARTIAL_WR_ERR   : natural  := 1;              -- BYTE_EN = 0: partial write errors
    READ_LATENCY     : positive := 1;              -- 1 or 2
    PWR_GATE         : natural  := 1;              -- power modes (0 / 1)
    ECC_EN           : natural  := 0;              -- SECDED (0 / 1)
    BANK_PG          : natural  := 0;              -- one power domain per bank (0 / 1)
    NUM_BANKS        : positive := 1;              -- banks (power of two)
    BIST_EN          : natural  := 0;              -- March C- engine (0 / 1)
    WIDTH_B          : natural := 0;             -- port B data width (multiple of 8); 0 = WIDTH
    BYTE_EN_B        : natural := 2;             -- port B byte-lane writes; 2 = BYTE_EN
    PARTIAL_WR_ERR_B : natural := 2;             -- port B partial-write error; 2 = PARTIAL_WR_ERR
    READ_LATENCY_B   : natural := 0;             -- port B: 1 or 2; 0 = READ_LATENCY
    COMMON_CLK       : natural  := 1;              -- 1: B clock is A's clock; 0: separate
    INIT_FILE        : string   := "";             -- preload (GENERIC/FPGA)
    RST_POL          : natural  := 0               -- 0 = active-low (reset pins)
  );
  port (
    -- Clocks and resets (B = A's clock when COMMON_CLK = 1)
    A_ACLK           : in  std_ulogic; -- port A bus clock (core, side-band)
    A_ARESETn        : in  std_ulogic; -- port A AXI active-low reset
    B_ACLK           : in  std_ulogic; -- port B bus clock
    B_ARESETn        : in  std_ulogic; -- port B AXI active-low reset

    -- AXI4-Lite bus, port A
    A_AWVALID        : in  std_ulogic;                                -- write address valid
    A_AWREADY        : out std_ulogic;                                -- write address accepted
    A_AWADDR         : in  std_ulogic_vector(ADDR_W - 1 downto 0);    -- write byte address
    A_WVALID         : in  std_ulogic;                                -- write data valid
    A_WREADY         : out std_ulogic;                                -- write data accepted
    A_WDATA          : in  std_ulogic_vector(WIDTH - 1 downto 0);     -- write data
    A_WSTRB          : in  std_ulogic_vector(WIDTH / 8 - 1 downto 0); -- write byte strobes
    A_BVALID         : out std_ulogic;                                -- write response valid
    A_BREADY         : in  std_ulogic;                                -- write response accepted
    A_BRESP          : out std_ulogic_vector(1 downto 0);             -- OKAY or SLVERR
    A_ARVALID        : in  std_ulogic;                                -- read address valid
    A_ARREADY        : out std_ulogic;                                -- read address accepted
    A_ARADDR         : in  std_ulogic_vector(ADDR_W - 1 downto 0);    -- read byte address
    A_RVALID         : out std_ulogic;                                -- read data valid
    A_RREADY         : in  std_ulogic;                                -- read data accepted
    A_RDATA          : out std_ulogic_vector(WIDTH - 1 downto 0);     -- read data
    A_RRESP          : out std_ulogic_vector(1 downto 0);             -- OKAY or SLVERR

    -- AXI4-Lite bus, port B
    B_AWVALID        : in  std_ulogic;                                  -- write address valid
    B_AWREADY        : out std_ulogic;                                  -- write address accepted
    B_AWADDR         : in  std_ulogic_vector(ADDR_W - 1 downto 0);      -- write byte address
    B_WVALID         : in  std_ulogic;                                  -- write data valid
    B_WREADY         : out std_ulogic;                                  -- write data accepted
    B_WDATA          : in  std_ulogic_vector(pick(WIDTH_B, 0, WIDTH) - 1 downto 0);     -- write data
    B_WSTRB          : in  std_ulogic_vector(pick(WIDTH_B, 0, WIDTH) / 8 - 1 downto 0); -- write byte strobes
    B_BVALID         : out std_ulogic;                                  -- write response valid
    B_BREADY         : in  std_ulogic;                                  -- write response accepted
    B_BRESP          : out std_ulogic_vector(1 downto 0);               -- OKAY or SLVERR
    B_ARVALID        : in  std_ulogic;                                  -- read address valid
    B_ARREADY        : out std_ulogic;                                  -- read address accepted
    B_ARADDR         : in  std_ulogic_vector(ADDR_W - 1 downto 0);      -- read byte address
    B_RVALID         : out std_ulogic;                                  -- read data valid
    B_RREADY         : in  std_ulogic;                                  -- read data accepted
    B_RDATA          : out std_ulogic_vector(pick(WIDTH_B, 0, WIDTH) - 1 downto 0);     -- read data
    B_RRESP          : out std_ulogic_vector(1 downto 0);               -- OKAY or SLVERR

    -- AXI4-Lite register port (4 KiB window, claude_axi4l_if_err;
    -- clock and reset: A_ACLK / A_ARESETn)
    R_AWVALID        : in  std_ulogic; -- register port: write address valid
    R_AWREADY        : out std_ulogic; -- register port: write address accepted
    R_AWADDR         : in  std_ulogic_vector(11 downto 0); -- register port: write byte address
    R_WVALID         : in  std_ulogic; -- register port: write data valid
    R_WREADY         : out std_ulogic; -- register port: write data accepted
    R_WDATA          : in  std_ulogic_vector(31 downto 0); -- register port: write data
    R_WSTRB          : in  std_ulogic_vector(3 downto 0); -- register port: write byte strobes
    R_BVALID         : out std_ulogic; -- register port: write response valid
    R_BREADY         : in  std_ulogic; -- register port: write response accepted
    R_BRESP          : out std_ulogic_vector(1 downto 0); -- register port: OKAY or SLVERR
    R_ARVALID        : in  std_ulogic; -- register port: read address valid
    R_ARREADY        : out std_ulogic; -- register port: read address accepted
    R_ARADDR         : in  std_ulogic_vector(11 downto 0); -- register port: read byte address
    R_RVALID         : out std_ulogic; -- register port: read data valid
    R_RREADY         : in  std_ulogic; -- register port: read data accepted
    R_RDATA          : out std_ulogic_vector(31 downto 0); -- register port: read data
    R_RRESP          : out std_ulogic_vector(1 downto 0); -- register port: OKAY or SLVERR

    -- Power modes (unchanged by the side-band retrofit)
    -- requested power mode per domain
    pwr_mode_req_i   : in  std_ulogic_vector(2 * num_domains(BANK_PG, NUM_BANKS) - 1 downto 0);
    -- power mode in effect per domain
    pwr_mode_ack_o   : out std_ulogic_vector(2 * num_domains(BANK_PG, NUM_BANKS) - 1 downto 0);

    -- BIST (BIST_EN; kept as pins for the planned mbist_ctrl)
    bist_start_i     : in  std_ulogic;                                  -- BIST: start (pulse)
    bist_done_o      : out std_ulogic;                                  -- BIST: finished (pulse)
    bist_fail_o      : out std_ulogic;                                  -- BIST: a word failed
    bist_fail_addr_o : out std_ulogic_vector(clog2(DEPTH) - 1 downto 0); -- BIST: first failing word

    -- Standard side-band (IP_SPEC_sideband.md)
    irq_o            : out std_ulogic; -- interrupt (level, registered)
    dbg_freeze_i     : in  std_ulogic; -- debug freeze (no effect in the sram)
    idle_o           : out std_ulogic; -- no clock edges needed

    -- Events (IP_SPEC_event.md; registered pulses, enabled by EVT_EN(3:0))
    evt_bus_err_o    : out std_ulogic; -- error response on a data port
    evt_ecc_corr_o   : out std_ulogic; -- ECC: corrected error
    evt_ecc_uncorr_o : out std_ulogic; -- ECC: uncorrectable error
    evt_clr_done_o   : out std_ulogic; -- clear pass finished

    -- DFT
    test_mode_i      : in  std_ulogic; -- scan test mode
    scan_en_i        : in  std_ulogic  -- scan shift enable
  );
end entity sram_axi4l_dp;

architecture rtl of sram_axi4l_dp is

  -- Port B options with the generics' "same as port A" defaults resolved
  -- (VHDL-93 form: Design Compiler does not accept a generic default that
  -- refers to another generic).
  constant WIDTH_B_C          : positive := pick(WIDTH_B, 0, WIDTH);
  constant BYTE_EN_B_C        : natural  := pick(BYTE_EN_B, 2, BYTE_EN);
  constant PARTIAL_WR_ERR_B_C : natural  := pick(PARTIAL_WR_ERR_B, 2, PARTIAL_WR_ERR);
  constant READ_LATENCY_B_C   : positive := pick(READ_LATENCY_B, 0, READ_LATENCY);

  -- Memory bus between the adapters and the core
  signal a_mem_req    : std_ulogic;
  signal a_mem_gnt    : std_ulogic;
  signal a_mem_we     : std_ulogic;
  signal a_mem_addr   : std_ulogic_vector(ADDR_W - 1 downto 0);
  signal a_mem_be     : std_ulogic_vector(WIDTH / 8 - 1 downto 0);
  signal a_mem_wdata  : std_ulogic_vector(WIDTH - 1 downto 0);
  signal a_mem_rvalid : std_ulogic;
  signal a_mem_rdata  : std_ulogic_vector(WIDTH - 1 downto 0);
  signal a_mem_err    : std_ulogic;
  signal b_mem_req    : std_ulogic;
  signal b_mem_gnt    : std_ulogic;
  signal b_mem_we     : std_ulogic;
  signal b_mem_addr   : std_ulogic_vector(ADDR_W - 1 downto 0);
  signal b_mem_be     : std_ulogic_vector(WIDTH_B_C / 8 - 1 downto 0);
  signal b_mem_wdata  : std_ulogic_vector(WIDTH_B_C - 1 downto 0);
  signal b_mem_rvalid : std_ulogic;
  signal b_mem_rdata  : std_ulogic_vector(WIDTH_B_C - 1 downto 0);
  signal b_mem_err    : std_ulogic;


  -- Register port and side-band signals (side-band retrofit 2026-12-16)
  signal r_wr_en       : std_ulogic;                      -- regbus write enable
  signal r_wr_addr     : std_ulogic_vector(9 downto 0);   -- regbus write word address
  signal r_wr_data     : std_ulogic_vector(31 downto 0);  -- regbus write data
  signal r_wr_strb     : std_ulogic_vector(3 downto 0);   -- regbus byte write enables
  signal r_rd_en       : std_ulogic;                      -- regbus read enable
  signal r_rd_addr     : std_ulogic_vector(9 downto 0);   -- regbus read word address
  signal r_rd_data     : std_ulogic_vector(31 downto 0);  -- regbus read data
  signal r_wr_err      : std_ulogic;                      -- regbus write error
  signal r_rd_err      : std_ulogic;                      -- regbus read error
  signal clr_req       : std_ulogic;                      -- CTRL.CLR pulse
  signal bist_start    : std_ulogic;                      -- CTRL.BIST_START or bist_start_i
  signal ecc_inj       : std_ulogic_vector(1 downto 0);   -- CTRL.ECC_INJ2 / ECC_INJ1
  signal core_busy     : std_ulogic;                      -- STATUS.BUSY
  signal core_quiet    : std_ulogic;                      -- core: nothing in flight
  signal ecc_armed     : std_ulogic_vector(1 downto 0);   -- STATUS.ECC_ARMED
  signal ev_bus_err    : std_ulogic;                      -- core pulse: error response
  signal ev_ecc_corr   : std_ulogic;                      -- core pulse: corrected error
  signal ev_ecc_uncorr : std_ulogic;                      -- core pulse: uncorrectable
  signal ev_clr_done   : std_ulogic;                      -- core pulse: clear done
  signal bist_done     : std_ulogic;                      -- bist_done_o
  signal bist_fail     : std_ulogic;                      -- bist_fail_o
  signal bist_fail_addr : std_ulogic_vector(clog2(DEPTH) - 1 downto 0);  -- bist_fail_addr_o
  -- pwr_mode_ack_o
  signal pwr_ack       : std_ulogic_vector(2 * num_domains(BANK_PG, NUM_BANKS) - 1 downto 0);
  signal evt           : std_ulogic_vector(3 downto 0);   -- event outputs

begin

  u_if_a : entity work.claude_axi4l_mem_if(rtl)
    generic map (
      DATA_W => WIDTH,
      ADDR_W => ADDR_W
    )
    port map (
      ACLK         => A_ACLK,
      ARESETn      => A_ARESETn,
      AWVALID      => A_AWVALID,
      AWREADY      => A_AWREADY,
      AWADDR       => A_AWADDR,
      WVALID       => A_WVALID,
      WREADY       => A_WREADY,
      WDATA        => A_WDATA,
      WSTRB        => A_WSTRB,
      BVALID       => A_BVALID,
      BREADY       => A_BREADY,
      BRESP        => A_BRESP,
      ARVALID      => A_ARVALID,
      ARREADY      => A_ARREADY,
      ARADDR       => A_ARADDR,
      RVALID       => A_RVALID,
      RREADY       => A_RREADY,
      RDATA        => A_RDATA,
      RRESP        => A_RRESP,
      mem_req_o    => a_mem_req,
      mem_gnt_i    => a_mem_gnt,
      mem_we_o     => a_mem_we,
      mem_addr_o   => a_mem_addr,
      mem_be_o     => a_mem_be,
      mem_wdata_o  => a_mem_wdata,
      mem_rvalid_i => a_mem_rvalid,
      mem_rdata_i  => a_mem_rdata,
      mem_err_i    => a_mem_err
    );

  u_if_b : entity work.claude_axi4l_mem_if(rtl)
    generic map (
      DATA_W => WIDTH_B_C,
      ADDR_W => ADDR_W
    )
    port map (
      ACLK         => B_ACLK,
      ARESETn      => B_ARESETn,
      AWVALID      => B_AWVALID,
      AWREADY      => B_AWREADY,
      AWADDR       => B_AWADDR,
      WVALID       => B_WVALID,
      WREADY       => B_WREADY,
      WDATA        => B_WDATA,
      WSTRB        => B_WSTRB,
      BVALID       => B_BVALID,
      BREADY       => B_BREADY,
      BRESP        => B_BRESP,
      ARVALID      => B_ARVALID,
      ARREADY      => B_ARREADY,
      ARADDR       => B_ARADDR,
      RVALID       => B_RVALID,
      RREADY       => B_RREADY,
      RDATA        => B_RDATA,
      RRESP        => B_RRESP,
      mem_req_o    => b_mem_req,
      mem_gnt_i    => b_mem_gnt,
      mem_we_o     => b_mem_we,
      mem_addr_o   => b_mem_addr,
      mem_be_o     => b_mem_be,
      mem_wdata_o  => b_mem_wdata,
      mem_rvalid_i => b_mem_rvalid,
      mem_rdata_i  => b_mem_rdata,
      mem_err_i    => b_mem_err
    );

  u_core : entity work.sram_core(rtl)
    generic map (
      TECH             => TECH,
      ADDR_W           => ADDR_W,
      WIDTH            => WIDTH,
      DEPTH            => DEPTH,
      BYTE_EN          => BYTE_EN,
      PARTIAL_WR_ERR   => PARTIAL_WR_ERR,
      READ_LATENCY     => READ_LATENCY,
      PWR_GATE         => PWR_GATE,
      ECC_EN           => ECC_EN,
      BANK_PG          => BANK_PG,
      NUM_BANKS        => NUM_BANKS,
      BIST_EN          => BIST_EN,
      DUAL_PORT        => 1,
      WIDTH_B          => WIDTH_B_C,
      BYTE_EN_B        => BYTE_EN_B_C,
      PARTIAL_WR_ERR_B => PARTIAL_WR_ERR_B_C,
      READ_LATENCY_B   => READ_LATENCY_B_C,
      COMMON_CLK       => COMMON_CLK,
      INIT_FILE        => INIT_FILE
    )
    port map (
      clk              => A_ACLK,
      rst_n            => A_ARESETn,
      clk_b            => B_ACLK,
      rst_b_n          => B_ARESETn,
      mem_req_i        => a_mem_req,
      mem_gnt_o        => a_mem_gnt,
      mem_we_i         => a_mem_we,
      mem_addr_i       => a_mem_addr,
      mem_be_i         => a_mem_be,
      mem_wdata_i      => a_mem_wdata,
      mem_rvalid_o     => a_mem_rvalid,
      mem_rdata_o      => a_mem_rdata,
      mem_err_o        => a_mem_err,
      mem_b_req_i      => b_mem_req,
      mem_b_gnt_o      => b_mem_gnt,
      mem_b_we_i       => b_mem_we,
      mem_b_addr_i     => b_mem_addr,
      mem_b_be_i       => b_mem_be,
      mem_b_wdata_i    => b_mem_wdata,
      mem_b_rvalid_o   => b_mem_rvalid,
      mem_b_rdata_o    => b_mem_rdata,
      mem_b_err_o      => b_mem_err,
      pwr_mode_req_i   => pwr_mode_req_i,
      pwr_mode_ack_o   => pwr_ack,
      clr_req_i        => clr_req,
      clr_done_o       => ev_clr_done,
      busy_o           => core_busy,
      bus_err_o        => ev_bus_err,
      quiet_o          => core_quiet,
      ecc_inj_i        => ecc_inj,
      ecc_corr_o       => ev_ecc_corr,
      ecc_uncorr_o     => ev_ecc_uncorr,
      ecc_armed_o      => ecc_armed,
      bist_start_i     => bist_start,
      bist_done_o      => bist_done,
      bist_fail_o      => bist_fail,
      bist_fail_addr_o => bist_fail_addr,
      test_mode_i      => test_mode_i
    );

  -----------------------------------------------------------------------------
  -- Register port (side-band retrofit 2026-12-16): bridge and register file
  -----------------------------------------------------------------------------
  u_reg_if : entity work.claude_axi4l_if_err
    generic map (
      DATA_W => 32,
      ADDR_W => 10
    )
    port map (
      ACLK    => A_ACLK,
      ARESETn => A_ARESETn,
      AWVALID => R_AWVALID,
      AWREADY => R_AWREADY,
      AWADDR  => R_AWADDR,
      WVALID  => R_WVALID,
      WREADY  => R_WREADY,
      WDATA   => R_WDATA,
      WSTRB   => R_WSTRB,
      BVALID  => R_BVALID,
      BREADY  => R_BREADY,
      BRESP   => R_BRESP,
      ARVALID => R_ARVALID,
      ARREADY => R_ARREADY,
      ARADDR  => R_ARADDR,
      RVALID  => R_RVALID,
      RREADY  => R_RREADY,
      RDATA   => R_RDATA,
      RRESP   => R_RRESP,
      wr_en   => r_wr_en,
      wr_addr => r_wr_addr,
      wr_data => r_wr_data,
      wr_strb => r_wr_strb,
      rd_en   => r_rd_en,
      rd_addr => r_rd_addr,
      rd_data => r_rd_data,
      wr_err  => r_wr_err,
      rd_err  => r_rd_err
    );

  u_regfile : entity work.sram_regfile(rtl)
    generic map (
      NPD   => num_domains(BANK_PG, NUM_BANKS),
      IDX_W => clog2(DEPTH)
    )
    port map (
      clk              => A_ACLK,
      rst_n            => A_ARESETn,
      wr_en            => r_wr_en,
      wr_addr          => r_wr_addr,
      wr_data          => r_wr_data,
      wr_strb          => r_wr_strb,
      rd_en            => r_rd_en,
      rd_addr          => r_rd_addr,
      rd_data          => r_rd_data,
      wr_err           => r_wr_err,
      rd_err           => r_rd_err,
      clr_req_o        => clr_req,
      bist_start_o     => bist_start,
      ecc_inj_o        => ecc_inj,
      core_busy_i      => core_busy,
      core_quiet_i     => core_quiet,
      bist_fail_i      => bist_fail,
      bist_fail_addr_i => bist_fail_addr,
      ecc_armed_i      => ecc_armed,
      pwr_mode_ack_i   => pwr_ack,
      ev_bus_err_i     => ev_bus_err,
      ev_ecc_corr_i    => ev_ecc_corr,
      ev_ecc_uncorr_i  => ev_ecc_uncorr,
      ev_clr_done_i    => ev_clr_done,
      ev_bist_done_i   => bist_done,
      pwr_mode_req_i   => pwr_mode_req_i,
      bist_start_i     => bist_start_i,
      irq_o            => irq_o,
      dbg_freeze_i     => dbg_freeze_i,
      idle_o           => idle_o,
      evt_o            => evt,
      test_mode_i      => test_mode_i
    );

  pwr_mode_ack_o   <= pwr_ack;
  bist_done_o      <= bist_done;
  bist_fail_o      <= bist_fail;
  bist_fail_addr_o <= bist_fail_addr;
  evt_bus_err_o    <= evt(0);
  evt_ecc_corr_o   <= evt(1);
  evt_ecc_uncorr_o <= evt(2);
  evt_clr_done_o   <= evt(3);
  -- scan_en_i: used by the scan insertion flow, not by the RTL

end architecture rtl;
