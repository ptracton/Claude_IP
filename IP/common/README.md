# IP/common — shared building blocks

`IP/common` holds the RTL, verification and synthesis pieces that more than one IP uses.
Each block is written once in SystemVerilog (`design/rtl/verilog/`) and once in VHDL-2008
(`design/rtl/vhdl/`). The two versions have the same name, ports, parameters and
cycle behaviour, and each block is verified once, here, in both languages. An IP that
instantiates a block does not verify it again; it verifies only its own logic.

The authoritative behaviour of each block is its specification in `.agents/IP_SPEC_*.md`
and the header comment of its RTL file. This page explains what each block is for, how it
works, and how the pieces fit together.

## Contents

| Directory | What is in it |
|-----------|---------------|
| `design/rtl/verilog/`, `design/rtl/vhdl/` | the shared RTL blocks (below) |
| `design/systemrdl/` | the standard register block's SystemRDL source and the register generators |
| `firmware/include/` | C headers shared by every driver (`platform.h`, `claude_std_regs.h`) |
| `firmware/cmake/` | cross-compile toolchain files (RISC-V 32, Arm Cortex-M33) |
| `verification/` | per-block verification, plus the shared bench, formal and runner infrastructure |
| `synthesis/` | the Design Compiler / PrimeTime flows of the shared blocks, and PDK library helpers |

## How the blocks fit together

A register IP (for example `IP/system/fifo` or `IP/system/timer`) has the same structure
for every bus:

```
 bus (APB4 / AHB-Lite / AXI4-Lite / Wishbone B4)
          |
  claude_<proto>_if  or  claude_<proto>_if_err      protocol -> register access bus
          |   wr_en / wr_addr / wr_data / wr_strb, rd_en / rd_addr / rd_data (+ wr_err / rd_err)
     <ip>_regfile  ── contains claude_std_regs (standard block at 0xFC0-0xFFF)
          |
       <ip>_core   ── may use claude_fifo_sync, claude_ecc_enc / _dec, claude_sync, ...
```

The bus bridges hide the protocol, so an IP's register file and core are written once and
reused for all four buses. The top level `<ip>_<proto>` is just bridge + regfile + core.

A memory-like IP, which may stall and report errors, uses the Claude memory bus (`mem_*`)
in place of the register access bus:

```
 bus slave port  ->  claude_<proto>_mem_if  ->  mem_* (target: SRAM, ...)
 mem_* (initiator)  ->  claude_<proto>_mst_if  ->  bus master port
```

A `claude_<protoA>_mem_if` followed by a `claude_<protoB>_mst_if` is a protocol bridge.
The memory bus rules are in `.agents/IP_SPEC_mem_bus.md` (rules 1-5) and
`.agents/IP_SPEC_mem_bus_initiator.md` (rules 6-9, `mem_prot`, timing).

## RTL blocks

### Register bus bridges: `claude_<proto>_if`

`claude_apb_if`, `claude_ahb_if`, `claude_axi4l_if`, `claude_wb_if`. Each turns one slave
protocol into the flat register access bus. Parameters: `DATA_W` (data width) and `ADDR_W`
(register word-address width). The word address is the byte address shifted right by 2.

The regfile behind the bridge registers its read data (valid the cycle after `rd_en`). Each
bridge is timed around that:

| Bridge | Write | Read | Errors |
|--------|-------|------|--------|
| APB4 | `wr_en` in ACCESS, zero wait states | `rd_en` in SETUP, data in ACCESS (`PREADY` always 1) | `PSLVERR` = 0 |
| AHB-Lite | zero wait states | one wait state: `rd_en` in the first data-phase cycle (`HREADY` low), data in the second | `HRESP` = OKAY |
| AXI4-Lite | AW and W captured together (`AWREADY` / `WREADY` always 1), `wr_en` and `BVALID` the next cycle | `rd_en` on AR, `RVALID` the cycle after | `BRESP` / `RRESP` = OKAY |
| Wishbone B4 | `ACK_O` one cycle after `STB_I` | same | `ERR_O` = 0 |

Because AHB-Lite reads issue `rd_en` in the data phase, a read straight after a write to the
same register returns the new value.

### Register bus bridges with errors: `claude_<proto>_if_err`

Spec: `.agents/IP_SPEC_if_err.md`. Same ports, timing and register access bus as
`claude_<proto>_if`, plus two inputs from the regfile:

- `wr_err`: valid in the `wr_en` cycle (the regfile's decode of `wr_addr`);
- `rd_err`: valid with `rd_data` (registered by the regfile with the data).

The bridge maps them to the protocol's error response: `PSLVERR`; the AHB-Lite two-cycle
ERROR response; `BRESP` / `RRESP` = SLVERR; `ERR_O` in place of `ACK_O`. The regfile decides
what is an error (for example an unmapped address or a write to a read-only register,
enabled by `STD_CTRL.ERR_EN`), and drives `rd_data` = 0 on an error read. With both error
inputs at 0, a bridge is cycle-identical to its `claude_<proto>_if`. New register IPs use
these bridges together with `claude_std_regs`.

### Memory bus slave adapters: `claude_<proto>_mem_if`

Turn a slave protocol into requests on the memory bus (`mem_req` / `mem_gnt`, then
`mem_rvalid` with `mem_rdata` / `mem_err`) for targets that may stall and may fail. The
bus response becomes the protocol's ready and error signals: `PREADY` / `PSLVERR`,
`HREADYOUT` / `HRESP`, `BVALID` / `RVALID` with SLVERR, `ACK_O` / `ERR_O`.

- **APB4:** the request is raised in SETUP, so a target that grants at once gives a
  zero-wait transfer.
- **AHB-Lite:** the request is raised in the first data-phase cycle, because write data is
  only valid then. Every beat therefore has at least one wait state.
- **AXI4-Lite:** one write and one read may be in flight. They are serialized onto the
  single memory port, round robin.
- **Wishbone B4:** classic cycles.

Byte enables come from the protocol's strobes on writes and are all ones on reads.

### Memory bus master adapters: `claude_<proto>_mst_if`

Take requests on the memory bus (the adapter is the target) and issue them as master
transfers: APB4, AHB-Lite (single transfers, `HSIZE` from the byte enables), AXI4-Lite and
Wishbone B4 classic.

- **One transfer at a time.** `mem_gnt_o` is high while the adapter is idle. With a zero-wait
  slave, the response (`mem_rvalid_o`) comes in cycle 3, so there is one transfer every 4
  cycles.
- **Registered outputs.** Every bus output and every `mem_*` output comes from a flop.
- **Errors.** `PSLVERR`, `HRESP`, `BRESP` / `RRESP` (SLVERR or DECERR) and `ERR_I` become
  `mem_err_o`.
- **Wishbone retry.** Wishbone `RTY_I` retries up to `MAX_RETRY` times, then answers with
  an error.
- **Protection.** `mem_prot_i` drives `PPROT` / `HPROT` / `AxPROT`. Wishbone ignores it.
- **No address decoding.** Decoding several slaves belongs to the bus demux or the
  `bus_matrix`.

### Standard register block: `claude_std_regs`

Spec: `.agents/IP_SPEC_sideband.md` (standard register block), bit layouts in
`.agents/IP_SPEC_fifo.md`. Register layout: `design/systemrdl/claude_std_regs.rdl`.

Every new register IP instantiates this block inside its regfile. It occupies byte addresses
0xFC0-0xFFF (word addresses 0x3F0-0x3FF) and provides:

- **Identification:** `STD_ID`, `STD_VERSION`, `STD_PARAMS`. These are constants set by
  parameters; a write to them is an access error.
- **Control:** `STD_CTRL` holds `DBG_FREEZE_EN` and `ERR_EN` (both reset to 1), and the
  optional freeze action and halt request. Writing `SOFT_RST` or `ABORT` gives a one-cycle
  pulse (`soft_rst_o`, `abort_o`) the cycle after the write. Both are blocked in test mode.
- **Interrupts:** `IRQ_STATUS`, `IRQ_ENABLE`, `IRQ_SET` and `IRQ_OVF`.
  - Each cause is either sticky (set by an event or by `IRQ_SET`, cleared by writing 1) or
    a level (follows an input). A set in the same cycle as a clear wins.
  - `IRQ_OVF` records an event that arrived while its sticky cause was already pending.
  - `irq_o` = OR of (status AND enable), registered.
- **Events and DMA:** `EVT_EN` / `EVT_MISS`; `DMA_CTRL` / `DMA_STAT` when `HAS_DMA` = 1.
- **Status:** `STD_STAT` holds `HALTED`, `SOFT_RST_BUSY`, `FRAME_ERR` and `REG_ERR` (sticky,
  set by any register access error the IP reports).
- **Debug freeze:** `freeze_o` = `dbg_freeze_i & DBG_FREEZE_EN`. The IP uses it to turn
  reads into peeks and to freeze its state.

A soft reset clears every status bit of the block and keeps the configuration.

**What the IP's regfile does around it:**
- decodes its own registers;
- adds the block's `wr_bad` / `rd_bad` outputs to its own access-error decode;
- reports every access error on `reg_err_i`;
- muxes `rd_val` into its read data for the block's addresses, and registers the read.

The block is 32 bits wide; an IP with a 64-bit bus reads 0 in the upper half.

`design/systemrdl/tools/generate_std_regs.py` generates `claude_std_regs_pkg.sv` / `.vhd`
and `firmware/include/claude_std_regs.h` from the `.rdl` file. Do not edit those files by
hand. `claude_rdl_gen.py` holds the generators every IP's own `.rdl` flow uses (SV / VHDL
packages, C header, HTML register page).

### Single-clock FIFO: `claude_fifo_sync`

Spec: `.agents/IP_SPEC_fifo.md` ("claude_fifo_sync (native)"). A native-interface FIFO
(`wr_en` / `wr_data` / `rd_en` / `rd_data`, flags). The bus FIFO IP `IP/system/fifo` wraps it.

- **Depth:** any `DEPTH`, not only a power of 2. The pointers wrap by compare, and a separate
  fill counter drives `count`, `full`, `empty` and the almost-full / almost-empty flags.
  Every flag comes from a flop.
- **Refused accesses:** a write when full, or a read when empty, changes nothing and sets a
  sticky overflow / underflow flag. `clr` flushes the FIFO synchronously.
- **Read modes (`FWFT`):**
  - `FWFT` = 0: `rd_data` is the popped entry, `RL` cycles after the pop (1, or 2 with ECC).
  - `FWFT` = 1: `rd_data` shows the head. Configurations with a read pipeline prefetch into
    a small output buffer, keep full throughput and exactly `DEPTH` entries of capacity.
    They need `DEPTH` >= 2 + `RL`.
- **Storage (`MEM_STYLE`):** 0 = flops, 1 = inferred two-port RAM, 2 = the sram IP's dual-port
  macro wrapper. The storage array is never reset.
- **`ECC_EN` = 1:** every entry is stored as a SECDED codeword (`claude_ecc_enc` /
  `claude_ecc_dec`).
  - `ecc_corr` / `ecc_uncorr` pulse once per delivered entry.
  - `ecc_inj` flips 1 or 2 bits of the next write, for testing.

### SECDED ECC: `claude_ecc_pkg`, `claude_ecc_enc`, `claude_ecc_dec`

Spec: `.agents/IP_SPEC_ecc.md`. An extended Hamming code (single-error correct, double-error
detect) for `K` data bits (1..4096).

- **Package:** `claude_ecc_pkg` sizes the code. `ecc_check_bits(K)` = r + 1, where r is the
  smallest value with 2^r >= K + r + 1.
- **Encoder:** combinational. It writes `{overall parity, check[r-1:0], data[K-1:0]}`.
  All-zero data encodes to the all-zero codeword.
- **Decoder:** combinational. It recomputes the check bits and the overall parity:
  - no error: data passed through;
  - parity = 1: single error, the data bit is corrected (a flipped check or parity bit
    leaves the data intact);
  - parity = 0 with a non-zero syndrome: double error, uncorrectable, data passed unchanged.

The code is bit-identical to the sram IP's `sram_ecc_enc` / `sram_ecc_dec`.
`verification/tools/claude_ecc.py` is the Python golden model.

### Stream register slice: `claude_skid_buffer`

Spec: `.agents/IP_SPEC_skid_buffer.md`, stream rules in `.agents/IP_SPEC_stream.md`. A
2-entry register slice for the Claude stream interface (`tvalid` / `tready`, `tdata`, and
optional `tuser` / `tid` / `tkeep`).

- **`REG` = 1:** cuts every combinational path between input and output and keeps one beat
  per clock. `s_data_tready` and the whole output side come from flops, with a latency of
  one cycle.
  - The second (skid) register catches the beat that arrives in the cycle the output stalls.
  - Order is kept, and nothing is lost or duplicated.
- **`REG` = 0:** plain wires.

It implements the `REG_IN` / `REG_OUT` boundary options of stream IPs.

### Clock-domain crossing: `claude_sync`, `claude_pulse_sync`

- **`claude_sync`:** a multi-flop synchronizer for level signals, `STAGES` flops per bit.
  Bits are synchronized independently, so a multi-bit input must be unrelated levels or
  change one bit at a time (Gray code). Each level must be held for longer than `STAGES` + 1
  destination cycles. In CDC lint, waive the crossing onto the first flop.
- **`claude_pulse_sync`:** moves one-cycle pulses between clocks. Each source pulse flips a
  toggle flop; the toggle is synchronized with `claude_sync`, and each change becomes a
  one-cycle destination pulse. Pulses closer than about three destination cycles may merge,
  so use it for events, not exact counts.

## Firmware

- **`firmware/include/platform.h`:** the MMIO layer every driver uses (`MMIO_WRITE32`,
  `MMIO_READ32`). To port the drivers to a platform, replace the access mechanism in this
  one file.
- **`firmware/include/claude_std_regs.h`:** offsets, fields and masks of the standard
  register block, generated from the `.rdl` file.
- **`firmware/cmake/`:** toolchain files for `riscv32` and `arm-cortex-m33` cross builds.

## Verification

Each block group has a directory under `verification/` with its benches, formal
harnesses, lint setup, UVM environment and a README with its results:

| Directory | Blocks | Runner |
|-----------|--------|--------|
| `if_err/` | `claude_<proto>_if_err` | `tools/verify_if_err.py` |
| `mem_if/` | `claude_<proto>_mem_if` | `tools/verify_mem_if.py` |
| `mst_if/` | `claude_<proto>_mst_if` (with system loopback tests in `mst_if/sys/`) | `tools/verify_mst_if.py` |
| `std_regs/` | `claude_std_regs` | `tools/verify_std_regs.py` |
| `fifo/` | `claude_fifo_sync` | `tools/verify_fifo.py` |
| `ecc/` | `claude_ecc_*` | `tools/verify_ecc.py` |
| `stream/` | `claude_skid_buffer` (and later stream components) | `tools/verify_stream.py` |

Each runner checks its blocks with the same set of flows, in SV and VHDL:
- directed simulation on several simulators, and code coverage;
- lint (Verilator, GHDL, Yosys; SpyGlass on csun.edu);
- formal (SymbiYosys, VC Formal);
- RTL mutants, which the benches must detect;
- UVM;
- synthesis: Vivado / Quartus / Yosys, and Design Compiler, PrimeTime and gate-level
  simulation.

Flows that need a tool missing from the host are reported as skipped. `verify_comp.py`
holds the common runner core, and each `verify_<group>.py` only describes its components in
a `GROUP` dictionary. `regression_common.py` runs or collects all groups and writes
`verification/regression/report.md`.

Latest full runs: csun.edu 2026-12-12 **PASS 2419/2419** (all seven components in one run,
456 min: skid_buffer 171, mst_if 566, mem_if 157, ecc 306, fifo_sync 435, if_err 558,
std_regs 226; `verification/regression/report.md`); standard host 2026-12-18 **PASS
2143/2143** (`report_standard_host.md`; ecc, fifo_sync, if_err, std_regs and mst_if re-run that
day, skid_buffer and mem_if from 2026-12-07; 2141 on 2026-12-07).

csun.edu 2026-12-20 / 21 (lane AT, after the gate-level benches moved their first clock edge
to 30 ns; `--collect` 2026-12-21 10:35): **3178/3179** — mst_if 643, ecc 471, fifo_sync 616,
std_regs 309, skid_buffer 205 re-run, mem_if 157 kept (no gate level), if_err 777/778. The
one FAIL is if_err's VC Formal job `claude_apb_if_err_syn_default_vhdl`, which hung 19 h in
analyze (`vhdlan` defunct) and was stopped; it passed on 2026-12-12 (lane X) and the if_err
RTL has not changed since, so it was not re-run (user 2026-12-21: formal re-runs only on
design RTL changes). Since 2026-12-21 `claude_vcf.py` kills a job after 2 x `FV_MAX_TIME` +
30 min, and `regression_common.py` keeps a component's passing formal results unless its
design RTL or formal inputs change (`--rerun-formal` forces a re-run; if_err's next run
re-runs formal because of this FAIL).

Shared infrastructure that IP benches also use:

| Path | Purpose |
|------|---------|
| `tasks/tasks_{apb,ahb,axi4l,wb,stream}.sv`, `tasks/claude_stream_bfm_pkg.vhd`, `tasks/uvm/` | bus and stream master tasks / BFMs for directed benches and UVM |
| `tests/ip_test_pkg.sv` / `.vhd` | check helpers that print one table row per check (`check_eq`, `test_start` / `test_done`) |
| `models/claude_mem_model.sv` / `.vhd` | behavioural memory on the `mem_*` bus (testbench only) |
| `dpi/claude_backdoor.c` | DPI backdoor read / deposit of any design variable by path (preload and peek memories) |
| `formal/` | SVA protocol checkers for the four buses, the memory bus and the stream, bound into SV or VHDL designs; `formal/vcf/claude_vcf_fpv.tcl` is the VC Formal script (see `formal/README.md`) |
| `tools/claude_vcf.py` | VC Formal driver: job setup, report parsing, waivers (including bounded-proof `inconclusive>=N`) |
| `tools/ip_tool_base.py` | base class of the tool scripts: environment checks, subprocess runner, results logs |
| `tools/uvm_common.py` | UVM runs of the shared blocks (xsim or VCS) |
| `tools/pdk_cell_models.py`, `tools/pdk_sram_models.py` | corrected copies of PDK cell and SRAM simulation models for gate-level simulation (vendor files are never modified) |
| `tools/claude_ecc.py`, `tools/claude_stream_vec.py` | ECC golden model; stream test-vector reader / writer |

## Synthesis

- `synthesis/comp/`: the Design Compiler (`designcompiler/synth.tcl`) and PrimeTime
  (`primetime/sta.tcl`) flow that `verify_comp.py --dc / --sta / --gls` runs for the
  component groups. Accepted failures are in `synthesis/comp/known_issues.md`.
- `synthesis/mst_if/`, `synthesis/stream/`: the same flows for those groups.
- `synthesis/designcompiler/`: PDK helpers shared by every IP:
  - `build_sky130_libs.py` compiles the SKY130 corners to `.db`;
  - `build_saed32_sram_libs.py` patches the SAED32 low-power SRAM libraries;
  - `drv_check.py` counts design-rule violators in DC / PrimeTime constraint reports.

The shared blocks are synthesized on SAED90, SAED32, SAED14 and SKY130 (Design Compiler)
and on Vivado / Quartus / Yosys. They carry no DFT ports of their own except where a block
holds state that test mode must control (`claude_std_regs`, `claude_fifo_sync`); the
`test_mode_i` / `scan_en_i` rules are in `.agents/rtl.md`.

## Adding a block

1. Write the spec (`.agents/IP_SPEC_<block>.md`), then the SV and VHDL RTL with matching
   header comments.
2. Add it to a verification group (or a new `verification/<group>/` with a
   `verify_<group>.py` built on `verify_comp.py`), and to `regression_common.py`.
3. List it in this README.
