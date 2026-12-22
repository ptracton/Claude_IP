-- claude_clk_icg_saed32.vhd - saed32 leaf of claude_clk_icg (internal primitive).
--
-- VHDL-2008 twin of claude_clk_icg_saed32.sv.
-- saed32nm RVT CGLPPRX2_RVT: latch_posedge_precontrol, SE latched with EN. Not
-- CGLPPSX2_RVT: that one is post-control (SE after the latch, spec v1.1).
-- One library cell; the cell's SDC sets dont_touch on it (u_cell).
-- Selected by claude_clk_icg (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_icg_saed32 is
  port (
    clk_i  : in  std_ulogic;  -- clock to gate
    en_i   : in  std_ulogic;  -- functional enable
    te_i   : in  std_ulogic;  -- test enable: forces the clock on
    clk_o  : out std_ulogic   -- gated clock
  );
end entity claude_clk_icg_saed32;

architecture rtl of claude_clk_icg_saed32 is

  component CGLPPRX2_RVT is
    port (
      CLK  : in  std_ulogic;
      EN   : in  std_ulogic;
      SE   : in  std_ulogic;
      GCLK : out std_ulogic
    );
  end component CGLPPRX2_RVT;

begin

  u_cell : component CGLPPRX2_RVT
    port map (
      CLK  => clk_i,
      EN   => en_i,
      SE   => te_i,
      GCLK => clk_o
    );

end architecture rtl;
