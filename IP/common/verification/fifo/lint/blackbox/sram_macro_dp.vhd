-- sram_macro_dp.vhd (fifo/lint/blackbox) - lint-only black box of the sram IP's sram_macro_dp (VHDL), so
-- that verify_fifo.py --lint analyses and synthesizes claude_fifo_sync without the
-- signed-off sram files (their own flow lints them) and the component is bound in every
-- configuration. Same generics and ports; outputs 0. Never simulated or synthesized for
-- real (see fifo/lint/waivers.md).

library ieee;
use ieee.std_logic_1164.all;
use work.claude_fifo_pkg.all;

entity sram_macro_dp is
  generic (
    TECH       : natural  := 0;     -- technology (ignored)
    W          : positive := 32;    -- word width
    D          : positive := 1024;  -- words (power of two)
    NLANES     : positive := 4;     -- write lanes
    COMMON_CLK : natural  := 1      -- one clock (ignored)
  );
  port (
    a_clk       : in  std_ulogic;                                    -- port A clock
    a_cs_i      : in  std_ulogic;                                    -- port A chip select
    a_we_i      : in  std_ulogic;                                    -- port A write
    a_addr_i    : in  std_ulogic_vector(fifo_clog2(D) - 1 downto 0);  -- port A address
    a_wdata_i   : in  std_ulogic_vector(W - 1 downto 0);             -- port A write data
    a_lane_we_i : in  std_ulogic_vector(NLANES - 1 downto 0);        -- port A lanes
    a_rdata_o   : out std_ulogic_vector(W - 1 downto 0);             -- port A read data (0)
    b_clk       : in  std_ulogic;                                    -- port B clock
    b_cs_i      : in  std_ulogic;                                    -- port B chip select
    b_we_i      : in  std_ulogic;                                    -- port B write
    b_addr_i    : in  std_ulogic_vector(fifo_clog2(D) - 1 downto 0);  -- port B address
    b_wdata_i   : in  std_ulogic_vector(W - 1 downto 0);             -- port B write data
    b_lane_we_i : in  std_ulogic_vector(NLANES - 1 downto 0);        -- port B lanes
    b_rdata_o   : out std_ulogic_vector(W - 1 downto 0);             -- port B read data (0)
    ls_i        : in  std_ulogic;                                    -- light sleep
    ds_i        : in  std_ulogic;                                    -- deep sleep
    sd_i        : in  std_ulogic                                     -- shutdown
  );
end entity sram_macro_dp;

architecture lint of sram_macro_dp is
begin
  a_rdata_o <= (others => '0');
  b_rdata_o <= (others => '0');
end architecture lint;
