-- bus_matrix_ahb_tgt.vhd — AHB-Lite target adapter for one bus matrix master port (VHDL-2008).
--
-- Acts as an AHB-Lite slave towards the external master and turns each
-- transfer into one request on the core's internal handshake.
--
--   Address phase: accepted when HREADY is high and HSEL and HTRANS(1)
--     (NONSEQ or SEQ; every beat is treated as a single transfer). HSIZE and
--     the low HADDR bits give the transfer's byte lanes (the naturally
--     aligned 2**HSIZE-byte block holding the address; all lanes for a full
--     bus word or more).
--   Data phase:    req is held, HREADY low, until the core reports done.
--     HWDATA/HWSTRB are passed through live: the master holds them for the
--     whole data phase. core_be is the lane mask, ANDed with HWSTRB on
--     writes (AHB5 write strobes; a master without HWSTRB ties it high).
--   Response:      OKAY ends the data phase in the done cycle. ERROR takes
--     two cycles (HREADY low + HRESP high, then HREADY high + HRESP high).
--
-- HREADY is this port's HREADYOUT; the port is the only slave on the master's
-- bus, so it is also the HREADY the master and this adapter sample.
-- Mirrors bus_matrix_ahb_tgt.sv.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity bus_matrix_ahb_tgt is
  generic (
    DATA_W : positive := 32;  -- data bus width
    ADDR_W : positive := 32   -- address width
  );
  port (
    clk    : in  std_ulogic; -- system clock
    rst_n  : in  std_ulogic; -- synchronous active-low reset

    -- AHB-Lite slave interface (towards the external master)
    HSEL   : in  std_ulogic;                                 -- slave select
    HADDR  : in  std_ulogic_vector(ADDR_W - 1 downto 0);     -- byte address
    HTRANS : in  std_ulogic_vector(1 downto 0);              -- transfer type
    HWRITE : in  std_ulogic;                                 -- 1 = write
    HSIZE  : in  std_ulogic_vector(2 downto 0);              -- transfer size, 2**HSIZE bytes
    HWDATA : in  std_ulogic_vector(DATA_W - 1 downto 0);     -- write data (data phase)
    HWSTRB : in  std_ulogic_vector(DATA_W / 8 - 1 downto 0); -- byte strobes (data phase)
    HRDATA : out std_ulogic_vector(DATA_W - 1 downto 0);     -- read data
    HREADY : out std_ulogic;                                 -- transfer done
    HRESP  : out std_ulogic;                                 -- 1 = ERROR

    -- Core handshake
    core_req    : out std_ulogic;                                 -- request held until done
    core_addr   : out std_ulogic_vector(ADDR_W - 1 downto 0);     -- byte address
    core_wdata  : out std_ulogic_vector(DATA_W - 1 downto 0);     -- write data
    core_we     : out std_ulogic;                                 -- 1 = write
    core_be     : out std_ulogic_vector(DATA_W / 8 - 1 downto 0); -- byte enables
    core_done   : in  std_ulogic;                                 -- one-cycle completion
    core_rdata  : in  std_ulogic_vector(DATA_W - 1 downto 0);     -- read data (valid with done)
    core_err    : in  std_ulogic;                                 -- error (valid with done)

    -- Side-band
    active      : out std_ulogic                                  -- a data phase is open or an address phase presented (idle_o)
  );
end entity bus_matrix_ahb_tgt;

architecture rtl of bus_matrix_ahb_tgt is

  constant STRB_W : positive := DATA_W / 8;

  -- ceil(log2(n)), at least 1: byte-offset width (as OffW in the SV twin).
  function off_width(n : positive) return positive is
    variable k : natural := 1;
  begin
    while 2 ** k < n loop
      k := k + 1;
    end loop;
    return k;
  end function off_width;

  constant OFF_W : positive := off_width(STRB_W);

  -- lane_mask — lanes of a 2**size-byte transfer at byte offset `offset`:
  -- lane b is on when it is in the same naturally aligned block.
  -- Shifts of OFF_W-bit values (not integer division by 2**size, which
  -- synthesizes to a full divider) keep this as small as the SV twin.
  function lane_mask(size : std_ulogic_vector(2 downto 0); offset : unsigned(OFF_W - 1 downto 0))
    return std_ulogic_vector is
    variable mask : std_ulogic_vector(STRB_W - 1 downto 0);
    variable sz   : natural range 0 to 7;
  begin
    sz := to_integer(unsigned(size));
    for b in 0 to STRB_W - 1 loop
      if shift_right(to_unsigned(b mod 2 ** OFF_W, OFF_W), sz) = shift_right(offset, sz) then
        mask(b) := '1';
      else
        mask(b) := '0';
      end if;
    end loop;
    if STRB_W = 1 then
      mask := (others => '1');
    end if;
    return mask;
  end function lane_mask;


  type tgt_state_t is (TGT_IDLE, TGT_BUSY, TGT_ERR2);

  signal state_q : tgt_state_t;
  signal state_d : tgt_state_t;
  signal addr_q  : std_ulogic_vector(ADDR_W - 1 downto 0);
  signal we_q    : std_ulogic;
  signal mask_q  : std_ulogic_vector(STRB_W - 1 downto 0);  -- byte lanes of the transfer
  signal aphase  : std_ulogic;  -- an address phase is presented
  signal hready_i: std_ulogic;

begin

  aphase <= HSEL and HTRANS(1);

  p_hready : process (state_q, core_done, core_err) is
  begin
    hready_i <= '1';
    HRESP    <= '0';
    case state_q is
      when TGT_BUSY =>
        hready_i <= core_done and not core_err;
        HRESP    <= core_done and core_err;
      when TGT_ERR2 =>
        HRESP    <= '1';
      when others =>
        null;
    end case;
  end process p_hready;

  p_next : process (state_q, core_done, core_err, hready_i, aphase) is
  begin
    state_d <= state_q;
    if state_q = TGT_BUSY and core_done = '1' and core_err = '1' then
      state_d <= TGT_ERR2;
    elsif hready_i = '1' then
      if aphase = '1' then
        state_d <= TGT_BUSY;
      else
        state_d <= TGT_IDLE;
      end if;
    end if;
  end process p_next;

  p_state : process (clk) is
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        state_q <= TGT_IDLE;
      else
        state_q <= state_d;
      end if;
    end if;
  end process p_state;

  p_aphase : process (clk) is
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        addr_q <= (others => '0');
        we_q   <= '0';
        mask_q <= (others => '0');
      elsif hready_i = '1' and aphase = '1' then
        addr_q <= HADDR;
        we_q   <= HWRITE;
        mask_q <= lane_mask(HSIZE, unsigned(HADDR(OFF_W - 1 downto 0)));
      end if;
    end if;
  end process p_aphase;

  core_req   <= '1' when state_q = TGT_BUSY else '0';
  core_addr  <= addr_q;
  core_we    <= we_q;
  core_wdata <= HWDATA;
  core_be    <= (mask_q and HWSTRB) when we_q = '1' else mask_q;
  HRDATA     <= core_rdata;
  HREADY     <= hready_i;
  active     <= '1' when state_q /= TGT_IDLE or aphase = '1' else '0';

end architecture rtl;
