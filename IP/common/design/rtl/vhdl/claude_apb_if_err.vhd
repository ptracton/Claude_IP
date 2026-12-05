-- claude_apb_if_err.vhd - APB4 bus-to-regfile bridge with register access errors
-- (shared Claude IP component).
--
-- VHDL-2008 twin of claude_apb_if_err.sv. Spec: .agents/IP_SPEC_if_err.md. Identical to
-- claude_apb_if (same ports, timing and regfile access bus) plus the regfile's error
-- inputs wr_err (valid with wr_en) and rd_err (valid with rd_data), decision D-E3:
-- error response: PSLVERR in the completing ACCESS cycle (zero wait states).
-- The regfile decides what is an error and applies STD_CTRL.ERR_EN (D-E1); it drives
-- rd_data = 0 on an error read (D-E5). With wr_err = rd_err = 0 the bridge is
-- cycle-identical to claude_apb_if.
--
-- Generics:
--   DATA_W : data width, 8 / 16 / 32 / 64 (default 32)
--   ADDR_W : regfile word-address width, 1..10 (default 4)

library ieee;
use ieee.std_logic_1164.all;

entity claude_apb_if_err is
  generic (
    DATA_W : positive := 32;
    ADDR_W : positive := 4
  );
  port (
    -- APB4 bus signals (PCLK/PRESETn are routed to regfile/core above this module)
    PCLK    : in  std_ulogic;
    PRESETn : in  std_ulogic;
    PSEL    : in  std_ulogic;
    PENABLE : in  std_ulogic;
    PADDR   : in  std_ulogic_vector(11 downto 0);
    PWRITE  : in  std_ulogic;
    PWDATA  : in  std_ulogic_vector(DATA_W - 1 downto 0);
    PSTRB   : in  std_ulogic_vector(DATA_W / 8 - 1 downto 0);
    PRDATA  : out std_ulogic_vector(DATA_W - 1 downto 0);
    PREADY  : out std_ulogic;
    PSLVERR : out std_ulogic;

    -- Register-file write channel
    wr_en   : out std_ulogic;
    wr_addr : out std_ulogic_vector(ADDR_W - 1 downto 0);
    wr_data : out std_ulogic_vector(DATA_W - 1 downto 0);
    wr_strb : out std_ulogic_vector(DATA_W / 8 - 1 downto 0);

    -- Register-file read channel
    rd_en   : out std_ulogic;
    rd_addr : out std_ulogic_vector(ADDR_W - 1 downto 0);
    rd_data : in  std_ulogic_vector(DATA_W - 1 downto 0);

    -- Register-file error inputs (IP_SPEC_if_err.md)
    wr_err  : in  std_ulogic;  -- write is an error (valid with wr_en)
    rd_err  : in  std_ulogic   -- read is an error (valid with rd_data)
  );
end entity claude_apb_if_err;

architecture rtl of claude_apb_if_err is
begin

  -----------------------------------------------------------------------------
  -- Parameter checks (rtl.md 4f)
  -----------------------------------------------------------------------------
  assert DATA_W = 8 or DATA_W = 16 or DATA_W = 32 or DATA_W = 64
    report "claude_apb_if_err: DATA_W = " & integer'image(DATA_W) & " out of range (8, 16, 32, 64)"
    severity failure;
  assert ADDR_W >= 1 and ADDR_W <= 10
    report "claude_apb_if_err: ADDR_W = " & integer'image(ADDR_W) & " out of range [1, 10]"
    severity failure;

  -- Write path: full access phase, write direction
  wr_en   <= PSEL and PENABLE and PWRITE;
  wr_addr <= PADDR(ADDR_W + 1 downto 2);
  wr_data <= PWDATA;
  wr_strb <= PSTRB;

  -- Read path: issue rd_en in SETUP phase so regfile registered read data is
  -- stable during ACCESS phase when PRDATA must be valid.
  rd_en   <= PSEL and (not PENABLE) and (not PWRITE);
  rd_addr <= PADDR(ADDR_W + 1 downto 2);
  PRDATA  <= rd_data;

  -- APB handshake: zero wait states; PSLVERR only in the completing ACCESS cycle
  PREADY  <= '1';
  PSLVERR <= PSEL and PENABLE and wr_err when PWRITE = '1' else
             PSEL and PENABLE and rd_err;

  -- Suppress unused-port warnings: PCLK and PRESETn are routed above this module
  -- pragma translate_off
  -- pragma translate_on

end architecture rtl;
