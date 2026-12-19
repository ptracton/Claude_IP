# Claude_IP — Top-Level Agent

## Mission

Generate world-class, high-quality, flexible, and reliable digital IP for FPGA and ASIC use.
Every IP block is delivered in **both SystemVerilog (SV) and VHDL-2008**, is fully verified,
linted, synthesized, and accompanied by firmware device-driver support and complete documentation.

---

## Reference Implementation (mandatory for all sub-agents)

`IP/system/timer/` is the **gold standard** for how an IP block is built. It has been
through every step below on both standard hosts and csun.edu (VCS/Xcelium, SpyGlass,
VC Formal, Design Compiler for SAED90/32/14 and SKY130, PrimeTime STA, post-synthesis
simulation, PrimePower).

**RULE — Build new IP from the timer.** Before generating any step's deliverables, read
the timer's equivalent files (scripts, testbenches, synthesis flow, `cleanup.sh`,
README layout) and follow them, applying the IP Name Substitution Rule below.

**RULE — Where a step file and the timer disagree, the timer wins.** The timer carries
fixes found by running the real tools that the step templates may not have caught up
with yet. When you find such a disagreement, update the step file in `.agents/` to match
the timer, in the same change.

Shared code still belongs in `IP/common/` (see the next section), not copied out of the
timer.

---

## Common Components Rule (mandatory for all sub-agents)

Reusable parts live in `IP/common/` and are shared across every IP project in this
repository. Using `IP/common/` enforces standardization and avoids duplicating code that
has already been written and verified.

**RULE — Check `IP/common/` before writing anything new.** Before creating any RTL
component, BFM task, SVA property template, Python tool utility, CMake module, or firmware
header, the sub-agent must first check whether an equivalent already exists in `IP/common/`.
If it does, use it directly — do not copy or rewrite it.

**RULE — Put reusable work in `IP/common/`, not in `IP/IP_NAME/`.** If a component
produced by a sub-agent would be useful to another IP project (bus BFMs, synchronizer
cells, Python base classes, `platform.h`, CMake modules, etc.) it must be placed in
`IP/common/` rather than inside the IP-specific directory. The IP-specific directory
contains only what is unique to that IP block.

**RULE — `IP_COMMON_PATH` is the canonical reference to `IP/common/`.** All scripts and
generated files must reference common components through the `IP_COMMON_PATH` environment
variable, never through a hardcoded path.

The `IP/common/` directory structure is:

```
IP/common/
├── design/
│   └── rtl/
│       ├── verilog/          # Shared SV bus-to-regfile bridges + primitives
│       │   ├── claude_apb_if.sv      # APB4   → regbus (wr_en/rd_en) bridge
│       │   ├── claude_ahb_if.sv      # AHB-Lite → regbus bridge
│       │   ├── claude_axi4l_if.sv    # AXI4-Lite → regbus bridge
│       │   ├── claude_wb_if.sv       # Wishbone B4 → regbus bridge
│       │   ├── claude_<proto>_mem_if.sv  # APB4/AHB-Lite/AXI4-Lite/WB → memory bus (mem_*)
│       │   ├── claude_<proto>_mst_if.sv  # memory bus (mem_*) → APB4/AHB-Lite/AXI4-Lite/WB master
│       │   ├── claude_sync.sv        # N-flop level synchronizer (CDC)
│       │   ├── claude_pulse_sync.sv  # toggle-based pulse synchronizer (CDC)
│       │   ├── claude_skid_buffer.sv # 2-entry full-throughput claude stream register slice
│       │   └── ...                   # reset synchronizers, etc.
│       └── vhdl/             # VHDL-2008 equivalents of every component in verilog/
│           ├── claude_apb_if.vhd
│           ├── claude_ahb_if.vhd
│           ├── claude_axi4l_if.vhd
│           ├── claude_wb_if.vhd
│           ├── claude_<proto>_mem_if.vhd
│           ├── claude_<proto>_mst_if.vhd
│           ├── claude_sync.vhd
│           ├── claude_pulse_sync.vhd
│           ├── claude_skid_buffer.vhd
│           └── ...
├── verification/
│   ├── tasks/            # Protocol BFM task libraries (one file per bus protocol)
│   │   ├── ahb_bfm.sv
│   │   ├── apb_bfm.sv
│   │   ├── axi4lite_bfm.sv
│   │   ├── wishbone_bfm.sv
│   │   ├── tasks_stream.sv          # claude stream source / sink BFM (SV, Icarus-safe)
│   │   ├── claude_stream_bfm_pkg.vhd # the same BFM in VHDL-2008 (bit-identical beats)
│   │   └── uvm/                     # shared UVM agents (the only place for SV interfaces):
│   │                                #  stream source / sink, mem_* initiator, bus master
│   │                                #  (APB / AHB / AXI4-Lite / WB), bench control
│   ├── mem_if/           # memory adapters: benches, UVM, formal
│   ├── regression/       # report.md (csun.edu) / report_standard_host.md (regression_common.py)
│   ├── mst_if/           # master adapters: benches, system test, UVM, formal, lint, waivers
│   ├── stream/           # claude stream components: benches, formal harnesses, lint, waivers
│   ├── tests/            # Generic test helper packages (shared by all IPs)
│   │   ├── ip_test_pkg.sv    # SV: check_eq, test_start, test_done
│   │   └── ip_test_pkg.vhd  # VHDL-2008: same helpers
│   ├── formal/           # Reusable formal checkers (VC Formal; see formal/README.md)
│   │   ├── claude_fv_defines.svh # assume/assert-by-role macros
│   │   ├── claude_apb_fv.sv      # APB4 protocol checker + transaction observer
│   │   ├── claude_ahb_fv.sv      # AHB-Lite protocol checker + transaction observer
│   │   ├── claude_axi4l_fv.sv    # AXI4-Lite protocol checker + transaction observer
│   │   ├── claude_wb_fv.sv       # Wishbone B4 protocol checker + transaction observer
│   │   ├── claude_reg_fv.sv      # protocol-neutral register read-back checker
│   │   ├── claude_stream_fv.sv   # claude stream handshake checker (source or sink role)
│   │   └── vcf/claude_vcf_fpv.tcl # generic VC Formal FPV run script
│   ├── dpi/              # DPI-C helpers for testbenches
│   │   └── claude_backdoor.c # claude_bd_get/put (VPI), claude_bd_vget/vput (VHPI): read / deposit by path
│   └── tools/            # Python base class and shared utilities for all tool scripts
│       ├── ip_tool_base.py
│       ├── claude_vcf.py     # VC Formal driver (jobs, report parsing, waivers)
│       ├── claude_stream_vec.py # claude stream vector files: read / write / compare
│       ├── verify_stream.py  # runner for the stream components (sim, coverage, lint, formal, DC)
│       ├── verify_mst_if.py  # runner for the master adapters (same flows + system test)
│       ├── verify_mem_if.py  # runner for the memory adapters (sim, formal, lint, FPGA)
│       ├── uvm_common.py     # UVM runner for every component (xsim / VCS) and UVM mutants
│       ├── regression_common.py # runs every component runner for this host -> regression/report*.md
│       ├── pdk_sram_models.py # vendor SRAM-macro simulation models, bugs fixed in copies
│       │                      #  (SAED14, SKY130; gate_level=True: SKY130 liberty read delay)
│       └── pdk_cell_models.py # vendor standard-cell models, bugs fixed in copies (SAED90 SSR flops)
├── synthesis/designcompiler/   # shared library caches for DC / PrimeTime / PrimePower
│   ├── build_sky130_libs.py       # SKY130 standard cells + OpenRAM SRAM .lib -> .db (sky130_lib/)
│   └── build_saed32_sram_libs.py  # patched SAED32-LP SRAM liberty (saed32_lib/, not committed)
├── firmware/
│   ├── include/          # platform.h MMIO stub, shared C types
│   └── cmake/            # Shared CMake toolchain files (used directly by all IPs)
│       ├── arm-cortex-m33.cmake  # ARM Cortex-M33 bare-metal cross-compilation
│       └── riscv32.cmake         # RISC-V 32-bit bare-metal cross-compilation
└── doc/                  # Shared documentation templates
```

**RULE — Every new `IP/common/` component is verified to the same depth as a full IP**
(user 2026-11-30), in `IP/common/verification/<group>/` with a `verify_<group>.py` runner:
- directed SV and pure-VHDL benches on Icarus, **Verilator**, GHDL, xsim and ModelSim
  (`--sim local`), every SV / VHDL pairing; VCS and Xcelium on csun.edu, with code coverage;
- **UVM** (`uvm.md`, "IP/common components"): shared agents from
  `verification/tasks/uvm/`, a reference-model scoreboard, a coverage gate and mutants
  (`--uvm`; xsim here, VCS on csun.edu);
- lint (Verilator, GHDL; SpyGlass on csun.edu) with out-of-range parameter checks;
- formal (VC Formal, csun.edu) with mutants;
- synthesis: Yosys, Vivado and Quartus (`--fpga`, both languages); Design Compiler,
  PrimeTime and gate-level simulation on csun.edu;
- a system test when the component only makes sense in a system (master adapters through
  `bus_matrix`, `--sys`).
Runners: a new component group describes itself in a `GROUP` dictionary and calls
`verification/tools/verify_comp.py` (the shared runner core: every flow above, the result
lines the regression reads; its docstring lists the keys). `verify_ecc.py`,
`verify_fifo.py` and `verify_if_err.py` work this way. Extend the core with optional keys
whose default keeps the old behaviour (as `incdirs` and `dc_in2out_ok` were added) rather
than writing a new runner.
Results go to the runner's `results.log` and the component README; the checklist
(`IP_PHASE_CHECKLIST.md`, Phase 0) tracks them per column. A new component also joins
`verification/tools/regression_common.py` (`COMPONENTS`: runner, flags and required flows
per host, source globs for the stale-result guard), whose report
(`verification/regression/report.md` on csun.edu, `report_standard_host.md` elsewhere) is
the sign-off summary of all shared components. No firmware, register
generation or per-IP `setup.sh`: shared components have none.

**Bus bridge components (`claude_*_if`)** are the canonical adapters between standard bus
protocols (APB4, AHB-Lite, AXI4-Lite, Wishbone B4) and the internal Claude IP register-file
bus (`wr_en / wr_addr / wr_data / wr_strb / rd_en / rd_addr / rd_data`). Every IP block that
acts as a bus slave instantiates one of these common bridges — never a per-IP copy. The bridge
modules have no IP-specific logic and are parameterized by `DATA_W` and `ADDR_W`.

**RULE — New IP blocks must instantiate `claude_*_if` from common, not write their own.**

**Error-capable bridges (`claude_<proto>_if_err`, spec `.agents/IP_SPEC_if_err.md`)** add two
inputs from the regfile, `wr_err` (valid with `wr_en`) and `rd_err` (valid with `rd_data`), and
return them as the protocol's error response (APB PSLVERR, AHB two-cycle ERROR, AXI SLVERR,
Wishbone ERR_O). The bridge does not decide what is an error; the regfile does. With both
inputs 0 the bridge is cycle-identical to `claude_<proto>_if`. New register IP uses these
(`rtl.md`); signed-off IP keeps `claude_<proto>_if`. Verified once in
`IP/common/verification/if_err/` (`verify_if_err.py`). That group has three things later work
can reuse: a regfile model with an address map (`if_err/tb/claude_regfile_model.{sv,vhd}`:
RW / RO / WO / unmapped words, `err_en`, sticky `reg_err`, X outside the valid cycles); the
old bridge run on the same bus and compared every cycle until the first error; and a formal
miter against the old bridge.

**Memory adapters (`claude_<proto>_mem_if`)** are the counterpart for memory-like IP (SRAM,
ROM, flash controllers). They connect the same four bus protocols to the Claude memory bus
(`mem_req/gnt/we/addr/be/wdata` → `mem_rvalid/rdata/err`). That bus supports a full-width byte
address, back-pressure on the grant and the response, error responses, AHB bursts and
HSIZE byte lanes, and serialized AXI4-Lite reads and writes. The spec is
`IP/common/design/rtl/mem_bus.md`, and the adapters are verified once, in
`IP/common/verification/mem_if/` (`verification/tools/verify_mem_if.py`). Memory IP must use
these adapters rather than the register bridges. Their AHB port has `HSIZE` and separate
`HREADY` (in) / `HREADYOUT` (out). Their AHB testbenches define `CLAUDE_BFM_AHB_HSIZE` before
including `tasks_ahb.sv`, which enables the BFM's sized-transfer and INCR4 burst tasks.

**Master adapters (`claude_<proto>_mst_if`)** run the memory bus the other way: an IP that
starts transactions (DMA, CPU, jtag2bus, uart2bus, VGA, NPU) issues `mem_*` requests, and
the adapter is their `mem_*` target and an APB4, AHB-Lite, AXI4-Lite or Wishbone B4
**master** on the bus (`bus_matrix`, a bridge, or a single slave). Spec:
`.agents/IP_SPEC_mem_bus.md`, "Initiator side" (rules 6–9, `mem_prot`, timing).
- One transfer at a time; every bus output registered. `mem_err` reports the bus error
  response (APB PSLVERR, AHB HRESP, AXI BRESP/RRESP[1], Wishbone ERR_I).
- Per protocol: AHB `HAS_HWSTRB` (0: a write whose byte enables are not a naturally aligned
  block answers `mem_err` without a bus access, rule 8) and `HAS_HNONSEC`; Wishbone classic
  cycles with RTY retried up to `MAX_RETRY` times; AXI4-Lite `DATA_W` 32 or 64.
- A slave adapter followed by a master adapter is a complete protocol bridge (4 + 4 adapters
  instead of 12 bridges).
**RULE — An IP that starts bus transactions instantiates `claude_<proto>_mst_if` from common;
it does not drive a bus protocol itself.** Verified once in `IP/common/verification/mst_if/`
(`verification/tools/verify_mst_if.py`): loopback benches against the signed-off slave
adapters and `claude_mem_model`, a system test through `bus_matrix` (`--sys`), UVM with the
shared `mem_*` initiator agent, formal with the protocol checkers in the master-checked
role.

**Stream register slice (`claude_skid_buffer`)** is the 2-entry, full-throughput register
slice of the claude stream (`.agents/IP_SPEC_stream.md`, component spec
`.agents/IP_SPEC_skid_buffer.md`). It is what a streaming block's `REG_IN = 1` / `REG_OUT = 1`
means: `s_data_tready`, `m_data_tvalid` and the payload come from flops, one beat per clock,
latency 1; `REG = 0` makes it wires. Absent optional signals (`UW = 0`, `IW = 0`,
`HAS_KEEP = 0`) keep a 1-bit port that is ignored (input) or 0 (output); every later stream
component follows that convention. Verified once in `IP/common/verification/stream/`
(`verification/tools/verify_stream.py`), with the shared stream BFMs (`tasks_stream.sv`,
`claude_stream_bfm_pkg.vhd`), checker (`claude_stream_fv.sv`) and vector tool
(`claude_stream_vec.py`), which the stream FIFO and format converter reuse.

**Clock-domain-crossing cells (`claude_sync`, `claude_pulse_sync`)** are the shared
synchronizers.
- `claude_sync` passes independent level bits through `STAGES` (default 2) flops on the
  destination clock, with a synchronous active-low reset to `RST_VAL`.
- `claude_pulse_sync` turns a one-cycle source pulse into a one-cycle destination pulse
  through a toggle flop and a `claude_sync`. Pulses closer together than about three
  destination cycles may merge.

**RULE — Every clock crossing goes through these cells.** Register the signal in its
source domain first, so no combinational logic feeds a synchronizer. Never select, gate
or derive a clock in RTL (`b_clk = sel ? clk_a : clk_b`, or VHDL `b_clk <= clk`). In VHDL
a clock assignment adds a delta cycle and races the flops on the copy against the
original. If two ports may share a clock, give each its own clock pin and document that
both must be driven from the same clock. The first user is the sram dual port
(`IP/system/sram/design/rtl/*/sram_cdc.*`).

**Backdoor access (`verification/dpi/claude_backdoor.c`)** reads or deposits any design
variable by hierarchical path through VPI, the way UVM's `uvm_hdl_deposit` does. Values are
binary strings, MSB first. Use it to preload, peek and poke memory arrays.
- VHDL objects (a VHDL DUT under an SV bench): VPI finds but cannot read them. Use
  `claude_bd_vget` / `claude_bd_vput` (VHPI, `vhpiLogicVecVal`), compiled with
  `-DCLAUDE_BD_VHPI` (VCS: also `-DCLAUDE_BD_VHPI_ROOTS`, paths resolved below VHDL root
  instances). Paths use VHDL syntax: `tb.u_x.gen_bank(1).u_leaf.mem(5)`. On VCS a deposit
  is visible from the next delta: wait `#0` and re-read before the next backdoor access.
- **Do not use `$deposit`.** VCS rejects it at compile time (ICPD, illegal combination of
  drivers) on any variable written in `always_ff`, and no option downgrades it. Xcelium
  accepts it, but the testbench must run on both.
- Compile flags: VCS `-debug_access+r+w` plus the `.c` file; Xcelium `-access +rw` plus the
  `.c` file.
- Untested on Questa. Icarus has no DPI-C, so backdoor tests must be skipped there. Vivado
  xsim has no VPI: the sram bench compiles with `+define+TB_NO_BACKDOOR` there and logs the
  backdoor checks SKIPPED (2026-11-25). Verilator needs the target arrays public (`.vlt`).
- First user: the sram ECC test (`IP/system/sram/verification/tests/test_ecc.sv`).

`IP_COMMON_PATH` is set by `setup.sh` and points to this directory.

---

## SystemVerilog Interface Prohibition (mandatory for all sub-agents)

**RULE — Do NOT use SystemVerilog `interface` constructs in directed-test files.**

Icarus Verilog does not support SV `interface` blocks. Since Icarus is a required
simulator for all directed tests, `interface` is forbidden in every RTL source file,
every directed-test testbench, and every BFM task library.

All inter-module connections — including the internal register-access bus between
`IP_NAME_<proto>_if`, `IP_NAME_regfile`, and `IP_NAME_core` — must be expressed as
explicit individual `input` / `output` ports on every module boundary.

**UVM exception**: UVM runs exclusively on Vivado xsim, which fully supports SV
interfaces. `virtual interface` is the standard UVM VIF mechanism and is **permitted**
inside `verification/tasks/uvm/`. It must not appear outside that directory.

Any use of `interface` / `modport` / `virtual interface` outside `verification/tasks/uvm/`
is a quality-gate failure and must be rewritten before the step can be marked complete.

---

## IP Name Substitution Rule (mandatory for all sub-agents)

Throughout these agent documents the string `IP_NAME` is used as a placeholder only.

**RULE — Every sub-agent must replace every occurrence of `IP_NAME` with the actual name
of the IP block being developed before generating any file, directory, variable, function,
module, entity, or string literal.**

This substitution applies without exception to:

- Directory and file names (`gpio/`, `generate_gpio.py`, `gpio_regfile.sv`, etc.)
- Shell variable names (`CLAUDE_GPIO_PATH`, `GPIO_DESIGN_PATH`, etc.)
- Python variable names and string literals
- RTL module and entity names (`gpio`, `gpio_ahb`, `gpio_reg_pkg`, etc.)
- C function and macro names (`gpio_init()`, `GPIO_REG_CTRL_OFFSET`, etc.)
- Comments, print statements, log messages, and documentation

No generated file may contain the literal string `IP_NAME`. If it does, the sub-agent has
failed to perform the substitution and must correct all occurrences before proceeding.

---

## Environment Variable Rules (mandatory for all sub-agents)

Every IP block uses a dedicated environment variable `CLAUDE_<IP_NAME>_PATH` (e.g., for an IP
named `uart` the variable is `CLAUDE_UART_PATH`). This variable holds the absolute path to the
`IP_NAME/` directory — the directory containing `setup.sh`. It is set by `setup.sh` and is the
canonical root for all path references inside every script and tool.

**RULE — Use `CLAUDE_<IP_NAME>_PATH` for all paths.** No script, tool, or generated file may
use a hardcoded absolute path to refer to anything inside the IP directory. All paths are
derived from `CLAUDE_<IP_NAME>_PATH`.

**RULE — All scripts must guard on `CLAUDE_<IP_NAME>_PATH`.** Every shell script and Python
tool must check at startup that `CLAUDE_<IP_NAME>_PATH` is set and non-empty. If it is not
set the script must print a clear error and exit non-zero. It must **not** proceed.

Shell script guard (place immediately after the shebang):
```bash
if [ -z "${CLAUDE_IP_NAME_PATH}" ]; then
    echo "ERROR: CLAUDE_IP_NAME_PATH is not set."
    echo "       Please run:  source IP_NAME/setup.sh"
    exit 1
fi
```

Python script guard (place at the top of `main()`):
```python
import os, sys
IP_NAME_PATH = os.environ.get("CLAUDE_IP_NAME_PATH")
if not IP_NAME_PATH:
    print("ERROR: CLAUDE_IP_NAME_PATH is not set.")
    print("       Please run:  source IP_NAME/setup.sh")
    sys.exit(1)
```

---

## Tools With Each Step Rule (mandatory for all sub-agents)

**RULE (user, 2026-10-18) — Each step's tools and infrastructure are built in that step.**
Runner scripts (`verification/tools/sim_<ip>.py` and the other step runners), regression
hooks and results logs must be written in the step that needs them. They cannot wait for a
later step.
- Every reported result must come from the IP's own runner, never from scratch or
  scratchpad scripts or hand-typed tool commands.
- A step is not complete while its runner is a skeleton.
- When a runner gains a capability (more protocols, technologies, coverage), extend it in
  the same piece of work.

Why: in sram Step 4 a new bench was run from a scratch script while `sim_sram.py` was still
the Step 1 skeleton, so the user could not reproduce the reported results.

---

## Signed-Off Code Rule (mandatory for all sub-agents)

**RULE (user, 2026-11-25) — On a standard host, avoid changes that force a re-run on
csun.edu.** VCS, Xcelium, VC Formal, SpyGlass, Design Compiler and PrimeTime exist only on
csun.edu, and re-running their matrices takes hours on another machine. When a free tool
on the standard host needs something:
- put waivers in tool configuration files (e.g. a Verilator `.vlt`), not RTL pragmas;
- put tool quirks in runner scripts or generated copies (e.g. Quartus SV-2005 copies made by
  `IP/common/verification/tools/quartus_sv.py`);
- put simulator-only bench code under that simulator's `ifdef` (e.g. `XILINX_SIMULATOR`);
- edit RTL only where no csun.edu flow elaborates it (the XILINX / ALTERA leaves).
List every change to shared RTL or bench code in the README / handoff and say whether a
csun.edu re-run is recommended. First applied: sram plan §20.

---

## Design-for-Test Rule (mandatory for all sub-agents)

**RULE (user, 2026-11-26) — Every IP is scan-ready.** Synthesizing any SoC built from
this library must give scan flops, scan chains and a JTAG / boundary-scan chain with no
change to any IP's RTL. Full background: `.agents/IP_PLAN.md` §3.9 (decision D7).

**Scope.** The rule applies to every new IP from its first RTL (Step 3). The timer, sram
and bus_matrix predate it and do not have the ports yet. They are retrofitted in a
planned revision that includes the csun.edu re-runs; do not retrofit them as a side
effect of other work (Signed-Off Code Rule). **This is an exception to "the timer wins":
for DFT ports and rules, this section and `rtl.md` §4c win over the timer.**

**Ports, on every top-level of every IP (every protocol variant, SV and VHDL):**

| Port | Dir | Width | Meaning |
|---|---|---|---|
| `test_mode_i` | in | 1 | 1 = chip in scan / ATPG test mode; static for the whole test |
| `scan_en_i` | in | 1 | 1 = scan shift, 0 = capture; only meaningful while `test_mode_i` = 1 |

- Active high, and not affected by the reset-polarity parameter.
- Tied to 0 in functional use, on FPGA, and in every directed and UVM testbench, unless a
  test is specifically about DFT behavior. Synthesis then removes the logic.
- Scan-chain data ports (`scan_in` / `scan_out`) are **not** RTL ports. DFT Compiler creates
  and stitches them at SoC level.
- An IP with no clock cell, internal reset, self-timed logic, memory or secret (most simple
  peripherals) still has both ports, so the SoC generator can wire every IP the same way
  and the port list never changes when such logic is added later. Consume them with the
  style guide's unused-signal idiom (SV `logic unused_test; assign unused_test = ^{test_mode_i, scan_en_i};`,
  the VHDL equivalent), and give the waiver its standard class (DFT0) in `waivers.md`.

**The seven RTL rules:**

1. **Clocks are controllable from the test clock.** Clock logic exists only inside the
   shared `claude_clk_*` cells (the clock-crossing rule above already forbids it elsewhere).
   In test mode, clock gates are forced on (`TE = scan_en_i | test_mode_i`), clock muxes
   select the test clock and dividers bypass to their source clock.
2. **Resets are controllable in test mode.** Any reset generated inside the chip (watchdog,
   soft-reset bits, debug `ndmreset`, reset-synchronizer outputs) is forced inactive, or
   replaced by the top-level reset pin, while `test_mode_i` = 1.
3. **No combinational loops, no latches outside the clock-gate cells, and no flops clocked
   by data signals.**
4. **Self-timed logic stops in test mode** (TRNG ring oscillators, any other oscillator).
5. **Memories are tested by MBIST, not scan.** In test mode, memory macros and inferred RAMs
   get a bypass or observation flops (`test_mode_i`) so the logic around them stays
   ATPG-testable.
6. **CDC synchronizers stay ordinary flops** and are scanned like the rest (`claude_sync`,
   `claude_pulse_sync` need no change). During shift every clock is the test clock.
7. **Scan must not leak secrets.** Key registers (key store, AES key and state, HMAC key)
   are cleared when `test_mode_i` rises. The lifecycle controller can forbid test mode in
   production.

Every deviation is a documented exception at the line where it occurs (Coding Standards,
"no undocumented deviations") and is listed in the IP's README under Known Limitations.

**How it is checked:** `rtl.md` §4c (design and quality gate), `lint.md` (DFT checks),
`synthesis.md` (Design Compiler `dft_drc` per IP; functional STA with the test ports held
at 0), and at SoC level the scan insertion and ATPG flow in `.agents/IP_PLAN.md` §3.9.

---

## Documentation Location Rule (mandatory for all sub-agents, user 2026-11-27)

- **Interface specifications** (shared by many IPs: buses, streams, events, side-band, TAP,
  formats, reset, metadata, SoC YAML) live in **`.agents/IP_SPEC_<name>.md`**, permanently.
  This includes the shipped memory-bus spec, `.agents/IP_SPEC_mem_bus.md`.
- **The requirements and documentation of one IP block stay with that block**, as for the timer,
  sram and bus_matrix: `IP/<category>/<ip>/README.md` (overview, architecture, results,
  known limitations, progressively filled by each sub-agent) and `IP/<category>/<ip>/doc/spec.md`
  (the IP's requirements and functional specification, written in Step 1 / setup), plus the
  generated register documentation in `doc/` and `<ip>.ip.yaml` at the IP root.
- Whenever an interface spec says "the IP spec", "the block's spec" or "documented in its spec",
  it means that IP's `doc/spec.md` (and its README where the README template has a section for
  it).
- An IP's `doc/spec.md` cites the interface specs it implements, with their versions, and never
  copies their rules.
- The catalog entries in `.agents/IP_PLAN.md` (§6–§12) are the starting requirements of each
  planned IP; when the IP's Step 1 starts, they are moved into its `doc/spec.md`, and the plan
  entry is shortened to a one-line summary with a link.

## Coding Standards (mandatory for all sub-agents)

All generated RTL and testbench code **must** conform to the project coding style guides:

- `.agents/VerilogCodingStyle.md` — lowRISC Comportable style for SystemVerilog
- `.agents/VHDL2008CodingStyle.md` — IEEE 1076-2008 VHDL style

**RULE — Read before writing.** Sub-agents must read both style guides in full before
generating any SystemVerilog or VHDL-2008 code. There are no exceptions.

**RULE — The coding style documents are immutable.** They must never be edited, summarized,
paraphrased, or overridden. If a rule in a style guide conflicts with any other instruction,
the style guide takes precedence for all matters of code formatting and structure.

**RULE — No undocumented deviations.** If a tool constraint, language limitation, or
synthesis requirement makes strict compliance impossible, the deviation must be documented
with an inline comment at the exact line where it occurs, stating the reason. Deviations
are the exception, not the rule.

---

## Design Principles

- **Dual-language parity**: Every module, package, and testbench component is written in both SV
  and VHDL-2008. Functionality must be bit-for-bit identical across both implementations.
- **Parameterization**: Data width, address width, and bus protocol parameters are always generic/
  parameter-driven. No hardcoded widths.
- **Reset policy**: Synchronous active-low reset unless the target technology explicitly requires
  otherwise. Reset polarity is a top-level parameter.
- **Clock domain hygiene**: Each clock domain is explicit. CDC crossings use verified synchronizer
  cells only. No implicit multi-cycle paths.
- **Bus-protocol agnosticism**: Core logic is decoupled from bus wrappers. Bus interfaces are thin
  adapter layers that terminate at a simple register-file interface.
- **Lint-clean from day one**: Code must pass the linter (Step 5) before a PR is merged. Never
  defer lint fixes.
- **Simulation-synthesis equivalence**: Constructs that simulate differently from how they
  synthesize are forbidden in RTL files (only allowed in `verification/`).

---

## Repository Layout (canonical — established by Step 1)

Each IP block lives as a peer of `common/` inside the `IP/` directory. The layout below
shows both the shared common tree and a single IP block tree.

```
IP/
├── common/                                 # Shared components — see Common Components Rule
│   ├── rtl/verilog/                        # Shared SV primitives
│   ├── rtl/vhdl/                           # Shared VHDL-2008 primitives
│   ├── verification/tasks/                 # Protocol BFM task libraries
│   ├── verification/formal/                # Reusable formal checkers + VC Formal run script
│   ├── verification/tools/                 # Python base class (ip_tool_base.py), claude_vcf.py
│   ├── firmware/include/                   # platform.h and shared C types
│   ├── firmware/cmake/                     # Shared CMake modules
│   └── doc/                                # Shared documentation templates
│
└── IP_NAME/
├── README.md                               # Top-level documentation (progressively filled by each sub-agent)
├── IP_NAME.ip.yaml                         # Machine-readable IP metadata (.agents/IP_SPEC_ip_meta.md)
├── cleanup.sh                              # Removes all build/sim artifacts
├── setup.sh                                # Exports environment variables and tool paths
├── design/
│   ├── behavioral/                         # Behavioral / reference models
│   ├── rtl/
│   │   ├── verilog/                        # SystemVerilog RTL sources + bus adapters
│   │   └── vhdl/                           # VHDL-2008 RTL sources + bus adapters
│   └── systemrdl/
│       ├── IP_NAME.rdl                     # SystemRDL 2.0 source (single source of truth)
│       └── tools/
│           └── generate_IP_NAME.py         # Drives PeakRDL to generate all outputs
├── doc/                                    # Specifications, architecture, and generated docs
├── firmware/
│   ├── build/                              # Compiled output (gitignored)
│   ├── build.sh                            # Invokes CMake (toolchain files from IP/common)
│   ├── examples/                           # Usage example programs
│   ├── include/                            # Public C headers (driver API + generated regs)
│   ├── lib/                                # Built static library output
│   ├── obj/                                # Intermediate object files (gitignored)
│   └── src/                                # Driver implementation sources
├── synthesis/
│   ├── quartus/                            # Quartus Prime synthesis scripts and reports
│   ├── vivado/                             # Vivado synthesis scripts and reports
│   ├── yosys/                              # Yosys synthesis scripts and reports
│   ├── designcompiler/                     # Design Compiler scripts, reports, netlists (csun.edu only)
│   ├── primetime/                          # PrimeTime STA script and reports (csun.edu only)
│   └── known_issues.md                     # Documented synthesis warnings/findings (any host)
│   (design/upf/IP_NAME_<pdk>.upf           # power intent, IPs with power domains; checked by
│                                           #  verification/tools/lp_IP_NAME.py with VC LP)
└── verification/
    ├── formal/                             # SymbiYosys formal scripts and results
    │   └── vcf/                            # VC Formal checkers, bind modules, waivers, results
    ├── lint/                               # Lint results and waiver files
    ├── modelsim/                           # ModelSim GUI .do scripts (compile+sim and wave)
    │   ├── tb_IP_NAME_<proto>.do           # Compile + vsim + run (one per bus protocol)
    │   └── tb_IP_NAME_<proto>_wave.do      # Wave config only, loadable independently
    ├── regression/                         # Regression reports
    ├── tasks/                              # Reusable simulation task libraries
    ├── testbench/
    │   └── testbench.sv                    # Top-level simulation testbench
    ├── tests/                              # Individual directed and UVM test cases
    ├── tools/
    │   ├── formal_IP_NAME.py               # Formal verification runner (SymbiYosys / VC Formal)
    │   ├── lint_IP_NAME.py                 # Lint runner
    │   ├── run_regression.py               # Regression runner and reporter
    │   ├── sim_IP_NAME.py                  # Simulation runner (Icarus/GHDL/ModelSim)
    │   └── uvm_IP_NAME.py                  # UVM runner (Vivado xsim)
    ├── vivado/                             # Vivado xsim GUI projects (one per bus protocol)
    │   ├── create_project_<proto>.tcl      # Creates .xpr targeting xc7z010clg400-1
    │   ├── wave_<proto>.tcl                # xsim waveform config (auto-sourced at sim start)
    │   └── work/                           # Generated project files (gitignored)
    └── work/                               # Icarus/GHDL/ModelSim working dirs (gitignored)
```

---

## Sub-Agents

Each step is defined in its own file under `.agents/`. Sub-agents communicate via files in the
repository — never via in-memory state. Each sub-agent must verify that all prior-step
deliverables exist before starting work.

| Step | Agent File | Description |
|------|-----------|-------------|
| 1  | [.agents/setup.md](.agents/setup.md) | Directory structure and environment setup |
| 2  | [.agents/rdl.md](.agents/rdl.md) | SystemRDL register definitions and code generation |
| 3  | [.agents/rtl.md](.agents/rtl.md) | RTL design and bus-interface adapters |
| 4  | [.agents/directed_tests.md](.agents/directed_tests.md) | Directed simulation tests |
| 5  | [.agents/lint.md](.agents/lint.md) | RTL linting |
| 6  | [.agents/uvm.md](.agents/uvm.md) | UVM verification environment |
| 7  | [.agents/formal.md](.agents/formal.md) | Formal verification via SymbiYosys and Synopsys VC Formal |
| 8  | [.agents/regression.md](.agents/regression.md) | Regression harness and reporting |
| 9  | [.agents/firmware.md](.agents/firmware.md) | C99 device driver library (runs in parallel with Steps 3–8); register-less IPs: memory tests + hook-based side-band helpers, host unit tests + mutants (`fw_<ip>.py`) |
| 10 | [.agents/synthesis.md](.agents/synthesis.md) | Synthesis via Yosys, Vivado, Quartus; Design Compiler + PrimeTime + gate-level simulation on csun.edu; UPF + VC LP for IPs with power domains |
| 11 | [.agents/power.md](.agents/power.md) | Post-synthesis power analysis via PrimePower (PTPX) |
| 12 | [.agents/cleanup.md](.agents/cleanup.md) | Final cleanup, documentation, and release tag — **always last** |

**RULE — Cleanup (Step 12) is always the last thing done.** No other step runs after it.
If any earlier step is re-run or changed after cleanup (a fix, a new technology, a csun.edu
re-run), cleanup must be run again before the IP is considered released.

---

## Power Analysis (Step 11 — csun.edu only)

Power analysis runs **after synthesis (Step 10)** and uses the gate-level netlist and SDF
produced by Synopsys Design Compiler. It is an optional but important step for ASIC
tape-out readiness and design optimization.

### When to run

Run power analysis when:
- Synthesis (Step 10) has completed and DC netlists exist under
  `synthesis/designcompiler/netlists/<pdk>/`
- The design targets an ASIC PDK (SAED90, SAED32, SAED14, or SKY130)
- Power consumption is a design concern or a specification requirement
- Identifying power hotspots to guide RTL optimization

Do **not** run power analysis:
- Before synthesis is complete (no netlist exists)
- For FPGA targets (Vivado/Quartus) — power estimation is handled by those tools natively
- On a host other than csun.edu (requires `pt_shell` and the SAED or SKY130 liberty `.db` files)

### How to run

```bash
source setup.sh
cd verification/tools

# All PDKs, all protocols
python sim_IP_NAME.py --power

# Specific PDK and protocol
python sim_IP_NAME.py --power --pdk saed90 --proto apb
python sim_IP_NAME.py --power --pdk saed32 --proto all
```

`--power` automatically implies `--postsyn` — the gate-level simulation runs first to
capture switching activity, then PrimePower analyses power from the resulting waveform.

### What it produces

The flow for each `(proto, pdk)` pair:

1. **Gate-level simulation** — VCS compiles and runs the SV testbench with the DC netlist
   and SDF back-annotation, producing `vcdplus.vpd`
2. **SAIF generation** — `vcd2saif -instance tb_IP_NAME_{proto}/u_dut` converts the VPD
   to a switching-activity file scoped to the DUT instance
3. **PTPX analysis** — `pt_shell` reads the liberty DB, netlist, SDC (for the clock) and
   SAIF (`read_saif -strip_path tb_IP_NAME_{proto}/u_dut`), runs `update_power`, and
   generates the reports below

If the gate-level simulation in step 1 does not pass, power analysis is **skipped**
(`SKIP` in the summary): activity from a failing, X-filled simulation produces
plausible-looking but meaningless power numbers.

`vcd2saif` and `pt_shell` both exit 0 on errors, so pass/fail is judged by the
SAIF file existing, `pt_shell.log` having no `Error:` lines (other than the
harmless startup PT-063), and every report being non-empty.

**Variant for IPs whose gate-level bench holds several netlists (sram):** VCS writes
one backward SAIF per netlist instance (`+saif`, `$set_toggle_region` /
`$toggle_report`), PrimePower runs once per netlist, the libraries include the SRAM
macros at the typical corner, DC's wire-load model is applied by name (the `.sdc`'s
synthesis-corner library line is dropped), SAIF annotation must be >= 99 %, and power
groups are checked for negative values (the SAED32-LP SRAM liberty has negative
input-pin internal power: its macro share is reported as invalid). Outputs:
`verification/work/power/<proto>_<lang>_<pdk>/power/<netlist>/`, summary
`verification/work/power/results.log`. Details: `.agents/power.md`.

Output files land in `verification/work/postsyn/<pdk>/<proto>/power/`:

| File | Contents |
|---|---|
| `power.saif` | Switching activity extracted from simulation |
| `run_power.tcl` | Auto-generated PTPX script (inspect for debug) |
| `pt_shell.log` | Full pt_shell transcript |
| `power_annotation.rpt` | SAIF annotation coverage — should be ~100% of nets |
| `power_overall.rpt` | Total power broken down by power group (mW) |
| `power_hierarchy.rpt` | Power per block (regfile, core, bus bridge) |
| `power_top_cells.rpt` | Top 10 leaf cells ranked by total power |
| `power_top_nets.rpt` | Top 10 nets ranked by switching power |

The console summary prints overall, per-block, top-10 cell and top-10 net power
immediately after the analysis completes.

### Interpreting results

- **Annotation first**: if `power_annotation.rpt` shows nets not annotated from the
  activity file, the SAIF scope is wrong and every number below is unreliable.
- **Overall power**: the Total row of `power_overall.rpt` gives internal + switching +
  leakage power in mW. Compare against the power budget in the specification.
  The flow is pre-layout (ideal clock, wire-load models), so clock-tree power is not
  included; the directed-test workload is not an application profile.
- **Top 10 worst cells** (`power_top_cells.rpt`): instances consuming the most power.
  High internal power → combinational depth or glitching. High switching power → high
  toggle rate or large fanout.
- **Top 10 worst nets** (`power_top_nets.rpt`): nets with the highest switching power,
  driven by toggle rate × capacitance. Long wires or high-fanout clock-enable nets
  often appear here.

### Prerequisites and troubleshooting

| Problem | Likely cause | Fix |
|---|---|---|
| `pt_shell not found` | PrimeTime not in PATH | `source <synopsys_install>/pt/bin/pt_setup.sh` |
| `liberty DB not found` | Wrong `db_libs` path in `POSTSYN_PDK_CONFIGS` | Update path in `sim_IP_NAME.py` |
| `netlist not found` | Synthesis not run | Run Step 10 first (`synthesis/run_vendor_synth.py --dc`) |
| `vcd2saif not found` | VCS not in PATH | `source setup.sh` or re-source the VCS environment |
| `link_design failed` | Liberty/netlist mismatch | Verify PDK DB matches the cells in the netlist |

### Agent file

Full detail on the PTPX flow, liberty paths, and Tcl commands is in
[.agents/power.md](.agents/power.md).

---

## Code Coverage (Step 4 onwards — VCS, csun.edu)

Code coverage comes from the directed-simulation runner. The reference implementation is
`IP/system/sram/verification/tools/sim_sram.py --coverage`. The timer and bus_matrix runners
do not collect coverage yet.

### How to run
```bash
source IP/system/sram/setup.sh
python3 IP/system/sram/verification/tools/sim_sram.py --proto all --tech all --coverage --jobs 8
```

### What it does
- **Compile:**
  - `-cm line+cond+fsm+tgl+branch`, `-cm_dir <run>/cov.vdb`, and `-cm_hier <run>/cov_hier.cfg`.
  - The hierarchy file keeps the IP's top-levels and everything below them
    (`+moduletree sram_<proto>`, `+moduletree sram_<proto>_dp`).
  - `-cm_noconst -cm_seqnoconst` leave out logic that is constant by construction: tie-offs and
    parameter-disabled features, also through flops. For example, `ecc_corr_o` of an instance
    with `ECC_EN = 0` is reported Unreachable instead of uncovered. Inputs the testbench could
    drive are not constant, so the tests drive them (e.g. `ecc_inj_i` / `bist_start_i` on
    instances without those features, checking they are ignored).
  - It drops what is not our code: the vendor SRAM macro models (`-moduletree SRAM1*`,
    `SRAMLP*`, `sky130_sram_*`, ...; not a bare `SRAM*`, which matches upper-case VHDL tops).
  - Testbench, BFMs, reference model and bus_matrix are outside the trees, so they are not
    counted.
- **Simulate:** with the same `-cm` / `-cm_dir`.
- **Merge:** every run's `cov.vdb` with `urg`.
- **Output:**
  - `verification/work/coverage/summary.txt`: all runs merged, total then one line per module
    definition, weakest first.
  - `verification/work/coverage/per_run.txt`: one line per run (bus x technology) with its
    total and its weakest module; `per_run_modules.txt` lists every module of every run.
    Targets apply per run: a merged report can hide a weak single bus or technology.
  - `verification/work/coverage/dashboard.html`, `modlist.txt` / `hierarchy.txt`: the full urg
    report.
  - `verification/work/coverage_urg.log`: the merge log.

### Known issues
- **A plain urg merge silently drops data.** Each protocol bench is a different top, and
  each technology instantiates a different macro leaf. urg takes the first `-dir` as the base
  design and discards every instance not found in it (warning `CMR-VCINF`, thousands of times),
  while still reporting `rc 0`. Neither `-flex_merge union` nor `-map <module>` fixes this.
  **Use `urg -lca -flex_merge modules`**, which merges code coverage by module definition
  across different hierarchies. It is an LCA feature: without `-lca` urg stops with
  `URG-LCA-FEATURE`.
- **VCS only; Xcelium cannot be reported on csun.edu.**
  - Xcelium collects code coverage (`xrun -coverage all -covfile <ccf>`, writing
    `cov_work/scope/<test>/*.ucd`).
  - Select the IP with `select_coverage -all -module <top>...` lines in the `.ccf`.
    `-covdut <top>` fails with `*E,COVMDU` when the bench has more than one instance of the top.
  - csun.edu has no IMC (the Cadence tool that merges and reports `.ucd`), so Xcelium coverage
    cannot be read there. Only VCS numbers exist.
  - Even with IMC, Xcelium and VCS count differently (expression/toggle rules, FSM extraction),
    so their percentages are not directly comparable.
  - Standard hosts have no coverage flow; Icarus and GHDL have none.
- **Read the per-module numbers, not just the total.** Modules or technologies that no run
  instantiates (sram: the XILINX/ALTERA leaves on csun.edu) are missing from the report
  entirely rather than shown at 0%.
- Coverage of parameter-dependent code depends on the configurations the bench instantiates.
  Unused generate branches count against the module.
- **Target (user, 2026-10-18): 90% score for every component, for each technology and bus
  type.** Check it in `per_run.txt`: every run's weakest module must be at or above 90.
  - sram status 2026-10-18: met. Every module of all 20 runs (4 buses x 5 technologies) is
    >= 92.95. Run totals are 94.3-95.6; merged total 95.8.
  - Individual metrics below 90 remain in a few modules (bus adapters' condition coverage
    73-85, sram_pwr_ctrl FSM 87.5, sram_cdc toggle 88.5, sram_clr cond 89.8).
  - History: 66.5 on the first measurement, when power/clear/BIST/dual-port tests were stubs.
- **FSM reset transitions count.** VCS reports "state X -> reset state" for every state; they
  are covered only by asserting reset while the FSM is in X. The sram's `test_reset_busy`
  does that (reset during BIST, clears, stalled reads, power transitions).

### VHDL DUTs (mixed language, 2026-10-18)
The VHDL top-levels are verified with the **same SV bench** (BFMs, tests, reference models):
`sim_sram.py --lang vhdl` compiles the VHDL tops *and* the VHDL bus_matrix, with
`+define+VHDL_DUT`. Tool issues found, all handled in the runner or bench — reuse them:
- **VCS flow:** `vlogan` (vendor Verilog models) → `vhdlan -vhdl08` (DUT) → `vlogan -sverilog`
  (bench) → `vcs <tb_top>`, with `synopsys_sim.setup` (`WORK > DEFAULT`) in the run directory.
  Xcelium: one `xrun` with `-v200x -inc_v200x_pkg`.
- **Xcelium `-namemap_mixgen` is required.** Without it a VHDL generic map binds Verilog
  parameters *by position*: the PDK wrappers' `VERBOSE => 0` set the SKY130 model's first
  parameter (`NUM_WMASKS`) to 0 (2-bit mask, X in upper bytes). Warning: `*W,CUSENMP`.
- **VCS evaluates a dependent VHDL generic default from the other generic's *default***
  (`READ_LATENCY_B := READ_LATENCY` gave 1 with `READ_LATENCY => 2`) when SV instantiates the
  VHDL top. Pure VHDL on VCS and Xcelium are correct. The bench passes port-B options
  explicitly on VCS (`DP_B` macro); `sram_model` now checks every response's latency
  (`READ_LATENCY` / `READ_LATENCY_B`), which is what exposed it.
- **SV → VHDL XMRs (VCS):** reading internal VHDL signals works; a native `force` of a
  VHDL bit-select, or of a signal the bench also reads, is a compile error
  (`VHDLSEMEARR-NYS`). Use `$hdl_xmr_force(path, "0", "0 ns", "freeze", "", 0)` /
  `$hdl_xmr_release`. Xcelium's native force works.
- **Backdoor into VHDL storage needs VHPI** (VPI handles VHDL objects but cannot read them).
  `claude_backdoor.c` has `claude_bd_vget/vput` (`-DCLAUDE_BD_VHPI`), using
  `vhpiLogicVecVal`. VCS: compile with `-DCLAUDE_BD_VHPI_ROOTS` (each VHDL instance under SV
  is a root instance named `\/tb/u_x\`; paths are resolved relative to it); a VHPI deposit is
  visible from the next delta cycle (`bd_flip` waits `#0` and re-reads). VCS ships a pre-IEEE
  `vhpi_user.h` (`numscalars`, `enums`); Xcelium the IEEE one (`numElems`, `enumvs`).
- **Coverage of VHDL (VCS):**
  - `+moduletree` of VHDL entities needs `-lca -cm_hier_enable_moduletree_vhdl` and
    upper-case entity names; a bare `-moduletree SRAM*` then also matches `SRAM_AHB`.
  - `+moduletree` does not descend below a VHDL instance inside an SV generate block: name it
    with `+tree`, and then drop vendor models with `-module` (an explicit tree overrides
    `-moduletree`).
  - **Constant filtering does not apply to VHDL toggle** (VCS guide: line and condition
    only). `sim_sram.py` carries the SV twin's constant analysis over: a VHDL bit that did not
    toggle is excluded when the SV twin (same instance path, else same generics) has it
    Unreachable (`<run>/vhdl_const.el`, audit list `vhdl_const_excl.txt`). A VHDL coverage
    run therefore schedules its SV twin automatically.
  - urg applies INSTANCE exclusions to each parameter set's score but **not** to the module
    list; `_vhdl_toggle_fix()` recomputes each VHDL module's toggle from its parameter sets
    (score = mean of metrics, as urg). MODULE exclusions with generics are not accepted, and
    `-module_node` does not work on parameterized units.
  - Concurrent `assert`s of generics (elaboration checks) and the `INIT_FILE` preload count as
    uncovered conditions/lines: wrapped in `--synopsys coverage_off` / `--synopsys coverage_on`
    (the SV twins' `initial` checks are filtered as constants). The pragma does not remove a
    signal declaration from toggle coverage in this VCS; the GENERIC leaf's `MEM` array (SV
    memories are not toggle-covered) has its untoggled bits excluded by the runner instead.
  - urg merges parameter sets with identical toggle shape into one section whose header shows
    one of them: do not trust section headers to identify an instance's parameters.

### Recording results (standard)
**RULE (user, 2026-10-18) — Coverage results are recorded every time simulation results
are.** The IP's README "Simulation Results" section must contain, from the latest
`--coverage` run:
1. what is measured: metrics, scope, exclusions (`-cm_noconst`), merge method;
2. the target and whether it is met;
3. the per-run table (`per_run.txt`: every bus x technology, metrics and weakest module);
4. the merged per-module table (`summary.txt`);
5. metrics below 90% inside passing modules, and what is not covered at all and why (e.g. FPGA
   leaves, simulators without coverage).

Generate the tables from the report files rather than typing numbers. Also record the date and
the tool versions. The sram README is the reference
(`IP/system/sram/README.md`, Simulation Results → Code coverage).

### Adding coverage to another IP's runner
Copy `COV_METRICS`, `cov_hier()`, the `-cm` additions in `run_vcs()` and `merge_coverage()`
from `sim_sram.py`. Change the `+moduletree` entries to the IP's top-levels and the exclusions
to its vendor or third-party models.

---

## Inter-Agent Contracts

| Producer | Consumer(s) | Contract Artifact |
|----------|------------|-------------------|
| setup (1) | All | `setup.sh`, `cleanup.sh`, directory tree |
| rdl (2) | rtl (3), uvm (6), firmware (9) | `design/rtl/verilog/`, `design/rtl/vhdl/`, `firmware/include/IP_NAME_regs.h` |
| rtl (3) | directed_tests (4), lint (5), uvm (6), formal (7) | `design/rtl/verilog/`, `design/rtl/vhdl/` |
| directed_tests (4) | lint (5), regression (8) | `verification/work/*/results.log`, `verification/work/coverage/summary.txt` (VCS `--coverage`) |
| lint (5) | uvm (6), regression (8) | `verification/lint/lint_results.log` |
| uvm (6) | formal (7), regression (8) | `verification/work/xsim/uvm/results.log` |
| formal (7) | regression (8) | `verification/formal/results.log`, `verification/formal/vcf/results.log` |
| regression (8) | synthesis (10) | `verification/work/regression_results.log` (all `PASS`/`SKIP`; `run_regression.py` exits 0) — directed, lint, UVM, formal |
| synthesis (10) | power (11) | `synthesis/designcompiler/netlists/<pdk>/IP_NAME_<proto>.{v,sdf,sdc}` |
| power (11) | cleanup (12) | `verification/work/postsyn/<pdk>/<proto>/power/power_*.rpt` |
| All (2–11) | cleanup (12) | Full passing regression |

---

## Quality Gates

A sub-agent **must not** mark its step complete until all of the following are satisfied:

1. **Parse-clean**: all generated/written source files pass a syntax check with the relevant
   open-source tool (`iverilog -tnull`, `ghdl -s`, `verilator --lint-only`, `gcc -fsyntax-only`).
2. **Style-compliant**: code matches the applicable coding style guide.
3. **Self-consistent**: file names, module/entity names, port names, and package names are
   consistent across SV and VHDL twins.
4. **Documented**: every public interface has an inline comment block.
5. **Reproducible**: any script produces the same result when run twice from a clean state.

---

## Tool Versions and Installation Paths

| Tool | Version / Path | Purpose |
|------|---------------|---------|
| Icarus Verilog | 11.0+ (via OSS CAD Suite) | SV directed simulation |
| GHDL | 3.0+ (via OSS CAD Suite) | VHDL directed simulation |
| Verilator | 5.043 (via OSS CAD Suite; must precede a distribution `/usr/bin/verilator` in PATH, see `setup.md`) | SV linting; SV directed simulation (`--binary --timing --vpi`, GENERIC tech; sram) |
| Yosys | 0.60 (via OSS CAD Suite, with the `slang` and `ghdl` plugins) | Open-source synthesis (SV read with `read_slang`, VHDL with the ghdl plugin) |
| OSS CAD Suite | `/opt/oss-cad-suite/bin` | Open-source EDA toolchain |
| ModelSim ASE | `/opt/intelFPGA_pro/21.1/modelsim_ase/bin` | Mixed-language simulation |
| Vivado | `/opt/Xilinx/Vivado/2023.2/settings64.sh` | xsim: UVM and mixed-language directed simulation incl. the XILINX (XPM) and ALTERA (`altera_mf`) leaves; synthesis (target: Zynq-7010) |
| Quartus Prime Lite | `/opt/intelFPGA_lite/23.1std/quartus/bin` | Intel synthesis (target: Cyclone V SE 5CSEMA4U23C6); reads SystemVerilog-2005 only, so SV goes through generated copies (`synthesis.md`); its `eda/sim_lib/altera_mf.{v,vhd}` models are used by xsim |
| arm-none-eabi-gcc | system package (`apt install gcc-arm-none-eabi`) | ARM Cortex-M33 firmware cross-compiler |
| riscv-none-elf-gcc | xPack 15.2.0 at `/opt/xpack-riscv-none-elf-gcc-15.2.0-1/bin` | RISC-V 32-bit firmware cross-compiler |
| PeakRDL | 2.0+ (Python venv) | SystemRDL compilation |
| CMake | 3.20+ | Firmware build system |
| Python | 3.10+ | Tool scripts |
| Python venv | `<repo_root>/virtualenv/CLAUDE_IP/bin/activate` | Isolated Python environment |
| Design Compiler (`dc_shell`) | csun.edu only, on `$PATH` | ASIC synthesis (target: SAED90, SAED32, SAED14, SKY130) |
| Library Compiler (`lc_shell`) | csun.edu only, on `$PATH` | Compiles sky130's ASCII `.lib` to `.db` (sky130 ships no pre-compiled `.db`, unlike SAED) |
| SAED90/32/14 PDKs | `/opt/ECE_Lib/...` (csun.edu, shared install) | ASIC standard cell libraries |
| SKY130 PDK | `$CLAUDE_SKY130_PDK_PATH`, set by `setup.sh` (csun.edu: `/home/users6/pet43490/PDK/sky130A`, per-user install — not /tmp, which gets wiped — stable symlink to `volare/sky130/versions/<hash>/`) | Open-source ASIC standard cell library |
| volare | 0.20+ (Python venv) | Fetches/manages sky130 (and other open) PDK versions |
| SpyGlass (`spyglass_vc`) | csun.edu only, on `$PATH` | SV lint (replaces Verilator there); no working VHDL-2008 path — VHDL lint is unavailable on csun.edu |
| PrimeTime (`pt_shell`) | csun.edu only, on `$PATH` | STA via separate `run_primetime_sta.py` script — SAED90/32/14 (one corner each) and SKY130 (all 3 PVT corners) |
| PrimePower (`pt_shell`, power mode) | csun.edu only, on `$PATH` | Power analysis from gate-level SAIF (`sim_<ip>.py --power`, Step 11) |
| Synopsys VCS MX (`vcs`) | Y-2026.03, csun.edu only | SV/VHDL directed simulation, gate-level simulation, UVM (`-ntb_opts uvm-1.2`; Vivado is not available there) |
| Synopsys URG (`urg`) | Y-2026.03 (with VCS), csun.edu only | Merges and reports VCS code coverage (`sim_<ip>.py --coverage`; needs `-lca -flex_merge modules` for different designs) |
| Cadence Xcelium (`xrun`) | 25.03, csun.edu only | SV/VHDL directed simulation (no coverage flow yet) |
| Synopsys VC Formal (`vcf`) | Y-2026.03, csun.edu only | Formal property verification of SV and VHDL tops (replaces SymbiYosys there) |
| Synopsys VC LP (`vc_static_shell`, `enable_lp base`) | Y-2026.03, csun.edu only | Static UPF / low-power checks (`lp_<ip>.py`; first user: sram, Step 10) |

---

## Escalation Policy

If a sub-agent encounters an ambiguity, conflict, or toolchain failure it cannot resolve
autonomously, it must:

1. Write a clearly titled `doc/issues/<agent>_<timestamp>_issue.md` describing the problem,
   what was attempted, and what information is needed.
2. Halt and return control to the orchestrating agent (this document's owner) with the issue
   file path in its response.

Do **not** silently work around tool failures by disabling checks or skipping steps.
