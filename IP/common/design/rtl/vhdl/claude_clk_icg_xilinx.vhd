-- claude_clk_icg_xilinx.vhd - xilinx leaf of claude_clk_icg (internal primitive).
--
-- VHDL-2008 twin of claude_clk_icg_xilinx.sv.
-- Xilinx 7-series BUFGCE: global clock buffer with a glitch-free clock enable
-- (CE = en_i | te_i, sampled at the rising edge of I). UltraScale: same name. Built by
-- Vivado only (UNISIM); FPGA builds use claude_clk_gate CLK_GATE_EN = 0 by default.
-- Selected by claude_clk_icg (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_icg_xilinx is
  port (
    clk_i  : in  std_ulogic;  -- clock to gate
    en_i   : in  std_ulogic;  -- functional enable
    te_i   : in  std_ulogic;  -- test enable: forces the clock on
    clk_o  : out std_ulogic   -- gated clock
  );
end entity claude_clk_icg_xilinx;

architecture rtl of claude_clk_icg_xilinx is

  component BUFGCE is
    port (
      I  : in  std_ulogic;
      CE : in  std_ulogic;
      O  : out std_ulogic
    );
  end component BUFGCE;

  signal ce : std_ulogic;  -- en_i or te_i

begin

  ce <= en_i or te_i;

  u_cell : component BUFGCE
    port map (
      I  => clk_i,
      CE => ce,
      O  => clk_o
    );

end architecture rtl;
