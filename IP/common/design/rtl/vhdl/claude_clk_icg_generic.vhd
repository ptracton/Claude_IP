-- claude_clk_icg_generic.vhd - generic leaf of claude_clk_icg (internal primitive).
--
-- VHDL-2008 twin of claude_clk_icg_generic.sv.
-- Behavioral clock gate for simulation, formal and Yosys: a latch, transparent while
-- clk_i = 0, holds en_i | te_i; clk_o = clk_i & latch. Synthesizes to a latch and an AND
-- gate: the one latch allowed in the library (lint waiver, IP/common/verification/clk/
-- lint/waivers.md). ASIC and FPGA builds use the technology leaves.
-- Selected by claude_clk_icg (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_icg_generic is
  port (
    clk_i  : in  std_ulogic;  -- clock to gate
    en_i   : in  std_ulogic;  -- functional enable
    te_i   : in  std_ulogic;  -- test enable: forces the clock on
    clk_o  : out std_ulogic   -- gated clock
  );
end entity claude_clk_icg_generic;

architecture rtl of claude_clk_icg_generic is

  signal en_l : std_ulogic;  -- enable latched while clk_i = 0

begin

  -- Latch: transparent while clk_i is low, closed while it is high.
  p_latch : process (clk_i, en_i, te_i) is
  begin
    if clk_i = '0' then
      en_l <= en_i or te_i;
    end if;
  end process p_latch;

  clk_o <= clk_i and en_l;

end architecture rtl;
