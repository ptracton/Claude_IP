-- timer_axi4l.vhd — AXI4-Lite top-level of the timer IP (VHDL-2008).
--
-- Instantiates claude_axi4l_if_err (IP/common), timer_regfile and timer_core. Contains
-- no logic: port declarations, wiring and the parameter check.
-- Side-band (.agents/IP_SPEC_sideband.md, retrofit 2026-12-16): irq_o, dbg_freeze_i,
-- idle_o, the underflow event evt_underflow_o (IP_SPEC_event.md) and the DFT ports;
-- standard register block at 0xFC0 of the 4 KiB window; register access errors.
-- Port-for-port equivalent to timer_axi4l.sv.
--
-- Generics:
--   DATA_W  : data bus width, 32 only (checked below)
--   RST_POL : reset polarity, 0 = active-low (default; carried by the bus reset pin)

library ieee;
use ieee.std_logic_1164.all;

entity timer_axi4l is
  generic (
    DATA_W  : positive := 32; -- data bus width
    RST_POL : natural  := 0   -- 0 = active-low reset
  );
  port (
    -- AXI4-Lite global signals
    ACLK    : in  std_ulogic;                                   -- AXI clock
    ARESETn : in  std_ulogic;                                   -- AXI active-low reset

    -- Write address channel
    AWVALID : in  std_ulogic;                                   -- master write address valid
    AWREADY : out std_ulogic;                                   -- slave ready
    AWADDR  : in  std_ulogic_vector(11 downto 0);               -- write byte address

    -- Write data channel
    WVALID  : in  std_ulogic;                                   -- master write data valid
    WREADY  : out std_ulogic;                                   -- slave ready
    WDATA   : in  std_ulogic_vector(DATA_W - 1 downto 0);       -- write data
    WSTRB   : in  std_ulogic_vector(DATA_W / 8 - 1 downto 0);  -- byte enables

    -- Write response channel
    BVALID  : out std_ulogic;                                   -- slave response valid
    BREADY  : in  std_ulogic;                                   -- master ready
    BRESP   : out std_ulogic_vector(1 downto 0);                -- response

    -- Read address channel
    ARVALID : in  std_ulogic;                                   -- master read address valid
    ARREADY : out std_ulogic;                                   -- slave ready
    ARADDR  : in  std_ulogic_vector(11 downto 0);               -- read byte address

    -- Read data channel
    RVALID  : out std_ulogic;                                   -- slave data valid
    RREADY  : in  std_ulogic;                                   -- master ready
    RDATA   : out std_ulogic_vector(DATA_W - 1 downto 0);       -- read data
    RRESP   : out std_ulogic_vector(1 downto 0);                -- response

    -- Side-band (IP_SPEC_sideband.md)
    irq_o           : out std_ulogic;  -- interrupt, level (IRQ_STATUS & IRQ_ENABLE)
    dbg_freeze_i    : in  std_ulogic;  -- debug freeze: prescaler and counter hold
    idle_o          : out std_ulogic;  -- no clock edges needed (registered)

    -- Events (IP_SPEC_event.md)
    evt_underflow_o : out std_ulogic;  -- one-cycle pulse per underflow (EVT_EN(0))

    -- DFT
    test_mode_i     : in  std_ulogic;  -- scan test mode (0 in functional use)
    scan_en_i       : in  std_ulogic   -- scan shift enable (0 in functional use)
  );
end entity timer_axi4l;

architecture rtl of timer_axi4l is

  -- -------------------------------------------------------------------------
  -- Parameter checks (rtl.md 4f, IP_SPEC_sideband.md rule 6): the timer register
  -- file is 32 bits wide (doc/spec.md, timer.ip.yaml). Evaluated in a constant, so
  -- the check reports at elaboration before the fixed-width timer_regfile port maps
  -- below can fail on a size mismatch.
  -- -------------------------------------------------------------------------
  function params_ok (data_w : natural) return boolean is
  begin
    assert data_w = 32
      report "timer_axi4l: DATA_W = " & integer'image(data_w) & " out of range {32}"
      severity failure;
    return data_w = 32;
  end function params_ok;

  constant PARAMS_CHECKED : boolean := params_ok(DATA_W);

  constant ADDR_W : positive := 10;  -- regfile word address: the whole 4 KiB window

  -- Regbus
  signal if_wr_en      : std_ulogic;
  signal if_wr_addr    : std_ulogic_vector(ADDR_W - 1 downto 0);
  signal if_wr_data    : std_ulogic_vector(DATA_W - 1 downto 0);
  signal if_wr_strb    : std_ulogic_vector(DATA_W / 8 - 1 downto 0);
  signal if_rd_en      : std_ulogic;
  signal if_rd_addr    : std_ulogic_vector(ADDR_W - 1 downto 0);
  signal if_rd_data    : std_ulogic_vector(DATA_W - 1 downto 0);
  signal if_wr_err     : std_ulogic;
  signal if_rd_err     : std_ulogic;

  -- Register file <-> core
  signal ctrl_en       : std_ulogic;
  signal ctrl_mode     : std_ulogic;
  signal ctrl_prescale : std_ulogic_vector(7 downto 0);
  signal ctrl_restart  : std_ulogic;
  signal load_val      : std_ulogic_vector(DATA_W - 1 downto 0);
  signal freeze        : std_ulogic;
  signal soft_rst      : std_ulogic;
  signal evt_en        : std_ulogic;
  signal bus_act       : std_ulogic;
  signal hw_count_val  : std_ulogic_vector(DATA_W - 1 downto 0);
  signal hw_active     : std_ulogic;
  signal ev_underflow  : std_ulogic;

begin

  -- Bus bridge (error-capable, IP_SPEC_if_err.md)
  u_axi4l_if : entity work.claude_axi4l_if_err
    generic map (
      DATA_W => DATA_W,
      ADDR_W => ADDR_W
    )
    port map (
      ACLK    => ACLK,
      ARESETn => ARESETn,
      AWVALID => AWVALID,
      AWREADY => AWREADY,
      AWADDR  => AWADDR,
      WVALID  => WVALID,
      WREADY  => WREADY,
      WDATA   => WDATA,
      WSTRB   => WSTRB,
      BVALID  => BVALID,
      BREADY  => BREADY,
      BRESP   => BRESP,
      ARVALID => ARVALID,
      ARREADY => ARREADY,
      ARADDR  => ARADDR,
      RVALID  => RVALID,
      RREADY  => RREADY,
      RDATA   => RDATA,
      RRESP   => RRESP,
      wr_en   => if_wr_en,
      wr_addr => if_wr_addr,
      wr_data => if_wr_data,
      wr_strb => if_wr_strb,
      rd_en   => if_rd_en,
      rd_addr => if_rd_addr,
      rd_data => if_rd_data,
      wr_err  => if_wr_err,
      rd_err  => if_rd_err
    );

  -- Register file (standard block inside)
  u_regfile : entity work.timer_regfile
    port map (
      clk           => ACLK,
      rst_n         => ARESETn,
      wr_en         => if_wr_en,
      wr_addr       => if_wr_addr,
      wr_data       => if_wr_data,
      wr_strb       => if_wr_strb,
      rd_en         => if_rd_en,
      rd_addr       => if_rd_addr,
      rd_data       => if_rd_data,
      wr_err        => if_wr_err,
      rd_err        => if_rd_err,
      ctrl_en       => ctrl_en,
      ctrl_mode     => ctrl_mode,
      ctrl_prescale => ctrl_prescale,
      ctrl_restart  => ctrl_restart,
      load_val      => load_val,
      freeze        => freeze,
      soft_rst      => soft_rst,
      evt_en        => evt_en,
      bus_act       => bus_act,
      hw_count_val  => hw_count_val,
      hw_active     => hw_active,
      ev_underflow  => ev_underflow,
      irq_o         => irq_o,
      dbg_freeze_i  => dbg_freeze_i,
      test_mode_i   => test_mode_i
    );

  -- Core logic
  u_core : entity work.timer_core
    generic map (
      DATA_W => DATA_W
    )
    port map (
      clk             => ACLK,
      rst_n           => ARESETn,
      ctrl_en         => ctrl_en,
      ctrl_mode       => ctrl_mode,
      ctrl_prescale   => ctrl_prescale,
      ctrl_restart    => ctrl_restart,
      load_val        => load_val,
      freeze          => freeze,
      soft_rst        => soft_rst,
      evt_en          => evt_en,
      bus_act         => bus_act,
      hw_count_val    => hw_count_val,
      hw_active       => hw_active,
      ev_underflow    => ev_underflow,
      evt_underflow_o => evt_underflow_o,
      idle_o          => idle_o,
      test_mode_i     => test_mode_i
    );

  -- scan_en_i is used by the scan insertion flow, not by the RTL.

end architecture rtl;
