# Claude_IP

A collection of production-quality digital IP blocks for FPGA and ASIC design.
Every IP is delivered in both **SystemVerilog** and **VHDL-2008**, with one
top-level per bus protocol (APB4, AHB-Lite, AXI4-Lite, Wishbone B4). Each IP is
verified, linted, synthesized and documented through the same flow.

Two tool flows are supported, and every script picks one from the host name:
- **Open-source / FPGA (standard hosts):** Icarus Verilog, Verilator, GHDL,
  ModelSim, Vivado (xsim, UVM and synthesis), Quartus, Yosys and SymbiYosys.
- **Commercial ASIC (`*.csun.edu` hosts):** Synopsys VCS, Cadence Xcelium,
  VC Formal, SpyGlass, VC LP, Design Compiler, PrimeTime and PrimePower. It
  targets the SAED90/32/14 and SkyWater SKY130 PDKs.

The [timer](IP/system/timer/) is the reference implementation: new IPs follow
its structure, scripts and documentation. The [sram](IP/system/sram/) is the
reference for memory IP, vendor macros, several synthesized configurations
and power intent (UPF). Shared components in [IP/common/](IP/common/) are verified
once, to the same depth as an IP (directed sims on every simulator, UVM, lint, formal,
FPGA and ASIC synthesis), and summarized by one regression report.

## Project Structure

```
Claude_IP/
├── IP/
│   ├── common/          Shared components (bus bridges, BFMs, formal checkers, test packages, tool libraries)
│   ├── interface/       Bus interconnect and interface IP
│   └── system/          System peripherals (timer, sram)
├── .agents/             Sub-agent workflow definitions (12-step IP development process), specs,
│                        plan, checklist, handoff (current state + csun.edu queue) and tool notes
├── CLAUDE.md            Entry point for Claude Code sessions (on csun.edu: run the queued re-runs first)
└── virtualenv/          Python virtual environment for PeakRDL, volare and tool scripts
```

Every IP has the same layout: `design/` (RTL in SV and VHDL, plus SystemRDL
where it has registers), `verification/`, `synthesis/`, `firmware/` (where it
has registers), `doc/` and a `README.md` with all results. Each IP's
`setup.sh` sets `CLAUDE_<IP>_PATH` and detects the host.

## IP Catalog

### System

| IP | Description | Protocols | Status |
|----|-------------|-----------|--------|
| [timer](IP/system/timer/) | Programmable 32-bit timer with prescaler, one-shot/free-running modes, interrupt, trigger output, restart and atomic snapshot | APB4, AHB-Lite, AXI4-Lite, WB | Complete (both flows); side-band retrofit 2026-12-16 (`irq_o`, `evt_underflow_o`, `idle_o`, DFT ports, standard register block): csun.edu re-verified (lane AG), open-source set re-run on csun.edu; ModelSim / xsim directed + UVM, Vivado and Quartus re-run on a standard host 2026-12-17 (PASS) |
| [sram](IP/system/sram/) | Configurable on-chip SRAM over vendor macros (SAED90/32/14, SKY130 OpenRAM, Xilinx XPM, Altera altsyncram, generic). Byte enables, power modes (RUN / light sleep / deep sleep / shutdown, per bank), SECDED ECC, March C- BIST, clear engine, optional second port with its own width and clock. Register port (`R_*`, standard block), `irq_o`, four events, `idle_o`, DFT bypass (side-band retrofit 2026-12-16) | APB4, AHB-Lite, AXI4-Lite, WB (single and dual port) | Steps 1-12 done; side-band retrofit re-verified on csun.edu 2026-12-17 (regression 2844/2844; lint, Yosys and Verilator 4/4 with the open-source tools); `sram.ip.yaml` PARAMS PASS; xsim re-run on a standard host 2026-12-17 (20/20 + 4 SKIP); Vivado / Quartus re-run on a standard host 2026-12-17 (24/24 each); `v1.0.0` tag pending |

### Interface

| IP | Description | Protocols | Status |
|----|-------------|-----------|--------|
| [bus_matrix](IP/interface/bus_matrix/) | Crossbar interconnect, 1–16 masters × 1–32 slaves. Base/mask address map with decode errors, per-slave round-robin or fixed-priority arbitration with grant lock, error propagation. Default config: CPU + DMA, 4-region map | APB4, AHB-Lite, AXI4-Lite, WB | Complete on the csun.edu flow; side-band retrofit 2026-12-17 (`idle_o`, DFT ports, parameter checks): csun.edu regression 123/123 (lane AL), open-source set re-run on csun.edu (lane AM); ModelSim / xsim (directed + UVM) re-run on a standard host 2026-12-18 (PASS, 113 checks per run); Vivado / Quartus 8/8 each 2026-12-18 |

### Shared components (IP/common)

| Component | Description | Status |
|----|-------------|--------|
| `claude_<proto>_mst_if` master adapters | memory bus (`mem_*`) -> APB4 / AHB-Lite / AXI4-Lite / WB master | csun.edu signed off (2026-11-28); standard host 420/420 incl. UVM and system test (2026-11-30) |
| `claude_<proto>_mem_if` memory adapters | APB4 / AHB-Lite / AXI4-Lite / WB slave -> memory bus | csun.edu signed off (re-verification queued); standard host 187/187 incl. UVM (2026-11-30) |
| `claude_skid_buffer` | 2-entry full-throughput claude stream register slice | csun.edu 118/118 (2026-11-29; bench re-run queued); standard host 118/118 incl. UVM (2026-11-30) |
| `claude_<proto>_if`, `claude_sync`, `claude_pulse_sync` | register bridges, CDC synchronizers | verified through the timer / sram / bus_matrix flows; Vivado and Quartus synthesis of every file checked 2026-11-29 |

Regression report of the shared components:
`IP/common/verification/regression/report_standard_host.md` — **2143/2143 PASS**, all seven
components (2026-12-18, `IP/common/verification/tools/regression_common.py`); csun.edu
`report.md` 2419/2419 (2026-12-12).

### Verification status (csun.edu flow)

The timer, sram and bus_matrix rows predate their side-band retrofits (2026-12-16 / 17); the
retrofit re-verification results are in each IP's README (top note) and the Catalog above.

| IP | Directed sim (VCS + Xcelium, SV + VHDL) | Lint (SpyGlass SV) | UVM | Formal (VC Formal) | DC + PrimeTime (4 PDKs) | Gate-level sim | Power |
|----|------|------|-----|------|------|------|------|
| timer | 16/16 PASS | PASS | 1/1 PASS on xsim (standard host; not run on csun.edu) | 8/8 PASS | SAED90 -0.40 ns accepted; others MET | SAED32/14, SKY130 PASS; SAED90 known fail | 12/16 (SAED90 skipped) |
| bus_matrix | 16/16 PASS (82 checks each) | PASS | 5/5 PASS on VCS, 100 % coverage | 10/10 PASS | SAED90 -0.56 ns accepted; others MET | 16/16 PASS | 16/16 |
| master adapters `claude_<proto>_mst_if` (common; 2026-11-28) | 152/152 PASS (4 protocols x 4 SV/VHDL pairings x widths / options); system test through bus_matrix 32/32 | 4/4 PASS (+ 18 parameter checks) | 120/120 on xsim (standard host); VCS run queued | 20/20 PASS; mutants 14/14 | 32 netlists MET; STA 48/48 at 6 targets (setup, hold, DRVs) | 32/32 PASS (SDF and zero delay) | — |
| `claude_skid_buffer` (common; 2026-11-29) | 25/25 PASS (VCS, Xcelium, VCS-MX; 5 parameter sets), coverage 100 % SV | 5/5 PASS (+ 7 parameter checks) | 50/50 on xsim (standard host); VCS run queued | 10/10 PASS; mutants 3/3 | 16 netlists MET; STA 24/24 | 16/16 PASS | — |
| sram | 80/80 PASS (4 buses x SV/VHDL x 5 technologies) | 24/24 PASS (20 lint + 4 CDC) | 1440/1440 PASS on VCS + Xcelium; mutants 9/9 | 26/26 PASS (bounded waivers) | 96 netlists; SAED32/14, SKY130 MET (STA at 6 targets); SAED90 -0.2 to -1.4 ns accepted | 24/24 PASS; SAED90 known fail | 36/36 (SAED90 skipped; SAED32 macro power not valid) |

### Verification status (standard-host flow)

| IP | Directed sim | Lint | UVM (xsim) | Firmware | FPGA / open-source synthesis | Regression |
|----|------|------|------|------|------|------|
| sram | Verilator 4/4 (SV, generic tech; `test_sideband` skipped, Verilator bug); Vivado xsim 20/20 (SV + VHDL tops, generic / Xilinx XPM / Altera altsyncram; 4 combinations xsim cannot run are skipped); 13 tests per run (2026-12-17 / 18) | Verilator 20/20, GHDL 49/49 configurations (2026-12-18) | — (VCS only) | 167/167 host checks, ARM Cortex-M33 and RISC-V cross builds | Vivado 24/24 (block RAM, 100 MHz met), Quartus 24/24 (M10K), Yosys 24/24 | 552/552 PASS (2026-12-18) |
| master adapters (common) | Icarus 19, Verilator 19, GHDL 19, xsim 76, ModelSim 76; system test 40 (xsim, ModelSim, Icarus, Verilator) | Verilator 4, GHDL 4, parameter checks 14 | 120/120; mutants 5/5 | — | Vivado 8, Quartus 8, Yosys 8 | IP/common report 2143/2143, all seven components (2026-12-18) |
| memory adapters (common) | Icarus 5, Verilator 5, xsim 10, ModelSim 10 | Verilator 4, GHDL 4 | 120/120 (shared bus master agent); mutants 5/5 | — | Vivado 8, Quartus 8, Yosys 8 | (same report) |
| `claude_skid_buffer` (common) | Icarus 5, Verilator 5, GHDL 5, xsim 10, ModelSim 10 (tests + vector pass) | Verilator 5, GHDL 5, parameter checks 6 | 50/50; mutants 3/3 | — | Vivado 2, Quartus 2, Yosys 10 | (same report) |

The timer and bus_matrix SV directed benches were re-run on Icarus, xsim and ModelSim
on 2026-11-30 (4/4 each) after a change to the shared bus BFMs. Full standard-host
regressions at the release versions, 2026-12-18/19: timer 118/118, sram 552/552, fifo
1311/1311 PASS; bus_matrix's was not re-run.

**csun.edu queue** ([.agents/handoff.md](.agents/handoff.md), "csun.edu: DO THESE FIRST"):
item 13 (queued 2026-12-18): release versions for the tags `timer-v1.0.0`, `sram-v2.0.0` and
`fifo-v1.0.0` (`STD_VERSION` changed in all three; full csun.edu regressions, DC and sram gate
level before tagging; the standard-host full runs passed 2026-12-19). Item 12 (queued 2026-12-18): SpyGlass, VC Formal and `--collect` for the sram
`sram_macro_dp_altera` `clock1` fix (standard-host half done). The IP/common csun.edu
regression passed 2419/2419 on 2026-12-12; after the 2026-12-18 `verify_comp.py` change and
the 2026-12-17 `mst_if` system-bench change, ecc, fifo_sync, if_err, std_regs and mst_if are
stale there until re-run (they passed again on the standard host, 2143/2143).
Since 2026-12-17 the OSS CAD Suite (Icarus, Verilator, GHDL, Yosys, SymbiYosys) also runs on
csun.edu (`IP/common/oss_cad_suite_csun.sh`, `CLAUDE_OSS_CSUN`, default 1); ModelSim, Vivado
and Quartus remain standard-host only.

The sram's formal (VC Formal) and UVM flows run only on csun.edu; they have
not been ported to open-source tools. The standard-host work changed only RTL that no csun.edu flow
elaborates (the Xilinx / Altera memory leaves) plus xsim-only bench code; see
the sram README for the list and the optional csun.edu re-runs.

See each IP's README for the details and `synthesis/known_issues.md` for the
accepted SAED90 violations. The sram also has power intent (UPF) for the PDKs
whose macros lack sleep pins, checked with VC LP (12/12 PASS). Its power
(PrimePower, typical corner, 100 MHz) is dominated by the SRAM macros' clock
energy: about 9-20 mW on SAED14 and 11-54 mW on SKY130 depending on the
configuration; SAED32's macro power cannot be estimated from its vendor
liberty (negative internal-power data), so only its logic power is reported.

## Shared Components

The [IP/common/](IP/common/) directory contains components shared by all IPs:

- **Bus bridges** (`design/rtl/verilog/`, `design/rtl/vhdl/`):
  `claude_<proto>_if` turns APB4, AHB-Lite, AXI4-Lite or Wishbone B4 into a
  simple register bus; `claude_<proto>_mem_if` turns it into a pipelined
  memory bus (request / grant / response, used by the sram);
  `claude_<proto>_mst_if` (master adapters, 2026-11-28) take requests on that
  memory bus and issue them as APB4, AHB-Lite, AXI4-Lite or Wishbone B4 master
  transfers, for initiators such as a DMA or a CPU (a slave adapter followed by
  a master adapter is a protocol bridge; spec `.agents/IP_SPEC_mem_bus.md`);
  `claude_sync` / `claude_pulse_sync` are clock-domain synchronizers.
- **Stream register slice** `claude_skid_buffer` (`design/rtl/`), spec
  `.agents/IP_SPEC_skid_buffer.md`.
- **BFM task libraries** (`verification/tasks/`): handshake-correct bus
  masters for directed tests, configurable address width and timeout, with an
  error flag (Verilator-safe: drives skewed with `` `CLAUDE_BFM_DRV ``); the claude
  stream source / sink BFM in SV (`tasks_stream.sv`) and VHDL
  (`claude_stream_bfm_pkg.vhd`).
- **UVM agents** (`verification/tasks/uvm/`): stream source / sink, `mem_*` initiator,
  bus master for APB4 / AHB-Lite (bursts, BUSY) / AXI4-Lite (transfers in flight) /
  Wishbone, and a bench-control interface; reusable by any IP.
- **Models** (`verification/models/`): `claude_mem_model`, a `mem_*` memory target with
  delays, an error range, rule checks and a backdoor.
- **Test packages** (`verification/tests/`): `ip_test_pkg` for SV and
  VHDL-2008.
- **Formal checkers** (`verification/formal/`):
  - `claude_<proto>_fv`, SVA protocol checkers usable on either side of a bus;
  - `claude_reg_fv`, a register read-back checker;
  - `claude_mem_fv`, `claude_mem_xfer_fv` and `claude_mst_xfer_fv`, the memory-bus
    checker and the end-to-end checkers of the slave and master adapters;
  - the VC Formal run script.
- **Python tool libraries** (`verification/tools/`):
  - `claude_vcf.py`, the VC Formal driver with waivers;
  - `ip_tool_base.py`, a shared environment and results helper;
  - `run_regression.py`;
  - `pdk_sram_models.py` / `pdk_cell_models.py`, corrected copies of vendor
    SRAM-macro and standard-cell simulation models (SAED14 / SKY130 macro
    model bugs, SKY130 gate-level read delay, SAED90 set/reset flip-flop
    priority); the vendor files are never edited;
  - `verify_mem_if.py`, the memory-adapter runner (simulation on every simulator, lint,
    UVM, VC Formal, FPGA);
  - `verify_mst_if.py`, the master-adapter runner (simulation on every
    simulator, system test through bus_matrix, UVM, lint, VC Formal, Design Compiler,
    PrimeTime, gate-level, FPGA); master-adapter synthesis scripts are in
    `synthesis/mst_if/`;
  - `verify_stream.py` (stream components) and `claude_stream_vec.py` (stream vector
    files);
  - `uvm_common.py`, the UVM runner of every shared component (xsim or VCS) with
    mutants; `regression_common.py`, the shared-component regression and report.
- **Library caches** (`synthesis/designcompiler/`):
  `build_sky130_libs.py` compiles SKY130's standard-cell and OpenRAM SRAM
  `.lib` files to `.db` with Library Compiler, for DC, PrimeTime and
  PrimePower; `build_saed32_sram_libs.py` builds a patched copy of the
  SAED32 low-power SRAM liberty (missing SD / LS / DS pins added; not
  committed, rebuilt on demand).
- **CMake toolchain files** (`firmware/cmake/`): ARM Cortex-M33 and RISC-V
  32-bit cross-compilation.

## Development Workflow

Each IP follows a 12-step sub-agent workflow defined in
[.agents/Claude_IP.md](.agents/Claude_IP.md). Shared `IP/common` components follow the
Common Components Rule there (same verification depth, no registers or firmware), and
[.agents/IP_PHASE_CHECKLIST.md](.agents/IP_PHASE_CHECKLIST.md) tracks both:

1. **setup**: directory tree, `setup.sh` (host detection), `cleanup.sh`,
   tool skeletons
2. **rdl**: SystemRDL register definitions and code generation (PeakRDL).
   Only for IPs with registers.
3. **rtl**: core logic and bus adapters in SV and VHDL-2008
4. **directed_tests**: testbenches on Icarus/Verilator/GHDL/ModelSim/xsim,
   or on VCS/Xcelium on csun.edu. Every SV bench must pass on the OSS CAD Suite Icarus
   and on Verilator (`directed_tests.md` lists the tool pitfalls).
5. **lint**: Verilator and GHDL, or SpyGlass on csun.edu. Zero un-waived
   findings.
6. **uvm**: UVM environment on Vivado xsim, or on VCS on csun.edu
7. **formal**: SymbiYosys BMC, or VC Formal unbounded proofs with shared
   protocol checkers (SV and VHDL)
8. **regression**: `run_regression.py` with full pass/fail reporting (directed,
   lint, UVM, formal). Synthesis starts only once it passes. Shared components:
   `regression_common.py` (required flows per host, stale-result guard).
9. **firmware**: C99 device driver (or, for the register-less sram, memory
   tests and side-band helpers), cross-compiled for ARM Cortex-M33 and RISC-V.
   Runs in parallel with Steps 3-8.
10. **synthesis**:
    - Yosys, Vivado (Zynq-7010) and Quartus (Cyclone V SE);
    - Design Compiler (SAED90/32/14, SKY130);
    - PrimeTime STA;
    - SDF gate-level simulation;
    - UPF power intent, checked with VC LP (IPs with power domains).
11. **power**: PrimePower analysis of the gate-level netlist with SAIF from
    gate-level simulation (csun.edu; one SAIF per netlist when a bench holds
    several, typical-corner cell and macro libraries)
12. **cleanup**: scrub artifacts, finalize docs, tag the release. Always the
    last step; re-run it if anything earlier changes afterwards.

## Tool Requirements

**Standard hosts**

| Tool | Purpose |
|------|---------|
| Icarus Verilog 13.0-devel (OSS CAD Suite) | SV directed simulation (the target version; `setup.sh` puts it first in PATH) |
| GHDL 3.0+ | VHDL-2008 directed simulation |
| Verilator 5.043 (OSS CAD Suite) | SV linting and SV directed simulation |
| Yosys 0.60 (slang and ghdl plugins) / SymbiYosys | Open-source synthesis and formal verification |
| ModelSim (Intel FPGA edition) 21.1 | Mixed-language simulation |
| Vivado 2023.2 | xsim directed (mixed SV/VHDL, Xilinx XPM) and UVM simulation (`xelab --O0`), Zynq-7010 synthesis |
| Quartus Prime Lite 23.1 | Cyclone V SE synthesis (SystemVerilog-2005 only; SV goes through generated copies); `altera_mf` simulation models for xsim |

**`*.csun.edu` hosts**

| Tool | Purpose |
|------|---------|
| Synopsys VCS Y-2026.03 | SV/VHDL directed simulation, UVM, gate-level simulation |
| Cadence Xcelium 25.03 | SV/VHDL directed simulation |
| Synopsys VC Formal Y-2026.03 | Formal property verification (SV and VHDL) |
| Synopsys SpyGlass Y-2026.03 | SV lint and CDC (VHDL-2008 lint is not available there) |
| Synopsys VC LP (VC Static) Y-2026.03 | Static UPF / low-power checks |
| Synopsys Design Compiler / Library Compiler | ASIC synthesis; SKY130 `.db` generation |
| Synopsys PrimeTime / PrimePower | Static timing analysis; power analysis |
| SAED90/32/14 and SKY130 PDKs | Standard-cell libraries (SKY130 via `volare`) |

**Both**

| Tool | Purpose |
|------|---------|
| arm-none-eabi-gcc | ARM Cortex-M33 firmware |
| riscv-none-elf-gcc | RISC-V 32-bit firmware |
| PeakRDL 2.0+ | SystemRDL register generation |
| Python 3.10+ | Tool scripts |

## License

[MIT License](LICENSE) -- Copyright (c) 2026 Phil Tracton
