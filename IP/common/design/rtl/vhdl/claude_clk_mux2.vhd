-- claude_clk_mux2.vhd - glitch-free 2:1 clock multiplexer (shared clock cell).
--
-- VHDL-2008 twin of claude_clk_mux2.sv; behaviour is identical.
-- clk_o is clk0_i (sel_i = '0') or clk1_i (sel_i = '1'), switched without a runt pulse: the
-- old clock is stopped after a full high phase, clk_o stays low, and the new clock starts
-- with a full high phase. The two clocks may be unrelated (any ratio, any phase). Spec:
-- .agents/IP_SPEC_clk.md ("claude_clk_mux2"); DFT rule 1: .agents/IP_PLAN.md §3.9.
--
-- Behaviour (generic structure, every TECH but TECH_XILINX):
--   - Side k (k = 0, 1) has an enable chain of SYNC_STAGES rising-edge flops in clk<k>_i,
--     input req<k> = (sel_i selects k) and the other side not busy; en<k> = the last chain
--     flop. busy<k>_q (one flop, set from the same edge as the chain) is '1' while any chain
--     flop is set and for one clk<k> cycle after en<k> falls, i.e. until the last gated high
--     phase of clk<k> has ended. The other side samples only this one flop (no glitch from a
--     multi-bit compare across the clock domains), so it starts only once side k is off.
--   - busy0_q and busy1_q are never '1' together (outside reset). The one remaining race is
--     a sel_i change within a flop's metastability window of busy<k>_q rising: the same
--     class of event as any synchronizer failure.
--   - Each side's clock goes through claude_clk_icg (the enable is latched while the clock is
--     low), the two gated clocks are or-ed (claude_clk_or_cell), and claude_clk_mux_cell
--     selects test_clk_i while test_mode_i = '1' (a static select, DFT rule 1). test_mode_i
--     also drives the gates' te_i, so scan can clock the side flops through them.
--   - A switch takes SYNC_STAGES + 1 cycles of the old clock, then SYNC_STAGES + 1 of the new
--     one, plus the synchronizer uncertainty; clk_o is low in between. Both clocks must run
--     during a switch (a stopped old clock holds clk_o on it).
--   - Reset: rst0_n / rst1_n are synchronous, each in its own clock domain. A side in reset
--     goes through the same handshake as a switch: the RST_SEL side requests (sel_i ignored)
--     and comes on once the other side is not busy; the other side turns off. So clk_o runs
--     on the RST_SEL clock during reset (after one switch time), without a runt pulse
--     whatever was on before, and the two resets may be asserted in any order. After reset
--     sel_i takes over. The RST_SEL side's flops take their values from that handshake (its
--     chain fills with '1's), the other side's chain clears.
--   - sel_o = en1: '1' while clk1_i drives clk_o (a clk1_i-domain flop), '0' otherwise.
-- TECH_XILINX: BUFGMUX_CTRL (glitch-free in hardware) switched by sel_i directly; rst0_n,
-- rst1_n, test_clk_i and test_mode_i are ignored (tied '0' on FPGA) and sel_o = sel_i.
-- Constraints: IP/common/synthesis/clk/claude_clk_mux2.sdc.
--
-- Generics:
--   TECH        : technology, 0..6 (claude_tech_pkg, default TECH_GENERIC_C)
--   SYNC_STAGES : enable synchronizer flops per side, 2..4 (default 2)
--   RST_SEL     : clock selected in reset, 0..1 (default 0)

library ieee;
use ieee.std_logic_1164.all;
use work.claude_tech_pkg.all;

entity claude_clk_mux2 is
  generic (
    TECH        : natural := TECH_GENERIC_C;  -- technology (claude_tech_pkg)
    SYNC_STAGES : natural := 2;               -- enable synchronizer flops per side
    RST_SEL     : natural := 0                -- clock selected in reset
  );
  port (
    clk0_i      : in  std_ulogic;  -- clock 0
    clk1_i      : in  std_ulogic;  -- clock 1 (unrelated to clk0_i)
    rst0_n      : in  std_ulogic;  -- synchronous active-low reset, clk0_i domain
    rst1_n      : in  std_ulogic;  -- synchronous active-low reset, clk1_i domain
    sel_i       : in  std_ulogic;  -- '0' = clk0_i, '1' = clk1_i; asynchronous level
    test_clk_i  : in  std_ulogic;  -- test clock
    test_mode_i : in  std_ulogic;  -- '1' = clk_o = test_clk_i (DFT)
    clk_o       : out std_ulogic;  -- selected clock
    sel_o       : out std_ulogic   -- '1' = clk1_i drives clk_o
  );
end entity claude_clk_mux2;

architecture rtl of claude_clk_mux2 is

  function stages(v : natural) return positive is
  begin
    if v < 2 or v > 4 then
      return 2;                    -- out of range: the assert below stops elaboration
    end if;
    return v;
  end function stages;

  constant SS : positive := stages(SYNC_STAGES);

  -- Side state (architecture scope: the formal harness binds to it).
  signal en0     : std_ulogic;  -- side 0 enable (last chain flop)
  signal en1     : std_ulogic;  -- side 1 enable
  signal busy0_q : std_ulogic;  -- side 0 on, coming on, or in its last cycle
  signal busy1_q : std_ulogic;  -- side 1 on, coming on, or in its last cycle

begin

  -- -------------------------------------------------------------------------
  -- Generic checks (rtl.md 4f)
  -- -------------------------------------------------------------------------
  assert TECH <= TECH_MAX_C
    report "claude_clk_mux2: TECH = " & integer'image(TECH) & " out of range [0, 6]"
    severity failure;
  assert SYNC_STAGES >= 2 and SYNC_STAGES <= 4
    report "claude_clk_mux2: SYNC_STAGES = " & integer'image(SYNC_STAGES) &
           " out of range [2, 4]"
    severity failure;
  assert RST_SEL <= 1
    report "claude_clk_mux2: RST_SEL = " & integer'image(RST_SEL) & " out of range [0, 1]"
    severity failure;

  -- -------------------------------------------------------------------------
  -- Generic structure: enable chains, ICGs, OR, test mux
  -- -------------------------------------------------------------------------
  g_gen : if TECH /= TECH_XILINX_C generate
    signal s0_q  : std_ulogic_vector(SS - 1 downto 0);  -- side 0 chain, s0_q(SS-1) = en0
    signal s1_q  : std_ulogic_vector(SS - 1 downto 0);  -- side 1 chain
    signal req0  : std_ulogic;                          -- side 0 may come on
    signal req1  : std_ulogic;                          -- side 1 may come on
    signal gclk0 : std_ulogic;                          -- clk0_i gated by en0
    signal gclk1 : std_ulogic;                          -- clk1_i gated by en1
    signal mclk  : std_ulogic;                          -- gclk0 or gclk1
  begin

    -- In reset the request is RST_SEL's choice instead of sel_i's.
    p_req : process (all) is
    begin
      if rst0_n = '1' then
        req0 <= (not sel_i) and (not busy1_q);
      elsif RST_SEL = 0 then
        req0 <= not busy1_q;
      else
        req0 <= '0';
      end if;
      if rst1_n = '1' then
        req1 <= sel_i and (not busy0_q);
      elsif RST_SEL = 1 then
        req1 <= not busy0_q;
      else
        req1 <= '0';
      end if;
    end process p_req;

    -- busy<k>_q <= any flop of the next chain value or of the chain now (the last flop now
    -- is the trailing cycle). The side that is not RST_SEL clears its chain in reset (busy
    -- keeps the trailing cycle).
    p_side0 : process (clk0_i) is
    begin
      if rising_edge(clk0_i) then
        if rst0_n = '0' and RST_SEL /= 0 then
          s0_q <= (others => '0');
          if s0_q /= (s0_q'range => '0') then
            busy0_q <= '1';
          else
            busy0_q <= '0';
          end if;
        else
          s0_q    <= s0_q(SS - 2 downto 0) & req0;
          if req0 = '1' or s0_q /= (s0_q'range => '0') then
            busy0_q <= '1';
          else
            busy0_q <= '0';
          end if;
        end if;
      end if;
    end process p_side0;

    p_side1 : process (clk1_i) is
    begin
      if rising_edge(clk1_i) then
        if rst1_n = '0' and RST_SEL /= 1 then
          s1_q <= (others => '0');
          if s1_q /= (s1_q'range => '0') then
            busy1_q <= '1';
          else
            busy1_q <= '0';
          end if;
        else
          s1_q    <= s1_q(SS - 2 downto 0) & req1;
          if req1 = '1' or s1_q /= (s1_q'range => '0') then
            busy1_q <= '1';
          else
            busy1_q <= '0';
          end if;
        end if;
      end if;
    end process p_side1;

    en0   <= s0_q(SS - 1);
    en1   <= s1_q(SS - 1);
    sel_o <= s1_q(SS - 1);

    u_icg0 : entity work.claude_clk_icg
      generic map (
        TECH => TECH
      )
      port map (
        clk_i => clk0_i,
        en_i  => en0,
        te_i  => test_mode_i,  -- DFT: test mode opens the gate (clk_o is test_clk_i then)
        clk_o => gclk0
      );

    u_icg1 : entity work.claude_clk_icg
      generic map (
        TECH => TECH
      )
      port map (
        clk_i => clk1_i,
        en_i  => en1,
        te_i  => test_mode_i,  -- DFT: test mode opens the gate (clk_o is test_clk_i then)
        clk_o => gclk1
      );

    u_or : entity work.claude_clk_or_cell
      generic map (
        TECH => TECH
      )
      port map (
        a_i   => gclk0,
        b_i   => gclk1,
        clk_o => mclk
      );

    u_mux : entity work.claude_clk_mux_cell
      generic map (
        TECH => TECH
      )
      port map (
        clk0_i => mclk,
        clk1_i => test_clk_i,
        s_i    => test_mode_i,
        clk_o  => clk_o
      );

  end generate g_gen;

  -- -------------------------------------------------------------------------
  -- TECH_XILINX: BUFGMUX_CTRL (claude_clk_mux_cell's Xilinx leaf) on sel_i; rst0_n,
  -- rst1_n, test_clk_i and test_mode_i are ignored
  -- -------------------------------------------------------------------------
  g_xilinx : if TECH = TECH_XILINX_C generate
    en0     <= not sel_i;
    en1     <= sel_i;
    busy0_q <= not sel_i;
    busy1_q <= sel_i;
    sel_o   <= sel_i;

    u_mux : entity work.claude_clk_mux_cell
      generic map (
        TECH => TECH
      )
      port map (
        clk0_i => clk0_i,
        clk1_i => clk1_i,
        s_i    => sel_i,
        clk_o  => clk_o
      );
  end generate g_xilinx;

end architecture rtl;
