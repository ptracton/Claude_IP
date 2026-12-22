// claude_tech_pkg.sv - technology selection shared by the claude_clk_* clock cells.
//
// Same numbering as sram_pkg (D-C1 in .agents/IP_SPEC_clk.md), so a SoC passes one TECH
// value to the sram and to the clock cells. sram_pkg keeps its own constants.

package claude_tech_pkg;

  parameter int unsigned TECH_GENERIC = 0;  // behavioral (simulation, formal, Yosys)
  parameter int unsigned TECH_XILINX  = 1;  // 7-series clock buffers (BUFGCE, BUFGMUX_CTRL)
  parameter int unsigned TECH_ALTERA  = 2;  // clock control block (altclkctrl)
  parameter int unsigned TECH_SAED90  = 3;  // saed90nm cells
  parameter int unsigned TECH_SAED32  = 4;  // saed32nm RVT cells
  parameter int unsigned TECH_SAED14  = 5;  // saed14nm RVT cells (+ the cg library)
  parameter int unsigned TECH_SKY130  = 6;  // sky130_fd_sc_hd cells
  parameter int unsigned TECH_MAX     = 6;  // largest valid TECH

endpackage : claude_tech_pkg
