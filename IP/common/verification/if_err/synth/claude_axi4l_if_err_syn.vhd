-- claude_axi4l_if_err_syn.vhd - Synthesis wrapper of claude_axi4l_if_err (verify_if_err.py --dc / --sta /
-- --gls). Generated from the bridge's port list; do not edit by hand.
--
-- Pass-through: the bridge's ports, with its clock and reset renamed clk / rst_n (the names
-- the shared Design Compiler / PrimeTime scripts constrain).

library ieee;
use ieee.std_logic_1164.all;

entity claude_axi4l_if_err_syn is
  generic (
    DATA_W : positive := 32;
    ADDR_W : positive := 4
  );
  port (
    clk     : in  std_ulogic;
    rst_n   : in  std_ulogic;
    AWVALID : in  std_ulogic;
    AWREADY : out std_ulogic;
    AWADDR  : in  std_ulogic_vector(11 downto 0);
    WVALID  : in  std_ulogic;
    WREADY  : out std_ulogic;
    WDATA   : in  std_ulogic_vector(DATA_W - 1 downto 0);
    WSTRB   : in  std_ulogic_vector(DATA_W / 8 - 1 downto 0);
    BVALID  : out std_ulogic;
    BREADY  : in  std_ulogic;
    BRESP   : out std_ulogic_vector(1 downto 0);
    ARVALID : in  std_ulogic;
    ARREADY : out std_ulogic;
    ARADDR  : in  std_ulogic_vector(11 downto 0);
    RVALID  : out std_ulogic;
    RREADY  : in  std_ulogic;
    RDATA   : out std_ulogic_vector(DATA_W - 1 downto 0);
    RRESP   : out std_ulogic_vector(1 downto 0);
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
end entity claude_axi4l_if_err_syn;

architecture rtl of claude_axi4l_if_err_syn is
begin
  u_bridge : entity work.claude_axi4l_if_err
    generic map (DATA_W => DATA_W, ADDR_W => ADDR_W)
    port map (
      ACLK    => clk,
      ARESETn => rst_n,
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
