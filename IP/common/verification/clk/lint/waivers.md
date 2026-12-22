# Lint waivers - claude_clk_* clock cells

Format as in a regular IP (`.agents/lint.md`): file, lines, tool + code, justification,
suppression.

| File | Lines | Tool / code | Justification | Suppression |
|---|---|---|---|---|
| `IP/common/design/rtl/{verilog,vhdl}/claude_clk_icg_generic.*` | `p_latch` | GHDL synthesis (latch inferred, an error without the flag) | The generic ICG latch (transparent while `clk_i` = 0) is the one latch allowed in the library (`.agents/IP_SPEC_clk.md`, "Primitive leaves"). SV uses `always_latch` (Verilator, Yosys and SpyGlass `lint_rtl` accept it with no message). | `ghdl_synth_flags ["--latches"]` in `verify_clk.py` (GHDL lint synthesis, Yosys + GHDL plugin, param-check) |
| `IP/common/design/rtl/verilog/claude_clk_gate.sv` | `g_pass.unused_en` | SpyGlass `W528` (set but not read); Verilator accepts the `unused_*` name | With `CLK_GATE_EN = 0` (pass-through) `en_i` and `te_i` are ignored inputs | `//spyglass disable_block W528` / `enable_block W528` |
| `IP/common/design/rtl/vhdl/claude_clk_{icg,mux_cell,or_cell}.vhd` | vendor / ASIC leaf components | GHDL `-Wbinding` / `-Wdefault-binding` | GHDL warns about every unbound component, also in untaken `if` generates. Simulation and lint add the port-only black boxes `lint/blackbox/claude_clk_leaf_stubs.vhd` (16 leaves: Xilinx, Altera, SAED90 / 32 / 14) so every component is bound; the TECH_GENERIC leaf is the real file. The stubs drive `clk_o <= 'X'` and are never synthesized; DC / PrimeTime / gate level link the real leaves and library cells. SKY130 VHDL builds use the SV leaf (`__` in the cell names). | lint / sim file lists in `verify_clk.py` (`prim_rtl`, `LEAF_STUBS`) |

The VHDL `claude_clk_gate` needs no suppression: GHDL does not warn about unread inputs.
