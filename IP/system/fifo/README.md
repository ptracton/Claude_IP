# fifo — FIFO register IP (`fifo_sync_<proto>`)

## Overview

Single-clock FIFO with a CPU register interface, in four bus variants (APB4, AHB-Lite,
AXI4-Lite, Wishbone B4), SystemVerilog and VHDL-2008. The bus can push, pop or both
(`BUS_SIDE`); the other side is a native FIFO port on the top. Storage is flops, inferred RAM
or the sram IP's macro, with optional SECDED per entry. It is the first IP with the standard
side-band and register block of `.agents/IP_SPEC_sideband.md` and the error-capable bridges
`claude_<proto>_if_err`.

- Requirements: [doc/spec.md](doc/spec.md); approved definition `.agents/IP_SPEC_fifo.md` v1.2
  ("Bus versions", "Implementation notes v1.2").
- Status (2026-12-08): Steps 1–9 done on the standard host (setup, register map + generator,
  RTL SV + VHDL, directed benches: 390/390 simulations, 44/44 mutants killed; lint 337/337;
  UVM 270/270 on xsim, 40/40 UVM mutants killed; formal SymbiYosys 46/46, 11/11 formal
  mutants killed; firmware driver 173/173; regression 1311/1311). csun.edu (2026-12-09 to
  2026-12-11): VCS / Xcelium 260 sims + 414 coverage rows, sim mutants 44/44, SpyGlass
  146/146, UVM on VCS 270/270 and 40/40 mutants, VC Formal 54/54, regression 1395/1395;
  Step 10 synthesis done (see Synthesis Results); Step 11 power 130/130 (2026-12-11, see
  Power Analysis).

Environment: `source IP/system/fifo/setup.sh` (sets `CLAUDE_FIFO_PATH`, `IP_COMMON_PATH`).

## Design Architecture

```
 fifo_sync_<proto>  (top: wiring only)
 ┌──────────────────────────────────────────────────────────────────────────────┐
 │                                                                              │
 │  bus ──► claude_<proto>_if_err ──regbus──► fifo_regfile ──push/pop/ctl──► fifo_core
 │          (IP/common, D-F2)     wr_err/      │  registers 0x000-0x01C        │  claude_fifo_sync
 │                                rd_err ◄─────┤  claude_std_regs 0xFC0        │  BUS_SIDE routing
 │                                             │  access errors, IRQ, freeze   │  events, DMA req
 │                                             │                               │  idle_o
 │                      irq_o ◄────────────────┘     ◄──status/events/head─────┘
 │                      dbg_freeze_i ──►                         ▲   │
 │                                                  fifo_wr_* ───┘   └──► fifo_rd_*
 │                                              dma_*_req_o / ack_i, idle_o, test_mode_i
 └──────────────────────────────────────────────────────────────────────────────┘
```

- **`fifo_regfile`** decodes the 4 KiB window (`ADDR_W` = 10), holds the FIFO registers,
  instantiates the shared standard block **`claude_std_regs`** (`IP/common`: `STD_*`,
  `IRQ_*`, `DMA_*`, `STD_STAT` at `0xFC0`), and produces `bus_push` / `bus_pop` for `DATA`, the access-error decode for the
  bridge, the sticky flags (W1C, set wins), interrupts (`irq_o` registered), ECC counters, DMA
  registers, and the registered flush / soft-reset / ECC-injection pulses. Debug freeze and
  `rd_peek` turn a `DATA` read into a peek.
- **`fifo_core`** wraps `claude_fifo_sync` (W = `DATA_W`; FWFT forced to 1 when the bus pops,
  so a `DATA` read is served from the head in one cycle), routes push / pop by `BUS_SIDE`,
  turns refused accesses into overflow / underflow events, clips the thresholds to `DEPTH`,
  computes the DMA requests and `idle_o`, and gates the flush with `test_mode_i`.
- Hierarchy follows `rtl.md` (bridge + regfile + core); the spec's diagram shows the same
  blocks with the core unwrapped (implementation notes v1.2).

### Parameters

| Parameter | Default | Range | Meaning |
|---|---|---|---|
| `DATA_W` | 32 | 32, 64 (APB4: 32) | bus width = entry width (D-F9); registers other than `DATA` / `PEEK` use `[31:0]` |
| `DEPTH` | 16 | 1 … 65535 | entries (any value) |
| `BUS_SIDE` | 0 | 0, 1, 2 | 0 bus pushes and pops; 1 bus pushes, native pops; 2 native pushes, bus pops |
| `FWFT` | 0 | 0, 1 | native read port with `BUS_SIDE` 1 (standard / first-word fall-through) |
| `MEM_STYLE` | 0 | 0, 1, 2 | flops, inferred RAM, sram macro (`sram_macro_dp`) |
| `TECH` | 0 | 0 … 6 | sram technology for `MEM_STYLE` 2 |
| `ECC_EN` | 0 | 0, 1 | SECDED per entry |
| `HAS_DMA` | 0 | 0, 1 | DMA request / acknowledge |
| `RST_POL` | 0 | 0 | reset polarity: that of the bus's reset pin (as the timer) |

Ranges are checked at elaboration in both languages (`fifo_core`, `fifo_regfile`,
`claude_fifo_sync`).

### Clocks, resets, idle

One clock (the bus clock) and the bus's synchronous reset (Wishbone `RST_I` inverted in the
top, as `timer_wb`). No gated branches (`CLK_GATE_EN` not offered), no power gating.
`idle_o` (a clock-gating hint, not a data flag: "the power manager may stop this clock"):
- `BUS_SIDE` 0: registered, high after eight quiet cycles in a row (no register access, no
  DMA request or ack, no flush) at **any** fill level. The eight cycles let the last access
  finish everywhere (prefetch pipeline, DMA ready count and request, status and interrupt).
  A gated FIFO keeps its contents, and the power manager ungates before any bus access.
- `BUS_SIDE` 1 / 2: always 0. The native port is sampled every cycle and has no wake path,
  so a gated clock would lose a native push or pop.
- 0 in test mode.

### DFT checklist (`rtl.md` §4c)

1. Clocks: no gating, muxing or division.
2. Resets: the only internally generated clear is the flush (`CTRL.CLEAR`, `STD_CTRL.SOFT_RST`),
   gated by `test_mode_i` in `fifo_core`.
3. No combinational loops, no latches, no data-clocked flops.
4. No oscillators or self-timed logic.
5. Memories: as `claude_fifo_sync` (flops / inferred RAM need nothing; the SRAM style follows
   the sram IP, no bypass: DFT0 waiver class there).
6. No synchronizers.
7. No secrets.

### Boundary timing

Side-band outputs (`irq_o`, `idle_o`, `dma_*_req_o`) and `fifo_full` / `fifo_empty` /
`fifo_ecc_uncorr` come from flops. `fifo_rd_data` comes from the FIFO storage through the read
mux (flops / RAM output, no input-to-output path). Bus read data paths are the bridges'
documented ones.

## Register Map

Source: [design/systemrdl/fifo.rdl](design/systemrdl/fifo.rdl) (includes
`$IP_COMMON_PATH/design/systemrdl/claude_std_regs.rdl`); generated
[doc/fifo_regs.html](doc/fifo_regs.html), `firmware/include/fifo_regs.h` and the
`fifo_reg_pkg` packages by `design/systemrdl/tools/generate_fifo.py` (`--check` verifies the
checked-in outputs are current). Summary in [doc/spec.md](doc/spec.md).

Implemented standard registers: `STD_ID` (type `0x0010`, options `[1:0] BUS_SIDE`, `[2] FWFT`,
`[4:3] MEM_STYLE`, `[5] ECC_EN`, `[6]` `DATA_W` = 64, `[7] HAS_DMA`), `STD_VERSION` (1.0.0),
`STD_PARAMS` (`HAS_DMA`, `IRQ_W` = 1), `STD_CTRL` (`DBG_FREEZE_EN`, `ERR_EN`, `SOFT_RST`),
`IRQ_STATUS` / `IRQ_ENABLE` / `IRQ_SET` / `IRQ_OVF` (causes 0–6), `DMA_CTRL` / `DMA_STAT`
(`HAS_DMA` = 1), `STD_STAT` (`SOFT_RST_BUSY`, `REG_ERR`). Read 0, writes ignored, no error:
`EVT_EN`, `EVT_MISS`, `OWNER`, `0xFF8`, `0xFFC`, `STD_CTRL.FREEZE_ACTION` / `HALT_REQ` /
`ABORT`, `STD_STAT.HALTED` / `FRAME_ERR`.

## Interfaces

### Top level (`fifo_sync_<proto>`, identical in SV and VHDL)

| Port | Dir | Width | Description |
|---|---|---|---|
| bus ports | | | as `claude_<proto>_if_err` (APB4 `P*`, AHB-Lite `H*`, AXI4-Lite `AW*` / `W*` / `B*` / `AR*` / `R*`, Wishbone `*_I` / `*_O` with `ERR_O`) |
| `fifo_wr_en` | in | 1 | native push (`BUS_SIDE` 2) |
| `fifo_wr_data` | in | `DATA_W` | native entry to push (`BUS_SIDE` 2) |
| `fifo_full` | out | 1 | FIFO full (every mode) |
| `fifo_rd_en` | in | 1 | native pop (`BUS_SIDE` 1) |
| `fifo_rd_data` | out | `DATA_W` | native popped entry / head (`BUS_SIDE` 1) |
| `fifo_empty` | out | 1 | FIFO empty (every mode) |
| `fifo_ecc_uncorr` | out | 1 | pulse with `fifo_rd_data`: uncorrectable (`BUS_SIDE` 1, `ECC_EN` 1) |
| `irq_o` | out | 1 | interrupt, level |
| `dbg_freeze_i` | in | 1 | debug freeze |
| `idle_o` | out | 1 | no clock edges needed |
| `dma_tx_req_o` / `dma_rx_req_o` | out | 1 | DMA requests (`HAS_DMA` 1) |
| `dma_tx_ack_i` / `dma_rx_ack_i` | in | 1 | DMA unit done (pulse) |
| `test_mode_i` / `scan_en_i` | in | 1 | DFT (0 in functional use) |

### `fifo_regfile` / `fifo_core`

Port lists with one-line descriptions are in the headers of
[design/rtl/verilog/fifo_regfile.sv](design/rtl/verilog/fifo_regfile.sv) and
[design/rtl/verilog/fifo_core.sv](design/rtl/verilog/fifo_core.sv) (VHDL twins identical).
Regbus to the bridge: `wr_en`, `wr_addr[9:0]`, `wr_data`, `wr_strb`, `rd_en`, `rd_addr[9:0]`,
`rd_data` (next cycle), `rd_peek`, `wr_err` (with `wr_en`), `rd_err` (with `rd_data`).

## Simulation Results

One SV bench per protocol, [verification/testbench/tb_fifo_sync_\<proto\>.sv](verification/testbench/),
drives the DUT through its own `DATA_W`-wide bus master and checks it against the behavioural
reference model [design/behavioral/fifo_model.sv](design/behavioral/fifo_model.sv) (instance
`u_model`; register map in `fifo_model_defs.svh`): queue with ECC classes, register model,
native-side checker, per-cycle pin checks (native data, `fifo_ecc_uncorr`, `idle_o` with its
exact 8-cycle window, unused outputs 0, no X). The bench's monitor reports each completed bus
transfer to the model (`sb_wr` / `sb_rd` / `sb_cycle`); the native-side driver, the test
helpers and the test sequence are in
[fifo_tb_common.svh](verification/testbench/fifo_tb_common.svh). The model sees only top-level
pins, so the same model checks the SV and VHDL tops and the gate-level netlists (2026-12-11:
moved out of `fifo_tb_common.svh`, checks unchanged). The VHDL
tops run under the same SV bench, mixed language (spec "Implementation notes v1.2, Step 4").
Tests, in order ([verification/tests/](verification/tests/)):

| Test | Checks |
|---|---|
| `reset` | reset value of every register and output |
| `rw`, `access_err` | write / read-back of every configuration register; error responses (unmapped, RO, WO, `IRQ_SET` read, `DATA` on the native side) with `ERR_EN` 1 and 0, `STD_STAT.REG_ERR` |
| `strobe` | every strobe pattern on `THRESH`, `IRQ_ENABLE`, `DMA_CTRL`; `DATA` ignores strobes; `CTRL.CLEAR` and the `STATUS` W1C need theirs |
| `back2back` | transfers with no idle cycle, pushes and pops at full rate |
| `fill_drain` | fill to full + overflow, drain to empty + underflow, settled state per level |
| `thresholds` | `AE` / `AF` at every edge, changed at run time, values above `DEPTH` |
| `clear_soft` | `CLEAR` (keeps sticky bits), `SOFT_RST` (clears status, keeps configuration), both ignored in test mode |
| `peek_freeze` | `PEEK`; debug freeze (`DATA` read returns the head without popping), `DBG_FREEZE_EN` 0 |
| `ecc` | 1-bit injection corrected, 2-bit delivered with `ECC_UNCORR` (no bus error), `ECC_CNT` W1C |
| `native` | native side against the bus side, full rate, refused native accesses |
| `irq` | every cause with its enable, `IRQ_SET`, W1C, `IRQ_OVF` |
| `idle` | `idle_o` empty and holding data, after accesses, in test mode |
| `dma` | requests against level, `BURST` and watermarks; a DMA master moving data; `ACK_ERR` |
| `random` ×3 | 400 random operations per seed (pushes, pops, registers, CLEAR, ECC injection, native traffic), settled checks every 50 |
| `reset_mid` | reset in the middle of traffic |

17 parameter sets per protocol (`sim_fifo.py --list`; the 3 `DATA_W` 64 sets not on APB):
`BUS_SIDE` 0 / 1 / 2, `FWFT` 0 / 1, `MEM_STYLE` 0 / 1 / 2 (generic sram macro model), `ECC_EN`,
`HAS_DMA`, `DEPTH` 1 / 2 / 3 / 4 / 5 / 16 / 17 / 100, `DATA_W` 32 / 64.

| Simulator (standard host, 2026-12-07) | DUT | Runs | Result | Time (`--jobs`) |
|---|---|---|---|---|
| Icarus Verilog 13.0-devel (OSS CAD Suite) | SV | 65 | PASS | 47 s (1) |
| Verilator 5.043 | SV | 65 | PASS | 36 min (2), 1.1 GB peak |
| Vivado xsim 2023.2 | SV + VHDL | 130 | PASS | 8 min (2), 0.7 GB peak |
| ModelSim Intel FPGA 21.1 | SV + VHDL | 130 | PASS | 67 s (2) |
| VCS Y-2026.03-SP1 (csun.edu, 2026-12-10) | SV + VHDL | 130 | PASS | 47 min with Xcelium and coverage (1) |
| Xcelium 25.03 (csun.edu, 2026-12-10) | SV + VHDL | 130 | PASS | (in the VCS time) |

**Quality gate:** `python3 verification/tools/sim_fifo.py --mutants` injects 11 RTL bugs
(freeze, reset value, strobes, `ERR_EN`, sticky / ECC cause order, idle window, DMA burst
unit, head, native ECC flag, test-mode flush gate) into `fifo_regfile` / `fifo_core`; each must
fail the bench: 44/44 killed (11 × 4 protocols; Icarus on the standard host, VCS on csun.edu
2026-12-10).

**Code coverage (csun.edu, 2026-12-10, VCS `--coverage`):** 414/414 PASS. Gate 1: every run
and DUT module (`fifo_regfile`, `fifo_core`, `fifo_sync_<proto>`) scores >= 90 % after the
waivers in `verification/coverage_waivers.txt` (lowest 93.17, `fifo_core` in `push_ecc_d5`).
Gate 2: all runs merged per protocol, DUT language and module, 24/24 >= 90 % (lowest 94.90,
`apb/vhdl/fifo_core`; `fifo_sync_<proto>` 97.8-98.2). The benches sample outputs at `smp_ev`,
6 ns after the rising edge (gate-level SDF fix, 2026-12-10). The standard-host simulators
re-ran on that bench and on the shared `fifo_model` on 2026-12-18 (regression below): Icarus,
Verilator, xsim and ModelSim 390/390 PASS, mutants 44/44 killed.
Results: `verification/work/<sim>/<proto>_<lang>/results.log`, `verification/work/mutants.log`.

Run: `python3 verification/tools/sim_fifo.py` (this host's simulators, every protocol, set
and language); `--sim icarus --proto ahb --set push_fwft_ecc` for one run; `--sim local
--jobs 2` on the standard host; `--sim all --coverage` on csun.edu.

## Interactive Simulation (GUI)

Default parameter set, SV top; `source IP/system/fifo/setup.sh` first.

**ModelSim** ([verification/modelsim/](verification/modelsim/)): in the Transcript,
`do <path>/verification/modelsim/tb_fifo_sync_apb.do` compiles, starts `vsim`, loads
`tb_fifo_sync_apb_wave.do` (groups: clock / reset, bench cycle and fail count, bus, native
port, side-band / DMA / DFT, regfile, core) and runs to the bench's PASS / FAIL line. Reload
only the waves with `do .../tb_fifo_sync_apb_wave.do`. Other sets: add `-G<NAME>=<value>`
to the `vsim` line.

**Vivado** ([verification/vivado/](verification/vivado/)): `vivado -mode tcl -source
verification/vivado/create_project_apb.tcl` creates
`verification/work/vivado_gui/apb/tb_fifo_sync_apb.xpr` (xc7z010clg400-1, xelab `--O0`);
Flow > Run Simulation > Run Behavioral Simulation sources `wave_apb.tcl`, which adds the
waves and runs the bench.

Both checked 2026-12-07 on APB (ModelSim batch, Vivado `launch_simulation`): PASS.

## Lint Results

Runner: `verification/tools/lint_fifo.py` (rules `.agents/lint.md`). It runs the shared
IP/common back ends (`verify_comp.lint_flow`) on every protocol top and every parameter set of
`sim_fifo.py` (17 sets; APB without the three 64-bit ones: 65 top / set combinations), plus
the FIFO's own DFT, side-band and parameter checks. Results: `verification/lint/lint_results.log`
(first line `PASS` / `FAIL`); tool logs in `verification/work/lint/`.

Standard host, 2026-12-08 (Verilator 5.043, GHDL 6.0.0-dev, Yosys 0.60): **PASS, 325/325**
(1 skipped), 5 min 25 s, 75 MB peak. Re-run in the regression after D-F11 (three prefetch
`DEPTH` cases added): **337/337**.

| Language | Tool | Runs | Warnings | Waivers | Result |
|---|---|---|---|---|---|
| SV | Verilator `--lint-only -Wall` | 65 | 0 | W1 (SpyGlass only), W2, W3 | PASS |
| VHDL | GHDL `-a` + `--synth --std=08` (any warning fails, latches included) | 65 | 0 | none | PASS |
| SV | Yosys `synth` | 65 | | | PASS |
| VHDL | Yosys + GHDL plugin `synth` | 65 | | | PASS |
| SV | SpyGlass `lint/lint_rtl` (csun.edu, 2026-12-11) | 65 | 0 | W1 | PASS |
| VHDL | (csun.edu) | | | | SKIPPED: no GHDL, SpyGlass has no VHDL-2008 mode |

| Check | Result |
|---|---|
| Out-of-range parameters stop elaboration (Verilator and GHDL): `DATA_W` 16 / 48, `DEPTH` 0 / 65536, `BUS_SIDE` 3, `FWFT` 2, `MEM_STYLE` 3, `TECH` 7, `ECC_EN` 2, `HAS_DMA` 2 on every top; `DATA_W` 64 on APB; FWFT prefetch below `DEPTH` 2 + `RL` (D-F11: RAM `DEPTH` 2 with bus pops, ECC `DEPTH` 3 with BUS_SIDE 2, SRAM + ECC `DEPTH` 3 with native FWFT) | 53/53 PASS |
| DFT: `test_mode_i` / `scan_en_i` are 1-bit inputs of every top and `fifo_core` (SV, VHDL); no latch or loop finding; no pragma on the DFT ports | PASS |
| SIDEBAND: side-band ports close every top's port list in the standard order; no clock assigned in the RTL; no `claude_clk_gate` | PASS |
| PARAMS: every ranged parameter has an out-of-range case; `ip_meta.py --check` | PASS; `ip_meta.py` SKIPPED (not written yet) |
| Quality gate `lint_fifo.py --inject` (unread SV signal, VHDL latch in copies of `fifo_core`): Verilator, GHDL and Yosys + GHDL fail on every top | PASS |

With `MEM_STYLE = 2` the lint file list uses the black box of `sram_macro_dp` from
IP/common's FIFO lint: the sram files are signed off and linted by the sram's own flow.

Waivers (`verification/lint/waivers.md`): W1 SpyGlass `W528` on the `unused_*` sinks of
inputs a mode ignores (D-S1 convention); W2 Verilator `UNUSEDPARAM` on `RST_POL`; W3
Verilator `UNUSEDPARAM` on the generated `FIFO_ADDR_W`. All are pragmas in the RTL (not yet
signed off on csun.edu). Testbench: none.

Two parameter checks were missing and were added in this step: `DATA_W` 64 on APB was
accepted (the spec allows 32 only; check in `fifo_sync_apb`), and `FWFT` 2 was accepted with
`BUS_SIDE` 0 / 2, where the core runs with `FWFT` 1 (check in `fifo_core`). Icarus 65/65 and
ModelSim 130/130 were re-run after the change.

```bash
python3 verification/tools/lint_fifo.py                    # everything (both hosts)
python3 verification/tools/lint_fifo.py --lang sv --proto apb --set default,sram_ecc
python3 verification/tools/lint_fifo.py --set default --inject   # quality gate (must report every linter failed)
```

## UVM Verification Results

Runner: `verification/tools/uvm_fifo.py` (rules `.agents/uvm.md`), on the shared IP/common back
ends (`verify_comp.uvm_flow` / `uvm_mutant_flow`): Vivado xsim on the standard host, VCS
(`-ntb_opts uvm-1.2`) on csun.edu. Results: `verification/work/<sim>/uvm/results.log` and
`mutants.log` (first line `PASS` / `FAIL`); simulator logs in
`verification/work/uvm/<sim>/<proto>/<set>/<lang>/`.

Environment (`verification/tasks/uvm/`): the shared bus master agent of IP/common
(`claude_uvm_bus_pkg`: APB4, AHB-Lite with bursts and BUSY, AXI4-Lite with transfers in
flight, Wishbone) drives `fifo_sync_<proto>`, SV or VHDL top (mixed language);
`fifo_uvm_pkg.sv` holds the scoreboard, the native-side driver, a covergroup and the tests;
`fifo_uvm_ctl_if.sv` carries the native side and side-band pins; `tb_fifo_uvm_<proto>.sv` is
one top per protocol (DUT parameters as top parameters, slave-side bus rules in `p_bus_chk`,
DFT pins tied 0). The reference model is the directed benches' `fifo_model`
([design/behavioral/fifo_model.sv](design/behavioral/fifo_model.sv), 2026-12-12): each top
instantiates it ([fifo_uvm_model_api.svh](verification/tasks/uvm/fifo_uvm_model_api.svh)) and
the scoreboard calls it through the abstract class `fifo_model_api` (a package cannot name a
module instance). The scoreboard gives it every bus beat with the cycle the beat started
(`sb_rd_beat`), the pins each falling edge (`sb_pins`) and the native side one cycle late
(`sb_native`), with the model's UVM knobs on (`amb_ok`: a pop of a young head may go either
way; `settled`: registers that move with the FIFO compared when the test holds it still), and
turns the model's mismatches into UVM errors. It keeps what is the UVM bench's own: the cycle
of each beat, `idle_o` within windows (the beat's regfile cycle is not known there; the
directed benches check it exactly), the settled pin checks and the coverage. The move kept
every counter of the old class model identical (VCS, 7 configurations over all four
protocols and three tests, same seed). csun.edu 2026-12-12 on the shared model: UVM 270/270,
UVM mutants 40/40; directed 674/674, mutants 44/44, gate level 128/128. 2026-12-12 (standard-host
rules review): `uvm_fifo.py` gives xvlog the include paths as `-i <behavioral> --include
<tasks/uvm>` (the shared `uvm_build` de-duplicates its list, so a second `-i` was dropped and
its directory read as a source file); csun.edu re-run on VCS UVM 270/270, UVM mutants 40/40;
xsim not yet run. It prints `SCB: PASS=<n> FAIL=<n>`.

Parameter sets (from `sim_fifo.py`): `default`, `d1` (`DEPTH` 1), `push` (`BUS_SIDE` 1, DMA),
`push_fwft_ecc` (`BUS_SIDE` 1, `FWFT` 1, RAM, ECC, `DEPTH` 4), `pop_ecc_d17` (`BUS_SIDE` 2,
ECC, `DEPTH` 17, DMA), `sram_ecc` (sram macro, ECC, `DEPTH` 17, DMA), `w64_pop_ecc` (64-bit,
`BUS_SIDE` 2, ECC; not on APB). 27 top / set combinations, SV and VHDL tops, five tests each.

| Test | What it does |
|---|---|
| `fifo_random_test` | Rounds of random pushes, pops and register traffic with the native side running, freeze, ECC injection, clear, soft reset, settled checks; then fill to overflow and drain to underflow with register, error and freeze accesses at full and empty. Coverage gate (below) |
| `fifo_fill_drain_test` | Fill to full and drain to empty back to back, thresholds settled at every level, overflow / underflow from the bus and the native side; `STATUS` W1C with byte 1's strobe off (sticky bits stay) and on (they clear) |
| `fifo_access_test` | Every register and unmapped words, read and written with `ERR_EN` 1 and 0; `STD_STAT.REG_ERR`, upper bits 0, constant registers |
| `fifo_reset_test` | Reset between traffic rounds: every register's reset value |
| `fifo_dma_test` | `HAS_DMA` 1: ack errors, requests at every level and burst unit, a DMA master serving the requests; `HAS_DMA` 0: requests stay 0 |

| Test | Buses | Simulator | Runs | Result |
|---|---|---|---|---|
| `fifo_random_test` | APB4, AHB-Lite, AXI4-Lite, Wishbone | Vivado xsim 2023.2 | 54 | PASS |
| `fifo_fill_drain_test` | APB4, AHB-Lite, AXI4-Lite, Wishbone | Vivado xsim 2023.2 | 54 | PASS |
| `fifo_access_test` | APB4, AHB-Lite, AXI4-Lite, Wishbone | Vivado xsim 2023.2 | 54 | PASS |
| `fifo_reset_test` | APB4, AHB-Lite, AXI4-Lite, Wishbone | Vivado xsim 2023.2 | 54 | PASS |
| `fifo_dma_test` | APB4, AHB-Lite, AXI4-Lite, Wishbone | Vivado xsim 2023.2 | 54 | PASS |
| all five | all four | VCS Y-2026.03-SP1 (csun.edu, 2026-12-11) | 270 | PASS |

Standard host, 2026-12-08 (Vivado xsim 2023.2, UVM 1.2): **PASS, 270/270**, 15 min 34 s,
0.69 GB peak (`--jobs 2`); scoreboard `PASS=1485230 FAIL=0` over the 270 runs.
csun.edu, 2026-12-11 (VCS, `-ntb_opts uvm-1.2`): **PASS, 270/270**, 5 min (`--jobs 2`); UVM
mutants 40/40 killed.

Coverage: `cg_xfer` crosses the access kind (push, overflow, pop, refused pop, freeze read,
PEEK, register read, register write, error) with the level (empty, mid, full). The random
test's gate requires every bin the configuration can reach, plus the event counters (full,
overflow, underflow, clear, IRQ, ECC corrected and uncorrected, native push / pop, `idle_o`).
Left out of the gate: the level "mid" with `DEPTH` 1, a push at full (it is an overflow), an
overflow below full, a pop at empty (refused), the kinds of a side the bus does not have,
PEEK without a head (`BUS_SIDE` 1, `FWFT` 0), and refused pops at mid / full (the head was
pushed in the last few cycles: timing, not a target). Reached: every reachable bin in all 54
random runs (12 to 21 bins per configuration). The tool's raw `cg_xfer` figure counts the
unreachable bins too, so it stays below 100 %.

Mutants (`--mutants`, the RTL mutants of `sim_fifo.py`, each must fail at least one UVM
test): **40/40** (11 min 4 s). `clr_in_test_mode` is left out: the UVM tops tie
`test_mode_i` to 0 (functional mode only), so no UVM test can see it; the directed benches
kill it.

Bench notes:
- AXI4-Lite and Wishbone write the regfile one cycle before BVALID / ACK_O. The scoreboard
  therefore processes the native side one cycle late, after the bus beats of the same edge.
  With `BUS_SIDE` 1 (bus pushes, native reader) on AXI4-Lite, BREADY is held high, because a
  random BREADY stall would delay the monitor's report by any number of cycles. B
  back-pressure itself is verified by the `claude_axi4l_if_err` UVM; `BUS_SIDE` 0 / 2 keep
  the random BREADY.
- `status_strobes_ignored` was first killed by random traffic only, and survived on AXI4-Lite
  once the random sequence changed; `fifo_fill_drain_test` now checks `STATUS` W1C with
  byte 1's strobe off and on, so every protocol kills it deterministically.
- A `CTRL` write with both `CLEAR` and `ECC_INJ_*` set drops the injection arm (the flush
  clears it on the same edge, `claude_fifo_sync` `p_inject`); the model follows the RTL.

```bash
python3 verification/tools/uvm_fifo.py --jobs 2              # every protocol, set, language, test
python3 verification/tools/uvm_fifo.py --proto axi4l --set push --lang sv --test fifo_random_test
python3 verification/tools/uvm_fifo.py --mutants --jobs 2
python3 verification/tools/uvm_fifo.py --list
```

## Formal Verification Results

Two flows share the block checkers `verification/formal/fifo_core_fv.sv` and
`verification/formal/fifo_regfile_fv.sv`, which use ports only and immediate assertions:

- **SymbiYosys** (standard host, SV): `verification/tools/formal_fifo.py --tool sby`.
  Yosys has no concurrent SVA and ignores `bind`. For each protocol the runner therefore
  generates a flat wrapper, `verification/formal/fifo_<proto>_formal.sv`: the real top,
  renamed, with both checkers instantiated on its `u_regfile` / `u_core` connections and reset
  assumed in the first step. It also generates `fifo_<proto>_bmc.sby` / `_cover.sby` with one
  task per configuration. All of these are rewritten on every run. The bus inputs are free.
  A BMC run passes only if the model contains both checkers' assertions, so a dropped
  checker cannot pass vacuously.
- **VC Formal** (csun.edu, SV and VHDL): `--tool vcf`, files in `verification/formal/vcf/`
  (common protocol checker, register-map checker, binds; see its
  [README](verification/formal/vcf/README.md)). csun.edu, 2026-12-10 (VC Formal
  Y-2026.03-SP1): **54/54 PASS** (12 APB + 14 each AHB / AXI4-Lite / Wishbone; 7
  configurations incl. `sram` x SV / VHDL; 30 min per job, `push_std` / `w64` 1 h). Bounded
  `a_order` / ECC proofs are waived only above a depth floor (`fifo_fv_waivers.txt`: ECC
  configurations >= 20, others >= 32; user decisions 2026-12-09). Three AHB jobs that stopped
  at depth 19 with other jobs in parallel passed run alone; record built by `--rejudge`.
  csun.edu, 2026-12-19 / 20 (version 1.0.0, lane AX, `--jobs 2 --resume`, then a `--jobs 1`
  pass while other lanes loaded the host): **50/54**. Four ECC jobs stayed below the depth
  floor of 20 (no counterexample): `fifo_sync_ahb_push_std` SV + VHDL and `fifo_sync_ahb_w64`
  VHDL at depth 18-19, `fifo_sync_axi4l_push_std` VHDL starved to depth 6. They were not
  re-run (user 2026-12-21: formal re-runs only on design RTL changes; it reads no bench).
  The only RTL change since all 54 passed on 2026-12-10 / 11 is the 1.0.0 version constant,
  which every job checks (the regmap harness proves `STD_VERSION`), so the 2026-12-11
  result stands for these four. `formal_fifo.py --tool vcf` now honours `--jobs` and
  `--resume` (keeps a passing run newer than its RTL / checker files); `regression_fifo.py`
  gives formal its own 20 h timeout and judges it stale only against RTL, checkers, binds and
  waivers.

```bash
source IP/system/fifo/setup.sh
python3 verification/tools/formal_fifo.py --jobs 2          # sby: 4 protocols x BMC / cover x configurations
python3 verification/tools/formal_fifo.py --mutants --jobs 2
python3 verification/tools/formal_fifo.py --list            # configurations
```

Results: `verification/formal/results.log` and `mutants.log` (last line `OVERALL:`); run
directories under `verification/work/formal/sby/`.

**SymbiYosys, standard host, 2026-12-08** (Yosys 0.60+36 OSS CAD Suite, `smtbmc boolector`,
depth 20, `--jobs 2`): **46/46 PASS** (23 BMC + 23 cover), 74 min wall time, at most 0.3 GB
(re-run in the regression after D-F11 moved `pop` and `w64` to DEPTH 4; first run 51 min).
Entries are BMC time / cover time:

| Protocol | both | d1 | push | push_std | pop | w64 |
|---|---|---|---|---|---|---|
| APB | PASS 259 s / PASS 5 s | PASS 11 s / PASS 4 s | PASS 377 s / PASS 8 s | PASS 755 s / PASS 7 s | PASS 376 s / PASS 8 s | n/a (32-bit) |
| AHB | PASS 132 s / PASS 6 s | PASS 11 s / PASS 4 s | PASS 292 s / PASS 9 s | PASS 719 s / PASS 7 s | PASS 245 s / PASS 11 s | PASS 753 s / PASS 14 s |
| AXI4-Lite | PASS 200 s / PASS 6 s | PASS 10 s / PASS 4 s | PASS 323 s / PASS 10 s | PASS 626 s / PASS 10 s | PASS 482 s / PASS 10 s | PASS 1408 s / PASS 19 s |
| Wishbone | PASS 97 s / PASS 5 s | PASS 12 s / PASS 4 s | PASS 137 s / PASS 12 s | PASS 714 s / PASS 22 s | PASS 289 s / PASS 9 s | PASS 286 s / PASS 34 s |

The configurations keep DEPTH small, so the solver fills the FIFO and the tracked entry
completes within the depth:

| Name | Parameters (others at their defaults) |
|------|---------------------------------------|
| both | DEPTH 4, HAS_DMA 1 |
| d1 | DEPTH 1 |
| push | BUS_SIDE 1, FWFT 1, MEM_STYLE 1, ECC_EN 1, DEPTH 4, HAS_DMA 1 |
| push_std | BUS_SIDE 1, FWFT 0, ECC_EN 1, DEPTH 3 |
| pop | BUS_SIDE 2, MEM_STYLE 1, ECC_EN 1, DEPTH 4, HAS_DMA 1 |
| w64 | DATA_W 64, ECC_EN 1, DEPTH 4, HAS_DMA 1 (not APB) |

The sram macro (MEM_STYLE 2) is covered only by the VC Formal `sram` configuration.

**What is checked.**
- `fifo_core_fv`:
  - the fill level and `full` / `empty`, and the native pins;
  - almost-full / almost-empty against the clipped thresholds;
  - overflow / underflow pulses;
  - data order: a tracked entry, chosen by a free constant, comes back bit for bit;
  - ECC events on the delivery of an injected entry;
  - DMA requests and acknowledge errors;
  - `idle_o` (definition, and no state-dependent output change while idle and quiet);
  - unused outputs at 0.
- `fifo_regfile_fv`:
  - push / pop strobes and data (including debug freeze and peek);
  - access errors with ERR_EN;
  - read data of every FIFO register;
  - THRESH;
  - CLEAR / SOFT_RST and ECC_INJ pulses;
  - `irq_o` with sticky set-wins / W1C / IRQ_SET.

The core checker assumes three facts about the regfile side, and the regfile checker
asserts them (`a_g_act`, `a_g_cfg`, `a_g_pulse`). Both checkers are always present, so the
assume-guarantee pair is discharged in every run. Covers show that each behaviour is
reachable. Details are in the checker headers.

**Formal mutants** (`--mutants`, APB BMC, the configuration that exposes each): **11/11
killed**. They are the 11 RTL mutants of `sim_fifo.py`, and each is killed by a failing
assertion:

| Mutant | Config | Killed by |
|--------|--------|-----------|
| freeze_ignored | both | `fifo_regfile_fv.a_pop` |
| af_reset | both | `fifo_regfile_fv.a_thresh` |
| status_strobes_ignored | both | `fifo_regfile_fv.a_rd_data` |
| err_en_ignored | both | `fifo_regfile_fv.a_wr_err` |
| ovf_unf_swapped | both | `fifo_regfile_fv.a_rd_data` |
| ecc_irq_swapped | pop | `fifo_regfile_fv.a_irq` |
| idle_early | both | `fifo_core_fv.a_idle_def` |
| rx_burst_ignored | both | `fifo_core_fv.a_dma_rx` |
| head_hidden | both | `fifo_core_fv.a_order_fwft` |
| native_unc_lost | push | `fifo_core_fv.a_ecc_pin` |
| clr_in_test_mode | both | `fifo_core_fv.a_unf` |

**Finding, fixed (D-F11, 2026-12-08).** With a prefetch stage (RAM / SRAM store or ECC on the
FWFT core) and DEPTH < 2 + read latency, `full` and `empty` were high together for a few cycles
after a push into the empty FIFO: the level counts the entry before it reaches the head. User
decision: never allowed. `claude_fifo_sync` now stops elaboration for those configurations
(DEPTH below 3, or 4 with ECC), `fifo_core_fv` asserts `a_not_both` in every configuration,
the `pop` and `w64` configurations moved to DEPTH 4 and the simulation set `d3_ram_ecc` to
`d4_ram_ecc`. Lint has three new out-of-range cases for the rule.

**Scoped cover.** `c_set_wins` (a sticky STATUS event in the same cycle as its W1C write) is
compiled only for BUS_SIDE 1 / 2. With BUS_SIDE 0, the bus access of that cycle causes every
event. APB, AHB and Wishbone make one access per cycle, so they cannot reach the cover (the
first run showed it unreached on those buses). The set-wins rule is still asserted in every
configuration.

**Engine.** `smtbmc boolector` as `.agents/formal.md` specifies. A trial on `apb bmc both`
gave bitwuzla 244 s against boolector 261 s; yices was slower. Not worth a deviation.

## Regression

`verification/regression/run_regression.sh` (or `python3 verification/tools/regression_fifo.py
--jobs 2`) runs every verification step for the host and checks every result line;
`--collect` only re-reads the existing logs. Details: `verification/regression/README.md`.

| Host | Date | Result | Steps | Time |
|---|---|---|---|---|
| Standard | 2026-12-08 (after D-F11) | **PASS** 1138/1138 (1 skipped entry: `ip_meta.py --check`) | sim 390, sim mutants 44, lint 337, UVM 270, UVM mutants 40, formal 46, formal mutants 11 | 156 min, `--jobs 2`, 1.1 GB peak |
| Standard | 2026-12-08 (Step 9) | **PASS** 1311/1311: the run above plus `firmware` 173 (`fw_fifo.py`, then `--collect`; no other step's sources changed) | as above, plus firmware 173 | firmware 1 min |
| Standard | 2026-12-18 10:19 (queue item 6: `smp_ev` benches, shared `fifo_model`, `uvm_fifo.py` xsim include fix) | **PASS** 1311/1311 (1 skipped entry: `ip_meta.py --check`) | sim 390, sim mutants 44, lint 337, UVM 270 (first xsim run with the include fix), UVM mutants 40, formal 46 (SymbiYosys), formal mutants 11, firmware 173 (ARM + RISC-V cross builds) | 160 min, `--jobs 2`, memory peak +4.2 GB over baseline |
| Standard | 2026-12-18 16:57 (stale steps after the `verify_comp.py` `fpga_flow` change) | **PASS** 1311/1311 (`--collect`; 1 skipped entry as above) | re-run: sim 390, sim mutants 44, lint 337, UVM 270, UVM mutants 40 (`--skip-formal --skip-formal-mutants --skip-firmware`); formal, formal mutants and firmware from the 10:19 run (not stale) | 81 min, `--jobs 2` |
| Standard | 2026-12-19 00:59 (full run at version 1.0.0; `STD_VERSION` checked against `0x0001_0000` by the shared `fifo_model`) | **PASS** 1311/1311 (1 skipped entry as above) | sim 390, sim mutants 44, lint 337, UVM 270, UVM mutants 40, formal 46 (SymbiYosys), formal mutants 11, firmware 173 (ARM + RISC-V cross builds) | 147 min, `--jobs 2` |
| csun.edu | 2026-12-11 (`--collect`) | **PASS** 1395/1395 (formal mutants: standard host only) | sim 674 (VCS / Xcelium + coverage), sim mutants 44, SpyGlass 146, UVM VCS 270, UVM mutants 40, VC Formal 54, firmware 167 (cross builds SKIPPED: no cross compilers on csun.edu) | steps run 2026-12-10 / 11 |
| csun.edu | 2026-12-11 19:18 (`--collect` after the `fifo_model` refactor) | **FAIL as reported, accepted** 1395/1397: every entry passes; lint and formal are only flagged stale (see below) | sim 674 + sim mutants 44 + UVM 270 + UVM mutants 40 re-run 19:01-19:18 on the shared model; gate level 128/128; lint, formal, firmware results kept | lane U, 27 min |
| csun.edu | 2026-12-12 07:45 (`--collect` after the UVM scoreboard moved onto `fifo_model`) | **FAIL as reported, accepted** 1395/1397: every entry passes; only the same lint / formal stale flags | gate level 128/128, sim 674 + sim mutants 44, UVM 270 + UVM mutants 40 re-run 07:20-07:45 (lane V); lint, formal, firmware results kept | 25 min |
| csun.edu | 2026-12-12 08:44 (`--collect` after the `uvm_fifo.py` xsim include fix) | **FAIL as reported, accepted** 1395/1397: every entry passes; only the same lint / formal stale flags | UVM 270 + UVM mutants 40 re-run 08:34-08:44 on VCS (lane W; VCS command line unchanged); other results kept | 10 min |
| csun.edu | 2026-12-21 12:32 (version 1.0.0, csun queue item 13; lanes AS / AX / AW / BA, `--collect`) | **FAIL as reported** 1658/1662: only 4 VC Formal ECC jobs, inconclusive below the depth floor on a loaded host and not re-run (no design RTL change since their 2026-12-11 pass; user rule 2026-12-21, see Formal Verification Results) | everything re-run: sim 674 + sim mutants 44 (2026-12-21, benches start the clock at 30 ns), SpyGlass + Verilator + GHDL lint 402, UVM 270 + UVM mutants 40, VC Formal 54 (50 PASS, `--jobs 2 --resume`), formal mutants 11, firmware 167; ip_meta PARAMS PASS 235/235 (16 WARN, as 2026-12-15) | 2026-12-19 / 21 |

Report: `verification/regression/report_standard_host.md`. A step fails when its log is
missing, partial (fewer entries than its runner's lists give), contradicts its own verdict line,
or is older than any source file of that step. The first `--collect` on the Step 4–7 logs found
four such stale steps: sim and sim mutants older than the Step 5 RTL range checks, UVM mutants
(run 09:02) older than the 09:18 `fifo_uvm_pkg.sv` edit, formal older than a runner fix. The
full run refreshed all four with no change in result (1126/1126, 137 min). The run in the
table is the re-run after the D-F11 parameter rule changed `claude_fifo_sync`.

**2026-12-21: `work/` folders deleted (user, disk space).** The sim, sim-mutant, UVM and UVM-mutant logs and the DC netlists were in them, so `--collect` now gives 630/654 (lint, formal, formal mutants, firmware still read; synthesis `results.log` files kept). `report.md` and this README
hold the latest results; do not regenerate `report.md` with `--collect` until those steps are
re-run (it would record them as missing).

The 2026-12-11 19:18 collect (after the bench model moved into `design/behavioral/fifo_model.sv`)
reports two stale steps and no failed entry: lint (results 07:26, older than the 07:36 edit of
the shared `IP/common/verification/tools/verify_comp.py`) and formal (results 2026-12-10, older
than the `sim_fifo.py` include-path / docstring edit). Neither edit changes what those steps
check, so their results are kept without a re-run (user decisions 2026-12-11 for formal and
2026-12-12 for lint). The next full regression clears both flags.

## Firmware

One C99 driver for all four bus versions (they share the register map), in
`firmware/`: public API `include/fifo.h`, generated register definitions
`include/fifo_regs.h`, `include/platform.h` (a link to the common MMIO stub in
`IP/common/firmware/include/`; replace it for your MCU), driver `src/fifo.c`, private
accessors `src/fifo_access.h`, example `examples/fifo_example.c`, host unit test
`test/` (never shipped).

**Driver model.** `fifo_init(&dev, base)` checks `STD_ID` (type code `0x0010`, major
version) and that the `STD_ID` options agree with `CONFIG`, reads the build parameters into the
handle, and resets the instance (`STD_CTRL` 0, soft reset, `THRESH` = {0, `DEPTH`}, interrupts
and DMA off). Every other call takes the handle. The driver refuses, with a return code and no
bus access, what the hardware would turn into a register error or a silent flag: a push or pop
on a side the bus does not own (`FIFO_ERR_DIR`), a pop while `STATUS.EMPTY` = 1 or a push while
`FULL` = 1 (`FIFO_ERR_EMPTY` / `FIFO_ERR_FULL`), ECC or DMA calls on an instance without them,
and 32-bit calls on a 64-bit FIFO or the reverse (`FIFO_ERR_WIDTH`: `DATA` ignores byte
strobes). `fifo_read_buf` checks `STATUS.EMPTY` before every pop, because `LEVEL` counts
entries still on their way to the head; `fifo_write_buf` sizes its bursts from `LEVEL`
(native pops only add room).

**64-bit FIFOs.** One `DATA` access is one whole entry, so a `DATA_W` = 64 instance needs a
single 64-bit bus access per entry. A platform that can issue one defines `MMIO_READ64` /
`MMIO_WRITE64` next to the 32-bit macros; without them (the common `platform.h`)
`fifo_push64` / `fifo_pop64` / `fifo_peek64` return `FIFO_ERR_UNSUPPORTED` instead of
splitting an entry into two pushes.

### Build Targets

| Target | Toolchain | Flags | Output |
|---|---|---|---|
| ARM Cortex-M33 | `arm-none-eabi-gcc` | `-mcpu=cortex-m33 -mthumb -mfloat-abi=soft` | `firmware/lib/arm-cortex-m33/libfifo.a` |
| RISC-V 32 | `riscv-none-elf-gcc` (xPack) | `-march=rv32imac_zicsr -mabi=ilp32` | `firmware/lib/riscv32/libfifo.a` |

`bash firmware/build.sh [clean] [arm|riscv]` (toolchain files from
`IP/common/firmware/cmake/`; `-Wall -Wextra -Werror -pedantic`; a missing compiler is skipped
with a warning). The example binary is off by default (`-DFIFO_BUILD_EXAMPLE=ON` with a
board's startup file and linker script).

### Code Size

`libfifo.a`, `-O2` Release, 2026-12-08:

| Target | Compiler | .text | .data | .bss |
|---|---|---|---|---|
| ARM Cortex-M33 | arm-none-eabi-gcc 13.2.1 | 1456 B | 0 B | 0 B |
| RISC-V 32 | riscv-none-elf-gcc 15.2.0 | 1524 B | 0 B | 0 B |

### Verification

`python3 verification/tools/fw_fifo.py` (also the regression step `firmware`), results in
`verification/firmware/fw_results.log`. Standard host, 2026-12-08: **PASS 173/173**.

| Step | What | Result |
|---|---|---|
| host | `test/test_fifo.c` against `test/fifo_model.c`, a model of the register file (spec "Bus versions", implementation notes, `claude_std_regs.sv`: `BUS_SIDE` directions, prefetch lag of `STATUS.EMPTY` behind `LEVEL`, sticky W1C flags, `CLEAR` dropping an armed ECC injection, soft reset, IRQ sticky / level causes, `IRQ_SET` write-only, DMA, access errors); host gcc 13.3 with address and undefined-behaviour sanitizers | 116/116 checks |
| mutants | 47 deliberate bugs in `src/fifo.c` (checks removed, fields swapped, wrong encodings, missing waits, read-modify-writes that clobber), each must fail the host test | 47/47 killed |
| compile | driver and example with the real `platform.h`; driver with `MMIO_READ64` / `MMIO_WRITE64` defined | 3/3 |
| cross | `build.sh` per target (no warnings), header syntax check and example compile with each cross compiler | 6/6 |

The first mutation run left 2 alive: `ecc_counts_swapped` (the test had one corrected and one
uncorrectable error, so swapping the counters was invisible; now 2 and 1) and a mutant placed
after the check it was meant to disable (rewritten).

### API Summary

| Function | Description |
|---|---|
| `void fifo_write_reg(uintptr_t base, uint32_t offset, uint32_t value)` | Write a 32-bit value to a FIFO register (no checks). |
| `uint32_t fifo_read_reg(uintptr_t base, uint32_t offset)` | Read a 32-bit value from a FIFO register. |
| `int fifo_init(fifo_dev_t *dev, uintptr_t base)` | Identify the instance at base and bring it to its reset state. |
| `int fifo_soft_reset(const fifo_dev_t *dev)` | Soft reset: flush plus every status register cleared; configuration kept. |
| `int fifo_clear(const fifo_dev_t *dev)` | Flush the FIFO (CTRL.CLEAR); sticky STATUS flags are kept. |
| `int fifo_get_version(const fifo_dev_t *dev, uint32_t *major, uint32_t *minor, uint32_t *patch)` | Read the IP version from STD_VERSION. |
| `int fifo_push(const fifo_dev_t *dev, uint32_t value)` | Push one entry (32-bit FIFO). |
| `int fifo_pop(const fifo_dev_t *dev, uint32_t *value)` | Pop one entry (32-bit FIFO). |
| `int fifo_peek(const fifo_dev_t *dev, uint32_t *value)` | Read the head entry without popping it (32-bit FIFO). |
| `int fifo_push64(const fifo_dev_t *dev, uint64_t value)` | Push one entry (64-bit FIFO, one 64-bit access). |
| `int fifo_pop64(const fifo_dev_t *dev, uint64_t *value)` | Pop one entry (64-bit FIFO, one 64-bit access). |
| `int fifo_peek64(const fifo_dev_t *dev, uint64_t *value)` | Read the head entry without popping it (64-bit FIFO). |
| `int fifo_write_buf(const fifo_dev_t *dev, const uint32_t *buf, uint32_t n, uint32_t *done)` | Push up to n entries (32-bit FIFO), as many as there is room for. |
| `int fifo_read_buf(const fifo_dev_t *dev, uint32_t *buf, uint32_t n, uint32_t *done)` | Pop up to n entries (32-bit FIFO), as many as are readable. |
| `uint32_t fifo_level(const fifo_dev_t *dev)` | Fill level (LEVEL), including entries still on their way to the head. |
| `uint32_t fifo_status(const fifo_dev_t *dev)` | STATUS register (levels EMPTY / FULL / ALMOST_* and the sticky flags). |
| `int fifo_set_thresholds(const fifo_dev_t *dev, uint32_t ae, uint32_t af)` | Set the almost-empty / almost-full thresholds (THRESH). |
| `uint32_t fifo_get_flags(const fifo_dev_t *dev)` | Sticky STATUS flags (OVERFLOW, UNDERFLOW, ECC_CORR, ECC_UNCORR). |
| `int fifo_clear_flags(const fifo_dev_t *dev, uint32_t mask)` | Clear sticky STATUS flags (W1C). |
| `int fifo_irq_enable(const fifo_dev_t *dev, uint32_t mask)` | Enable interrupt causes (`IRQ_ENABLE` OR mask). |
| `int fifo_irq_disable(const fifo_dev_t *dev, uint32_t mask)` | Disable interrupt causes (`IRQ_ENABLE` AND NOT mask). |
| `uint32_t fifo_irq_pending(const fifo_dev_t *dev)` | Pending enabled causes (IRQ_STATUS AND IRQ_ENABLE): what drives irq_o. |
| `int fifo_irq_clear(const fifo_dev_t *dev, uint32_t mask)` | Acknowledge sticky causes (IRQ_STATUS W1C) and their IRQ_OVF bits. |
| `int fifo_irq_raise(const fifo_dev_t *dev, uint32_t mask)` | Raise sticky causes from software (IRQ_SET), e.g. to test the handler. |
| `uint32_t fifo_irq_overflow(const fifo_dev_t *dev)` | Interrupt overflow: sticky causes that fired again while still pending (IRQ_OVF). |
| `int fifo_ecc_inject(const fifo_dev_t *dev, uint32_t bits)` | Arm a 1-bit or 2-bit error on the next accepted push (CTRL.ECC_INJ1 / 2). |
| `int fifo_ecc_counts(const fifo_dev_t *dev, uint32_t *corr, uint32_t *uncorr)` | Read the saturating ECC counters (ECC_CNT). |
| `int fifo_ecc_clear_counts(const fifo_dev_t *dev)` | Clear both ECC counters (ECC_CNT, write 1s). |
| `int fifo_set_err_en(const fifo_dev_t *dev, int on)` | Enable or disable bus error responses for register access errors (STD_CTRL.ERR_EN). |
| `int fifo_set_dbg_freeze(const fifo_dev_t *dev, int on)` | Let dbg_freeze_i stop DATA pops (STD_CTRL.DBG_FREEZE_EN): while frozen a DATA read returns the head without popping. |
| `int fifo_take_reg_error(const fifo_dev_t *dev)` | Report and clear STD_STAT.REG_ERR (unmapped / read-only register, or DATA in a direction the bus does not own). |
| `int fifo_dma_config(const fifo_dev_t *dev, int tx_en, int rx_en, uint32_t burst, uint32_t tx_wm, uint32_t rx_wm)` | Configure the DMA requests (DMA_CTRL). |
| `int fifo_dma_take_errors(const fifo_dev_t *dev, uint32_t *err)` | Report and clear the DMA acknowledge errors (DMA_STAT, an ack with no request). |

Return codes: `FIFO_OK` 0; `FIFO_ERR_ARG`, `_ID`, `_EMPTY`, `_FULL`, `_DIR`, `_WIDTH`, `_NOECC`,
`_NODMA`, `_TIMEOUT`, `_UNSUPPORTED` (negative, `fifo.h`).

## Synthesis Results

Step 10, csun.edu, 2026-12-09. Netlist matrix (spec D-F12): `base` (RTL defaults: 32 bits,
`DEPTH` 16, flops), `opts` (`DATA_W` 64, APB 32; `DEPTH` 17, ECC, DMA), `push` (`BUS_SIDE` 1,
`FWFT` 1, `MEM_STYLE` 1, `DEPTH` 64, ECC), `sram` (`BUS_SIDE` 2, PDK SRAM macros, `DEPTH` 256,
ECC) x 4 buses x SV / VHDL = 32 netlists per PDK. 100 MHz, 40 % I/O budgets, clock gating
level 1 (`compile_ultra -gate_clock`, test enable = `scan_en_i | test_mode_i`). Details,
decisions and the bugs found: `synthesis/known_issues.md`.

| Flow | Runner | Result |
|---|---|---|
| Design Compiler (dft_drc, clock gating, input-to-output allow-list, timing) | `synthesis/run_vendor_synth.py --dc` | 128/128: SAED32, SAED14, SKY130 32/32 met; SAED90 4/32 met, 28 accepted known failures |
| PrimeTime STA (setup and hold; SKY130 at SS / TT / FF) | `synthesis/run_primetime_sta.py` | 192/192: every SAED32 / SAED14 / SKY130 corner 32/32, no violator (worst setup 0.00 ns, DC optimises to the 0.2 ns margin; worst hold +0.02 ns, SAED32); SAED90 28 accepted |
| Gate-level simulation (directed bench, SDF) | `synthesis/run_vendor_synth.py --gls` | 128/128 (2026-12-10): SAED32, SAED14, SKY130 32/32 PASS; SAED90 8/8 `base` PASS, 24 accepted known failures (`opts` / `push` / `sram`, which miss timing by 3 to 53 ns) |
| Vivado / Quartus (out of context) | `synthesis/run_vendor_synth.py --fpga` | **64/64 PASS** 2026-12-18 13:47 (standard host, `--jobs 1`, 28 min): Vivado 32/32, Quartus 32/32, 0 critical warnings on either tool; the 8 `sram` netlists put 9,984 bits (256 x 39) in M10K. Quartus reads the `sram` configuration with `TECH = 2` (ALTERA) and SV-2005 copies of the SV (see below); Vivado keeps `TECH = 0`. First run the same day: 60/64 (the 4 SV `sram` netlists failed in Quartus). `synthesis/fpga/results.log` |

**Quartus, SV `sram` configuration (fixed 2026-12-18).** The first `--fpga` run failed the 4
SV `sram` netlists in Quartus. Three causes, found one after the other on `fifo_sync_apb_sram`:
1. Quartus Lite cannot parse the sram SV macro sources (generate blocks outside
   `generate` regions, `genvar` in loop headers, error 10149); SV-2005 copies made by
   `quartus_sv.py` (then the sram IP's) fix this.
2. With `TECH = 0` (generic, as the FPGA matrix sets it) Quartus rejects
   `sram_macro_dp_generic.sv` (10028, multiple constant drivers on `mem`: both ports
   write it from their own clocked process). Vivado and the VHDL model are fine.
3. With `TECH = 2` (ALTERA) `sram_macro_dp_altera` fails with `COMMON_CLK = 1` (272006:
   `clock1` connected but unused with these parameters; 287078). The sram FPGA matrix
   only synthesizes `COMMON_CLK 0`, so this leaf path had not been elaborated before.

Fixes (user decision 2026-12-18): (3) in the sram RTL, SV and VHDL: `clock1` is tied to its
default with `COMMON_CLK = 1` (sram README; csun.edu re-verification queued). (1) and (2) in
the flow: `quartus_sv.py` moved to `IP/common/verification/tools/`, and
`verify_comp.fpga_flow` takes two optional component keys, `fpga_tool_params` and
`fpga_quartus_sv2005`; this IP's `run_vendor_synth.py` sets Quartus `TECH = 2` for
`MEM_STYLE 2` and the SV-2005 copies. The generic dual-port model is unchanged: Vivado
(`TECH = 0`) synthesizes it, Quartus does not accept it.

Design Compiler results per configuration (ranges over 4 buses x SV / VHDL; area in µm²;
every netlist in `synthesis/designcompiler/results.log`):

| PDK | Config | Cells | Flops | Area | Clock gates | Flops gated | WNS (ns) |
|---|---|---|---|---|---|---|---|
| SAED32 | base | 2,458-2,703 | 645-746 | 6,989-7,810 | 22-27 | 95-96 % | +0.09 .. +0.64 |
| SAED32 | opts | 4,469-7,471 | 1,081-1,999 | 12,834-22,188 | 33-37 | 95-97 % | 0.00 .. +0.27 |
| SAED32 | push | 9,956-10,227 | 2,921-3,021 | 29,939-30,776 | 80-84 | 99 % | +0.12 .. +0.30 |
| SAED32 | sram | 2,048-2,230 | 330-431 | 268,722-269,332 | 15-20 | 86-91 % | 0.00 .. +0.13 |
| SAED14 | base | 1,698-1,945 | 645-746 | 955-1,067 | 22-27 | 95-96 % | 0.00 |
| SAED14 | opts | 3,217-5,194 | 1,081-1,999 | 1,757-2,977 | 33-37 | 95-97 % | 0.00 |
| SAED14 | push | 6,598-6,786 | 2,921-3,021 | 4,082-4,189 | 80-84 | 99 % | 0.00 |
| SAED14 | sram | 1,584-1,780 | 329-430 | 104,762-104,854 | 15-20 | 87-91 % | 0.00 |
| SKY130 | base | 1,716-1,855 | 645-746 | 18,861-21,223 | 22-27 | 95-96 % | 0.00 |
| SKY130 | opts | 3,343-5,307 | 1,081-1,999 | 34,548-59,481 | 33-37 | 95-97 % | 0.00 |
| SKY130 | push | 6,675-6,867 | 2,921-3,021 | 80,782-83,070 | 80-84 | 99 % | 0.00 |
| SKY130 | sram | 2,017-2,184 | 330-430 | 1,033,152-1,035,449 | 16-20 | 90-91 % | 0.00 |
| SAED90 | base | 2,007-2,108 | 645-746 | 26,590-28,865 | 22-27 | 95-96 % | -1.07 .. 0.00 |
| SAED90 | opts | 4,396-6,690 | 1,081-1,999 | 54,047-90,299 | 33-37 | 95-97 % | -52.86 .. -35.83 |
| SAED90 | push | 8,595-9,596 | 2,921-3,021 | 127,889-137,662 | 80-84 | 99 % | -49.31 .. -31.07 |
| SAED90 | sram | 2,350-2,523 | 333-433 | 615,717-618,504 | 16-20 | 89-91 % | -3.77 .. -3.34 |

The `sram` area is almost all SRAM macros. `push` stores 64 entries in flops (`MEM_STYLE` 1
is flops in DC, no RAM inference), hence its size.

Findings:
- **SAED90 misses 100 MHz** on 28 of 32 netlists (wire-load model; worst -52.9 ns, `opts`
  write data -> storage). Accepted (user decision 2026-12-09), as for the timer and sram.
- **SKY130 input fanout** through the bus bridge (`PWDATA` feedthroughs) violated
  `max_fanout`; fixed with `set_fix_multiple_port_nets -feedthroughs`.
- **Gate level** found three timing causes and one bench limit, all fixed or handled
  (details in `known_issues.md`): a SAED32 flop model with no delay on DC's synchronous-clear
  case (fixed copy, `pdk_cell_models.py`); clock-gate skew that pre-CTS STA does not model
  (gate-level SDF zeroes the gate AND cells' delays, user decision "GLS clock = STA clock");
  the SKY130 SRAM model ignoring the SDF's read delay (`pdk_sram_models.py` now annotates it);
  and test mode, which is not functional in a clock-gated netlist without scan (the two
  bench checks that use it are skipped at gate level). SAED90 then still failed from reset
  everywhere: its wire-load model put up to 166 ns on the gated clock nets and 137 ns on the
  test-enable net, which STA does not time (both now zeroed in the gate-level SDF too), and
  the benches sampled outputs at 5 ns, earlier than the 6 ns the SDC allows (now a 6 ns
  sample point, `smp_ev`).

**Version 1.0.0 re-run (csun.edu, lanes AS / AW, 2026-12-19 / 21).** Design Compiler 127/128:
every result as Step 10 except `fifo_sync_apb_opts_vhdl` on SAED32, FAIL "dft_drc report
unreadable": DC could not start `tmax64` for `dft_drc` on the loaded host (TEST-1311; the
netlist meets timing, WNS +0.000 ns). Recorded as a tool failure, not re-run (user 2026-12-21;
`synthesis/known_issues.md`). PrimeTime 191/192: new FAIL `fifo_sync_axi4l_sram` at SKY130
ss_100C_1v60, setup -0.000 ns with 1 violator: accepted (user 2026-12-21, `known_failures`, `synthesis/known_issues.md`; KNOWN from the next STA run). Gate level 128/128
(2026-12-21, benches start the clock at 30 ns; SAED90 24 known as before).

## Power Analysis

Step 11, csun.edu, 2026-12-11: `synthesis/run_primepower.py --cg --jobs 3`, 130/130 PASS
(`synthesis/power/results.log`; 1 h). Re-run 2026-12-21 (version 1.0.0, 30 ns bench clock
start, lane BA): 131/131 PASS, 1 h; lane AW's run with `--no-dc` failed the 32 ungated runs
because their netlists (`work/power/nocg`) had been cleaned, so `--cg` without `--no-dc` is
the command to use after a cleanup. PrimePower Y-2026.03-SP1, averaged mode, at 100 MHz and
the typical corner (SAED90 typ, SAED32 tt 1.05 V 25 °C, SAED14 tt 0.8 V 25 °C, SKY130
tt 1.8 V 25 °C; SRAM macros at typical too), on the Step 10 netlists with DC's wire-load model.
Every run annotates ≥ 99.9 % of nets from the SAIF.

- **Active:** the Step 4 directed bench at gate level with SDF; a recorder bound into the
  bench (no bench change) writes the SAIF of `u_dut` from the end of the first reset to the
  end of the run.
- **Idle:** a bench generated from each netlist's ports: every input 0, reset, then 2000
  cycles recorded; `idle_o` is checked through the window (1 for `base` / `opts`, 0 for
  `push` / `sram`, spec "Clocks, resets, idle"). The floor a power manager removes by
  stopping the clock.
- **Clock gating off:** `base` and `opts` (SV, 4 buses) synthesized once more without
  `-gate_clock`, same stimulus: the saving of DC's level 1 gating.
- SAED90: 24 netlists SKIPPED (their gate-level runs are the accepted Step 10 timing
  failures, activity not valid), and 6 of the 8 ungated ones, which miss timing too.

Total power in mW, ranges over 4 buses x SV / VHDL (8 netlists per cell):

| PDK | Config | Active | Idle |
|---|---|---|---|
| SAED32 | base | 0.88-0.97 | 0.82-0.90 |
| SAED32 | opts | 1.60-2.76 | 1.48-2.58 |
| SAED32 | push | 3.79-3.87 | 3.50-3.61 |
| SAED32 | sram | 0.76-0.90 ¹ | 0.63-0.71 |
| SAED14 | base | 0.050-0.070 | 0.007-0.018 |
| SAED14 | opts | 0.095-0.177 | 0.014-0.025 |
| SAED14 | push | 0.144-0.192 | 0.019-0.029 |
| SAED14 | sram | 3.35-3.40 | 3.27-3.29 |
| SKY130 | base | 0.31-0.39 | 0.15-0.24 |
| SKY130 | opts | 0.58-0.80 | 0.30-0.37 |
| SKY130 | push | 0.76-0.89 | 0.36-0.44 |
| SKY130 | sram | 19.39-19.47 | 18.99-19.06 |
| SAED90 | base | 0.23-0.28 | 0.15-0.16 |

¹ `fifo_sync_ahb_sram` (active) not counted: the SAED32 SRAM liberty's negative input-pin
internal power makes the macro share negative (vendor data, the sram finding).

Clock-gating saving (total power, gated vs. ungated netlist, `base` and `opts`, SV):

| PDK | Netlists | Active | Idle |
|---|---|---|---|
| SAED32 | 8 | 45-49 % | 46-50 % |
| SAED14 | 8 | 57-71 % | 84-95 % |
| SKY130 | 8 | 86-92 % | 91-96 % |
| SAED90 | 2 (`base` AHB, WB) | 65-67 % | 63-76 % |

Findings:
- SAED32 is leakage-bound (0.85 of the 0.88 mW of `base`), so gating saves about half and
  idle is close to active. SAED14 and SKY130 are clock-bound: gated, the idle FIFO uses
  14-26 % (SAED14) and 45-62 % (SKY130) of its active power.
- With SRAM macros the macros dominate (SAED14 3.3 mW, SKY130 19 mW, idle or not): the macro
  liberties charge clock energy on every edge, selected or not (as in the sram IP,
  `IP/system/sram/synthesis/known_issues.md`); the FIFO's level 1 gating does not reach the
  macro clock. The `sram` configuration has `BUS_SIDE` 2, where `idle_o` stays 0 (the native
  port may be used at any time), so only the SoC, which knows the native side is quiet, can
  stop that clock.

## Known Limitations

- `PEEK` reads 0 with `BUS_SIDE` 1 and `FWFT` 0 (the core runs in standard-read mode).
- With a RAM / SRAM store or ECC, a `DATA` read right after a push can find the head not yet
  valid (returns 0, sets `UNDERFLOW`); software reads `DATA` only while `STATUS.EMPTY` = 0.
- The UVM benches check `idle_o` within windows, not exactly: the UVM scoreboard does not know
  in which cycle of a beat the bridge accessed the regfile. The directed benches check the
  exact 8-cycle window (same `fifo_model`, `chk_idle` on).
