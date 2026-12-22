-- claude_clk_leaf_stubs.vhd - black boxes of the technology leaves of claude_clk_icg,
-- claude_clk_mux_cell and claude_clk_or_cell, for the VHDL simulations and lint of
-- IP/common/verification/clk (verify_clk.py: GHDL, VCS-MX, Xcelium).
--
-- The VHDL wrappers instantiate every leaf as a component in its own if-generate; only the
-- TECH_GENERIC leaf is elaborated in these runs, but GHDL warns (-Wbinding,
-- -Wdefault-binding) for every component without an entity in work, even in a branch that
-- is not taken. The real vendor leaves instantiate library cells that only their own flow
-- has (and the SKY130 leaves are SV only), so these port-only entities bind the components
-- instead. Never in a synthesis file list: Design Compiler and the FPGA flows read the real
-- leaves. Same ports as design/rtl/verilog/claude_clk_<prim>_<tech>.sv. Output 'X': a stub
-- is never meant to be simulated.

library ieee;
use ieee.std_logic_1164.all;

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_icg_xilinx is
  port (
    clk_i  : in  std_ulogic;
    en_i   : in  std_ulogic;
    te_i   : in  std_ulogic;
    clk_o  : out std_ulogic
  );
end entity claude_clk_icg_xilinx;

architecture stub of claude_clk_icg_xilinx is
begin
  clk_o <= 'X';
end architecture stub;

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_icg_altera is
  port (
    clk_i  : in  std_ulogic;
    en_i   : in  std_ulogic;
    te_i   : in  std_ulogic;
    clk_o  : out std_ulogic
  );
end entity claude_clk_icg_altera;

architecture stub of claude_clk_icg_altera is
begin
  clk_o <= 'X';
end architecture stub;

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_icg_saed90 is
  port (
    clk_i  : in  std_ulogic;
    en_i   : in  std_ulogic;
    te_i   : in  std_ulogic;
    clk_o  : out std_ulogic
  );
end entity claude_clk_icg_saed90;

architecture stub of claude_clk_icg_saed90 is
begin
  clk_o <= 'X';
end architecture stub;

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_icg_saed32 is
  port (
    clk_i  : in  std_ulogic;
    en_i   : in  std_ulogic;
    te_i   : in  std_ulogic;
    clk_o  : out std_ulogic
  );
end entity claude_clk_icg_saed32;

architecture stub of claude_clk_icg_saed32 is
begin
  clk_o <= 'X';
end architecture stub;

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_icg_saed14 is
  port (
    clk_i  : in  std_ulogic;
    en_i   : in  std_ulogic;
    te_i   : in  std_ulogic;
    clk_o  : out std_ulogic
  );
end entity claude_clk_icg_saed14;

architecture stub of claude_clk_icg_saed14 is
begin
  clk_o <= 'X';
end architecture stub;

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_icg_sky130 is
  port (
    clk_i  : in  std_ulogic;
    en_i   : in  std_ulogic;
    te_i   : in  std_ulogic;
    clk_o  : out std_ulogic
  );
end entity claude_clk_icg_sky130;

architecture stub of claude_clk_icg_sky130 is
begin
  clk_o <= 'X';
end architecture stub;

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_mux_cell_xilinx is
  port (
    clk0_i : in  std_ulogic;
    clk1_i : in  std_ulogic;
    s_i    : in  std_ulogic;
    clk_o  : out std_ulogic
  );
end entity claude_clk_mux_cell_xilinx;

architecture stub of claude_clk_mux_cell_xilinx is
begin
  clk_o <= 'X';
end architecture stub;

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_mux_cell_altera is
  port (
    clk0_i : in  std_ulogic;
    clk1_i : in  std_ulogic;
    s_i    : in  std_ulogic;
    clk_o  : out std_ulogic
  );
end entity claude_clk_mux_cell_altera;

architecture stub of claude_clk_mux_cell_altera is
begin
  clk_o <= 'X';
end architecture stub;

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_mux_cell_saed90 is
  port (
    clk0_i : in  std_ulogic;
    clk1_i : in  std_ulogic;
    s_i    : in  std_ulogic;
    clk_o  : out std_ulogic
  );
end entity claude_clk_mux_cell_saed90;

architecture stub of claude_clk_mux_cell_saed90 is
begin
  clk_o <= 'X';
end architecture stub;

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_mux_cell_saed32 is
  port (
    clk0_i : in  std_ulogic;
    clk1_i : in  std_ulogic;
    s_i    : in  std_ulogic;
    clk_o  : out std_ulogic
  );
end entity claude_clk_mux_cell_saed32;

architecture stub of claude_clk_mux_cell_saed32 is
begin
  clk_o <= 'X';
end architecture stub;

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_mux_cell_saed14 is
  port (
    clk0_i : in  std_ulogic;
    clk1_i : in  std_ulogic;
    s_i    : in  std_ulogic;
    clk_o  : out std_ulogic
  );
end entity claude_clk_mux_cell_saed14;

architecture stub of claude_clk_mux_cell_saed14 is
begin
  clk_o <= 'X';
end architecture stub;

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_mux_cell_sky130 is
  port (
    clk0_i : in  std_ulogic;
    clk1_i : in  std_ulogic;
    s_i    : in  std_ulogic;
    clk_o  : out std_ulogic
  );
end entity claude_clk_mux_cell_sky130;

architecture stub of claude_clk_mux_cell_sky130 is
begin
  clk_o <= 'X';
end architecture stub;

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_or_cell_saed90 is
  port (
    a_i    : in  std_ulogic;
    b_i    : in  std_ulogic;
    clk_o  : out std_ulogic
  );
end entity claude_clk_or_cell_saed90;

architecture stub of claude_clk_or_cell_saed90 is
begin
  clk_o <= 'X';
end architecture stub;

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_or_cell_saed32 is
  port (
    a_i    : in  std_ulogic;
    b_i    : in  std_ulogic;
    clk_o  : out std_ulogic
  );
end entity claude_clk_or_cell_saed32;

architecture stub of claude_clk_or_cell_saed32 is
begin
  clk_o <= 'X';
end architecture stub;

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_or_cell_saed14 is
  port (
    a_i    : in  std_ulogic;
    b_i    : in  std_ulogic;
    clk_o  : out std_ulogic
  );
end entity claude_clk_or_cell_saed14;

architecture stub of claude_clk_or_cell_saed14 is
begin
  clk_o <= 'X';
end architecture stub;

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_or_cell_sky130 is
  port (
    a_i    : in  std_ulogic;
    b_i    : in  std_ulogic;
    clk_o  : out std_ulogic
  );
end entity claude_clk_or_cell_sky130;

architecture stub of claude_clk_or_cell_sky130 is
begin
  clk_o <= 'X';
end architecture stub;

-- claude_clk_pll leaves (group 5). The vendor leaves as above (outputs 'X'). The ASIC leaf
-- claude_clk_pll_asic is the SoC's hard PLL macro, for which this IP ships no RTL: here it
-- drives '0', because verify_clk.py lints and synthesizes (GHDL, Yosys) the wrapper with
-- TECH = SAED32 (the generic model is simulation only). Design Compiler / PrimeTime link the
-- pin-only Liberty model IP/common/synthesis/clk/claude_clk_pll_asic.lib instead.

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_pll_xilinx is
  generic (
    NOUT            : natural;
    CLKIN_PERIOD_PS : natural;
    MULT            : natural;
    DIVIN           : natural;
    DIVOUT0         : natural;
    DIVOUT1         : natural;
    DIVOUT2         : natural;
    DIVOUT3         : natural
  );
  port (
    clk_i    : in  std_ulogic;
    rst_i    : in  std_ulogic;
    pwrdn_i  : in  std_ulogic;
    clk_o    : out std_ulogic_vector(NOUT - 1 downto 0);
    locked_o : out std_ulogic
  );
end entity claude_clk_pll_xilinx;

architecture stub of claude_clk_pll_xilinx is
begin
  clk_o    <= (others => 'X');
  locked_o <= 'X';
end architecture stub;

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_pll_altera is
  generic (
    NOUT            : natural;
    CLKIN_PERIOD_PS : natural;
    MULT            : natural;
    DIVIN           : natural;
    DIVOUT0         : natural;
    DIVOUT1         : natural;
    DIVOUT2         : natural;
    DIVOUT3         : natural
  );
  port (
    clk_i    : in  std_ulogic;
    rst_i    : in  std_ulogic;
    pwrdn_i  : in  std_ulogic;
    clk_o    : out std_ulogic_vector(NOUT - 1 downto 0);
    locked_o : out std_ulogic
  );
end entity claude_clk_pll_altera;

architecture stub of claude_clk_pll_altera is
begin
  clk_o    <= (others => 'X');
  locked_o <= 'X';
end architecture stub;

library ieee;
use ieee.std_logic_1164.all;

entity claude_clk_pll_asic is
  port (
    clk_i     : in  std_ulogic;
    rst_i     : in  std_ulogic;
    pwrdn_i   : in  std_ulogic;
    mult_i    : in  std_ulogic_vector(8 downto 0);
    divin_i   : in  std_ulogic_vector(7 downto 0);
    divout0_i : in  std_ulogic_vector(8 downto 0);
    divout1_i : in  std_ulogic_vector(8 downto 0);
    divout2_i : in  std_ulogic_vector(8 downto 0);
    divout3_i : in  std_ulogic_vector(8 downto 0);
    clk_o     : out std_ulogic_vector(3 downto 0);
    locked_o  : out std_ulogic
  );
end entity claude_clk_pll_asic;

architecture stub of claude_clk_pll_asic is
begin
  clk_o    <= (others => '0');
  locked_o <= '0';
end architecture stub;
