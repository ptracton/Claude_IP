-- claude_wb_if_err.vhd - Wishbone B4 bus-to-regfile bridge with register access errors
-- (shared Claude IP component).
--
-- VHDL-2008 twin of claude_wb_if_err.sv. Spec: .agents/IP_SPEC_if_err.md. Identical to
-- claude_wb_if (same ports, timing and regfile access bus) plus the regfile's error
-- inputs wr_err (valid with wr_en) and rd_err (valid with rd_data), decision D-E3:
-- error response: ERR_O instead of ACK_O, in the cycle ACK_O would come; never both.
-- The regfile decides what is an error and applies STD_CTRL.ERR_EN (D-E1); it drives
-- rd_data = 0 on an error read (D-E5). With wr_err = rd_err = 0 the bridge is
-- cycle-identical to claude_wb_if.
--
-- Generics:
--   DATA_W : data width, 8 / 16 / 32 / 64 (default 32)
--   ADDR_W : regfile word-address width, 1..10 (default 4)

library ieee;
use ieee.std_logic_1164.all;

entity claude_wb_if_err is
  generic (
    DATA_W : positive := 32;
    ADDR_W : positive := 4
  );
  port (
    -- Wishbone B4 signals
    CLK_I   : in  std_ulogic;
    RST_I   : in  std_ulogic;   -- synchronous active-high reset
    CYC_I   : in  std_ulogic;
    STB_I   : in  std_ulogic;
    WE_I    : in  std_ulogic;
    ADR_I   : in  std_ulogic_vector(11 downto 0);
    DAT_I   : in  std_ulogic_vector(DATA_W - 1 downto 0);
    SEL_I   : in  std_ulogic_vector(DATA_W / 8 - 1 downto 0);
    DAT_O   : out std_ulogic_vector(DATA_W - 1 downto 0);
    ACK_O   : out std_ulogic;
    ERR_O   : out std_ulogic;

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
end entity claude_wb_if_err;

architecture rtl of claude_wb_if_err is

  signal stb_prev_q : std_ulogic;
  signal term_q     : std_ulogic;  -- transfer terminates this cycle (old ACK_O)
  signal we_q       : std_ulogic;  -- ... it is a write
  signal werr_q     : std_ulogic;  -- ... a write the regfile reported as an error
  signal wr_en_i    : std_ulogic;  -- internal copy of wr_en
  signal err        : std_ulogic;  -- the terminating transfer is an error

begin

  -----------------------------------------------------------------------------
  -- Parameter checks (rtl.md 4f)
  -----------------------------------------------------------------------------
  assert DATA_W = 8 or DATA_W = 16 or DATA_W = 32 or DATA_W = 64
    report "claude_wb_if_err: DATA_W = " & integer'image(DATA_W) & " out of range (8, 16, 32, 64)"
    severity failure;
  assert ADDR_W >= 1 and ADDR_W <= 10
    report "claude_wb_if_err: ADDR_W = " & integer'image(ADDR_W) & " out of range [1, 10]"
    severity failure;

  -- -------------------------------------------------------------------------
  -- Capture STB to generate one-cycle ACK and rd_en/wr_en pulses
  -- -------------------------------------------------------------------------
  p_ack : process (CLK_I) is
  begin
    if rising_edge(CLK_I) then
      if RST_I = '1' then
        stb_prev_q <= '0';
      else
        stb_prev_q <= CYC_I and STB_I and (not stb_prev_q);
      end if;
    end if;
  end process p_ack;

  -- wr_en / rd_en fire in the cycle when STB_I is first seen
  wr_en_i <= CYC_I and STB_I and WE_I         and (not stb_prev_q);
  wr_en   <= wr_en_i;
  rd_en   <= CYC_I and STB_I and (not WE_I)   and (not stb_prev_q);
  wr_addr <= ADR_I(ADDR_W + 1 downto 2);
  rd_addr <= ADR_I(ADDR_W + 1 downto 2);
  wr_data <= DAT_I;
  wr_strb <= SEL_I;

  -- -------------------------------------------------------------------------
  -- Termination, registered one cycle after wr_en / rd_en (claude_wb_if's ACK_O),
  -- with the direction and a write's error; a read's error is rd_err in that cycle.
  -- -------------------------------------------------------------------------
  p_ack_out : process (CLK_I) is
  begin
    if rising_edge(CLK_I) then
      if RST_I = '1' then
        term_q <= '0';
        we_q   <= '0';
        werr_q <= '0';
      else
        term_q <= CYC_I and STB_I and (not stb_prev_q);
        we_q   <= WE_I;
        werr_q <= wr_en_i and wr_err;
      end if;
    end if;
  end process p_ack_out;

  err   <= werr_q when we_q = '1' else rd_err;
  ACK_O <= term_q and (not err);
  ERR_O <= term_q and err;
  DAT_O <= rd_data;

end architecture rtl;
