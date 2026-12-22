-- claude_clk_icg_saed14.vhd - saed14 leaf of claude_clk_icg (internal primitive).
--
-- VHDL-2008 twin of claude_clk_icg_saed14.sv.
-- saed14nm RVT SAEDRVT14_CKGTPLT_V5_1 (library saed14rvt_cg_*, linked in addition to
-- base): pre-control clock gate, SE latched with EN.
-- One library cell; the cell's SDC sets dont_touch on it (u_cell).
-- Selected by claude_clk_icg (TECH); not for direct use. Spec: .agents/IP_SPEC_clk.md.

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_icg_saed14 is
  port (
    clk_i  : in  std_ulogic;  -- clock to gate
    en_i   : in  std_ulogic;  -- functional enable
    te_i   : in  std_ulogic;  -- test enable: forces the clock on
    clk_o  : out std_ulogic   -- gated clock
  );
end entity claude_clk_icg_saed14;

architecture rtl of claude_clk_icg_saed14 is

  component SAEDRVT14_CKGTPLT_V5_1 is
    port (
      CK   : in  std_ulogic;
      EN   : in  std_ulogic;
      SE   : in  std_ulogic;
      Q    : out std_ulogic
    );
  end component SAEDRVT14_CKGTPLT_V5_1;

begin

  u_cell : component SAEDRVT14_CKGTPLT_V5_1
    port map (
      CK   => clk_i,
      EN   => en_i,
      SE   => te_i,
      Q    => clk_o
    );

end architecture rtl;
