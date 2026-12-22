// claude_clk_gate.sv - integrated clock gate (shared clock cell).
//
// clk_o follows clk_i while the enable latched at its rising edge (en_i | te_i) is 1, and
// is held low otherwise. Glitch-free by construction: the enable latch is closed while
// clk_i = 1. Spec: .agents/IP_SPEC_clk.md ("claude_clk_gate"); clock-gating rules:
// .agents/IP_SPEC_sideband.md "Clock gating".
//
// Behaviour:
//   - en_i comes from flops on the ungated branch of clk_i (sideband rule 2); it must meet
//     the gate's setup to the rising edge of clk_i (the cell SDC times it).
//   - te_i = scan_en_i | test_mode_i (the caller ORs them, sideband rule 1) forces the
//     clock on.
//   - CLK_GATE_EN = 0: pass-through, clk_o = clk_i, no cell (sideband rule 5; the default
//     for FPGA builds). en_i and te_i are ignored.
//   - No reset, no flops: the latch is transparent while clk_i = 0.
// The gate itself is claude_clk_icg (TECH selects the leaf: behavioral latch + AND, a
// library clock-gating cell, BUFGCE or altclkctrl). Constraints:
// IP/common/synthesis/clk/claude_clk_gate.sdc.
//
// Parameters:
//   TECH        : technology, 0..6 (claude_tech_pkg, default TECH_GENERIC)
//   CLK_GATE_EN : 1 = gate (default), 0 = pass-through

module claude_clk_gate #(  // package names qualified: Yosys rejects an import
  parameter int unsigned TECH        = claude_tech_pkg::TECH_GENERIC,  // technology
  parameter int unsigned CLK_GATE_EN = 1                               // 1 = gate, 0 = pass
) (
  input  logic clk_i,  // root clock
  input  logic en_i,   // functional enable, sampled at the rising edge of clk_i
  input  logic te_i,   // test enable (scan_en_i | test_mode_i): forces the clock on
  output logic clk_o   // gated clock
);

  // -------------------------------------------------------------------------
  // Parameter checks (rtl.md 4f)
  // -------------------------------------------------------------------------
  localparam bit TechOk = (TECH <= claude_tech_pkg::TECH_MAX);
  localparam bit GateOk = (CLK_GATE_EN <= 1);
  generate                                  // explicit generate: Quartus needs it
    if (!TechOk) begin : g_chk_tech
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_tech ();  // Quartus has no elaboration $error
`else
      $error("claude_clk_gate: TECH = %0d out of range [0, 6]", TECH);
`endif
    end
    if (!GateOk) begin : g_chk_gate
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_gate ();
`else
      $error("claude_clk_gate: CLK_GATE_EN = %0d out of range [0, 1]", CLK_GATE_EN);
`endif
    end
  endgenerate
`ifdef __ICARUS__
  initial begin : p_chk_icarus              // Icarus 12 ignores $error in generate
    if (!TechOk) $fatal(1, "claude_clk_gate: TECH = %0d out of range [0, 6]", TECH);
    if (!GateOk) $fatal(1, "claude_clk_gate: CLK_GATE_EN = %0d out of range [0, 1]",
                        CLK_GATE_EN);
  end
`endif

  // -------------------------------------------------------------------------
  // Gate or pass-through
  // -------------------------------------------------------------------------
  generate
    if (CLK_GATE_EN != 0) begin : g_gate
      claude_clk_icg #(
        .TECH (TECH)
      ) u_icg (
        .clk_i (clk_i),
        .en_i  (en_i),
        .te_i  (te_i),
        .clk_o (clk_o)
      );
    end
    if (CLK_GATE_EN == 0) begin : g_pass
      // Ignored inputs (sideband rule 5): read here so lint sees them used.
      //spyglass disable_block W528
      logic unused_en;
      assign unused_en = en_i | te_i;
      //spyglass enable_block W528
      assign clk_o = clk_i;
    end
  endgenerate

endmodule : claude_clk_gate
