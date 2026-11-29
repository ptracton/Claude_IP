# Claude_IP

A collection of production-quality digital IP blocks for FPGA and ASIC design.
Every IP is delivered in both **SystemVerilog** and **VHDL-2008**, with one
top-level per bus protocol (APB4, AHB-Lite, AXI4-Lite, Wishbone B4). Each IP is
verified, linted, synthesized and documented through the same flow.

Two tool flows are supported, and every script picks one from the host name:
- **Open-source / FPGA (standard hosts):** Icarus Verilog, GHDL, ModelSim,
  Verilator, Vivado (xsim and synthesis), Quartus, Yosys and SymbiYosys.
- **Commercial ASIC (`*.csun.edu` hosts):** Synopsys VCS, Cadence Xcelium,
  VC Formal, SpyGlass, VC LP, Design Compiler, PrimeTime and PrimePower. It
  targets the SAED90/32/14 and SkyWater SKY130 PDKs.

The [timer](IP/system/timer/) is the reference implementation: new IPs follow
its structure, scripts and documentation. The [sram](IP/system/sram/) is the
reference for memory IP, vendor macros, several synthesized configurations
and power intent (UPF).

## Project Structure

```
Claude_IP/
├── IP/
│   ├── common/          Shared components (bus bridges, BFMs, formal checkers, test packages, tool libraries)
│   ├── interface/       Bus interconnect and interface IP
│   └── system/          System peripherals (timer, sram)
├── .agents/             Sub-agent workflow definitions (12-step IP development process) and tool notes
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
| [timer](IP/system/timer/) | Programmable 32-bit timer with prescaler, one-shot/free-running modes, interrupt, trigger output, restart and atomic snapshot | APB4, AHB-Lite, AXI4-Lite, WB | Complete (both flows) |
| [sram](IP/system/sram/) | Configurable on-chip SRAM over vendor macros (SAED90/32/14, SKY130 OpenRAM, Xilinx XPM, Altera altsyncram, generic). Byte enables, power modes (RUN / light sleep / deep sleep / shutdown, per bank), SECDED ECC, March C- BIST, clear engine, optional second port with its own width and clock. Side-band control, no registers | APB4, AHB-Lite, AXI4-Lite, WB (single and dual port) | Steps 1-12 done (standard host: no open-source formal or UVM; cleanup done 2026-11-25, `v1.0.0` tag and csun.edu clean regression pending) |

### Interface

| IP | Description | Protocols | Status |
|----|-------------|-----------|--------|
| [bus_matrix](IP/interface/bus_matrix/) | Crossbar interconnect, 1–16 masters × 1–32 slaves. Base/mask address map with decode errors, per-slave round-robin or fixed-priority arbitration with grant lock, error propagation. Default config: CPU + DMA, 4-region map | APB4, AHB-Lite, AXI4-Lite, WB | Complete on the csun.edu flow; standard-host scripts ported, not yet re-run |

### Verification status (csun.edu flow)

| IP | Directed sim (VCS + Xcelium, SV + VHDL) | Lint (SpyGlass SV) | UVM | Formal (VC Formal) | DC + PrimeTime (4 PDKs) | Gate-level sim | Power |
|----|------|------|-----|------|------|------|------|
| timer | 16/16 PASS | PASS | 1/1 PASS on xsim (standard host; not run on csun.edu) | 8/8 PASS | SAED90 -0.40 ns accepted; others MET | SAED32/14, SKY130 PASS; SAED90 known fail | 12/16 (SAED90 skipped) |
| bus_matrix | 16/16 PASS (82 checks each) | PASS | 5/5 PASS on VCS, 100 % coverage | 10/10 PASS | SAED90 -0.56 ns accepted; others MET | 16/16 PASS | 16/16 |
| master adapters `claude_<proto>_mst_if` (common; 2026-11-28) | 152/152 PASS (4 protocols x 4 SV/VHDL pairings x widths / options) | 4/4 PASS (+ 18 parameter checks) | — | 20/20 PASS; mutants 14/14 | 32 netlists MET; STA 48/48 at 6 targets (setup, hold, DRVs) | 32/32 PASS (SDF and zero delay) | — |
| sram | 80/80 PASS (4 buses x SV/VHDL x 5 technologies) | 24/24 PASS (20 lint + 4 CDC) | 1440/1440 PASS on VCS + Xcelium; mutants 9/9 | 26/26 PASS (bounded waivers) | 96 netlists; SAED32/14, SKY130 MET (STA at 6 targets); SAED90 -0.2 to -1.4 ns accepted | 24/24 PASS; SAED90 known fail | 36/36 (SAED90 skipped; SAED32 macro power not valid) |

### Verification status (standard-host flow)

| IP | Directed sim | Lint | Firmware | FPGA / open-source synthesis | Regression |
|----|------|------|------|------|------|
| sram | Verilator 4/4 (SV, generic tech); Vivado xsim 20/20 (SV + VHDL tops, generic / Xilinx XPM / Altera altsyncram; 4 combinations xsim cannot run are skipped); 12 tests per run | Verilator 20/20, GHDL 40/40 configurations | 152/152 host checks, ARM Cortex-M33 and RISC-V cross builds | Vivado 24/24 (block RAM, 100 MHz met), Quartus 24/24 (M10K), Yosys 24/24 | 513/513 PASS (2026-11-25) |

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
- **BFM task libraries** (`verification/tasks/`): handshake-correct bus
  masters for directed tests, configurable address width and timeout, with an
  error flag.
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
  - `verify_mem_if.py`, the memory-adapter verification runner;
  - `verify_mst_if.py`, the master-adapter runner (simulation on every
    simulator, lint, VC Formal, Design Compiler, PrimeTime, gate-level, FPGA);
    master-adapter synthesis scripts are in `synthesis/mst_if/`.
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
[.agents/Claude_IP.md](.agents/Claude_IP.md):

1. **setup**: directory tree, `setup.sh` (host detection), `cleanup.sh`,
   tool skeletons
2. **rdl**: SystemRDL register definitions and code generation (PeakRDL).
   Only for IPs with registers.
3. **rtl**: core logic and bus adapters in SV and VHDL-2008
4. **directed_tests**: testbenches on Icarus/GHDL/ModelSim/Verilator/xsim,
   or on VCS/Xcelium on csun.edu
5. **lint**: Verilator and GHDL, or SpyGlass on csun.edu. Zero un-waived
   findings.
6. **uvm**: UVM environment on Vivado xsim, or on VCS on csun.edu
7. **formal**: SymbiYosys BMC, or VC Formal unbounded proofs with shared
   protocol checkers (SV and VHDL)
8. **regression**: `run_regression.py` with full pass/fail reporting (directed,
   lint, UVM, formal). Synthesis starts only once it passes.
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
| Icarus Verilog 11+ | SV directed simulation |
| GHDL 3.0+ | VHDL-2008 directed simulation |
| Verilator 5.043 (OSS CAD Suite) | SV linting and SV directed simulation |
| Yosys 0.60 (slang and ghdl plugins) / SymbiYosys | Open-source synthesis and formal verification |
| ModelSim ASE 21.1 | Mixed-language simulation (optional) |
| Vivado 2023.2 | xsim directed (mixed SV/VHDL, Xilinx XPM) and UVM simulation, Zynq-7010 synthesis |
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
