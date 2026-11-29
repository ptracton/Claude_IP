-- claude_skid_buffer.vhd - 2-entry full-throughput register slice for the claude stream
-- (shared component).
--
-- VHDL-2008 twin of claude_skid_buffer.sv; behaviour is identical.
-- Cuts every combinational path through a claude stream connection and keeps
-- one beat per clock. It is what REG_IN = 1 and REG_OUT = 1 mean in
-- .agents/IP_SPEC_stream.md ("Boundary registering"); the component spec is
-- .agents/IP_SPEC_skid_buffer.md.
--
-- Behaviour (REG = 1):
--   Two beat registers: main drives m_data_*, skid catches the one beat that
--   arrives in the cycle the output stalls (s_data_tready is registered, so it
--   cannot drop in that cycle).
--   s_data_tready, m_data_tvalid and the whole m_data_* payload come straight
--   from flops. m_data_tready reaches only flop enables and the main-register
--   source select. No combinational path between s_* and m_*.
--   Latency 1 cycle, 1 beat per clock whenever the sink is ready, capacity
--   2 beats, strict order, nothing lost or duplicated.
--   Reset: m_data_tvalid = 0 and s_data_tready = 0 while rst_n is low;
--   s_data_tready rises at the first edge after reset. Every flop is reset.
--   Ready-less streams need nothing extra: with m_data_tready tied to 1 the
--   cell never fills and s_data_tready stays 1.
-- REG = 0: wires (m_data_* = s_data_*, s_data_tready = m_data_tready), latency 0.
--
-- Absent optional signals (UW = 0, IW = 0, HAS_KEEP = 0, spec decision D-S1):
-- the port is still there, 1 bit wide; the input is ignored and the output is 0.
-- No DFT ports: ordinary flops only (DFT rules 3 and 6), as for the bus cells.
--
-- Generics:
--   DW       : tdata width, 1..4096 (default 16)
--   UW       : tuser width, 0..64 (default 2; 0 = no tuser)
--   IW       : tid width, 0..16 (default 0; 0 = no tid)
--   HAS_KEEP : 1 = tkeep present (DW a multiple of 8), 0 = absent (default 0)
--   REG      : 1 = skid buffer (default), 0 = pass-through wires
--
-- Port widths of the optional signals are written with integer arithmetic
-- instead of a function (no package needed, and Design Compiler accepts it):
-- UW + 1 / (UW + 1) = max(UW, 1); HAS_KEEP * (DW / 8) + 1 - HAS_KEEP = the
-- tkeep width, or 1 when absent.

library ieee;
use ieee.std_logic_1164.all;

entity claude_skid_buffer is
  generic (
    DW       : positive := 16;  -- tdata width (1..4096)
    UW       : natural  := 2;   -- tuser width (0..64, 0 = absent)
    IW       : natural  := 0;   -- tid width (0..16, 0 = absent)
    HAS_KEEP : natural  := 0;   -- 1 = tkeep present (DW multiple of 8)
    REG      : natural  := 1    -- 1 = skid buffer, 0 = pass-through
  );
  port (
    clk           : in  std_ulogic;  -- clock
    rst_n         : in  std_ulogic;  -- sync active-low reset

    -- Input stream (the cell is the sink): valid, accepted, payload, frame end,
    -- then the optional signals (absent: 1 bit, ignored)
    s_data_tvalid : in  std_ulogic;
    s_data_tready : out std_ulogic;
    s_data_tdata  : in  std_ulogic_vector(DW - 1 downto 0);
    s_data_tlast  : in  std_ulogic;
    s_data_tuser  : in  std_ulogic_vector(UW + 1 / (UW + 1) - 1 downto 0);
    s_data_tid    : in  std_ulogic_vector(IW + 1 / (IW + 1) - 1 downto 0);
    s_data_tkeep  : in  std_ulogic_vector(HAS_KEEP * (DW / 8) - HAS_KEEP downto 0);

    -- Output stream (the cell is the source): same order (absent: 1 bit, 0)
    m_data_tvalid : out std_ulogic;
    m_data_tready : in  std_ulogic;
    m_data_tdata  : out std_ulogic_vector(DW - 1 downto 0);
    m_data_tlast  : out std_ulogic;
    m_data_tuser  : out std_ulogic_vector(UW + 1 / (UW + 1) - 1 downto 0);
    m_data_tid    : out std_ulogic_vector(IW + 1 / (IW + 1) - 1 downto 0);
    m_data_tkeep  : out std_ulogic_vector(HAS_KEEP * (DW / 8) - HAS_KEEP downto 0)
  );
end entity claude_skid_buffer;

architecture rtl of claude_skid_buffer is

  -- Beat packing: {tkeep, tid, tuser, tlast, tdata}; absent fields take no bits.
  constant KW_C    : natural := HAS_KEEP * (DW / 8);  -- tkeep bits stored
  constant UOFF_C  : natural := DW + 1;               -- tuser offset
  constant IOFF_C  : natural := UOFF_C + UW;          -- tid offset
  constant KOFF_C  : natural := IOFF_C + IW;          -- tkeep offset
  constant BEATW_C : natural := KOFF_C + KW_C;        -- stored beat width

  -- Fill state. Bit 0 is "main full" and drives m_data_tvalid directly, so the
  -- output valid comes from a flop with no decode after it (explicit encoding,
  -- the same as the SV enum).
  constant ST_EMPTY_C : std_ulogic_vector(1 downto 0) := "00";  -- nothing held
  constant ST_ONE_C   : std_ulogic_vector(1 downto 0) := "01";  -- main full, skid empty
  constant ST_TWO_C   : std_ulogic_vector(1 downto 0) := "11";  -- main and skid full

  signal s_beat : std_ulogic_vector(BEATW_C - 1 downto 0);  -- input beat, packed
  signal m_beat : std_ulogic_vector(BEATW_C - 1 downto 0);  -- output beat, packed

begin

  -----------------------------------------------------------------------------
  -- Parameter checks (rtl.md 4f)
  -----------------------------------------------------------------------------
  assert DW >= 1 and DW <= 4096
    report "claude_skid_buffer: DW = " & integer'image(DW) & " out of range [1, 4096]"
    severity failure;
  assert UW <= 64
    report "claude_skid_buffer: UW = " & integer'image(UW) & " out of range [0, 64]"
    severity failure;
  assert IW <= 16
    report "claude_skid_buffer: IW = " & integer'image(IW) & " out of range [0, 16]"
    severity failure;
  assert HAS_KEEP <= 1 and (HAS_KEEP = 0 or DW mod 8 = 0)
    report "claude_skid_buffer: HAS_KEEP = " & integer'image(HAS_KEEP) &
           " needs 0 or 1, and 1 needs DW a multiple of 8"
    severity failure;
  assert REG <= 1
    report "claude_skid_buffer: REG = " & integer'image(REG) & " out of range [0, 1]"
    severity failure;

  -----------------------------------------------------------------------------
  -- Beat packing
  -----------------------------------------------------------------------------
  s_beat(DW - 1 downto 0) <= s_data_tdata;
  s_beat(DW)              <= s_data_tlast;
  m_data_tdata            <= m_beat(DW - 1 downto 0);
  m_data_tlast            <= m_beat(DW);

  -- Absent inputs are not read (separate if-generates: DC rejects else-generate).
  gen_user : if UW > 0 generate
    s_beat(UOFF_C + UW - 1 downto UOFF_C) <= s_data_tuser;
    m_data_tuser                          <= m_beat(UOFF_C + UW - 1 downto UOFF_C);
  end generate gen_user;
  gen_no_user : if UW = 0 generate
    m_data_tuser <= (others => '0');
  end generate gen_no_user;

  gen_id : if IW > 0 generate
    s_beat(IOFF_C + IW - 1 downto IOFF_C) <= s_data_tid;
    m_data_tid                            <= m_beat(IOFF_C + IW - 1 downto IOFF_C);
  end generate gen_id;
  gen_no_id : if IW = 0 generate
    m_data_tid <= (others => '0');
  end generate gen_no_id;

  gen_keep : if HAS_KEEP /= 0 generate
    s_beat(KOFF_C + KW_C - 1 downto KOFF_C) <= s_data_tkeep;
    m_data_tkeep                            <= m_beat(KOFF_C + KW_C - 1 downto KOFF_C);
  end generate gen_keep;
  gen_no_keep : if HAS_KEEP = 0 generate
    m_data_tkeep <= (others => '0');
  end generate gen_no_keep;

  -----------------------------------------------------------------------------
  -- REG = 1: skid buffer
  -----------------------------------------------------------------------------
  gen_reg : if REG /= 0 generate
    signal state_q, state_d : std_ulogic_vector(1 downto 0);  -- fill state
    signal ready_q, ready_d : std_ulogic;  -- s_data_tready (own flop, no gate after it)
    signal s_xfer           : std_ulogic;  -- input transfer this cycle
    signal m_xfer           : std_ulogic;  -- output transfer this cycle
    signal load_main        : std_ulogic;  -- main register loads this cycle
    signal main_from_skid   : std_ulogic;  -- ... from skid (else from the input)
    signal load_skid        : std_ulogic;  -- skid register captures the input
    signal main_q           : std_ulogic_vector(BEATW_C - 1 downto 0);  -- beat on m_data_*
    signal skid_q           : std_ulogic_vector(BEATW_C - 1 downto 0);  -- second beat
  begin

    s_xfer <= s_data_tvalid and ready_q;
    m_xfer <= state_q(0) and m_data_tready;

    -- Next-state decode.
    p_fsm_comb : process (all) is
    begin
      state_d        <= state_q;
      load_main      <= '0';
      main_from_skid <= '0';
      load_skid      <= '0';
      case state_q is
        -- ST_EMPTY: an input beat goes straight to main.
        when ST_EMPTY_C =>
          if s_xfer = '1' then
            state_d   <= ST_ONE_C;
            load_main <= '1';
          end if;
        -- ST_ONE: main drives the output. In + out: main takes the new beat;
        -- in only: the new beat waits in skid; out only: empty.
        when ST_ONE_C =>
          if s_xfer = '1' and m_xfer = '1' then
            load_main <= '1';
          elsif s_xfer = '1' then
            state_d   <= ST_TWO_C;
            load_skid <= '1';
          elsif m_xfer = '1' then
            state_d <= ST_EMPTY_C;
          end if;
        -- ST_TWO: input stalled (s_data_tready = 0). When main leaves, skid
        -- moves into main.
        when ST_TWO_C =>
          if m_xfer = '1' then
            state_d        <= ST_ONE_C;
            load_main      <= '1';
            main_from_skid <= '1';
          end if;
        -- Unused encoding ("10") and metavalues: back to empty.
        when others =>
          state_d <= ST_EMPTY_C;
      end case;
    end process p_fsm_comb;

    -- s_data_tready is high in every state but ST_TWO (state bit 1 clear).
    ready_d <= not state_d(1);

    -- State register.
    p_fsm_reg : process (clk) is
    begin
      if rising_edge(clk) then
        if rst_n = '0' then
          state_q <= ST_EMPTY_C;
          ready_q <= '0';
        else
          state_q <= state_d;
          ready_q <= ready_d;
        end if;
      end if;
    end process p_fsm_reg;

    -- Beat registers: load only on their enable (clock-gating friendly).
    p_main : process (clk) is
    begin
      if rising_edge(clk) then
        if rst_n = '0' then
          main_q <= (others => '0');
        elsif load_main = '1' then
          if main_from_skid = '1' then
            main_q <= skid_q;
          else
            main_q <= s_beat;
          end if;
        end if;
      end if;
    end process p_main;

    p_skid : process (clk) is
    begin
      if rising_edge(clk) then
        if rst_n = '0' then
          skid_q <= (others => '0');
        elsif load_skid = '1' then
          skid_q <= s_beat;
        end if;
      end if;
    end process p_skid;

    s_data_tready <= ready_q;
    m_data_tvalid <= state_q(0);
    m_beat        <= main_q;

  end generate gen_reg;

  -----------------------------------------------------------------------------
  -- REG = 0: pass-through wires (clk and rst_n are not read)
  -----------------------------------------------------------------------------
  gen_wire : if REG = 0 generate
    s_data_tready <= m_data_tready;
    m_data_tvalid <= s_data_tvalid;
    m_beat        <= s_beat;
  end generate gen_wire;

end architecture rtl;
