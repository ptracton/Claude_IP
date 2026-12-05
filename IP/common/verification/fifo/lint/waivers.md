# Lint waivers - claude_fifo_sync

Format as in a regular IP (`.agents/lint.md`): file, lines, tool + code, justification,
suppression.

| File | Lines | Tool / code | Justification | Suppression |
|---|---|---|---|---|
| `IP/common/design/rtl/verilog/claude_fifo_sync.sv` | `unused_cfg`, `unused_dft`, `g_no_enc.unused_inj` | SpyGlass `W528` (set but not read); Verilator accepts the `unused_*` names | Signals read only in some configurations (flop read port, result stream), the DFT pins (unused, DFT0, spec "Implementation notes") and `ecc_inj` with `ECC_EN = 0` (ignored input, D-S1 convention) | `//spyglass disable_block W528` / `enable_block W528` |
| `IP/system/sram/design/rtl/{verilog,vhdl}/sram_*` | all | (not linted here) | With `MEM_STYLE = 2` the lint flow uses the black box `fifo/lint/blackbox/sram_macro_dp.{sv,vhd}` instead of the sram's macro files: they are signed off and linted by the sram's own flow (with its own waivers: unused package parameters, the generic model's shared variable under GHDL `-frelaxed`). Simulation, formal and synthesis use the real files. | lint file list in `verify_fifo.py` (`lint_rtl`) |

The VHDL entity needs no suppression: GHDL does not warn about unread inputs. The VHDL stub is
included for every configuration so the `sram_macro_dp` component is always bound (GHDL
otherwise warns `-Wbinding` in configurations that never elaborate it).
