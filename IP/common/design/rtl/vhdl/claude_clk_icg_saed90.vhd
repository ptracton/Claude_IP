-- claude_clk_icg_saed90.vhd - saed90 leaf of claude_clk_icg (internal primitive).
--
-- VHDL-2008 twin of claude_clk_icg_saed90.sv.
-- saed90nm CGLPPRX2 (library clock_gating/saed90nm_max_cg, linked in addition to the
-- standard cells): latch_posedge_precontrol, SE latched with EN. Not CGLPPSX2: that one is
-- post-control (SE after the latch, spec v1.1).
-- One library cell; the cell's SDC sets dont_touch on it (u_cell).
-- Selected by claude_clk_icg (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_icg_saed90 is
  port (
    clk_i  : in  std_ulogic;  -- clock to gate
    en_i   : in  std_ulogic;  -- functional enable
    te_i   : in  std_ulogic;  -- test enable: forces the clock on
    clk_o  : out std_ulogic   -- gated clock
  );
end entity claude_clk_icg_saed90;

architecture rtl of claude_clk_icg_saed90 is

  component CGLPPRX2 is
    port (
      CLK  : in  std_ulogic;
      EN   : in  std_ulogic;
      SE   : in  std_ulogic;
      GCLK : out std_ulogic
    );
  end component CGLPPRX2;

begin

  u_cell : component CGLPPRX2
    port map (
      CLK  => clk_i,
      EN   => en_i,
      SE   => te_i,
      GCLK => clk_o
    );

end architecture rtl;
