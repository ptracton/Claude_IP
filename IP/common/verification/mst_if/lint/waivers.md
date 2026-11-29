# Lint waivers — master adapters (`claude_<proto>_mst_if`)

Format as in a regular IP (`.agents/lint.md`): file, line, tool + code, justification, and the
matching suppression.

| File | Lines | Tool / code | Justification | Suppression |
|---|---|---|---|---|
| `IP/common/design/rtl/verilog/claude_axi4l_mst_if.sv` | 255–258 | SpyGlass `W528` (set but not read) | `unused_resp` is the deliberate sink for `BRESP[0]` / `RRESP[0]`, which only tell SLVERR from DECERR; `mem_*` carries one error flag (spec), so the bits are unused by design. Verilator accepts it through its default `*unused*` name pattern. | `//spyglass disable_block W528` / `enable_block W528` around the declaration |
| `IP/common/design/rtl/verilog/claude_wb_mst_if.sv` | 228–231 | SpyGlass `W528` (set but not read) | `unused_prot` is the deliberate sink for `mem_prot_i`: Wishbone has no protection signal, so the spec drops `mem_prot` there; the port stays so every master adapter has the same `mem_*` interface. Verilator accepts it through its default `*unused*` name pattern. | `//spyglass disable_block W528` / `enable_block W528` around the declaration |

No other waivers. Verilator `-Wall`, GHDL analysis / synthesis, Yosys, the Vivado / Quartus
synthesis runs and SpyGlass `lint/lint_rtl` (csun.edu) are otherwise clean.

Notes (not waivers):

- SpyGlass `STARC05-2.11.3.1` (FSM next-state logic in the state-register block) was reported
  on all three adapters on 2026-11-28 and **fixed**, not waived: each state machine, SV and
  VHDL, is now two-process (combinational decode + register-only clocked block), as
  `.agents/VerilogCodingStyle.md` / `VHDL2008CodingStyle.md` require (user decision).
- VHDL lint on csun.edu is SKIPPED: no GHDL there, and SpyGlass has no VHDL-2008 mode
  (`.agents/reference_spyglass_lint.md`).
