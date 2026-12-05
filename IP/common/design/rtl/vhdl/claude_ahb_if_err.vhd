-- claude_ahb_if_err.vhd - AHB-Lite bus-to-regfile bridge with register access errors
-- (shared Claude IP component).
--
-- VHDL-2008 twin of claude_ahb_if_err.sv. Spec: .agents/IP_SPEC_if_err.md. Identical to
-- claude_ahb_if (same ports, timing and regfile access bus) plus the regfile's error
-- inputs wr_err (valid with wr_en) and rd_err (valid with rd_data), decision D-E3:
-- error response: the two-cycle ERROR (HRESP = 1 with HREADY = 0, then HRESP = 1 with
-- HREADY = 1); error write 2 cycles, error read 3 cycles; OKAY timing unchanged.
-- The regfile decides what is an error and applies STD_CTRL.ERR_EN (D-E1); it drives
-- rd_data = 0 on an error read (D-E5). With wr_err = rd_err = 0 the bridge is
-- cycle-identical to claude_ahb_if.
--
-- Generics:
--   DATA_W : data width, 8 / 16 / 32 / 64 (default 32)
--   ADDR_W : regfile word-address width, 1..10 (default 4)

library ieee;
use ieee.std_logic_1164.all;

entity claude_ahb_if_err is
  generic (
    DATA_W : positive := 32;
    ADDR_W : positive := 4
  );
  port (
    -- AHB-Lite bus signals
    HCLK    : in  std_ulogic;
    HRESETn : in  std_ulogic;
    HSEL    : in  std_ulogic;
    HADDR   : in  std_ulogic_vector(11 downto 0);
    HTRANS  : in  std_ulogic_vector(1 downto 0);
    HWRITE  : in  std_ulogic;
    HWDATA  : in  std_ulogic_vector(DATA_W - 1 downto 0);
    HWSTRB  : in  std_ulogic_vector(DATA_W / 8 - 1 downto 0);
    HRDATA  : out std_ulogic_vector(DATA_W - 1 downto 0);
    HREADY  : out std_ulogic;
    HRESP   : out std_ulogic;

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
end entity claude_ahb_if_err;

architecture rtl of claude_ahb_if_err is

  -- AHB HTRANS encoding: NONSEQ = "10"
  constant AHB_TRANS_NONSEQ : std_ulogic_vector(1 downto 0) := "10";

  -- Address-phase pipeline registers
  signal dphase_valid_q : std_ulogic;
  signal dphase_write_q : std_ulogic;
  signal dphase_addr_q  : std_ulogic_vector(ADDR_W - 1 downto 0);
  signal rd_wait_q      : std_ulogic;  -- first data-phase cycle of a read
  signal hready_i       : std_ulogic;  -- internal copy of HREADY (read back)
  signal rd_data_q      : std_ulogic;  -- second data-phase cycle of a read (rd_data valid)
  signal err2_q         : std_ulogic;  -- second cycle of an ERROR response
  signal wr_en_i        : std_ulogic;  -- internal copy of wr_en
  signal wr_err_now     : std_ulogic;  -- first ERROR cycle of a write
  signal rd_err_now     : std_ulogic;  -- first ERROR cycle of a read

begin

  -----------------------------------------------------------------------------
  -- Parameter checks (rtl.md 4f)
  -----------------------------------------------------------------------------
  assert DATA_W = 8 or DATA_W = 16 or DATA_W = 32 or DATA_W = 64
    report "claude_ahb_if_err: DATA_W = " & integer'image(DATA_W) & " out of range (8, 16, 32, 64)"
    severity failure;
  assert ADDR_W >= 1 and ADDR_W <= 10
    report "claude_ahb_if_err: ADDR_W = " & integer'image(ADDR_W) & " out of range [1, 10]"
    severity failure;

  -- -------------------------------------------------------------------------
  -- Address phase: sampled only when HREADY is high (a stalled data phase
  -- keeps its address-phase information; the master holds the next address
  -- phase until HREADY rises).
  -- -------------------------------------------------------------------------
  p_addr_phase : process (HCLK) is
  begin
    if rising_edge(HCLK) then
      if HRESETn = '0' then
        dphase_valid_q <= '0';
        dphase_write_q <= '0';
        dphase_addr_q  <= (others => '0');
        rd_wait_q      <= '0';
      else
        if hready_i = '1' then
          if HSEL = '1' and HTRANS = AHB_TRANS_NONSEQ then
            dphase_valid_q <= '1';
          else
            dphase_valid_q <= '0';
          end if;
          dphase_write_q <= HWRITE;
          dphase_addr_q  <= HADDR(ADDR_W + 1 downto 2);
        end if;
        -- Read wait state: set on an accepted read address phase, cleared
        -- after one cycle (HREADY is low while it is set).
        if hready_i = '1' and HSEL = '1' and HTRANS = AHB_TRANS_NONSEQ and
           HWRITE = '0' then
          rd_wait_q <= '1';
        else
          rd_wait_q <= '0';
        end if;
      end if;
    end if;
  end process p_addr_phase;

  -- Error-response state: the read-data cycle, and the second ERROR cycle.
  p_err : process (HCLK) is
  begin
    if rising_edge(HCLK) then
      if HRESETn = '0' then
        rd_data_q <= '0';
        err2_q    <= '0';
      else
        rd_data_q <= rd_wait_q;
        err2_q    <= wr_err_now or rd_err_now;
      end if;
    end if;
  end process p_err;

  -- Write channel: in the data phase; not again in the second ERROR cycle.
  wr_en_i <= dphase_valid_q and dphase_write_q and (not err2_q);
  wr_en   <= wr_en_i;
  wr_addr <= dphase_addr_q;
  wr_data <= HWDATA;
  wr_strb <= HWSTRB;

  -- Read channel: rd_en in the first (wait) cycle of the read data phase;
  -- the regfile's registered rd_data is valid in the second cycle.
  rd_en   <= rd_wait_q;
  rd_addr <= dphase_addr_q;
  HRDATA  <= rd_data;

  -- AHB handshake: one wait state on reads; two-cycle ERROR response on an error
  wr_err_now <= wr_en_i and wr_err;
  rd_err_now <= rd_data_q and rd_err;
  hready_i   <= (not rd_wait_q) and (not wr_err_now) and (not rd_err_now);
  HREADY     <= hready_i;
  HRESP      <= wr_err_now or rd_err_now or err2_q;

end architecture rtl;
