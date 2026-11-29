-- claude_wb_mst_if.vhd — Claude memory bus to Wishbone B4 master adapter (shared component).
--
-- VHDL-2008 twin of claude_wb_mst_if.sv; behaviour is identical.
-- Takes requests on the Claude memory bus (mem_*, the adapter is the target)
-- and issues them as Wishbone B4 classic master cycles. It is the
-- initiator-side counterpart of claude_wb_mem_if. The bus rules are in
-- .agents/IP_SPEC_mem_bus.md (rules 1-5) and .agents/IP_SPEC_mem_bus_initiator.md
-- (rules 6-9, mem_prot, timing).
--
-- Protocol notes:
--   One transfer at a time. mem_gnt_o is high whenever the adapter is idle;
--   a request is captured in its handshake cycle (cycle 0).
--   Cycle 1 onwards: CYC_O = STB_O = 1 with the request's fields, held until
--   the slave terminates the cycle with ACK_I, ERR_I or RTY_I (classic cycle).
--   The cycle after ACK_I / ERR_I: mem_rvalid_o, with mem_rdata_o = DAT_I and
--   mem_err_o = ERR_I captured at the termination (ERR_I wins if a slave
--   raises both). A slave that acknowledges one clock after STB_O:
--   mem_rvalid_o in cycle 3, one transfer per 4 cycles.
--   RTY_I: the cycle ends (CYC_O = STB_O = 0 for one clock) and is issued again
--   with the same fields, up to MAX_RETRY times. An RTY_I with no retries left
--   is answered with mem_err_o (mem_rdata_o = 0) and no further bus cycle.
--   Every Wishbone output and every mem_* output comes from a flop.
--   ADR_O is the byte address mem_addr_i unchanged; SEL_O = mem_be_i on reads
--   and writes; DAT_O = mem_wdata_i.
--   mem_prot_i is accepted and ignored: Wishbone has no protection signal.
--   During reset the bus is idle (CYC_O = STB_O = 0) and mem_gnt_o is 0.
--   No DFT ports: no clock, reset or memory logic of its own (spec).
--
-- Generics:
--   DATA_W    : data width, 8, 16, 32 or 64 (Wishbone port sizes; default 32)
--   ADDR_W    : byte address width, 1..64 (default 32)
--   MAX_RETRY : retries of a cycle terminated by RTY_I, 0..255 (default 4)

library ieee;
use ieee.std_logic_1164.all;

entity claude_wb_mst_if is
  generic (
    DATA_W    : positive := 32;  -- data bus width (8, 16, 32 or 64)
    ADDR_W    : positive := 32;  -- byte address width (1..64)
    MAX_RETRY : natural  := 4    -- retries after RTY_I (0..255)
  );
  port (
    -- Wishbone B4 signals (master side)
    CLK_I        : in  std_ulogic;                                  -- Wishbone clock
    RST_I        : in  std_ulogic;                                  -- active-high synchronous reset
    CYC_O        : out std_ulogic;                                  -- bus cycle valid
    STB_O        : out std_ulogic;                                  -- strobe
    WE_O         : out std_ulogic;                                  -- 1 = write
    ADR_O        : out std_ulogic_vector(ADDR_W - 1 downto 0);      -- byte address
    DAT_O        : out std_ulogic_vector(DATA_W - 1 downto 0);      -- write data
    SEL_O        : out std_ulogic_vector(DATA_W / 8 - 1 downto 0);  -- byte selects (reads and writes)
    DAT_I        : in  std_ulogic_vector(DATA_W - 1 downto 0);      -- read data
    ACK_I        : in  std_ulogic;                                  -- normal termination
    ERR_I        : in  std_ulogic;                                  -- error termination
    RTY_I        : in  std_ulogic;                                  -- retry termination

    -- Memory bus (target side)
    mem_req_i    : in  std_ulogic;                                  -- request valid
    mem_gnt_o    : out std_ulogic;                                  -- request accepted (adapter idle)
    mem_we_i     : in  std_ulogic;                                  -- 1 = write
    mem_addr_i   : in  std_ulogic_vector(ADDR_W - 1 downto 0);      -- byte address (rule 6)
    mem_be_i     : in  std_ulogic_vector(DATA_W / 8 - 1 downto 0);  -- byte enables (rules 7-9)
    mem_wdata_i  : in  std_ulogic_vector(DATA_W - 1 downto 0);      -- write data
    mem_prot_i   : in  std_ulogic_vector(2 downto 0);               -- protection (ignored: no Wishbone equivalent)
    mem_rvalid_o : out std_ulogic;                                  -- response valid (one cycle)
    mem_rdata_o  : out std_ulogic_vector(DATA_W - 1 downto 0);      -- read data
    mem_err_o    : out std_ulogic                                   -- response is an error
  );
end entity claude_wb_mst_if;

architecture rtl of claude_wb_mst_if is

  -- Cycle state: IDLE, CYCLE (CYC_O / STB_O high), GAP (one idle clock before a retry).
  type state_t is (ST_IDLE, ST_CYCLE, ST_GAP);

  signal state_q, state_d : state_t;
  signal gnt_q, gnt_d     : std_ulogic;  -- registered mem_gnt_o: high in IDLE, low in reset
  signal cyc_q, cyc_d     : std_ulogic;  -- registered CYC_O = STB_O
  signal rty_q, rty_d     : natural range 0 to MAX_RETRY;  -- retries used by the current request
  signal accept  : std_ulogic;  -- request handshake this cycle
  signal term    : std_ulogic;  -- ACK_I or ERR_I ends the cycle
  signal retry   : std_ulogic;  -- RTY_I ends the cycle (no ACK_I / ERR_I)
  signal give_up : std_ulogic;  -- ... with no retries left

begin

  assert DATA_W = 8 or DATA_W = 16 or DATA_W = 32 or DATA_W = 64
    report "claude_wb_mst_if: DATA_W = " & integer'image(DATA_W) & " out of range (8, 16, 32 or 64)"
    severity failure;
  assert ADDR_W >= 1 and ADDR_W <= 64 and MAX_RETRY <= 255
    report "claude_wb_mst_if: ADDR_W = " & integer'image(ADDR_W) & " (1..64) or MAX_RETRY = " &
           integer'image(MAX_RETRY) & " (0..255) out of range"
    severity failure;

  accept  <= mem_req_i and gnt_q;
  term    <= (ACK_I or ERR_I) when state_q = ST_CYCLE else '0';
  retry   <= RTY_I and not (ACK_I or ERR_I) when state_q = ST_CYCLE else '0';
  give_up <= retry when rty_q = MAX_RETRY else '0';

  -- State machine, next-state decode. CYC_O, STB_O and mem_gnt_o are registered
  -- outputs of the state register below.
  p_fsm_comb : process (all) is
  begin
    state_d <= state_q;
    gnt_d   <= gnt_q;
    cyc_d   <= cyc_q;
    rty_d   <= rty_q;
    case state_q is
      -- ST_IDLE: no cycle; mem_gnt_o high. A handshake starts the cycle.
      when ST_IDLE =>
        gnt_d <= '1';
        if accept = '1' then
          state_d <= ST_CYCLE;
          gnt_d   <= '0';
          cyc_d   <= '1';
          rty_d   <= 0;
        end if;
      -- ST_CYCLE: CYC_O / STB_O held until ACK_I, ERR_I or RTY_I. The retry limit is
      -- tested on rty_q itself, not on give_up: in the delta cycle where retry has
      -- risen but give_up has not, rty_q + 1 would leave the counter's range.
      when ST_CYCLE =>
        if term = '1' or (retry = '1' and rty_q = MAX_RETRY) then
          state_d <= ST_IDLE;
          gnt_d   <= '1';
          cyc_d   <= '0';
        elsif retry = '1' then
          state_d <= ST_GAP;
          cyc_d   <= '0';
          rty_d   <= rty_q + 1;
        end if;
      -- ST_GAP: one idle clock after RTY_I, then the same cycle again.
      when ST_GAP =>
        state_d <= ST_CYCLE;
        cyc_d   <= '1';
      -- Catch any parasitic or tool-inserted states.
      when others =>
        state_d <= ST_IDLE;
    end case;
  end process p_fsm_comb;

  -- State register.
  p_fsm_reg : process (CLK_I) is
  begin
    if rising_edge(CLK_I) then
      if RST_I = '1' then
        state_q <= ST_IDLE;
        gnt_q   <= '0';
        cyc_q   <= '0';
        rty_q   <= 0;
      else
        state_q <= state_d;
        gnt_q   <= gnt_d;
        cyc_q   <= cyc_d;
        rty_q   <= rty_d;
      end if;
    end if;
  end process p_fsm_reg;

  -- Address, direction, data and selects: captured at the handshake, held for
  -- the whole request (every retry repeats them).
  p_payload : process (CLK_I) is
  begin
    if rising_edge(CLK_I) then
      if RST_I = '1' then
        WE_O  <= '0';
        ADR_O <= (others => '0');
        DAT_O <= (others => '0');
        SEL_O <= (others => '0');
      elsif accept = '1' then
        WE_O  <= mem_we_i;
        ADR_O <= mem_addr_i;
        DAT_O <= mem_wdata_i;
        SEL_O <= mem_be_i;
      end if;
    end if;
  end process p_payload;

  -- Response: one-cycle mem_rvalid_o after the termination; an exhausted retry
  -- is an error with no data.
  p_rsp : process (CLK_I) is
  begin
    if rising_edge(CLK_I) then
      if RST_I = '1' then
        mem_rvalid_o <= '0';
        mem_rdata_o  <= (others => '0');
        mem_err_o    <= '0';
      else
        mem_rvalid_o <= term or give_up;
        if term = '1' then
          mem_rdata_o <= DAT_I;
          mem_err_o   <= ERR_I;
        elsif give_up = '1' then
          mem_rdata_o <= (others => '0');
          mem_err_o   <= '1';
        end if;
      end if;
    end if;
  end process p_rsp;

  CYC_O     <= cyc_q;
  STB_O     <= cyc_q;
  mem_gnt_o <= gnt_q;

end architecture rtl;
