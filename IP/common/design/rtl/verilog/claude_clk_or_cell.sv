// claude_clk_or_cell.sv - clock OR cell (internal primitive of the claude_clk_* cells).
//
// clk_o = a_i | b_i, one library cell so synthesis keeps it as written (dont_touch
// in the cell's SDC). FPGA: plain logic (no vendor OR clock buffer; user decision
// 2026-12-21). Internal: only the claude_clk_* cells instantiate it.
// Spec: .agents/IP_SPEC_clk.md ("Primitive leaves").
//
// TECH (claude_tech_pkg) selects the leaf, one if-generate per technology (no else
// generate: Design Compiler's VHDL-2008 subset rejects it in the VHDL twin):
//   GENERIC  claude_clk_or_cell_generic
//   XILINX   claude_clk_or_cell_generic
//   ALTERA   claude_clk_or_cell_generic
//   SAED90   claude_clk_or_cell_saed90
//   SAED32   claude_clk_or_cell_saed32
//   SAED14   claude_clk_or_cell_saed14
//   SKY130   claude_clk_or_cell_sky130
// Only the selected leaf is elaborated; the vendor leaves instantiate library cells and are
// compiled only by the flow of their technology.
//
// Parameters:
//   TECH : technology, 0..6 (claude_tech_pkg, default TECH_GENERIC)

module claude_clk_or_cell #(  // package names qualified: Yosys rejects an import
  parameter int unsigned TECH = claude_tech_pkg::TECH_GENERIC  // technology (claude_tech_pkg)
) (
  input  logic a_i,    // first input
  input  logic b_i,    // second input
  output logic clk_o   // a_i | b_i
);

  // -------------------------------------------------------------------------
  // Parameter checks (rtl.md 4f)
  // -------------------------------------------------------------------------
  localparam bit TechOk = (TECH <= claude_tech_pkg::TECH_MAX);
  generate                                  // explicit generate: Quartus needs it
    if (!TechOk) begin : g_chk_tech
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_tech ();  // Quartus has no elaboration $error
`else
      $error("claude_clk_or_cell: TECH = %0d out of range [0, 6]", TECH);
`endif
    end
  endgenerate
`ifdef __ICARUS__
  initial begin : p_chk_icarus              // Icarus 12 ignores $error in generate
    if (!TechOk) $fatal(1, "claude_clk_or_cell: TECH = %0d out of range [0, 6]", TECH);
  end
`endif

  // -------------------------------------------------------------------------
  // Leaf per technology
  // -------------------------------------------------------------------------
  generate
    if (TECH == claude_tech_pkg::TECH_GENERIC) begin : g_generic
      claude_clk_or_cell_generic u_leaf (
        .a_i    (a_i),
        .b_i    (b_i),
        .clk_o  (clk_o)
      );
    end
    if (TECH == claude_tech_pkg::TECH_XILINX) begin : g_xilinx
      claude_clk_or_cell_generic u_leaf (
        .a_i    (a_i),
        .b_i    (b_i),
        .clk_o  (clk_o)
      );
    end
    if (TECH == claude_tech_pkg::TECH_ALTERA) begin : g_altera
      claude_clk_or_cell_generic u_leaf (
        .a_i    (a_i),
        .b_i    (b_i),
        .clk_o  (clk_o)
      );
    end
    if (TECH == claude_tech_pkg::TECH_SAED90) begin : g_saed90
      claude_clk_or_cell_saed90 u_leaf (
        .a_i    (a_i),
        .b_i    (b_i),
        .clk_o  (clk_o)
      );
    end
    if (TECH == claude_tech_pkg::TECH_SAED32) begin : g_saed32
      claude_clk_or_cell_saed32 u_leaf (
        .a_i    (a_i),
        .b_i    (b_i),
        .clk_o  (clk_o)
      );
    end
    if (TECH == claude_tech_pkg::TECH_SAED14) begin : g_saed14
      claude_clk_or_cell_saed14 u_leaf (
        .a_i    (a_i),
        .b_i    (b_i),
        .clk_o  (clk_o)
      );
    end
    if (TECH == claude_tech_pkg::TECH_SKY130) begin : g_sky130
      claude_clk_or_cell_sky130 u_leaf (
        .a_i    (a_i),
        .b_i    (b_i),
        .clk_o  (clk_o)
      );
    end
  endgenerate

endmodule : claude_clk_or_cell
