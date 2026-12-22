-- claude_tech_pkg.vhd - technology selection shared by the claude_clk_* clock cells.
--
-- VHDL-2008 twin of claude_tech_pkg.sv. Same numbering as sram_pkg (D-C1 in
-- .agents/IP_SPEC_clk.md), so a SoC passes one TECH value to the sram and to the clock
-- cells. sram_pkg keeps its own constants.

package claude_tech_pkg is

  constant TECH_GENERIC_C : natural := 0;  -- behavioral (simulation, formal, Yosys)
  constant TECH_XILINX_C  : natural := 1;  -- 7-series clock buffers (BUFGCE, BUFGMUX_CTRL)
  constant TECH_ALTERA_C  : natural := 2;  -- clock control block (altclkctrl)
  constant TECH_SAED90_C  : natural := 3;  -- saed90nm cells
  constant TECH_SAED32_C  : natural := 4;  -- saed32nm RVT cells
  constant TECH_SAED14_C  : natural := 5;  -- saed14nm RVT cells (+ the cg library)
  constant TECH_SKY130_C  : natural := 6;  -- sky130_fd_sc_hd cells
  constant TECH_MAX_C     : natural := 6;  -- largest valid TECH

end package claude_tech_pkg;
