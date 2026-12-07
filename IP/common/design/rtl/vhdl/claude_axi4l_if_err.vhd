-- claude_axi4l_if_err.vhd - AXI4-Lite bus-to-regfile bridge with register access errors
-- (shared Claude IP component).
--
-- VHDL-2008 twin of claude_axi4l_if_err.sv. Spec: .agents/IP_SPEC_if_err.md. Identical to
-- claude_axi4l_if (same ports, timing and regfile access bus) plus the regfile's error
-- inputs wr_err (valid with wr_en) and rd_err (valid with rd_data), decision D-E3:
-- error response: BRESP / RRESP = SLVERR ("10"), registered with BVALID / RDATA and held
-- while the master stalls; timing unchanged.
-- The regfile decides what is an error and applies STD_CTRL.ERR_EN (D-E1); it drives
-- rd_data = 0 on an error read (D-E5). With wr_err = rd_err = 0 the bridge is
-- cycle-identical to claude_axi4l_if.
--
-- Generics:
--   DATA_W : data width, 8 / 16 / 32 / 64 (default 32)
--   ADDR_W : regfile word-address width, 1..10 (default 4)

library ieee;
use ieee.std_logic_1164.all;

entity claude_axi4l_if_err is
  generic (
    DATA_W : positive := 32;
    ADDR_W : positive := 4
  );
  port (
    -- AXI4-Lite global signals
    ACLK    : in  std_ulogic;
    ARESETn : in  std_ulogic;

    -- Write address channel
    AWVALID : in  std_ulogic;
    AWREADY : out std_ulogic;
    AWADDR  : in  std_ulogic_vector(11 downto 0);

    -- Write data channel
    WVALID  : in  std_ulogic;
    WREADY  : out std_ulogic;
    WDATA   : in  std_ulogic_vector(DATA_W - 1 downto 0);
    WSTRB   : in  std_ulogic_vector(DATA_W / 8 - 1 downto 0);

    -- Write response channel
    BVALID  : out std_ulogic;
    BREADY  : in  std_ulogic;
    BRESP   : out std_ulogic_vector(1 downto 0);

    -- Read address channel
    ARVALID : in  std_ulogic;
    ARREADY : out std_ulogic;
    ARADDR  : in  std_ulogic_vector(11 downto 0);

    -- Read data channel
    RVALID  : out std_ulogic;
    RREADY  : in  std_ulogic;
    RDATA   : out std_ulogic_vector(DATA_W - 1 downto 0);
    RRESP   : out std_ulogic_vector(1 downto 0);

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
end entity claude_axi4l_if_err;

architecture rtl of claude_axi4l_if_err is

  -- Write path registers
  -- Internal copies of the ready outputs, read back below (Design Compiler does
  -- not accept reading an out port, rtl.md / VHDL-2008 subset).
  signal awready_i     : std_ulogic;
  signal wready_i      : std_ulogic;
  signal arready_i     : std_ulogic;
  signal aw_captured_q : std_ulogic;
  signal aw_addr_q     : std_ulogic_vector(ADDR_W - 1 downto 0);
  signal w_captured_q  : std_ulogic;
  signal w_data_q      : std_ulogic_vector(DATA_W - 1 downto 0);
  signal w_strb_q      : std_ulogic_vector(DATA_W / 8 - 1 downto 0);
  signal bvalid_q      : std_ulogic;
  signal bslverr_q     : std_ulogic;  -- write response is SLVERR (held with BVALID)

  -- Read path registers
  signal ar_captured_q   : std_ulogic;
  signal ar_addr_q       : std_ulogic_vector(ADDR_W - 1 downto 0);
  signal ar_rd_pending_q : std_ulogic;
  signal rvalid_q        : std_ulogic;
  signal rdata_q         : std_ulogic_vector(DATA_W - 1 downto 0);
  signal rslverr_q       : std_ulogic;  -- read response is SLVERR (held with RVALID)

begin

  -----------------------------------------------------------------------------
  -- Parameter checks (rtl.md 4f)
  -----------------------------------------------------------------------------
  assert DATA_W = 8 or DATA_W = 16 or DATA_W = 32 or DATA_W = 64
    report "claude_axi4l_if_err: DATA_W = " & integer'image(DATA_W) & " out of range (8, 16, 32, 64)"
    severity failure;
  assert ADDR_W >= 1 and ADDR_W <= 10
    report "claude_axi4l_if_err: ADDR_W = " & integer'image(ADDR_W) & " out of range [1, 10]"
    severity failure;

  -- -------------------------------------------------------------------------
  -- Write address / data capture and wr_en generation
  -- -------------------------------------------------------------------------
  p_write : process (ACLK) is
  begin
    if rising_edge(ACLK) then
      if ARESETn = '0' then
        aw_captured_q <= '0';
        aw_addr_q     <= (others => '0');
        w_captured_q  <= '0';
        w_data_q      <= (others => '0');
        w_strb_q      <= (others => '0');
        bvalid_q      <= '0';
        bslverr_q     <= '0';
      else
        -- Capture write address
        if AWVALID = '1' and awready_i = '1' then
          aw_captured_q <= '1';
          aw_addr_q     <= AWADDR(ADDR_W + 1 downto 2);
        elsif aw_captured_q = '1' and w_captured_q = '1' then
          aw_captured_q <= '0';
        end if;

        -- Capture write data
        if WVALID = '1' and wready_i = '1' then
          w_captured_q <= '1';
          w_data_q     <= WDATA;
          w_strb_q     <= WSTRB;
        elsif aw_captured_q = '1' and w_captured_q = '1' then
          w_captured_q <= '0';
        end if;

        -- BVALID: assert one cycle after both AW and W captured
        if aw_captured_q = '1' and w_captured_q = '1' then
          bvalid_q  <= '1';
          bslverr_q <= wr_err;
        elsif BREADY = '1' then
          bvalid_q <= '0';
        end if;
      end if;
    end if;
  end process p_write;

  wr_en   <= aw_captured_q and w_captured_q;
  wr_addr <= aw_addr_q;
  wr_data <= w_data_q;
  wr_strb <= w_strb_q;

  awready_i <= '1';
  wready_i  <= '1';
  AWREADY   <= awready_i;
  WREADY    <= wready_i;
  BVALID  <= bvalid_q;
  BRESP   <= bslverr_q & '0';  -- OKAY (00) or SLVERR (10)

  -- -------------------------------------------------------------------------
  -- Read address capture and rd_en / RVALID generation
  -- -------------------------------------------------------------------------
  p_read : process (ACLK) is
  begin
    if rising_edge(ACLK) then
      if ARESETn = '0' then
        ar_captured_q   <= '0';
        ar_addr_q       <= (others => '0');
        ar_rd_pending_q <= '0';
        rvalid_q        <= '0';
        rdata_q         <= (others => '0');
        rslverr_q       <= '0';
      else
        -- Stage 1: capture AR
        if ARVALID = '1' and arready_i = '1' then
          ar_captured_q <= '1';
          ar_addr_q     <= ARADDR(ADDR_W + 1 downto 2);
        else
          ar_captured_q <= '0';
        end if;

        -- Stage 2: rd_data valid one cycle after rd_en
        ar_rd_pending_q <= ar_captured_q;
        if ar_rd_pending_q = '1' then
          rdata_q   <= rd_data;
          rslverr_q <= rd_err;
          rvalid_q <= '1';
        elsif RREADY = '1' and rvalid_q = '1' then
          rvalid_q <= '0';
        end if;
      end if;
    end if;
  end process p_read;

  rd_en   <= ar_captured_q;
  rd_addr <= ar_addr_q;

  arready_i <= '1';
  ARREADY   <= arready_i;
  RVALID  <= rvalid_q;
  RDATA   <= rdata_q;
  RRESP   <= rslverr_q & '0';  -- OKAY (00) or SLVERR (10)

end architecture rtl;
