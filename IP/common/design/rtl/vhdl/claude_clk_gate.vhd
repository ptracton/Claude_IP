-- claude_clk_gate.vhd - integrated clock gate (shared clock cell).
--
-- VHDL-2008 twin of claude_clk_gate.sv; behaviour is identical.
-- clk_o follows clk_i while the enable latched at its rising edge (en_i or te_i) is 1, and
-- is held low otherwise. Glitch-free by construction: the enable latch is closed while
-- clk_i = 1. Spec: .agents/IP_SPEC_clk.md ("claude_clk_gate"); clock-gating rules:
-- .agents/IP_SPEC_sideband.md "Clock gating".
--
-- Behaviour:
--   - en_i comes from flops on the ungated branch of clk_i (sideband rule 2); it must meet
--     the gate's setup to the rising edge of clk_i (the cell SDC times it).
--   - te_i = scan_en_i or test_mode_i (the caller ORs them, sideband rule 1) forces the
--     clock on.
--   - CLK_GATE_EN = 0: pass-through, clk_o = clk_i, no cell (sideband rule 5; the default
--     for FPGA builds). en_i and te_i are ignored.
--   - No reset, no flops: the latch is transparent while clk_i = 0.
-- The gate itself is claude_clk_icg (TECH selects the leaf: behavioral latch + AND, a
-- library clock-gating cell, BUFGCE or altclkctrl). Constraints:
-- IP/common/synthesis/clk/claude_clk_gate.sdc.
--
-- Generics:
--   TECH        : technology, 0..6 (claude_tech_pkg, default TECH_GENERIC_C)
--   CLK_GATE_EN : 1 = gate (default), 0 = pass-through

library ieee;
use ieee.std_logic_1164.all;
use work.claude_tech_pkg.all;

entity claude_clk_gate is
  generic (
    TECH        : natural := TECH_GENERIC_C;  -- technology (claude_tech_pkg)
    CLK_GATE_EN : natural := 1                -- 1 = gate, 0 = pass-through
  );
  port (
    clk_i : in  std_ulogic;  -- root clock
    en_i  : in  std_ulogic;  -- functional enable, sampled at the rising edge of clk_i
    te_i  : in  std_ulogic;  -- test enable (scan_en_i or test_mode_i): forces the clock on
    clk_o : out std_ulogic   -- gated clock
  );
end entity claude_clk_gate;

architecture rtl of claude_clk_gate is
begin

  -- -------------------------------------------------------------------------
  -- Generic checks (rtl.md 4f)
  -- -------------------------------------------------------------------------
  assert TECH <= TECH_MAX_C
    report "claude_clk_gate: TECH = " & integer'image(TECH) & " out of range [0, 6]"
    severity failure;
  assert CLK_GATE_EN <= 1
    report "claude_clk_gate: CLK_GATE_EN = " & integer'image(CLK_GATE_EN) &
           " out of range [0, 1]"
    severity failure;

  -- -------------------------------------------------------------------------
  -- Gate or pass-through
  -- -------------------------------------------------------------------------
  g_gate : if CLK_GATE_EN /= 0 generate
    u_icg : entity work.claude_clk_icg
      generic map (
        TECH => TECH
      )
      port map (
        clk_i => clk_i,
        en_i  => en_i,
        te_i  => te_i,
        clk_o => clk_o
      );
  end generate g_gate;

  -- Pass-through: en_i and te_i are ignored (sideband rule 5).
  g_pass : if CLK_GATE_EN = 0 generate
    clk_o <= clk_i;
  end generate g_pass;

end architecture rtl;
