-- timer_wb.vhd — Wishbone B4 top-level of the timer IP (VHDL-2008).
--
-- Instantiates claude_wb_if_err (IP/common), timer_regfile and timer_core. Contains
-- no logic: port declarations, wiring and the parameter check.
-- Side-band (.agents/IP_SPEC_sideband.md, retrofit 2026-12-16): irq_o, dbg_freeze_i,
-- idle_o, the underflow event evt_underflow_o (IP_SPEC_event.md) and the DFT ports;
-- standard register block at 0xFC0 of the 4 KiB window; register access errors.
-- Port-for-port equivalent to timer_wb.sv.
--
-- Generics:
--   DATA_W  : data bus width, 32 only (checked below)
--   RST_POL : reset polarity, 0 = active-low (default; carried by the bus reset pin)

library ieee;
use ieee.std_logic_1164.all;

entity timer_wb is
  generic (
    DATA_W  : positive := 32; -- data bus width
    RST_POL : natural  := 0   -- 0 = active-low reset
  );
  port (
    -- Wishbone B4 signals
    CLK_I   : in  std_ulogic;                                   -- Wishbone clock
    RST_I   : in  std_ulogic;                                   -- synchronous active-high reset
    CYC_I   : in  std_ulogic;                                   -- bus cycle valid
    STB_I   : in  std_ulogic;                                   -- strobe
    WE_I    : in  std_ulogic;                                   -- 1=write
    ADR_I   : in  std_ulogic_vector(11 downto 0);               -- byte address
    DAT_I   : in  std_ulogic_vector(DATA_W - 1 downto 0);       -- write data
    SEL_I   : in  std_ulogic_vector(DATA_W / 8 - 1 downto 0);  -- byte selects
    DAT_O   : out std_ulogic_vector(DATA_W - 1 downto 0);       -- read data
    ACK_O   : out std_ulogic;                                   -- acknowledge
    ERR_O   : out std_ulogic;                                   -- error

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
end entity timer_wb;

architecture rtl of timer_wb is

  -- -------------------------------------------------------------------------
  -- Parameter checks (rtl.md 4f, IP_SPEC_sideband.md rule 6): the timer register
  -- file is 32 bits wide (doc/spec.md, timer.ip.yaml). Evaluated in a constant, so
  -- the check reports at elaboration before the fixed-width timer_regfile port maps
  -- below can fail on a size mismatch.
  -- -------------------------------------------------------------------------
  function params_ok (data_w : natural) return boolean is
  begin
    assert data_w = 32
      report "timer_wb: DATA_W = " & integer'image(data_w) & " out of range {32}"
      severity failure;
    return data_w = 32;
  end function params_ok;

  constant PARAMS_CHECKED : boolean := params_ok(DATA_W);

  constant ADDR_W : positive := 10;  -- regfile word address: the whole 4 KiB window

  signal rst_n : std_ulogic;  -- ~RST_I (Wishbone reset is active-high)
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

  -- Wishbone uses an active-high synchronous reset; active-low rst_n for regfile and core
  rst_n <= not RST_I;

  -- Bus bridge (error-capable, IP_SPEC_if_err.md)
  u_wb_if : entity work.claude_wb_if_err
    generic map (
      DATA_W => DATA_W,
      ADDR_W => ADDR_W
    )
    port map (
      CLK_I   => CLK_I,
      RST_I   => RST_I,
      CYC_I   => CYC_I,
      STB_I   => STB_I,
      WE_I    => WE_I,
      ADR_I   => ADR_I,
      DAT_I   => DAT_I,
      SEL_I   => SEL_I,
      DAT_O   => DAT_O,
      ACK_O   => ACK_O,
      ERR_O   => ERR_O,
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
      clk           => CLK_I,
      rst_n         => rst_n,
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
      clk             => CLK_I,
      rst_n           => rst_n,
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
