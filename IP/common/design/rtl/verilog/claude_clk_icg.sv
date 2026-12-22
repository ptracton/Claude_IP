// claude_clk_icg.sv - integrated clock gate (internal primitive of the claude_clk_* cells).
//
// clk_o = clk_i & latch(en_i | te_i) (pre-control: te_i is latched with en_i, spec
// v1.1); the latch is transparent while clk_i = 0, so en_i / te_i are sampled at the
// rising edge of clk_i and clk_o never glitches.
// Internal: only the claude_clk_* cells instantiate it (claude_clk_gate is the public
// gate).
// Spec: .agents/IP_SPEC_clk.md ("Primitive leaves").
//
// TECH (claude_tech_pkg) selects the leaf, one if-generate per technology (no else
// generate: Design Compiler's VHDL-2008 subset rejects it in the VHDL twin):
//   GENERIC  claude_clk_icg_generic
//   XILINX   claude_clk_icg_xilinx
//   ALTERA   claude_clk_icg_altera
//   SAED90   claude_clk_icg_saed90
//   SAED32   claude_clk_icg_saed32
//   SAED14   claude_clk_icg_saed14
//   SKY130   claude_clk_icg_sky130
// Only the selected leaf is elaborated; the vendor leaves instantiate library cells and are
// compiled only by the flow of their technology.
//
// Parameters:
//   TECH : technology, 0..6 (claude_tech_pkg, default TECH_GENERIC)

module claude_clk_icg #(  // package names qualified: Yosys rejects an import
  parameter int unsigned TECH = claude_tech_pkg::TECH_GENERIC  // technology (claude_tech_pkg)
) (
  input  logic clk_i,  // clock to gate
  input  logic en_i,   // functional enable
  input  logic te_i,   // test enable: forces the clock on
  output logic clk_o   // gated clock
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
      $error("claude_clk_icg: TECH = %0d out of range [0, 6]", TECH);
`endif
    end
  endgenerate
`ifdef __ICARUS__
  initial begin : p_chk_icarus              // Icarus 12 ignores $error in generate
    if (!TechOk) $fatal(1, "claude_clk_icg: TECH = %0d out of range [0, 6]", TECH);
  end
`endif

  // -------------------------------------------------------------------------
  // Leaf per technology
  // -------------------------------------------------------------------------
  generate
    if (TECH == claude_tech_pkg::TECH_GENERIC) begin : g_generic
      claude_clk_icg_generic u_leaf (
        .clk_i  (clk_i),
        .en_i   (en_i),
        .te_i   (te_i),
        .clk_o  (clk_o)
      );
    end
    if (TECH == claude_tech_pkg::TECH_XILINX) begin : g_xilinx
      claude_clk_icg_xilinx u_leaf (
        .clk_i  (clk_i),
        .en_i   (en_i),
        .te_i   (te_i),
        .clk_o  (clk_o)
      );
    end
    if (TECH == claude_tech_pkg::TECH_ALTERA) begin : g_altera
      claude_clk_icg_altera u_leaf (
        .clk_i  (clk_i),
        .en_i   (en_i),
        .te_i   (te_i),
        .clk_o  (clk_o)
      );
    end
    if (TECH == claude_tech_pkg::TECH_SAED90) begin : g_saed90
      claude_clk_icg_saed90 u_leaf (
        .clk_i  (clk_i),
        .en_i   (en_i),
        .te_i   (te_i),
        .clk_o  (clk_o)
      );
    end
    if (TECH == claude_tech_pkg::TECH_SAED32) begin : g_saed32
      claude_clk_icg_saed32 u_leaf (
        .clk_i  (clk_i),
        .en_i   (en_i),
        .te_i   (te_i),
        .clk_o  (clk_o)
      );
    end
    if (TECH == claude_tech_pkg::TECH_SAED14) begin : g_saed14
      claude_clk_icg_saed14 u_leaf (
        .clk_i  (clk_i),
        .en_i   (en_i),
        .te_i   (te_i),
        .clk_o  (clk_o)
      );
    end
    if (TECH == claude_tech_pkg::TECH_SKY130) begin : g_sky130
      claude_clk_icg_sky130 u_leaf (
        .clk_i  (clk_i),
        .en_i   (en_i),
        .te_i   (te_i),
        .clk_o  (clk_o)
      );
    end
  endgenerate

endmodule : claude_clk_icg
