-- claude_wb_if_err_syn.vhd - Synthesis wrapper of claude_wb_if_err (verify_if_err.py --dc / --sta /
-- --gls). Generated from the bridge's port list; do not edit by hand.
--
-- Pass-through: the bridge's ports, with its clock and reset renamed clk / rst_n (the names
-- the shared Design Compiler / PrimeTime scripts constrain, reset inverted to RST_I).

library ieee;
use ieee.std_logic_1164.all;

entity claude_wb_if_err_syn is
  generic (
    DATA_W : positive := 32;
    ADDR_W : positive := 4
  );
  port (
    clk     : in  std_ulogic;
    rst_n   : in  std_ulogic;
    CYC_I   : in  std_ulogic;
    STB_I   : in  std_ulogic;
    WE_I    : in  std_ulogic;
    ADR_I   : in  std_ulogic_vector(11 downto 0);
    DAT_I   : in  std_ulogic_vector(DATA_W - 1 downto 0);
    SEL_I   : in  std_ulogic_vector(DATA_W / 8 - 1 downto 0);
    DAT_O   : out std_ulogic_vector(DATA_W - 1 downto 0);
    ACK_O   : out std_ulogic;
    ERR_O   : out std_ulogic;
    wr_en   : out std_ulogic;
    wr_addr : out std_ulogic_vector(ADDR_W - 1 downto 0);
    wr_data : out std_ulogic_vector(DATA_W - 1 downto 0);
    wr_strb : out std_ulogic_vector(DATA_W / 8 - 1 downto 0);
    rd_en   : out std_ulogic;
    rd_addr : out std_ulogic_vector(ADDR_W - 1 downto 0);
    rd_data : in  std_ulogic_vector(DATA_W - 1 downto 0);
    wr_err  : in  std_ulogic;
    rd_err  : in  std_ulogic
  );
end entity claude_wb_if_err_syn;

architecture rtl of claude_wb_if_err_syn is
  signal rst : std_ulogic;  -- active-high reset of the bridge
begin
  rst <= not rst_n;

  u_bridge : entity work.claude_wb_if_err
    generic map (DATA_W => DATA_W, ADDR_W => ADDR_W)
    port map (
      CLK_I   => clk,
      RST_I   => rst,
      CYC_I   => CYC_I,
      STB_I   => STB_I,
      WE_I    => WE_I,
      ADR_I   => ADR_I,
      DAT_I   => DAT_I,
      SEL_I   => SEL_I,
      DAT_O   => DAT_O,
      ACK_O   => ACK_O,
      ERR_O   => ERR_O,
      wr_en   => wr_en,
      wr_addr => wr_addr,
      wr_data => wr_data,
      wr_strb => wr_strb,
      rd_en   => rd_en,
      rd_addr => rd_addr,
      rd_data => rd_data,
      wr_err  => wr_err,
      rd_err  => rd_err
    );
end architecture rtl;
