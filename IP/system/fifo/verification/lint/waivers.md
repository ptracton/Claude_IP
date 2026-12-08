# Lint waivers - fifo (`fifo_sync_<proto>`)

Format: `.agents/lint.md` (file, lines, tool + code, justification, suppression). The FIFO is
not signed off on csun.edu yet, so its waivers are pragmas in the RTL. There is no
`verilator_waivers.vlt`: Verilator and GHDL report zero findings with the pragmas below.
Paths are relative to `IP/system/fifo`. Line numbers are as of 2026-12-08.

## RTL waivers (design/rtl/)

| Class | File | Lines | Tool / code | Justification | Suppression |
|---|---|---|---|---|---|
| W1 | `design/rtl/verilog/fifo_core.sv` | 189, 196, 207, 215 (`unused_bus_push`, `unused_fifo_wr`, `unused_bus_pop`, `unused_fifo_rd`) | SpyGlass `W528` (set but not read); Verilator accepts `unused_*` names | The `BUS_SIDE` mode leaves one bus direction or one native side unused: its inputs are ignored and its outputs driven 0 (D-S1 convention, spec "Bus versions" / Ports) | `//spyglass disable_block W528` / `enable_block W528` |
| W1 | `design/rtl/verilog/fifo_core.sv` | 276 (`unused_flags`) | as above | The core's own sticky flags: the regfile keeps the W1C copies, built from the event pulses | as above |
| W1 | `design/rtl/verilog/fifo_core.sv` | 358 (`unused_dma`) | as above | `HAS_DMA = 0`: the DMA ack inputs and controls are ignored, the request outputs driven 0 | as above |
| W1 | `design/rtl/verilog/fifo_core.sv` | 392 (`unused_idle`) | as above | `BUS_SIDE` 1 / 2: `idle_o` is 0 (spec, sideband idle rules 2 and 5), so the activity inputs are not used | as above |
| W1 | `design/rtl/verilog/fifo_regfile.sv` | 314 (`unused_ecc_cnt`) | as above | `ECC_EN = 0`: `ECC_CNT` reads 0 and writes have no effect | as above |
| W1 | `design/rtl/verilog/fifo_regfile.sv` | 384 (`unused_std`) | as above | Standard-block outputs for features the FIFO does not have (freeze activity, halt, abort, events): the FIFO has no counters, transfers or event inputs to drive with them | as above |
| W1 | `design/rtl/verilog/fifo_regfile.sv` | 439 (`unused_strb`) | as above | `DATA_W = 64`: `DATA` pushes take the whole entry and ignore the upper strobes (D-F9) | as above |
| W2 | `design/rtl/verilog/fifo_sync_<proto>.sv` | 28 (`fifo_sync_wb.sv`: 29) (`RST_POL`) | Verilator `UNUSEDPARAM` | `RST_POL` is part of the standard parameter list (sideband spec); the polarity is that of the bus's own reset pin, so the top does not read it | `/* verilator lint_off UNUSEDPARAM */` around the parameter |
| W3 | `design/rtl/verilog/fifo_reg_pkg.sv` | 11 (`FIFO_ADDR_W`) | Verilator `UNUSEDPARAM` | Generated register package: the address width is published for firmware and benches; the RTL uses the regfile's own `AddrW` | pragma written by the register generator |

DFT ports (`test_mode_i`, `scan_en_i`): no waiver. Both are used in `fifo_core` (flush and
`idle_o` gating, and passed to `claude_fifo_sync`), and `lint_fifo.py` checks that no pragma
covers them (DFT0 is the only class allowed there).

## Shared files (not linted here)

| Files | Handling | Justification |
|---|---|---|
| `IP/system/sram/design/rtl/{verilog,vhdl}/sram_*` | With `MEM_STYLE = 2` the lint file list uses the black box `IP/common/verification/fifo/lint/blackbox/sram_macro_dp.{sv,vhd}` (`verify_fifo.lint_rtl`) | The sram files are signed off and linted by the sram's own flow, with its own waivers (unused package parameters, GHDL `-frelaxed`). Simulation and synthesis use the real files. |
| `IP/common/design/rtl/**` (`claude_fifo_sync`, `claude_ecc_*`, `claude_std_regs`, `claude_<proto>_if_err`) | Linted as part of every FIFO top (no extra waiver); their own waivers are in `IP/common/verification/<group>/lint/waivers.md` | Shared components, signed off with IP/common |

## Testbench waivers (verification/)

None.
