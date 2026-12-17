-- sram_axi4l.vhd — AXI4-Lite top-level of the sram IP.
--
-- VHDL-2008 twin of sram_axi4l.sv: instantiates claude_axi4l_mem_if (IP/common)
-- and claude_axi4l_if_err (IP/common), sram_core and sram_regfile (register port,
-- side-band retrofit 2026-12-16). Contains no logic — only port declarations and submodule
-- wiring. Generics as in sram_axi4l.sv;
-- one-bit options are natural (0 / 1). Side-band ports of disabled options
-- are present; tie their inputs to 0.

library ieee;
use ieee.std_logic_1164.all;
use work.sram_pkg.all;

entity sram_axi4l is
  generic (
    TECH           : natural  := TECH_GENERIC_C; -- technology (TECH_*_C)
    ADDR_W         : positive := 32;             -- bus byte-address width
    WIDTH          : positive := 32;             -- data width (multiple of 8)
    DEPTH          : positive := 1024;           -- words (power of two)
    BYTE_EN        : natural  := 1;              -- byte-lane writes (0 / 1)
    PARTIAL_WR_ERR : natural  := 1;              -- BYTE_EN = 0: partial write is an error
    READ_LATENCY   : positive := 1;              -- 1 or 2
    PWR_GATE       : natural  := 1;              -- power modes (0 / 1)
    ECC_EN         : natural  := 0;              -- SECDED (0 / 1)
    BANK_PG        : natural  := 0;              -- one power domain per bank (0 / 1)
    NUM_BANKS      : positive := 1;              -- banks (power of two)
    BIST_EN        : natural  := 0;              -- March C- engine (0 / 1)
    INIT_FILE      : string   := "";             -- preload (GENERIC/FPGA)
    RST_POL        : natural  := 0               -- 0 = active-low; polarity carried by ARESETn
  );
  port (
    -- AXI4-Lite bus
    ACLK             : in  std_ulogic;                                -- bus clock
    ARESETn          : in  std_ulogic;                                -- AXI active-low reset
    AWVALID          : in  std_ulogic;                                -- write address valid
    AWREADY          : out std_ulogic;                                -- write address accepted
    AWADDR           : in  std_ulogic_vector(ADDR_W - 1 downto 0);    -- write byte address
    WVALID           : in  std_ulogic;                                -- write data valid
    WREADY           : out std_ulogic;                                -- write data accepted
    WDATA            : in  std_ulogic_vector(WIDTH - 1 downto 0);     -- write data
    WSTRB            : in  std_ulogic_vector(WIDTH / 8 - 1 downto 0); -- write byte strobes
    BVALID           : out std_ulogic;                                -- write response valid
    BREADY           : in  std_ulogic;                                -- write response accepted
    BRESP            : out std_ulogic_vector(1 downto 0);             -- OKAY or SLVERR
    ARVALID          : in  std_ulogic;                                -- read address valid
    ARREADY          : out std_ulogic;                                -- read address accepted
    ARADDR           : in  std_ulogic_vector(ADDR_W - 1 downto 0);    -- read byte address
    RVALID           : out std_ulogic;                                -- read data valid
    RREADY           : in  std_ulogic;                                -- read data accepted
    RDATA            : out std_ulogic_vector(WIDTH - 1 downto 0);     -- read data
    RRESP            : out std_ulogic_vector(1 downto 0);             -- OKAY or SLVERR

    -- AXI4-Lite register port (4 KiB window, claude_axi4l_if_err;
    -- clock and reset: ACLK / ARESETn)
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
end entity sram_axi4l;

architecture rtl of sram_axi4l is

  -- Memory bus between the adapter and the core
  signal mem_req      : std_ulogic;
  signal mem_gnt      : std_ulogic;
  signal mem_we       : std_ulogic;
  signal mem_addr     : std_ulogic_vector(ADDR_W - 1 downto 0);
  signal mem_be       : std_ulogic_vector(WIDTH / 8 - 1 downto 0);
  signal mem_wdata    : std_ulogic_vector(WIDTH - 1 downto 0);
  signal mem_rvalid   : std_ulogic;
  signal mem_rdata    : std_ulogic_vector(WIDTH - 1 downto 0);
  signal mem_err      : std_ulogic;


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

  u_if : entity work.claude_axi4l_mem_if(rtl)
    generic map (
      DATA_W => WIDTH,
      ADDR_W => ADDR_W
    )
    port map (
      ACLK         => ACLK,
      ARESETn      => ARESETn,
      AWVALID      => AWVALID,
      AWREADY      => AWREADY,
      AWADDR       => AWADDR,
      WVALID       => WVALID,
      WREADY       => WREADY,
      WDATA        => WDATA,
      WSTRB        => WSTRB,
      BVALID       => BVALID,
      BREADY       => BREADY,
      BRESP        => BRESP,
      ARVALID      => ARVALID,
      ARREADY      => ARREADY,
      ARADDR       => ARADDR,
      RVALID       => RVALID,
      RREADY       => RREADY,
      RDATA        => RDATA,
      RRESP        => RRESP,
      mem_req_o    => mem_req,
      mem_gnt_i    => mem_gnt,
      mem_we_o     => mem_we,
      mem_addr_o   => mem_addr,
      mem_be_o     => mem_be,
      mem_wdata_o  => mem_wdata,
      mem_rvalid_i => mem_rvalid,
      mem_rdata_i  => mem_rdata,
      mem_err_i    => mem_err
    );

  u_core : entity work.sram_core(rtl)
    generic map (
      TECH           => TECH,
      ADDR_W         => ADDR_W,
      WIDTH          => WIDTH,
      DEPTH          => DEPTH,
      BYTE_EN        => BYTE_EN,
      PARTIAL_WR_ERR => PARTIAL_WR_ERR,
      READ_LATENCY   => READ_LATENCY,
      PWR_GATE       => PWR_GATE,
      ECC_EN         => ECC_EN,
      BANK_PG        => BANK_PG,
      NUM_BANKS      => NUM_BANKS,
      BIST_EN        => BIST_EN,
      DUAL_PORT      => 0,
      INIT_FILE      => INIT_FILE
    )
    port map (
      clk              => ACLK,
      rst_n            => ARESETn,
      clk_b            => ACLK,
      rst_b_n          => ARESETn,
      mem_req_i        => mem_req,
      mem_gnt_o        => mem_gnt,
      mem_we_i         => mem_we,
      mem_addr_i       => mem_addr,
      mem_be_i         => mem_be,
      mem_wdata_i      => mem_wdata,
      mem_rvalid_o     => mem_rvalid,
      mem_rdata_o      => mem_rdata,
      mem_err_o        => mem_err,
      mem_b_req_i      => '0',
      mem_b_gnt_o      => open,
      mem_b_we_i       => '0',
      mem_b_addr_i     => (others => '0'),
      mem_b_be_i       => (others => '0'),
      mem_b_wdata_i    => (others => '0'),
      mem_b_rvalid_o   => open,
      mem_b_rdata_o    => open,
      mem_b_err_o      => open,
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
      ACLK    => ACLK,
      ARESETn => ARESETn,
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
      clk              => ACLK,
      rst_n            => ARESETn,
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
