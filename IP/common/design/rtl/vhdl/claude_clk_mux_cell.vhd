-- claude_clk_mux_cell.vhd - combinational 2:1 clock mux (internal primitive of the clock cells).
--
-- VHDL-2008 twin of claude_clk_mux_cell.sv; behaviour is identical.
-- clk_o = s_i ? clk1_i : clk0_i. NOT glitch-free: for static selects only (test
-- bypass, mode selects that change only while both clocks are stopped). The
-- glitch-free switch is claude_clk_mux2. Internal: only the claude_clk_* cells
-- instantiate it.
-- Spec: .agents/IP_SPEC_clk.md ("Primitive leaves").
--
-- TECH (claude_tech_pkg) selects the leaf, one if-generate per technology (no else
-- generate: Design Compiler's VHDL-2008 subset rejects it):
--   GENERIC  claude_clk_mux_cell_generic
--   XILINX   claude_clk_mux_cell_xilinx
--   ALTERA   claude_clk_mux_cell_altera
--   SAED90   claude_clk_mux_cell_saed90
--   SAED32   claude_clk_mux_cell_saed32
--   SAED14   claude_clk_mux_cell_saed14
--   SKY130   claude_clk_mux_cell_sky130
-- The leaves are instantiated as components: only the selected one must be analysed and
-- bound (simulation and lint read the generic leaf only; each vendor flow its own leaf).
-- SKY130: the SV leaf (claude_clk_mux_cell_sky130.sv; mixed-language in Design Compiler): a
-- VHDL identifier cannot hold the "__" of the sky130_fd_sc_hd cell names, and Design
-- Compiler keeps the backslashes of an extended identifier, so the cell would not link.
--
-- Generics:
--   TECH : technology, 0..6 (claude_tech_pkg, default TECH_GENERIC_C)

library ieee;
use ieee.std_logic_1164.all;
use work.claude_tech_pkg.all;

entity claude_clk_mux_cell is
  generic (
    TECH : natural := TECH_GENERIC_C  -- technology (claude_tech_pkg)
  );
  port (
    clk0_i : in  std_ulogic;  -- clock selected while s_i = 0
    clk1_i : in  std_ulogic;  -- clock selected while s_i = 1
    s_i    : in  std_ulogic;  -- select (static)
    clk_o  : out std_ulogic   -- selected clock
  );
end entity claude_clk_mux_cell;

architecture rtl of claude_clk_mux_cell is

  component claude_clk_mux_cell_generic is
    port (
      clk0_i : in  std_ulogic;  -- clock selected while s_i = 0
      clk1_i : in  std_ulogic;  -- clock selected while s_i = 1
      s_i    : in  std_ulogic;  -- select (static)
      clk_o  : out std_ulogic   -- selected clock
    );
  end component claude_clk_mux_cell_generic;

  component claude_clk_mux_cell_xilinx is
    port (
      clk0_i : in  std_ulogic;  -- clock selected while s_i = 0
      clk1_i : in  std_ulogic;  -- clock selected while s_i = 1
      s_i    : in  std_ulogic;  -- select (static)
      clk_o  : out std_ulogic   -- selected clock
    );
  end component claude_clk_mux_cell_xilinx;

  component claude_clk_mux_cell_altera is
    port (
      clk0_i : in  std_ulogic;  -- clock selected while s_i = 0
      clk1_i : in  std_ulogic;  -- clock selected while s_i = 1
      s_i    : in  std_ulogic;  -- select (static)
      clk_o  : out std_ulogic   -- selected clock
    );
  end component claude_clk_mux_cell_altera;

  component claude_clk_mux_cell_saed90 is
    port (
      clk0_i : in  std_ulogic;  -- clock selected while s_i = 0
      clk1_i : in  std_ulogic;  -- clock selected while s_i = 1
      s_i    : in  std_ulogic;  -- select (static)
      clk_o  : out std_ulogic   -- selected clock
    );
  end component claude_clk_mux_cell_saed90;

  component claude_clk_mux_cell_saed32 is
    port (
      clk0_i : in  std_ulogic;  -- clock selected while s_i = 0
      clk1_i : in  std_ulogic;  -- clock selected while s_i = 1
      s_i    : in  std_ulogic;  -- select (static)
      clk_o  : out std_ulogic   -- selected clock
    );
  end component claude_clk_mux_cell_saed32;

  component claude_clk_mux_cell_saed14 is
    port (
      clk0_i : in  std_ulogic;  -- clock selected while s_i = 0
      clk1_i : in  std_ulogic;  -- clock selected while s_i = 1
      s_i    : in  std_ulogic;  -- select (static)
      clk_o  : out std_ulogic   -- selected clock
    );
  end component claude_clk_mux_cell_saed14;

  component claude_clk_mux_cell_sky130 is
    port (
      clk0_i : in  std_ulogic;  -- clock selected while s_i = 0
      clk1_i : in  std_ulogic;  -- clock selected while s_i = 1
      s_i    : in  std_ulogic;  -- select (static)
      clk_o  : out std_ulogic   -- selected clock
    );
  end component claude_clk_mux_cell_sky130;

begin

  -- -------------------------------------------------------------------------
  -- Generic checks (rtl.md 4f)
  -- -------------------------------------------------------------------------
  assert TECH <= TECH_MAX_C
    report "claude_clk_mux_cell: TECH = " & integer'image(TECH) & " out of range [0, 6]"
    severity failure;

  -- -------------------------------------------------------------------------
  -- Leaf per technology
  -- -------------------------------------------------------------------------
  g_generic : if TECH = TECH_GENERIC_C generate
    u_leaf : component claude_clk_mux_cell_generic
      port map (
        clk0_i => clk0_i,
        clk1_i => clk1_i,
        s_i    => s_i,
        clk_o  => clk_o
      );
  end generate g_generic;
  g_xilinx : if TECH = TECH_XILINX_C generate
    u_leaf : component claude_clk_mux_cell_xilinx
      port map (
        clk0_i => clk0_i,
        clk1_i => clk1_i,
        s_i    => s_i,
        clk_o  => clk_o
      );
  end generate g_xilinx;
  g_altera : if TECH = TECH_ALTERA_C generate
    u_leaf : component claude_clk_mux_cell_altera
      port map (
        clk0_i => clk0_i,
        clk1_i => clk1_i,
        s_i    => s_i,
        clk_o  => clk_o
      );
  end generate g_altera;
  g_saed90 : if TECH = TECH_SAED90_C generate
    u_leaf : component claude_clk_mux_cell_saed90
      port map (
        clk0_i => clk0_i,
        clk1_i => clk1_i,
        s_i    => s_i,
        clk_o  => clk_o
      );
  end generate g_saed90;
  g_saed32 : if TECH = TECH_SAED32_C generate
    u_leaf : component claude_clk_mux_cell_saed32
      port map (
        clk0_i => clk0_i,
        clk1_i => clk1_i,
        s_i    => s_i,
        clk_o  => clk_o
      );
  end generate g_saed32;
  g_saed14 : if TECH = TECH_SAED14_C generate
    u_leaf : component claude_clk_mux_cell_saed14
      port map (
        clk0_i => clk0_i,
        clk1_i => clk1_i,
        s_i    => s_i,
        clk_o  => clk_o
      );
  end generate g_saed14;
  g_sky130 : if TECH = TECH_SKY130_C generate
    u_leaf : component claude_clk_mux_cell_sky130
      port map (
        clk0_i => clk0_i,
        clk1_i => clk1_i,
        s_i    => s_i,
        clk_o  => clk_o
      );
  end generate g_sky130;

end architecture rtl;
