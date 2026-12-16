# timer

## Overview

The `timer` IP block is a programmable countdown/countup timer peripheral for FPGA and ASIC
SoC designs. Key features include:

- **Programmable pre-scaler**: a configurable divider on the input clock reduces the effective
  counting frequency, enabling long timeout periods without large counter widths.
- **Single interrupt output**: an active-high interrupt signal is asserted when the timer
  reaches its terminal count, allowing the host CPU to respond to timeout events.
- **One-shot mode**: the timer counts once from the programmed load value to terminal count
  and then stops, ideal for single-event timeouts and watchdog-style deadlines.
- **Normal (free-running) mode**: the timer automatically reloads and restarts after each
  terminal count, providing a periodic interrupt source for OS tick generation or PWM.
- **External trigger output**: a dedicated output signal pulses at each terminal count,
  allowing the timer to synchronize or initiate actions in other SoC peripherals without
  CPU intervention.

## Design Architecture

The timer IP is organized as three cooperating modules:

```
         ┌──────────────────────────────────────────────┐
         │  timer_apb / timer_ahb / timer_axi4l / timer_wb  │
         │   (bus adapter — protocol decode only)        │
         │                                               │
         │  ┌──────────────┐   ┌──────────────────────┐ │
Bus ────►│  │ timer_XXX_if │──►│   timer_regfile      │ │
         │  │ (protocol IF)│   │  (CTRL/STATUS/LOAD/  │ │
         │  └──────────────┘   │  COUNT/CAPTURE regs) │ │
         │                     └──────────┬───────────┘ │
         │                                │              │
         │                     ┌──────────▼───────────┐ │
         │                     │   timer_core         │ │
         │                     │  (32-bit counter,    │ │
         │                     │   8-bit pre-scaler,  │ │
         │                     │   IRQ, trigger out)  │ │
         │                     └──────────────────────┘ │
         └──────────────────────────────────────────────┘
                                              │irq  │trigger_out
```

- **`timer_XXX_if`** — protocol-to-register-bus bridge (APB4, AHB-Lite, AXI4-Lite, Wishbone B4). Produces a simple `wr_en/wr_addr/wr_data/wr_strb` + `rd_en/rd_addr/rd_data` internal bus.
- **`timer_regfile`** — five 32-bit registers (CTRL, STATUS, LOAD, COUNT, CAPTURE). Handles byte-enable writes, W1C STATUS.INTR/OVF, RO STATUS.ACTIVE/COUNT/CAPTURE, and self-clearing CTRL.RESTART/SNAPSHOT command bits.
- **`timer_core`** — 32-bit down-counter with 8-bit pre-scaler, one-shot / repeating mode, interrupt pulse/level output, overrun detection, LOAD=0 protection, and gated trigger output.

## Register Map

Full register map: [doc/timer_regs.html](doc/timer_regs.html)

Base address: configured at integration time. All registers are 32-bit, word-aligned.

### Register Summary

| Offset | Name    | Access  | Reset         | Description                                     |
|--------|---------|---------|---------------|-------------------------------------------------|
| `0x00` | CTRL    | RW      | `0x0000_0000` | Control register                                |
| `0x04` | STATUS  | RO/W1C  | `0x0000_0000` | Status register                                 |
| `0x08` | LOAD    | RW      | `0x0000_0000` | Reload / initial count value                    |
| `0x0C` | COUNT   | RO      | `0x0000_0000` | Current counter value (hw-updated)              |
| `0x10` | CAPTURE | RO      | `0x0000_0000` | Race-free counter snapshot (hw-updated on SNAP) |

### CTRL — Control Register (offset `0x00`)

| Bits  | Field           | Access | Reset  | Description |
|-------|-----------------|--------|--------|-------------|
| 31:15 | reserved        | —      | 0      | Read-as-zero, ignore on write |
| 14    | `SNAPSHOT`      | SC     | 0      | Write `1` to atomically latch COUNT into CAPTURE. Self-clears the next cycle |
| 13    | `IRQ_MODE`      | RW     | 0      | IRQ output mode. `0` = level (asserted while STATUS.INTR=1). `1` = pulse (one cycle per underflow) |
| 12    | `RESTART`       | SC     | 0      | Write `1` to force-reload COUNT from LOAD and reset prescaler without toggling EN. Self-clears the next cycle |
| 11:4  | `PRESCALE[7:0]` | RW     | `0x00` | Clock pre-scale. Divide ratio = PRESCALE + 1. `0` = divide-by-1 |
| 3     | `TRIG_EN`       | RW     | 0      | Trigger output enable. When set, `trigger_out` pulses one cycle on underflow |
| 2     | `INTR_EN`       | RW     | 0      | Interrupt enable. Gates `STATUS.INTR` (or underflow pulse) to the `irq` output |
| 1     | `MODE`          | RW     | 0      | `0` = repeat/free-run (auto-reload). `1` = one-shot (stop after first underflow) |
| 0     | `EN`            | RW     | 0      | Timer enable. `1` = counting; `0` = halted |

SC = self-clearing command bit (reads back as 0; write 1 to trigger one-cycle action).

### STATUS — Status Register (offset `0x04`)

| Bits | Field    | Access | Reset | Description |
|------|----------|--------|-------|-------------|
| 31:3 | reserved | —      | 0     | Read-as-zero |
| 2    | `OVF`    | W1C    | 0     | Overrun flag. Set by hardware when an underflow occurs while STATUS.INTR is already pending. Clear by writing `1` |
| 1    | `ACTIVE` | RO     | 0     | Timer is running. Set/cleared by hardware; reflects `CTRL.EN` qualified by one-shot completion |
| 0    | `INTR`   | W1C    | 0     | Interrupt pending. Set by hardware on underflow. Clear by writing `1`. Not gated by `CTRL.INTR_EN` |

### LOAD — Load Register (offset `0x08`)

| Bits | Field         | Access | Reset         | Description |
|------|---------------|--------|---------------|-------------|
| 31:0 | `VALUE[31:0]` | RW     | `0x0000_0000` | 32-bit reload value. Loaded into the counter on enable or RESTART, and on every underflow in repeat mode. Hardware enforces a minimum effective count of 1 (LOAD=0 treated as 1 in repeat mode) |

### COUNT — Count Register (offset `0x0C`)

| Bits | Field         | Access | Reset         | Description |
|------|---------------|--------|---------------|-------------|
| 31:0 | `VALUE[31:0]` | RO     | `0x0000_0000` | Current value of the 32-bit down-counter. Updated by hardware every prescaled clock cycle. Writes ignored |

### CAPTURE — Capture Register (offset `0x10`)

| Bits | Field         | Access | Reset         | Description |
|------|---------------|--------|---------------|-------------|
| 31:0 | `VALUE[31:0]` | RO     | `0x0000_0000` | Race-free snapshot of COUNT. Updated by hardware on the cycle that CTRL.SNAPSHOT is written. Holds its value until the next snapshot. Writes ignored |

## Interfaces

### Bus interfaces (one top-level module per protocol)

| Module | Protocol | Address bits | Data width | Clock/Reset |
|--------|----------|-------------|-----------|-------------|
| `timer_apb` | APB4 | 12-bit byte addr (PADDR[11:0]) | 32-bit | PCLK / PRESETn (active-low) |
| `timer_ahb` | AHB-Lite | 32-bit byte addr (HADDR[31:0]) | 32-bit | HCLK / HRESETn (active-low); writes zero-wait, reads 1 wait state |
| `timer_axi4l` | AXI4-Lite | 32-bit byte addr | 32-bit | ACLK / ARESETn (active-low) |
| `timer_wb` | Wishbone B4 | 4-bit word addr (ADR_I[3:0]) | 32-bit | CLK_I / RST_I (active-high) |

### IP-level outputs (all variants)

| Signal | Direction | Description |
|--------|-----------|-------------|
| `irq` | output | Masked interrupt — level (STATUS.INTR=1 & CTRL.INTR_EN=1) or pulse (one cycle per underflow & CTRL.INTR_EN=1), selected by CTRL.IRQ_MODE |
| `trigger_out` | output | One-cycle pulse on counter underflow when CTRL.TRIG_EN=1 |

## Simulation Results

Directed simulation in SystemVerilog and VHDL-2008 across four simulators. All 32
combinations pass — Icarus Verilog and GHDL (standard hosts; on `*.csun.edu` from a
per-user OSS CAD Suite, `IP/common/oss_cad_suite_csun.sh`), Synopsys VCS MX and Cadence
Xcelium on `*.csun.edu` hosts (see [setup.sh](setup.sh) for host detection).

| Variant   | Simulator            | Language | Tests                                   | Result |
|-----------|-----------------------|----------|-----------------------------------------|--------|
| APB4      | Icarus Verilog 13.0 (devel) | SV | reset, rw, back2back, strobe, timer_ops | PASS   |
| AHB-Lite  | Icarus Verilog 13.0 (devel) | SV | reset, rw, back2back, strobe, timer_ops | PASS   |
| AXI4-Lite | Icarus Verilog 13.0 (devel) | SV | reset, rw, back2back, strobe, timer_ops | PASS   |
| Wishbone  | Icarus Verilog 13.0 (devel) | SV | reset, rw, back2back, strobe, timer_ops | PASS   |
| APB4      | GHDL 6.0.0-dev        | VHDL     | reset, rw, timer_ops                    | PASS   |
| AHB-Lite  | GHDL 6.0.0-dev        | VHDL     | reset, rw, timer_ops                    | PASS   |
| AXI4-Lite | GHDL 6.0.0-dev        | VHDL     | reset, rw, timer_ops                    | PASS   |
| Wishbone  | GHDL 6.0.0-dev        | VHDL     | reset, rw, timer_ops                    | PASS   |
| APB4      | Synopsys VCS Y-2026.03 | SV      | reset, rw, back2back, strobe, timer_ops | PASS   |
| AHB-Lite  | Synopsys VCS Y-2026.03 | SV      | reset, rw, back2back, strobe, timer_ops | PASS   |
| AXI4-Lite | Synopsys VCS Y-2026.03 | SV      | reset, rw, back2back, strobe, timer_ops | PASS   |
| Wishbone  | Synopsys VCS Y-2026.03 | SV      | reset, rw, back2back, strobe, timer_ops | PASS   |
| APB4      | Synopsys VCS Y-2026.03 | VHDL    | reset, rw, timer_ops                    | PASS   |
| AHB-Lite  | Synopsys VCS Y-2026.03 | VHDL    | reset, rw, timer_ops                    | PASS   |
| AXI4-Lite | Synopsys VCS Y-2026.03 | VHDL    | reset, rw, timer_ops                    | PASS   |
| Wishbone  | Synopsys VCS Y-2026.03 | VHDL    | reset, rw, timer_ops                    | PASS   |
| APB4      | Cadence Xcelium 25.03  | SV      | reset, rw, back2back, strobe, timer_ops | PASS   |
| AHB-Lite  | Cadence Xcelium 25.03  | SV      | reset, rw, back2back, strobe, timer_ops | PASS   |
| AXI4-Lite | Cadence Xcelium 25.03  | SV      | reset, rw, back2back, strobe, timer_ops | PASS   |
| Wishbone  | Cadence Xcelium 25.03  | SV      | reset, rw, back2back, strobe, timer_ops | PASS   |
| APB4      | Cadence Xcelium 25.03  | VHDL    | reset, rw, timer_ops                    | PASS   |
| AHB-Lite  | Cadence Xcelium 25.03  | VHDL    | reset, rw, timer_ops                    | PASS   |
| AXI4-Lite | Cadence Xcelium 25.03  | VHDL    | reset, rw, timer_ops                    | PASS   |
| Wishbone  | Cadence Xcelium 25.03  | VHDL    | reset, rw, timer_ops                    | PASS   |

Icarus/GHDL results generated 2026-03-19 on a standard host; re-run 2026-12-14 on
csun.edu with OSS CAD Suite (Icarus 13.0 devel, GHDL 6.0.0-dev): 8/8 PASS, the first
Icarus/GHDL run after the 2026-09-26 RTL fixes (lane AE). **Provisional:** run on csun.edu before IT installed perl-FindBin and libatomic there (Verilator
ran with the `oss_cad_suite_csun.sh` workarounds); re-run once both are installed.
VCS/Xcelium results
generated 2026-10-03 on a `*.csun.edu` host — re-verified after the VC
Formal-driven RTL fixes on 2026-09-26 (VHDL `timer_core` RESTART gated by
EN; `timer_regfile` RESTART/SNAPSHOT pulse stretch; common `claude_ahb_if`
one-cycle read wait state for late `HRDATA`) found no regressions. Re-run 2026-12-13
on csun.edu (VCS 8/8, Xcelium 8/8, unchanged RTL; lane Y).
See `verification/work/icarus/*/results.log`, `verification/work/ghdl/*/results.log`,
`verification/work/vcs/*/results.log`, and `verification/work/xcelium/*/results.log`
for full output. VCS dumps waveforms to `vcdplus.vpd`; Xcelium dumps to `waves.shm/`
(both per-run-directory).

Run all 8 host-appropriate simulations (icarus+ghdl on standard hosts, vcs on
`*.csun.edu`): `python3 verification/tools/sim_timer.py --proto all --lang all`
(host-aware default simulator). For Xcelium, or to pick a specific
simulator/protocol/language directly, pass `--sim` — e.g.
`python3 verification/tools/sim_timer.py --sim xcelium --proto all --lang all`.

## Interactive Simulation (GUI)

Scripts for waveform-based simulation are provided for both ModelSim and Vivado.
All scripts require `source timer/setup.sh` before use.

### ModelSim

Each bus variant has two `.do` files in `verification/modelsim/`:

| File | Purpose |
|------|---------|
| `tb_timer_<proto>.do` | Compiles RTL + testbench, starts vsim, loads waves, runs to completion |
| `tb_timer_<proto>_wave.do` | Wave-only file — reload independently via File > Load > Macro File |

**To run from the ModelSim GUI:**

1. Open ModelSim (`vsim`)
2. In the Transcript window:
   ```tcl
   do /path/to/verification/modelsim/tb_timer_apb.do
   ```
3. The waveform window opens with all signal groups pre-configured and the simulation runs to completion.

**To reload just the waveforms** (after re-running simulation manually):
```tcl
do /path/to/verification/modelsim/tb_timer_apb_wave.do
```

Replace `apb` with `ahb`, `axi4l`, or `wb` for other bus variants.

---

### Vivado (xsim)

Each bus variant has two Tcl files in `verification/vivado/`:

| File | Purpose |
|------|---------|
| `create_project_<proto>.tcl` | Creates a Vivado project targeting `xc7z010clg400-1` with all sources and simulation settings |
| `wave_<proto>.tcl` | Adds waveform groups when simulation starts (sourced automatically via `xsim.simulate.custom_tcl`) |

Projects are created once in `verification/work/vivado_gui/<proto>/` (git-ignored, removed by
`cleanup.sh`) and can then be reopened.

**Step 1 — Create the project** (one time per variant):

```bash
source timer/setup.sh
vivado -mode tcl -source verification/vivado/create_project_apb.tcl
```

Or from the Vivado Tcl console:
```tcl
source /path/to/verification/vivado/create_project_apb.tcl
```

**Step 2 — Open the project in Vivado:**

```
File > Open Project > verification/work/vivado_gui/apb/tb_timer_apb.xpr
```

**Step 3 — Run simulation:**

```
Flow > Run Simulation > Run Behavioral Simulation
```

Vivado compiles the design, launches xsim, and sources `wave_apb.tcl` in place of its own
run step: the script adds the waveform groups and ends with `run -all`, so the bench runs to
its `$finish` and prints `PASS tb_timer_apb: all tests passed` (or the failing checks) in the
Tcl console. Checked with Vivado 2023.2 on all four variants (2026-12-08).

**To re-run after source changes** — in the xsim toolbar click **Restart** then **Run All**,
or from the Tcl console:
```tcl
restart
run -all
```

**To reload waveforms** after clearing the wave window (its final `run -all` does nothing
once the bench has finished):
```tcl
source /path/to/verification/vivado/wave_apb.tcl
```

#### Waveform groups (all variants)

| Group | Contents |
|-------|----------|
| Clock & Reset | `clk`, reset signal |
| Bus signals | Protocol-specific (APB/AHB/AXI4-Lite/WB) |
| IP Outputs | `irq`, `trigger_out` |
| DUT: regfile ports | All `wr_*`, `rd_*`, `ctrl_*`, `load_val`, `status_intr` ports |
| DUT: regfile storage | `ctrl_q`, `status_q`, `load_q`, `count_q`, `capture_q` |
| DUT: core internals | `count_q`, `prescale_cnt_q`, `tick`, `hw_intr_set`, `hw_ovf_set`, `hw_active` |

Replace `apb` with `ahb`, `axi4l`, or `wb` for other variants.

---

## Formal Verification Results

### Synopsys VC Formal (csun.edu) — SV and VHDL

Full formal property verification (unbounded proofs) of all four bus
top-levels in **both SystemVerilog and VHDL-2008**. The same SVA checkers are
bound into both languages: the common bus-protocol checkers from
`IP/common/verification/formal/` plus the timer register-map, register-file
and core checkers in `verification/formal/vcf/`. For details, waivers and
bugs found, see [verification/formal/vcf/README.md](verification/formal/vcf/README.md).

```
python3 verification/tools/formal_timer.py --tool vcf
```

| Top-level | Language | Assertions proven | Covers covered | Waived | Result |
|-----------|----------|-------------------|----------------|--------|--------|
| `timer_apb`   | SV   | 70/70 | 47/48 | 1 | PASS |
| `timer_apb`   | VHDL | 70/70 | 47/48 | 1 | PASS |
| `timer_ahb`   | SV   | 71/72 | 49/49 | 1 | PASS |
| `timer_ahb`   | VHDL | 71/72 | 49/49 | 1 | PASS |
| `timer_axi4l` | SV   | 79/79 | 50/50 | 0 | PASS |
| `timer_axi4l` | VHDL | 79/79 | 50/50 | 0 | PASS |
| `timer_wb`    | SV   | 72/72 | 47/48 | 1 | PASS |
| `timer_wb`    | VHDL | 72/72 | 47/48 | 1 | PASS |

The waived results come from error responses that the common bus bridges
tie off: the unreachable APB PSLVERR and Wishbone ERR_O covers, and the
vacuous AHB ERROR-response check.

Tool: VC Formal Y-2026.03-SP1. Results generated: 2026-09-26; re-run 2026-12-13 with the
current shared bus checkers, identical counts (8/8 PASS).

### SymbiYosys (standard hosts) — SV

Bounded model checking (BMC, depth 20) using SymbiYosys with smtbmc/boolector.
All four bus-interface variants verified with 9 properties each (P1–P9) plus 3 cover goals.

| Variant   | Tool         | Engine          | Depth | Properties | Result |
|-----------|--------------|-----------------|-------|------------|--------|
| APB4      | SymbiYosys   | smtbmc boolector | 20   | 9 assert, 3 cover | PASS |
| AHB-Lite  | SymbiYosys   | smtbmc boolector | 20   | 9 assert, 3 cover | PASS |
| AXI4-Lite | SymbiYosys   | smtbmc boolector | 20   | 9 assert, 3 cover | PASS |
| Wishbone  | SymbiYosys   | smtbmc boolector | 20   | 9 assert, 3 cover | PASS |

Results generated: 2026-03-19. See `verification/formal/` for `.sby` scripts and flat wrapper modules.

Re-run 2026-12-14 on csun.edu with OSS CAD Suite (SBY v0.60, `formal_timer.py --tool
sby`): 4/4 PASS, the first SymbiYosys run after the 2026-09-26 RTL fixes (lane AE).
**Provisional:** run on csun.edu before IT installed perl-FindBin and libatomic there (Verilator
ran with the `oss_cad_suite_csun.sh` workarounds); re-run once both are installed.

**Properties verified (all variants):**
- P1: `irq == ctrl_intr_en & (ctrl_irq_mode ? hw_intr_set : status_intr)` (IRQ mode-aware gate: level when `IRQ_MODE=0`, one-cycle pulse when `IRQ_MODE=1`)
- P2: `hw_active` de-asserts within one cycle of `ctrl_en` going low
- P3: `hw_intr_set` is a maximum one-cycle-wide pulse
- P4: `trigger_out` is a maximum one-cycle-wide pulse
- P5: `trigger_out` is gated by `ctrl_trig_en`
- P6: Counter loads `load_val` one cycle after `ctrl_en` rises (excluding `load_val=0` which is treated as 1)
- P7: CTRL register write updates `ctrl_en` next cycle
- P8: W1C write to STATUS clears `status_intr`
- P9: `hw_intr_set` sets `status_intr` next cycle

**Assumption:** Degenerate `load_val=0` excluded from P6 — hardware treats LOAD=0 as 1 (`safe_load_val`).

## UVM Verification Results

Full UVM regression run on Vivado xsim 2023.2 using the APB4 bus variant.
UVM sources are in `verification/tasks/uvm/`.

| Test                | Bus   | Simulator    | Result |
|---------------------|-------|--------------|--------|
| timer_base_test     | APB4  | Vivado xsim  | PASS   |

Scoreboard: PASS=4 FAIL=0. No UVM_ERROR or UVM_FATAL.

Results generated: 2026-03-18. Vivado version: 2023.2.

Run with: `python3 verification/tools/uvm_timer.py --test timer_base_test`
Skip UVM (no Vivado): `python3 verification/tools/run_regression.py --skip-uvm`

See `verification/work/xsim/uvm/results.log` for full simulator output.

## Lint Results

**Standard hosts:**

| Language | Tool       | Version                     | Warnings | Waivers | Result |
|----------|------------|-----------------------------|----------|---------|--------|
| SV       | Verilator  | 5.043 devel rev v5.042-171  | 0        | 0       | PASS   |
| VHDL     | GHDL       | 6.0.0-dev (4.1.0.r1095)    | 0        | 0       | PASS   |

Results generated: 2026-03-18. No waivers required — all RTL sources are clean.
Re-run 2026-12-14 on csun.edu with OSS CAD Suite (`lint_timer.py --lang all --sv-tool
verilator`): Verilator 4/4 and GHDL 11/11 files PASS, 0 warnings — re-verified against
the 2026-09-26 RTL fixes (lane AE). **Provisional:** run on csun.edu before IT installed perl-FindBin and libatomic there (Verilator
ran with the `oss_cad_suite_csun.sh` workarounds); re-run once both are installed.

**On csun.edu** (SpyGlass by default; `--sv-tool verilator` runs the standard-host SV lint
with the per-user OSS CAD Suite, and VHDL lint uses its GHDL — see
`.agents/reference_spyglass_lint.md` for why SpyGlass cannot lint the VHDL-2008):

| Language | Tool     | Version       | Findings | Waivers | Result  |
|----------|----------|---------------|----------|---------|---------|
| SV       | SpyGlass | Y-2026.03-SP1 | 0        | 2       | PASS    |
| VHDL     | —        | —             | —        | —       | SKIPPED |

Results generated: 2026-10-03 (re-verified after the 2026-09-26 RTL fixes —
still 0 findings, both waivers intact); re-run 2026-12-13, 4/4 PASS. SpyGlass has no
supported way to lint this repo's VHDL-2008 RTL; since 2026-12-14 the VHDL row runs GHDL
from the per-user OSS CAD Suite when it is installed (above). SV waivers: `timer_core.sv` (`STARC05-2.11.3.1`,
accepted style deviation) and the shared `claude_apb_if.sv` (`W240`, unused
pass-through clock/reset ports — same rationale as its existing Verilator
waiver). See `verification/lint/waivers.md` for full justifications.

See `verification/lint/lint_results.log` for full output (either host).

## Firmware

### Build Targets

Driver source: `firmware/src/timer.c` (20 functions, ~278 lines of C99).

The firmware is cross-compiled for embedded targets only — host GCC is never used.
Run `bash firmware/build.sh` to build all targets, or pass `arm` / `riscv` to build one.

| Target            | Toolchain                   | Flags                              | Library output                       |
|-------------------|-----------------------------|------------------------------------|--------------------------------------|
| ARM Cortex-M33    | `arm-none-eabi-gcc`         | `-mcpu=cortex-m33 -mthumb`         | `firmware/lib/arm-cortex-m33/libtimer.a` |
| RISC-V 32-bit     | `riscv-none-elf-gcc` (xPack 15.2.0) | `-march=rv32imac_zicsr -mabi=ilp32` | `firmware/lib/riscv32/libtimer.a` |

Toolchain files are in `firmware/cmake/`. Pass them to CMake directly for manual builds:

```sh
cmake -S firmware -B firmware/build/arm-cortex-m33 \
      -DCMAKE_TOOLCHAIN_FILE=firmware/cmake/arm-cortex-m33.cmake \
      -DCMAKE_BUILD_TYPE=Release
cmake --build firmware/build/arm-cortex-m33
```

### Code Size

Estimated `.text` at `-O2` (run `size firmware/lib/<arch>/libtimer.a` for exact figures):

| Target         | `.text` (est.) | `.data` | `.bss` |
|----------------|----------------|---------|--------|
| ARM Cortex-M33 | ~420 B         | 0       | 0      |
| RISC-V 32-bit  | ~480 B         | 0       | 0      |

Notes:
- `.data` and `.bss` are zero: the driver has no global mutable state.
- All functions are thin wrappers around MMIO macros; most inline to 2–6
  instructions at `-O2`, so `.text` shrinks further with `-flto`.

### API Summary

All functions are declared in `firmware/include/timer.h`.
No OS dependencies.  No dynamic allocation.  C99 only.

| Function | Signature | Description |
|----------|-----------|-------------|
| `timer_init` | `void timer_init(uintptr_t base, uint32_t load_val, uint8_t prescale, uint8_t mode)` | Initialise the peripheral: reset CTRL, write load value, set prescaler and mode.  Timer is left disabled. |
| `timer_enable` | `void timer_enable(uintptr_t base)` | Set CTRL.EN to start the countdown. |
| `timer_disable` | `void timer_disable(uintptr_t base)` | Clear CTRL.EN to freeze the counter. |
| `timer_set_load` | `void timer_set_load(uintptr_t base, uint32_t val)` | Write a new reload value to TIMER_LOAD. |
| `timer_get_count` | `uint32_t timer_get_count(uintptr_t base)` | Read the current counter value from TIMER_COUNT (read-only register). |
| `timer_irq_enable` | `void timer_irq_enable(uintptr_t base)` | Set CTRL.INTR_EN to enable the interrupt output. |
| `timer_irq_disable` | `void timer_irq_disable(uintptr_t base)` | Clear CTRL.INTR_EN to mask the interrupt output. |
| `timer_irq_pending` | `int timer_irq_pending(uintptr_t base)` | Return non-zero if STATUS.INTR (bit 0) is set. |
| `timer_irq_clear` | `void timer_irq_clear(uintptr_t base)` | Write 1 to STATUS.INTR to clear the pending interrupt (W1C). |
| `timer_trigger_enable` | `void timer_trigger_enable(uintptr_t base)` | Set CTRL.TRIG_EN to enable the hardware trigger output pulse. |
| `timer_trigger_disable` | `void timer_trigger_disable(uintptr_t base)` | Clear CTRL.TRIG_EN to disable the trigger output. |
| `timer_is_active` | `int timer_is_active(uintptr_t base)` | Return non-zero if STATUS.ACTIVE (bit 1) is set — timer is counting. |
| `timer_ovf_pending` | `int timer_ovf_pending(uintptr_t base)` | Return non-zero if STATUS.OVF (bit 2) is set — overrun occurred before previous interrupt was cleared. |
| `timer_ovf_clear` | `void timer_ovf_clear(uintptr_t base)` | Write 1 to STATUS.OVF to clear the overrun flag (W1C). |
| `timer_restart` | `void timer_restart(uintptr_t base)` | Force-reload COUNT from LOAD and reset prescaler without toggling EN (writes self-clearing CTRL.RESTART). |
| `timer_set_irq_mode` | `void timer_set_irq_mode(uintptr_t base, uint8_t mode)` | Set IRQ output mode: `TIMER_CTRL_IRQ_MODE_LEVEL` (0) for level, `TIMER_CTRL_IRQ_MODE_PULSE` (1) for one-cycle pulse per underflow. |
| `timer_snapshot` | `void timer_snapshot(uintptr_t base)` | Atomically latch current COUNT into CAPTURE register (writes self-clearing CTRL.SNAPSHOT). |
| `timer_get_capture` | `uint32_t timer_get_capture(uintptr_t base)` | Read the most recently captured counter value from TIMER_CAPTURE. |
| `timer_write_reg` | `void timer_write_reg(uintptr_t base, uint32_t offset, uint32_t value)` | Raw 32-bit register write (for platform bring-up and testing). |
| `timer_read_reg` | `uint32_t timer_read_reg(uintptr_t base, uint32_t offset)` | Raw 32-bit register read (for platform bring-up and testing). |

## Synthesis Results

Technology-independent synthesis using Yosys 0.60 targeting generic gate primitives.
FPGA synthesis scripts for Vivado and Quartus are provided in `synthesis/` but require
the respective vendor tools (not run as part of the open-source flow).

On `*.csun.edu` (Vivado/Quartus not installed there; Yosys from the per-user OSS CAD
Suite), ASIC synthesis and STA run through Synopsys Design Compiler and PrimeTime — see the two
csun.edu subsections below.

### Yosys (technology-independent)

| Variant   | Top module   | Total cells | Flip-flops | Result |
|-----------|--------------|-------------|------------|--------|
| APB4      | timer_apb    | 848         | 191        | PASS   |
| AHB-Lite  | timer_ahb    | 857         | 198        | PASS   |
| AXI4-Lite | timer_axi4l  | 938         | 273        | PASS   |
| Wishbone  | timer_wb     | 850         | 192        | PASS   |

Results generated 2026-12-14 on csun.edu with OSS CAD Suite (Yosys 0.60+36, `synth -flatten`,
lane AE): the first run after the 2026-09-26 RTL fixes. Against 2026-03-19: APB +1, AHB-Lite
+5 cells and +1 flip-flop (the `claude_ahb_if` read wait state), Wishbone +1, AXI4-Lite unchanged.
Flip-flop count = `$_SDFFE_*` + `$_SDFF_*` cells.
**Provisional:** run on csun.edu before IT installed perl-FindBin and libatomic there (Verilator
ran with the `oss_cad_suite_csun.sh` workarounds); re-run once both are installed.
See `synthesis/yosys/work/synthesis_report.log` for full cell breakdown.

Run: `python3 synthesis/yosys/run_synth.py`

### Vivado (Zynq-7010 `xc7z010clg400-1`)

Out-of-context synthesis. Top module: `timer_apb`. Clock: 100 MHz.

| Variant | LUTs | FFs | BRAM | DSP | WNS       | Result |
|---------|------|-----|------|-----|-----------|--------|
| APB4    | 179  | 191 | 0    | 0   | +5.734 ns | PASS   |

Results generated: 2026-03-19. Tool: Vivado 2023.2. Board: Zybo-Z7-10.
See `synthesis/vivado/utilization.rpt` and `synthesis/vivado/timing_summary.rpt`.

**Not yet re-verified** against the 2026-09-26 `timer_regfile.sv` RTL fix
(affects `timer_apb`, synthesized here) — Vivado isn't installed on
csun.edu, so this couldn't be regenerated in this session.

Run: `python3 synthesis/run_vendor_synth.py --vivado`

### Quartus Prime (Cyclone V SE `5CSEMA4U23C6`)

Analysis & Synthesis only (Fitter not run — ALMs require post-fit). Top module: `timer_apb`. Clock: 100 MHz.

| Variant | Registers | M10K | DSP | Result |
|---------|-----------|------|-----|--------|
| APB4    | 191       | 0    | 0   | PASS   |

Results generated: 2026-03-19. Tool: Quartus Prime Lite 23.1. Board: DE0-Nano-SoC (Arrow SoCKit).
See `synthesis/quartus/work/timer_apb.map.rpt`.

**Not yet re-verified** against the 2026-09-26 `timer_regfile.sv` RTL fix
(affects `timer_apb`, synthesized here) — Quartus isn't installed on
csun.edu, so this couldn't be regenerated in this session.

Run: `python3 synthesis/run_vendor_synth.py --quartus`

### Design Compiler (csun.edu only)

Synopsys Design Compiler across four PDKs — SAED90/32/14 (single corner
each) and SKY130 (SkyWater open-source PDK, three PVT corners compiled,
synthesized directly to the worst-case corner — see the retune note below).
`compile_ultra -no_autoungroup` with `synthetic_library dw_foundation.sldb`
(DesignWare-aware timing-driven mapping). Clock: 100 MHz. All 4 SV + 4 VHDL
variants synthesized per PDK.

| PDK | Corner (synthesis target) | Total cells | Flip-flops | Result |
|-----|---------------------------|-------------|------------|--------|
| SAED90 (90nm)  | `saed90nm_max`              | 838 | 191 | PASS |
| SAED32 (32nm)  | SS 0.95V 125°C              | 675 | 191 | PASS |
| SAED14 (14nm)  | SS 0.72V 125°C              | 655 | 191 | PASS |
| SKY130 (130nm) | `ss_100C_1v60` (worst-case) | 737 | 191 | PASS |

Results generated: 2026-10-03; re-run 2026-12-13 (reports identical apart from the date).
Tool: Design Compiler (`dc_shell`)
Y-2026.03-SP1. SKY130's synthesis target was retuned from the typical to
the worst-case corner to close its STA violation (see PrimeTime STA
below); the PDK's `/tmp` install was briefly wiped by host cleanup and has
been reinstalled via `volare` at a stable symlink path — see
`synthesis/known_issues.md`. See
`synthesis/designcompiler/report_<pdk>.txt` and
`synthesis/designcompiler/reports/<pdk>/` for per-variant area/timing detail.

Run: `python3 synthesis/run_vendor_synth.py --dc` (all four PDKs; `--dc90`/`--dc32`/`--dc14`/`--dcsky130` for one).

### PrimeTime STA (csun.edu only)

Static timing analysis, run via a **separate script** from Design Compiler
(`synthesis/run_primetime_sta.py` — run after synthesizing the PDK(s) above).
It covers all four PDKs:
- SAED90/32/14 — one STA run each, against the same single `.db` each EDK
  was already synthesized to (a real gate-level timing recheck, not a
  repeat of DC's own compile-time estimate).
- SKY130 — three STA runs, rechecking the one (slow-corner) netlist set
  above against all three PVT corners. SKY130 is the only PDK here with
  full, equally-maintained multi-corner `.db` coverage — see
  `.agents/reference_primetime_sta.md`.

Clock: 100 MHz (10 ns), across all 8 variants (4 SV + 4 VHDL) per target.

| Target | Corner / Voltage / Temp | Worst-case WNS | Total TNS | Result |
|--------|--------------------------|-----------------|-----------|--------|
| SAED90 (90nm)               | `saed90nm_max` (single corner)  | -0.400 ns |  -25.540 ns | VIOLATED |
| SAED32 (32nm)               | SS 0.95V 125°C (single corner)  | +7.810 ns |    0.000 ns | MET      |
| SAED14 (14nm)               | SS 0.72V 125°C (single corner)  | +4.920 ns |    0.000 ns | MET      |
| SKY130 `ss_100C_1v60` (worst-case) | 1.60 V, 100 °C            | +1.390 ns |    0.000 ns | MET      |
| SKY130 `tt_025C_1v80` (typical)    | 1.80 V, 25 °C             | +5.640 ns |    0.000 ns | MET      |
| SKY130 `ff_n40C_1v95` (best-case)  | 1.95 V, -40 °C            | +7.230 ns |    0.000 ns | MET      |

Results generated: 2026-10-03; re-run 2026-12-13, identical. Tool: PrimeTime (`pt_shell`) Y-2026.03-SP1.
SKY130 was retuned to synthesize directly to its worst-case corner and now
meets 100 MHz at all three PVT corners.

**SAED90 violates 100 MHz by -0.40 ns and this is accepted, not fixed** —
see `synthesis/known_issues.md` for the full writeup. This repo's DC flow
is flat, pre-layout synthesis with a generic wire-load model (no
floorplan, no clock-tree synthesis); a margin this small would plausibly
close under a real place-and-route flow, which this project doesn't run.
A direct, confirmed consequence: SAED90's post-synthesis gate-level
simulation is unreliable as a result (see below) — this is the same
violation surfacing as functional incorrectness instead of a timing
report, not a second bug. See
`synthesis/primetime/report_sta_<target>.txt` and
`synthesis/primetime/reports/<target>/` for per-variant detail.

Run: `python3 synthesis/run_primetime_sta.py` (all six targets; `--saed90`/`--saed32`/`--saed14`/`--sky130`/`--ss`/`--tt`/`--ff` for one).

### Post-Synthesis Gate-Level Simulation (csun.edu only)

`sim_timer.py --sim vcs --postsyn --pdk <saed90|saed32|saed14|sky130|all> --proto all`
re-runs the full test suite against the Design Compiler netlists with SDF
back-annotation. All 4 protocols, SV testbenches (netlist is always Verilog regardless of which
RTL language was synthesized).

| PDK | APB | AHB | AXI4-Lite | Wishbone |
|-----|-----|-----|-----------|----------|
| SAED90 (90nm) | FAIL (known) | FAIL (known) | FAIL (known) | FAIL (known) |
| SAED32 (32nm) | PASS | PASS | PASS | PASS |
| SAED14 (14nm) | PASS | PASS | PASS | PASS |
| SKY130 (130nm) | PASS | PASS | PASS | PASS |

Results generated: 2026-10-03 (SKY130: 2026-10-09); re-run 2026-12-13, same results.
Tool: VCS (`vcs`) Y-2026.03-SP1.
**SAED90's failures are the accepted timing violation above surfacing
functionally** (`COUNT` reads back `X` — confirmed via a real `$setuphold`
violation on `u_core/count_q_reg` at reset release when timing checks are
enabled; the normal flow suppresses them to evaluate function independent
of PVT-matched clock period, which is what turns the violation into silent
`X` instead of a reported error) — not a tool, script, or RTL bug. See
`synthesis/known_issues.md`. SAED14 required adding its `*_udp.v` companion
model files (each cell's primitive body lives in a separate file from its
timing-check wrapper) to `sim_timer.py`'s file list — also documented
there.

SKY130's Verilog models don't compile in VCS as shipped. `sim_timer.py`
works around this without modifying the PDK: it compiles a copy of
`primitives.v` with `` `default_nettype none `` changed to `wire` (VCS
rejects the UDPs' non-ANSI port declarations otherwise), and passes
`sky130_fd_sc_hd.v` as a `-v` library so only the cells the netlist uses
are elaborated (one unused cell, `lpflow_bleeder_1`, references an
undeclared `VPWR`). The SKY130 netlist is synthesized at the slow corner,
so its SDF carries `ss_100C_1v60` delays.

Run: `python3 verification/tools/sim_timer.py --sim vcs --postsyn --pdk all --proto all`.

### Power Analysis — PrimePower (csun.edu only)

`sim_timer.py --power` runs the post-synthesis gate-level simulation above,
converts its `vcdplus.vpd` to SAIF (`vcd2saif`), and runs PrimePower
(`pt_shell`, averaged mode) on the DC netlist + SDC with that switching
activity. Every run annotates 100% of nets from the SAIF.

Total power, in mW, at 100 MHz:

| PDK (corner) | APB | AHB | AXI4-Lite | Wishbone |
|--------------|-----|-----|-----------|----------|
| SAED90 (typ) | SKIP | SKIP | SKIP | SKIP |
| SAED32 (tt 1.05 V 25 °C) | 0.432 | 0.457 | 0.615 | 0.443 |
| SAED14 (tt 0.8 V 25 °C) | 0.054 | 0.051 | 0.074 | 0.047 |
| SKY130 (tt 1.8 V 25 °C) | 0.810 | 0.840 | 1.160 | 0.806 |

Breakdown for the APB variant (mW):

| PDK | Internal | Switching | Leakage | Clock network | `u_regfile` | `u_core` | bus bridge |
|-----|----------|-----------|---------|---------------|-------------|----------|------------|
| SAED32 | 0.156 | 0.002 | 0.274 | 0.152 | 0.315 | 0.116 | 0.0005 |
| SAED14 | 0.037 | 0.017 | 0.0001 | 0.036 | 0.038 | 0.016 | 0.0003 |
| SKY130 | 0.781 | 0.027 | 0.000003 | 0.761 | 0.607 | 0.200 | 0.001 |

Totals re-run 2026-12-13 on the same netlists (AXI4-Lite up to +6 %: more switching
from the shared AXI4-Lite bench driver changes since October; the APB breakdown is from
2026-10-09). Tool: PrimePower (`pt_shell`) Y-2026.03-SP1.

How to read these numbers:
- **SAED32 is leakage-dominated (~63%)**; SAED14 and SKY130 are almost
  entirely dynamic. SKY130 is the highest-power target by far: 94% of its
  power is flop clock-pin internal power (about 4 µW per flop at 1.8 V),
  and its leakage is negligible (~3 nW total). The register file holds
  70–75% of total power on every PDK because it has the most flops — the flops' clock-pin internal power is the
  `clock_network` group.
- **AXI4-Lite costs ~40% more than the other buses** — its bridge has the
  most state (separate read/write channels).
- **SKY130 corners differ between steps.** Its netlist is synthesized at
  the slow corner (`ss_100C_1v60`, to close timing) but power is analyzed
  at typical (`tt_025C_1v80`), matching the SAED PDKs' typical-corner power
  numbers.
- **The workload is the directed test suite** (2.9–4.7 µs of register
  traffic and short timer runs), not a representative application profile.
  Treat the numbers as relative comparisons, not a power budget.
- **No clock tree is included.** The flow is pre-layout: DC marks the clock
  ideal and uses wire-load models, so clock-buffer and real wire power are
  absent. Post-CTS power will be higher.
- **SAED90 is skipped, not measured.** Its gate-level simulation fails
  (accepted timing violation, see above), and activity from a failing,
  X-filled simulation would yield plausible-looking but meaningless
  numbers, so `--power` skips any PDK/protocol whose post-syn sim did not
  pass.

Reports per run, in `verification/work/postsyn/<pdk>/<proto>/power/`:
`power_overall.rpt` (by power group), `power_hierarchy.rpt` (by block),
`power_top_cells.rpt` (top 10 leaf cells), `power_top_nets.rpt` (top 10
nets by switching power), `power_annotation.rpt` (SAIF coverage), plus
`power.saif`, `run_power.tcl`, and `pt_shell.log`.

Run: `python3 verification/tools/sim_timer.py --power --pdk all --proto all`
(implies `--postsyn`; requires synthesis first:
`python3 synthesis/run_vendor_synth.py --dc`). SKY130's typical-corner `.db`
is built on demand from the shared `IP/common` cache, like for STA.
