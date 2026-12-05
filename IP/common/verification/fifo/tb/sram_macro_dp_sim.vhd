-- sram_macro_dp_sim.vhd - simulation stand-in for the sram IP's VHDL dispatcher
-- sram_macro_dp, used only by the claude_fifo_sync VHDL simulations with MEM_STYLE = 2.
--
-- The real dispatcher (IP/system/sram/design/rtl/vhdl/sram_macro_dp.vhd) instantiates every
-- technology leaf directly, so a simulation would have to compile the Xilinx and Altera
-- leaves with their vendor libraries. The FIFO benches only use TECH = GENERIC, so this
-- entity (same name, generics and ports) wraps sram_macro_dp_generic and ignores TECH.
-- Synthesis (Design Compiler) uses the real dispatcher. Verification only.

library ieee;
use ieee.std_logic_1164.all;
use work.sram_pkg.all;

entity sram_macro_dp is
  generic (
    TECH       : natural  := 0;     -- ignored: always the generic model
    W          : positive := 32;    -- word width
    D          : positive := 1024;  -- words (power of two)
    NLANES     : positive := 4;     -- write lanes of W / NLANES bits
    COMMON_CLK : natural  := 1;     -- ignored (the generic model takes both clocks)
    INIT_FILE  : string   := ""     -- optional preload
  );
  port (
    a_clk       : in  std_ulogic;
    a_cs_i      : in  std_ulogic;
    a_we_i      : in  std_ulogic;
    a_addr_i    : in  std_ulogic_vector(clog2(D) - 1 downto 0);
    a_wdata_i   : in  std_ulogic_vector(W - 1 downto 0);
    a_lane_we_i : in  std_ulogic_vector(NLANES - 1 downto 0);
    a_rdata_o   : out std_ulogic_vector(W - 1 downto 0);
    b_clk       : in  std_ulogic;
    b_cs_i      : in  std_ulogic;
    b_we_i      : in  std_ulogic;
    b_addr_i    : in  std_ulogic_vector(clog2(D) - 1 downto 0);
    b_wdata_i   : in  std_ulogic_vector(W - 1 downto 0);
    b_lane_we_i : in  std_ulogic_vector(NLANES - 1 downto 0);
    b_rdata_o   : out std_ulogic_vector(W - 1 downto 0);
    ls_i        : in  std_ulogic;
    ds_i        : in  std_ulogic;
    sd_i        : in  std_ulogic
  );
end entity sram_macro_dp;

architecture sim of sram_macro_dp is
begin

  u_leaf : entity work.sram_macro_dp_generic
    generic map (
      W         => W,
      D         => D,
      NLANES    => NLANES,
      INIT_FILE => INIT_FILE
    )
    port map (
      a_clk       => a_clk,
      a_cs_i      => a_cs_i,
      a_we_i      => a_we_i,
      a_addr_i    => a_addr_i,
      a_wdata_i   => a_wdata_i,
      a_lane_we_i => a_lane_we_i,
      a_rdata_o   => a_rdata_o,
      b_clk       => b_clk,
      b_cs_i      => b_cs_i,
      b_we_i      => b_we_i,
      b_addr_i    => b_addr_i,
      b_wdata_i   => b_wdata_i,
      b_lane_we_i => b_lane_we_i,
      b_rdata_o   => b_rdata_o,
      ls_i        => ls_i,
      ds_i        => ds_i,
      sd_i        => sd_i
    );

end architecture sim;
