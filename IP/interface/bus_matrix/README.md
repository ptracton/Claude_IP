# bus_matrix

> **2026-12-17: side-band retrofit (user decisions 2026-12-17).** Every top gained
> `idle_o` (registered: no transaction in flight anywhere in the matrix; 0 in test mode)
> and the DFT ports `test_mode_i` / `scan_en_i`, and checks its parameter ranges at
> elaboration. No registers, `irq_o`, `dbg_freeze_i` or events: there is nothing to
> interrupt on or freeze (`doc/spec.md` "Side-band"). New directed test `test_sideband`,
> UVM `idle_o` checker, formal `a_idle_safe` / `a_idle_comes` / `a_idle_test`. Benches
> that instantiate the matrix (sram, `mst_if` system test) tie the new ports off.
> csun.edu re-verification 2026-12-17 (lane AL): regression 123/123, VC Formal 10/10
> jobs (the three idle assertions proven on every top), DC + dft_drc 32/32 variants,
> PrimeTime, gate-level simulation and PrimePower all PASS; the tables below are updated.
> Open-source set on csun.edu 2026-12-17 (lane AM, OSS CAD Suite): Icarus 4/4, GHDL 4/4
> (113 checks each), Verilator + GHDL lint, SymbiYosys (P7 / P8 `idle_o` added) and Yosys
> 8/8 PASS. Standard host 2026-12-18: Icarus, GHDL, ModelSim and xsim directed 24/24 (113
> checks each) and the 5 xsim UVM tests PASS; Vivado 8/8 and Quartus 8/8 PASS (all four buses,
> AHB-Lite included). `bus_matrix.ip.yaml` (v1.1.0)
> passes `ip_meta.py --check`: 163 pass, 8 with warnings (an SV `NUM_MASTERS` /
> `NUM_SLAVES` of 0 is rejected by a VCS port-width error before the range check runs).
>
> **2026-12-21 (csun.edu, lane AW): directed benches start the clock at 30 ns** (new standard,
> `.agents/directed_tests.md`; avoids a first-edge X lock in SDF netlists). Re-run with the
> changed benches: `run_regression.py --skip-uvm --skip-formal` 124/124 PASS (VCS + Xcelium
> 16 runs, 113 checks each, SpyGlass lint; UVM and VC Formal kept from lane AL: neither reads
> these benches), gate level 16/16 PASS (SAED90 included), PrimePower 16/16 PASS. RTL unchanged.
> Standard host owes Icarus / ModelSim / xsim runs of the changed benches.
>
> **2026-12-21: `work/` folders deleted (user, disk space).** The per-run simulation logs and `regression_results.log` were in `verification/work`; DC / PrimeTime outputs are kept. `verification/regression/report.md`
> and this README hold the latest results; re-run the regression before relying on `--collect`.

## Overview

A parameterized crossbar interconnect. It connects `NUM_MASTERS` bus masters to
`NUM_SLAVES` bus slaves, so different masters can reach different slaves at
the same time, and contention for one slave is arbitrated per slave. It has
four protocol variants (APB4, AHB-Lite, AXI4-Lite, Wishbone B4 classic), each
in SystemVerilog and VHDL-2008. Each variant connects masters and slaves of
that protocol.

Key features:
- 1–16 masters, 1–32 slaves, flat-packed port arrays
- Base + mask address decoding per slave; unmapped addresses get the
  protocol's error response
- One arbiter per slave: round robin (default) or fixed priority, and the
  grant is locked until the transaction completes
- Slave errors are passed back to the requesting master
- No registers: configuration is by elaboration-time parameters
- **The default configuration is a real address map** (`bus_matrix_pkg`), and
  it is the configuration that is synthesized, timed, simulated at gate level
  and power-analyzed

Full specification: [doc/spec.md](doc/spec.md).

## Design Architecture

```text
   M0 port           M1 port            (external masters)
      |                 |
  [<proto>_tgt]     [<proto>_tgt]       target adapters: protocol slave -> core handshake
      |                 |
  +---+-----------------+-----------------------------------+
  |  [decoder]       [decoder]          one per master       |
  |      \  \       /   /                                    |  bus_matrix_core
  |     [arb S0] [arb S1] [arb S2] [arb S3]   one per slave  |
  |      AND-OR request routing / response routing           |
  +---+--------+--------+--------+--------------------------+
      |        |        |        |
  [<proto>_ini] ...                     initiator adapters: core handshake -> protocol master
      |        |        |        |
     S0       S1       S2       S3      (external slaves)
```

- **Protocol-agnostic core** (`bus_matrix_core`): one decoder per master and
  one arbiter per slave, with AND-OR routing of the owner's request and of the
  slave's response. Decode errors are answered by the core itself, one cycle
  later.
- **Arbiter** (`bus_matrix_arb`): the grant is registered and held until the
  slave's transaction completes. No new grant is made on the edge that
  releases one, so a slave is idle for one cycle between transactions.
- **Adapters**: a target adapter (`bus_matrix_<proto>_tgt`) per master port
  turns each protocol transfer into one request on the internal handshake. An
  initiator adapter (`bus_matrix_<proto>_ini`) per slave port runs exactly
  one protocol transfer per grant.

### Default configuration (`bus_matrix_pkg`)

2 masters (M0 = CPU, M1 = DMA), 4 slaves, round robin:

| Slave | Region | Base | Mask | Size |
|-------|--------|------|------|------|
| S0 | Boot ROM    | `0x0000_0000` | `0xFFFF_0000` | 64 KB |
| S1 | SRAM        | `0x2000_0000` | `0xFFFE_0000` | 128 KB |
| S2 | Peripherals | `0x4000_0000` | `0xFFFF_0000` | 64 KB |
| S3 | External    | `0x6000_0000` | `0xF000_0000` | 256 MB |

Round robin is the default. With fixed priority, a CPU issuing back-to-back
AHB or Wishbone transfers starves the DMA (found by VC Formal, see below).

### Parameters

| Parameter | Default | Valid Range | Description |
|-----------|---------|-------------|-------------|
| `NUM_MASTERS` | 2 | 1–16 | Active masters |
| `NUM_SLAVES`  | 4 | 1–32 | Active slaves |
| `DATA_W`      | 32 | 32 | Data bus width |
| `ADDR_W`      | 32 | 32 | Address width |
| `ARB_MODE`    | 1 | 0–1 | 0 = fixed priority, 1 = round robin |
| `M_PRIORITY`  | M0=0, M1=1 | 4 bits/master | Lower value = higher priority (fixed priority only) |
| `S_BASE`      | map above | 32 bits/slave | Slave `j` base at `[j*32+:32]` |
| `S_MASK`      | map above | 32 bits/slave | Slave `j` mask at `[j*32+:32]` |

## Register Map

Not applicable. The bus matrix has no register file; all configuration is by
elaboration-time parameters (see Parameters above).

## Interfaces

| Module | Protocol | Master ports (`M_*`, matrix is the slave) | Slave ports (`S_*`, matrix is the master) |
|--------|----------|------------------------------|-----------------------------|
| `bus_matrix_apb`   | APB4        | `PSEL PENABLE PADDR PWRITE PWDATA PSTRB` → `PRDATA PREADY PSLVERR` | mirror image |
| `bus_matrix_ahb`   | AHB-Lite    | `HSEL HADDR HTRANS HWRITE HSIZE HWDATA HWSTRB` → `HREADY HRDATA HRESP` | `HSEL HADDR HTRANS HWRITE HSIZE HWDATA HWSTRB` ← `HREADY HRDATA HRESP` |
| `bus_matrix_axi4l` | AXI4-Lite   | `AW*`, `W*`, `B*`, `AR*`, `R*` | mirror image |
| `bus_matrix_wb`    | Wishbone B4 | `CYC STB WE ADR DAT_I SEL` → `DAT_O ACK ERR` | `CYC STB WE ADR DAT_O SEL` ← `DAT_I ACK ERR` |

AHB HSIZE (added 2026-10-18, SV and VHDL, found by the sram system bench):
the target adapter turns HSIZE and the low HADDR bits into the transfer's byte
lanes (ANDed with HWSTRB on writes); the initiator rebuilds HSIZE from those
lanes and the address (the naturally aligned 2^k-lane block holding the
address gives HSIZE = k, any other lane set gives the bus size with the lanes
in HWSTRB). The initiator aligns HADDR to the HSIZE it sends (added
2026-11-07, found while writing the HSIZE formal checks; `a_hsize_aligned` proves it): a sub-word write whose strobes do not form
an aligned block, e.g. a halfword at offset 2 with only byte 3 enabled, goes
out as a word-aligned full-word transfer with those strobes. DATA_W may be any multiple of 8 (the sram bench uses 8, 16, 24,
32 and 64). A master without HWSTRB ties it high.

Every signal is flat-packed: master `i` at `[i*W+:W]` of `M_<sig>`, and slave
`j` at `[j*W+:W]` of `S_<sig>`. All variants use `clk` and a synchronous
active-low `rst_n`. After the bus ports every top has `idle_o` (out) and the DFT
ports `test_mode_i` / `scan_en_i` (in, tie to 0); see `doc/spec.md` "Side-band". Per-protocol behaviour is described in
[doc/spec.md](doc/spec.md).

## Simulation Results

Directed simulation in SystemVerilog and VHDL-2008. Each run executes seven
protocol-neutral tests (`verification/tests/`), 113 checks in total (82 before the 2026-12-17 `test_sideband`):

| Test | Checks |
|------|--------|
| `test_reset` | Every master reads every slave after reset (data and OKAY) |
| `test_route` | Each master writes every slave and the other master reads it back, plus the top word of each slave |
| `test_strobe` | Byte-lane writes from both masters; an all-zero strobe writes nothing |
| `test_decode_err` | Unmapped and gap addresses return errors and never reach a slave; good traffic still works afterwards |
| `test_contention` | Both masters hammer the same slave and other slaves in parallel |
| `test_arb` | Simultaneous requests are granted in round-robin order |
| `test_sideband` | *[2026-12-17]* `idle_o` with no traffic, after every master / slave pair, after a decode error and after contention; `test_mode_i` forces it low; never high while a slave port is requested (whole run) |

Master side: the shared, handshake-correct BFMs in
`IP/common/verification/tasks/`. Slave side: the shared `claude_<proto>_if`
bridge plus a 4 KB memory per slave (`bus_matrix_tb_mem`).

| Variant | Simulator | SV | VHDL |
|---------|-----------|----|------|
| APB4      | Synopsys VCS Y-2026.03  | PASS (82) | PASS (82) |
| AHB-Lite  | Synopsys VCS Y-2026.03  | PASS (82) | PASS (82) |
| AXI4-Lite | Synopsys VCS Y-2026.03  | PASS (82) | PASS (82) |
| Wishbone  | Synopsys VCS Y-2026.03  | PASS (82) | PASS (82) |
| APB4      | Cadence Xcelium 25.03   | PASS (82) | PASS (82) |
| AHB-Lite  | Cadence Xcelium 25.03   | PASS (82) | PASS (82) |
| AXI4-Lite | Cadence Xcelium 25.03   | PASS (82) | PASS (82) |
| Wishbone  | Cadence Xcelium 25.03   | PASS (82) | PASS (82) |

Results generated 2026-10-10 on a `*.csun.edu` host (AHB-Lite re-run
2026-11-07 with HSIZE). Re-run 2026-11-14 after the 2026-11-13 RTL edits and
2026-12-13 (csun.edu re-verification, 16/16 runs PASS) and 2026-12-17 after the
side-band retrofit (all 16 runs PASS; SV runs report 113 checks, `test_sideband` 31 in
both languages). The VCS / Xcelium table above still shows the 82-check counts of 2026-10-10
(the csun.edu logs are not on the standard host); the standard-host table below is current.
Also on csun.edu 2026-12-17 (lane AM, per-user OSS CAD Suite, same versions as below): Icarus SV
and GHDL VHDL, all four protocols, PASS (113 checks per run).

Standard host (`salvage`), 2026-12-18, after the side-band retrofit (OSS CAD Suite
2025-12-13, ModelSim Intel FPGA Starter Edition 2021.1, Vivado 2023.2); every run passes all
seven tests, `test_sideband` 31 checks:

| Variant | Icarus 13.0 (SV) | GHDL 6.0.0-dev (VHDL) | ModelSim 2021.1 SV | ModelSim 2021.1 VHDL | xsim 2023.2 SV | xsim 2023.2 VHDL |
|---------|------|------|------|------|------|------|
| APB4      | PASS (113) | PASS (113) | PASS (113) | PASS (113) | PASS (113) | PASS (113) |
| AHB-Lite  | PASS (113) | PASS (113) | PASS (113) | PASS (113) | PASS (113) | PASS (113) |
| AXI4-Lite | PASS (113) | PASS (113) | PASS (113) | PASS (113) | PASS (113) | PASS (113) |
| Wishbone  | PASS (113) | PASS (113) | PASS (113) | PASS (113) | PASS (113) | PASS (113) |

Before the retrofit (2026-11-13, same tools): 24/24 PASS with 82 checks each.

Getting there took these tool-portability fixes (2026-10-11; the csun.edu
runs of 2026-11-07 include them):
- Tests: `UNMAPPED_ADDR` (an unpacked-array `localparam`, which Icarus does
  not support) became the function `unmapped_addr()`. In `test_contention`,
  the forked threads use task-level loop counters: declaring a variable inside
  a forked block (including a `for (int k ...)`) crashes the xsim 2023.2
  kernel when a task has more than one such fork.
- RTL: Icarus rejects a `?:` between two enum literals assigned to an enum, so
  `bus_matrix_ahb_tgt` and `bus_matrix_axi4l_ini` use `if`/`else` there. The
  generate rewrite for Quartus is under Synthesis Results.

Icarus is also supported because the shared tasks avoid `do`-`while`.

```bash
python3 verification/tools/sim_bus_matrix.py --sim all --proto all --lang all   # host-appropriate simulators
python3 verification/tools/sim_bus_matrix.py --sim xcelium --proto axi4l --lang vhdl
```

VCS dumps waveforms to `vcdplus.vpd` and Xcelium to `waves.shm/`, in
`verification/work/<sim>/<proto>_<lang>/`.

## Interactive Simulation (GUI)

Scripts for waveform-based simulation of the SV and the VHDL testbenches.
They require `source IP/interface/bus_matrix/setup.sh`. All 16 (4 protocols
x 2 languages x 2 tools) were tested 2026-11-13, with ModelSim 2021.1 via
`vsim -c -do` and Vivado 2023.2 via batch `launch_simulation`. Each one
compiles, loads every wave signal and passes the 82 checks.

| Tool | Script (`<v>` = `<proto>` for SV, `<proto>_vhdl` for VHDL) | Notes |
|------|--------|-------|
| ModelSim | `verification/modelsim/tb_bus_matrix_<v>.do` | `do` it from the ModelSim transcript; loads `tb_bus_matrix_<v>_wave.do` |
| Vivado   | `verification/vivado/create_project_<v>.tcl` | creates `verification/vivado/work/<v>/tb_bus_matrix_<v>.xpr`; `wave_<v>.tcl` runs on simulation start |

Wave groups: Clock & Reset, Master ports, Slave ports, Core handshake
(`mst_req/done`, `slv_req/done`, …) and Arbiters (the four grant vectors).
xsim names generate scopes `\gen_arb[j].u_arb `, so the Vivado wave script
shows the core's `gnt` array instead of each arbiter's `gnt`.

Fixed 2026-11-13:
- The ModelSim scripts `cd` into `verification/work/modelsim/<proto>_<lang>/`
  and use a local `work` library. They used to call `vmap`, which writes a
  `modelsim.ini`. From the IP root that was the read-only install copy, so
  the script stopped or loaded a stale library.
- The Vivado wave scripts end with `run -all`. `xsim.simulate.custom_tcl`
  replaces Vivado's default simulate script, which is what issues the run.
  Without it, the project loaded the waves and never ran the testbench, even
  though Vivado still printed "ran for 1ms". To re-source a wave script by
  hand, `restart` first.
- The AHB wave scripts show `M_HSIZE` / `S_HSIZE`.

## Formal Verification Results

### Synopsys VC Formal (csun.edu) — SV and VHDL

Unbounded proofs of all four bus top-levels in **both SystemVerilog and
VHDL-2008**, plus a stand-alone arbiter harness that checks both arbitration
modes with 4 masters:
- Shared protocol checkers sit on every master port (the matrix must behave
  as a slave and answer within 64 cycles) and on every slave port (the matrix
  must behave as a master).
- End-to-end checks: a slave only sees writes some master issued, and only
  inside its own region.
- Core routing / decode-error / response properties, and arbiter grant
  properties.

Details, waivers and findings:
[verification/formal/vcf/README.md](verification/formal/vcf/README.md).

```bash
python3 verification/tools/formal_bus_matrix.py --tool vcf
```

| Top-level | Language | Assertions proven | Covers covered | Waived | Result |
|-----------|----------|-------------------|----------------|--------|--------|
| arbiter harness (FP + RR, 4 masters) | SV   | 17/17 | 14/14 | 0  | PASS |
| arbiter harness (FP + RR, 4 masters) | VHDL | 17/17 | 14/14 | 0  | PASS |
| `bus_matrix_apb`   | SV   | 91/91 | 57/61 | 4  | PASS |
| `bus_matrix_apb`   | VHDL | 91/91 | 57/61 | 4  | PASS |
| `bus_matrix_ahb`   | SV   | 91/99 | 71/79 | 16 | PASS |
| `bus_matrix_ahb`   | VHDL | 91/99 | 71/79 | 16 | PASS |
| `bus_matrix_axi4l` | SV   | 99/99 | 61/73 | 12 | PASS |
| `bus_matrix_axi4l` | VHDL | 99/99 | 61/73 | 12 | PASS |
| `bus_matrix_wb`    | SV   | 75/75 | 57/61 | 4  | PASS |
| `bus_matrix_wb`    | VHDL | 75/75 | 57/61 | 4  | PASS |

On AHB the 8 assertions that are not "proven" are vacuous and waived
(`g_m_addr_hold.*` and `a_hsize_hold`): the initiator never presents an
address phase that a slave could stall. The AHB jobs also check HSIZE
(legal, aligned, strobes inside the transfer's lanes, same read lanes end to
end); writing them exposed the unaligned-HADDR bug fixed on 2026-11-07 (see Interfaces).

**AXI4-Lite needs a longer budget.** Its master-port response bounds
(`s_b_bounded` / `s_r_bounded`: B and R within `M_WAIT` = 64 cycles) take
27 to 100 minutes to prove, depending on the run; at 30 minutes they were
inconclusive in the 2026-10-10 run.
`formal_bus_matrix.py` therefore gives the AXI4-Lite jobs a 3-hour budget and
every other job 30 minutes. `--max-time` overrides both.

All waived results follow from two design choices: one single transfer per
grant, and one idle cycle between grants. Examples: back-to-back and pipelined
slave-side covers, and AXI back-pressure covers.

Tool: VC Formal Y-2026.03-SP1. Results generated: 2026-10-10; AHB jobs re-run
2026-11-07 with HSIZE; all ten jobs re-run 2026-11-15 on the current RTL
(after the 2026-11-13 edits and the `bus_matrix_ahb_ini` HADDR lint fix),
same counts, about 90 minutes in total; re-run 2026-12-13, same counts, 127 minutes
(AXI4-Lite SV 39 min, VHDL 69 min). Re-run 2026-12-17 after the side-band retrofit:
+3 assertions (`a_idle_safe`, `a_idle_comes`, `a_idle_test`, all proven) and +1 cover
(`c_idle_again`) per bus top; the same 8 AHB assertions stay bounded.

### SymbiYosys (standard hosts) — SV

`verification/formal/bus_matrix_core.sby`: BMC (depth 24) of `bus_matrix_core`
with the default address map, in two tasks, round robin and fixed priority. The
harness (`bus_matrix_props.sv`) assumes masters hold their requests and slaves
answer only when requested. It asserts these properties:
- P1–P2: done only while requesting; decode errors are answered next cycle.
- P3–P4: requests and responses reach the right counterpart.
- P5: slave-side fields are stable until done.
- P6: there is an idle cycle between transactions on a slave.
- P7 (2026-12-17): `idle_o` = 1 only with no slave request and no master completion.
- P8 (2026-12-17): `test_mode_i` forces `idle_o` to 0 on the next cycle.

| Task | Mode | Depth | Result |
|------|------|-------|--------|
| `rr` (round robin) | BMC | 24 | PASS |
| `fp` (fixed priority) | BMC | 24 | PASS |

SBY v0.60 / Yosys 0.60, boolector. Results generated 2026-11-13 on a standard
host (about 10 s per task); re-run 2026-12-17 on csun.edu (OSS CAD Suite) with P7 / P8, both
tasks PASS. A scratch mutation (`assert (!idle_o)`) fails, so P7 is not vacuous.

```bash
python3 verification/tools/formal_bus_matrix.py --tool sby
```

## UVM Verification Results

UVM 1.2 environment (`verification/uvm/`) for the AXI4-Lite variant in its
default configuration. It has two active master agents (CPU, DMA), and both
monitors feed two components:
- **Scoreboard:** it predicts every response from the address alone (OKAY,
  decode error, or slave error) and checks read data against a reference
  memory. The reference memory is keyed per slave, because each testbench
  slave holds 4 KB aliased across its region.
- **Coverage collector.**

The slaves are:
- S0/S1: the shared `claude_axi4l_if` bridge plus memory, as in the directed
  testbench. They always answer OKAY with no wait states.
- S2/S3: `verification/testbench/bus_matrix_tb_axi4l_slave.sv`, a behavioral
  AXI4-Lite slave. It inserts random wait states on every channel (up to 2
  cycles on S2, 4 on S3) and accepts AW and W independently. Offsets
  `0xE00`–`0xEFF` of its window answer **SLVERR** without writing, which
  exercises slave-error propagation separately from decode errors.

| Test | What it does | Data transfers / errors | Coverage | Result |
|------|--------------|-------------------------|----------|--------|
| `bus_matrix_base_test` | Builds the environment, no traffic | — | — | PASS |
| `bus_matrix_rw_test` | M0 writes then reads back 32 words on S0 and S1 | 64 W / 64 R | 36.5 % | PASS |
| `bus_matrix_contention_test` | M0 and M1 write and read the same S0 words at once | 32 W / 32 R | 32.9 % | PASS |
| `bus_matrix_map_test` | M0 and M1 in parallel walk every slave, then both run the decode-error sequence (below) | 152 W / 148 R, 96 decode errors, 16 slave errors | **100 %** | PASS |
| `bus_matrix_decerr_test` | Decode errors only, both masters at once | 8 W / 8 R, 96 decode errors | 72.1 % | PASS |

For each slave, `bus_matrix_map_test` runs:
- full-word writes and read-back;
- every byte-strobe pattern, merged into one word;
- the first word, the last word and a mid-region word;
- the slave-error page on S2/S3.

The decode-error sequence covers:
- the first byte past each region;
- the last word before each region;
- the inside of every gap in the map, and the top of the address space.

Before the error accesses, guard values are written into every slave word a
misrouted access would alias to, and afterwards they are checked unchanged.
All runs had 0 scoreboard mismatches.

Coverage crosses (all at 100 % in `bus_matrix_map_test`):
- master × region (S0–S3, decode error) × direction;
- outcome (OKAY per slave, slave error on S2/S3, decode error) × direction;
- slave × write-strobe pattern;
- slave × position in region (first, last, interior word);
- which map gap a decode error hit;
- both masters' latest completions on the same slave or on different slaves.

**Mutation check (2026-10-10).** Two deliberate DUT bugs were caught by the
new tests and missed by the older RW and contention tests:
- Target adapter always answers OKAY: 224 errors in `map_test`, 192 in
  `decerr_test`.
- Decoder ignores address bit 16, which leaks `0x0001_0000` into S0 and
  `0x4001_0000` into S2: 36 errors in each test. The guard read-back also
  caught the overwritten slave words.

Results generated 2026-10-10 on Synopsys VCS Y-2026.03. All 5 tests also
pass on Vivado xsim 2023.2 (standard host, re-run 2026-11-13 and 2026-12-18 after the
side-band retrofit), with the same transfer, error and coverage counts, 0 scoreboard
mismatches and no UVM_WARNING / UVM_ERROR / UVM_FATAL. xsim runs one
test per invocation. Each xsim run writes `results.log` and
`results_<test>.log` in `verification/work/xsim/uvm/`; the regression runs
all five and collects the per-test files.

```bash
python3 verification/tools/uvm_bus_matrix.py --test all --sim vcs     # csun.edu
python3 verification/tools/uvm_bus_matrix.py --test bus_matrix_map_test # xsim on standard hosts
```

## Lint Results

**On csun.edu** (SpyGlass; since 2026-12-17 also Verilator and GHDL from the per-user OSS CAD
Suite, lane AM: 4 SV tops and the VHDL files PASS. Both write `verification/lint/lint_results.log`,
so it holds whichever ran last):

| Language | Tool     | Version       | Findings | Waivers | Result  |
|----------|----------|---------------|----------|---------|---------|
| SV       | SpyGlass | Y-2026.03-SP1 | 0        | 0       | PASS    |
| VHDL     | —        | —             | —        | —       | SKIPPED |

Results generated 2026-10-10 (4 top-levels, `lint_rtl` goal); re-run 2026-11-14 and
2026-12-13 (0 real findings, 5 benign filtered per top-level).

The redesigned RTL was written to be SpyGlass-clean without waivers:
- no multiply-assigned signals in loops;
- one-hot picks use `x & (~x + 1)`;
- AND-OR routing uses generate chains;
- FSMs have separate next-state and state processes.

The VHDL mirrors the same structure. VHDL lint has no working path on csun.edu
(see `.agents/reference_spyglass_lint.md`).

**On standard hosts** (2026-11-13):

| Language | Tool      | Version     | Findings | Waivers | Result |
|----------|-----------|-------------|----------|---------|--------|
| SV       | Verilator | 5.043       | 0        | 3       | PASS   |
| VHDL     | GHDL      | 6.0.0-dev   | 0        | 0       | PASS   |

The 3 Verilator waivers are `UNUSEDSIGNAL` on port bits the design ignores by
intent: `HTRANS[0]`, `BRESP[0]` and `RRESP[0]`. Details are in
`verification/lint/waivers.md`.

## Firmware

Not applicable. The bus matrix has no registers, so there is no firmware
driver.

## Synthesis Results

All ASIC results below synthesize the **default configuration**
(`bus_matrix_pkg`) at 100 MHz. 30 % of the period is budgeted outside the
matrix on each side of every port.

### Yosys / Vivado / Quartus (standard hosts)

Default configuration, 100 MHz clock. Results generated 2026-11-13 (Yosys
0.60, Vivado 2023.2, Quartus Prime Lite 23.1std). All three tools now
synthesize both the SV and the VHDL-2008 top-levels.

| Variant | Lang | Yosys cells / DFFs | Vivado LUTs / FFs | Vivado WNS | Quartus registers |
|---------|------|-------------|-----------|----------|-----|
| APB4      | SV   | 1527 / 19  | 470 / 19  | +7.08 ns | 19  |
| APB4      | VHDL | 1530 / 19  | 472 / 19  | +7.08 ns | 19  |
| AHB-Lite  | SV   | 1854 / 97  | 507 / 97  | +5.24 ns | 99  |
| AHB-Lite  | VHDL | 1878 / 97  | 509 / 97  | +5.13 ns | 99  |
| AXI4-Lite | SV   | 2164 / 321 | 560 / 321 | +5.20 ns | 323 |
| AXI4-Lite | VHDL | 2126 / 321 | 571 / 321 | +4.89 ns | 323 |
| Wishbone  | SV   | 1504 / 15  | 463 / 15  | +7.54 ns | 15  |
| Wishbone  | VHDL | 1507 / 15  | 466 / 15  | +7.44 ns | 15  |

All columns after the side-band retrofit (+1 flop, `idle_q`): Yosys re-run 2026-12-17 on
csun.edu (lane AM, OSS CAD Suite); Vivado and Quartus re-run 2026-12-18 on the standard host
(Vivado 6 min, Quartus 1 min; no critical warnings in either; Quartus warnings are the
`unused_dft` sink, constant AHB outputs, the unused `HTRANS[0]` bits and `scan_en_i`).
Against 2026-11-13: Vivado +1 FF and +1 to +7 LUTs per variant, WNS within 0.1 ns.

- Vivado: Zynq-7010 (`xc7z010clg400-1`), out-of-context, all MET.
- Quartus: Cyclone V SE (`5CSEMA4U23C6`), Analysis & Synthesis only.
- Yosys: generic `synth -flatten`; VHDL via the ghdl plugin.
- AHB-Lite has 96 flops since the HSIZE ports, against 88 before; Design
  Compiler shows the same 8. Yosys counts 98 for the VHDL top because its
  FSM pass re-encodes each target adapter's 3-state VHDL enum one-hot (3 flops
  instead of 2). It leaves the SV FSM, which has explicit encodings, alone.
  Vivado and Quartus count 96 for both languages. (2026-12-17, csun.edu OSS CAD Suite: Yosys counts 97 for
  both AHB tops, i.e. 96 + `idle_q`; the one-hot re-encoding no longer shows.)
  After the retrofit Quartus counts 99 for both AHB tops: its "State Machine" report now
  extracts each target adapter's `state_q` (TgtIdle / TgtBusy / TgtErr2, read by the new
  `active` output) and encodes it one-hot, 3 flops instead of 2, so 96 + 2 + `idle_q`. Vivado
  keeps the 2-bit encoding (97).
- VHDL scripts: `synthesis/vivado/synth_<top>_vhdl.tcl` and
  `synthesis/quartus/synth_<top>_vhdl.tcl`, next to the SV ones. Reports:
  `synthesis/vivado/report.txt`, `synthesis/quartus/report.txt` (one row per
  variant and language).

```bash
python3 synthesis/yosys/run_synth.py
python3 synthesis/run_vendor_synth.py --vivado     # or --quartus
```

**RTL fixes for the open-source and FPGA tools (2026-11-13).** These came
with the AHB HSIZE work (2026-10-18) and the HADDR fix (2026-11-07), and were
found by re-running Yosys, Vivado and Quartus on a standard host:
- **SV `return` in functions:** Yosys 0.60 cannot parse `return <expr>;`, so
  Yosys failed on `bus_matrix_ahb`. `lane_mask` (`bus_matrix_ahb_tgt.sv`) and
  `be_size` (`bus_matrix_ahb_ini.sv`) now assign the function name instead.
- **VHDL divide in `lane_mask`:** `b / (2 ** sz)`, with `sz` taken from
  `HSIZE`, built a full 32-bit integer divider, so the VHDL AHB top was 22,980
  Yosys cells against 1,839 for SV. `lane_mask` and `be_size` now shift an
  `OFF_W`-bit `unsigned` offset, the same structure as the SV. An exhaustive
  GHDL comparison of the old and new functions (`DATA_W` 8, 16, 32 and 64)
  found no difference.
- **VHDL `maximum()`:** Quartus 23.1std does not provide that VHDL-2008
  function, so `bus_matrix_ahb_ini.vhd` uses a local `at_least_1()`.

These edits were re-verified on csun.edu on 2026-11-14 (VCS/Xcelium,
SpyGlass, Design Compiler, PrimeTime, gate-level, power) and 2026-11-15
(VC Formal, all ten jobs). The whole csun.edu set was re-run again on 2026-12-13 after the
2026-11-28 DRV fixes and the shared AHB checker change: same results.

**Quartus Prime Standard needs explicit generate regions.** It rejects
`for (genvar i = ...)` and generate `if`/`for` without
`generate`/`endgenerate`. So every generate in the SV RTL declares its
`genvar`s up front and sits inside `generate`/`endgenerate`. The SV tops
reference `bus_matrix_pkg::` by name rather than importing it in the module
header, which Yosys cannot parse.

### Design Compiler (csun.edu only)

Synopsys Design Compiler for SAED90/32/14 (one corner each) and SKY130
(synthesized at its worst-case corner, `ss_100C_1v60`). The flow uses:
- `compile_ultra -no_autoungroup` with DesignWare, then an incremental
  `compile_ultra` pass;
- `set_cost_priority -delay` and `set_max_fanout 16` (see
  `synthesis/known_issues.md` for why).

All 4 SV + 4 VHDL variants are synthesized per PDK.

| PDK | APB cells | AHB cells | AXI4-Lite cells | WB cells | Flip-flops (APB/AHB/AXI/WB) | Worst WNS | Result |
|-----|-----------|-----------|-----------------|----------|-----------------------------|-----------|--------|
| SAED90 (90nm)  | 1073 | 1347 | 2052 | 1000 | 19 / 97 / 317 / 15 | -0.57 ns | VIOLATED (accepted, 2026-11-28) |
| SAED32 (32nm)  | 768  | 1129 | 1890 | 739  | 19 / 97 / 317 / 15 | +3.39 ns | MET |
| SAED14 (14nm)  | 971  | 1213 | 1725 | 902  | 19 / 97 / 317 / 15 | +1.29 ns | MET |
| SKY130 (130nm) | 855  | 1132 | 1676 | 825  | 19 / 97 / 317 / 15 | +1.95 ns | MET |

The cell counts are for the SV variants; the VHDL twins are within about 17 %.
Results generated 2026-10-10; the AHB variants were re-synthesized on 2026-11-07
after the HSIZE change (8 more flops for the registered HSIZE / lane mask), and
all variants re-synthesized on 2026-11-14 after the 2026-11-13 RTL edits and the
`bus_matrix_ahb_ini` HADDR lint fix. On SAED90 AHB SV is now -0.36 ns and AHB
VHDL -0.20 ns (both inside the accepted -0.56 ns); AHB VHDL grew to about the
SV size after the VHDL `lane_mask`/`be_size` rewrite. Other variants are unchanged.
Re-run 2026-12-13: reports identical apart from the run date.
**2026-12-17 (side-band retrofit):** every variant re-synthesized; one more flop
(`idle_q`) per variant, cells within about 7 %, SAED90 worst slack -0.81 -> -0.57 ns.
Since 2026-12-17 every variant also runs a pre-scan `dft_drc` (`test_mode_i` Constant 1,
`IP/common/synthesis/designcompiler/claude_dft.tcl`, judged by `dft_drc_check.py`):
32/32 PASS, every flop scan-ready, 0 violations. Each report_<pdk>.txt has a DFT section.
**2026-11-28 (user-approved SAED32 design-rule fix):** every PDK re-synthesized with
`set_ideal_network -no_propagate` on clock and reset, and SAED32 with a DC-only
`set_max_capacitance 5.0` (after `write_sdc`); SAED32 cells +6–8 %, its PrimeTime
max_capacitance violators 174 -> 0. SAED90 moved from -0.56 to -0.81 ns (AHB SV; TNS
-218 -> -314 ns): the reset-derived nets are no longer ideal, so they carry real load.
Gate-level simulation still passes; -0.81 ns accepted (user decision 2026-11-28,
`synthesis/known_issues.md`). Tool: Design Compiler Y-2026.03-SP1. Per-variant
area and timing are in `synthesis/designcompiler/report_<pdk>.txt`.

**SAED90 misses 100 MHz by up to 0.81 ns (0.56 ns before 2026-11-28), and this is accepted.** The
failing paths are the arbiter grant → 69-bit routing mux → output port. Under
SAED90's wire-load models every buffer level of that fan-out costs 2.5–3 ns
of wire delay. Synthesis tuning plus an RTL change (`slv_req` driven by the
registered grant alone) brought it from -1.25 ns to -0.56 ns. Closing the
rest would need registered slave-side fields (about 2× area). See
`synthesis/known_issues.md`.

```bash
python3 synthesis/run_vendor_synth.py --dc     # all four PDKs; --dc90/--dc32/--dc14/--dcsky130 for one
```

### PrimeTime STA (csun.edu only)

`synthesis/run_primetime_sta.py` rechecks the DC netlists, one corner each for
SAED90/32/14 and all three PVT corners for SKY130. Clock: 100 MHz, all 8
variants per target.

| Target | Corner | Worst setup WNS | Worst hold WNS | Setup TNS | DRV violators | Result |
|--------|--------|-----------------|----------------|-----------|---------------|--------|
| SAED90 (90nm) | `saed90nm_max` | -0.570 ns | +0.820 ns | -182.91 ns | 0 | VIOLATED (accepted) |
| SAED32 (32nm) | SS 0.95 V 125 °C | +3.390 ns | +0.240 ns | 0 | 0 | MET |
| SAED14 (14nm) | SS 0.72 V 125 °C | +1.290 ns | +0.130 ns | 0 | 0 (min_capacitance not a design rule) | MET |
| SKY130 `ss_100C_1v60` | 1.60 V, 100 °C | +1.950 ns | +0.850 ns | 0 | 0 | MET |
| SKY130 `tt_025C_1v80` | 1.80 V, 25 °C  | +2.930 ns | +0.440 ns | 0 | 0 | MET |
| SKY130 `ff_n40C_1v95` | 1.95 V, -40 °C | +3.330 ns | +0.300 ns | 0 | 0 | MET |

Results generated 2026-10-10; all targets re-run 2026-11-07 after the AHB
HSIZE change and again 2026-11-14 (AHB SV/VHDL and SAED90 TNS moved), and on
2026-11-28 after the SAED32 design-rule fix. Since 2026-11-28 a target PASSes only with no
design-rule violator (max_transition / max_capacitance / max_fanout, counted by
`IP/common/synthesis/designcompiler/drv_check.py`); before, PASS only meant PrimeTime ran.
Re-run 2026-12-13: reports identical apart from the run date. Re-run 2026-12-17 on the
retrofit netlists (table updated; 6/6 targets, 0 design-rule violators).
Tool: PrimeTime Y-2026.03-SP1.
- SAED14's 280 min_capacitance violators (new 2026-11-07, `bus_matrix_ahb_vhdl`
  only) are core cells that drive the slave-side output ports directly
  (`S_HADDR`, `S_HWDATA`, `S_HWSTRB`, `S_HWRITE`): the STA puts no load on
  output ports, so a weak cell driving only its wire sits just under the
  library's minimum (slack 0.00 at two decimals). A pre-layout constraint
  artifact, accepted (2026-11-15) like the SAED32 one below.
- SAED32's max-capacitance violators (19.7 fF against a 16 fF limit, on the
  grant/select nets; accepted 2026-11-15) are fixed (2026-11-28, user request): SAED32
  input pins have a capacitance range, DC sized with the nominal value and PrimeTime
  checks the top of the range; see `synthesis/known_issues.md`.
- The per-target reports (`synthesis/primetime/report_sta_<target>.txt`) list
  setup WNS, hold WNS and violator counts for each variant.

```bash
python3 synthesis/run_primetime_sta.py     # all six targets; --saed90/--saed32/--saed14/--sky130/--ss/--tt/--ff for one
```

### Post-Synthesis Gate-Level Simulation (csun.edu only)

The full directed suite (82 checks) runs against the DC netlists with SDF
back-annotation in VCS. The SV testbench is used, because the netlist is
Verilog whichever RTL language was synthesized.

| PDK | APB | AHB | AXI4-Lite | Wishbone |
|-----|-----|-----|-----------|----------|
| SAED90 (90nm)  | PASS | PASS | PASS | PASS |
| SAED32 (32nm)  | PASS | PASS | PASS | PASS |
| SAED14 (14nm)  | PASS | PASS | PASS | PASS |
| SKY130 (130nm) | PASS | PASS | PASS | PASS |

Results generated 2026-10-10; AHB re-run on all four PDKs 2026-11-07 (PASS); all re-run
2026-11-28 on the re-synthesized netlists (20/20 PASS); re-run 2026-12-13 (20/20 PASS); re-run 2026-12-17 on the retrofit netlists (PASS).
- SAED90 cell models: since 2026-11-28 the shared corrected copies
  (`IP/common/verification/tools/pdk_cell_models.py`). The vendor `saed90nm.v` gives
  DFFSSRX* reset priority where the liberty gives set priority; the re-synthesized
  `bus_matrix_apb` uses three DFFSSRX1 and hung at zero delay with the vendor model.
- SAED90 passes despite its STA violation, because its failing paths end at
  output ports against an assumed 3 ns external budget. The testbench's slaves
  have no logic between those ports and their flops.
- The testbench files carry `` `timescale 1ns / 1ps ``. Without it they
  inherit a SAED32 cell model's `1ps/1ps` and the clock runs 1000× too fast.
- SKY130's VCS model workarounds are the same as the timer's (patched
  `primitives.v`, `sky130_fd_sc_hd.v` as a `-v` library).

```bash
python3 verification/tools/sim_bus_matrix.py --sim vcs --postsyn --pdk all --proto all
```

### Power Analysis — PrimePower (csun.edu only)

`sim_bus_matrix.py --power` runs the gate-level simulation above, converts its
`vcdplus.vpd` to SAIF, and runs PrimePower (averaged mode) on the netlist with
that activity. Every run annotates 100 % of nets from the SAIF.

Total power in mW at 100 MHz (typical corners):

| PDK (corner) | APB | AHB | AXI4-Lite | Wishbone |
|--------------|-----|-----|-----------|----------|
| SAED90 (typ)              | 0.064 | 0.115 | 0.203 | 0.066 |
| SAED32 (tt 1.05 V 25 °C)  | 0.156 | 0.366 | 0.901 | 0.145 |
| SAED14 (tt 0.8 V 25 °C)   | 0.027 | 0.053 | 0.085 | 0.026 |
| SKY130 (tt 1.8 V 25 °C)   | 0.129 | 0.469 | 1.343 | 0.109 |

APB breakdown (mW):

| PDK | Internal | Switching | Leakage |
|-----|----------|-----------|---------|
| SAED90 | 0.018 | 0.011 | 0.035 |
| SAED32 | 0.028 | 0.002 | 0.126 |
| SAED14 | 0.004 | 0.023 | 0.00005 |
| SKY130 | 0.097 | 0.032 | 0.000002 |

Results generated 2026-10-10; AHB re-run 2026-11-07 after the HSIZE change
(+8-14 %, from the 8 extra flops); all re-run 2026-11-28 on the re-synthesized netlists
(SAED32 +3-16 %: the cells upsized for the 5 fF capacitance limit leak more; the other
PDKs within 5 %); re-run 2026-12-13, all 16 totals unchanged; re-run 2026-12-17 on the retrofit netlists
(totals within about 7 %, table updated). Tool: PrimePower Y-2026.03-SP1.

How to read these numbers:
- **Power follows flip-flop count.** AXI4-Lite has 316 flops, because its
  target adapters register the address, data and responses of both channels.
  Its two target adapters account for about 87 % of its SKY130 power. APB (18
  flops) and Wishbone (14) are almost entirely combinational.
- **SAED32 is leakage-dominated** (81 % for APB). SAED14 and SKY130 are almost
  entirely dynamic.
- **The workload is the directed test suite**, not an application profile. Use
  the numbers as relative comparisons.
- **The flow is pre-layout.** There is no clock tree, and the wires are
  wire-load models, so post-CTS power will be higher.

Reports are in `verification/work/postsyn/<pdk>/<proto>/power/`.

```bash
python3 verification/tools/sim_bus_matrix.py --power --pdk all --proto all
```

## Regression

```bash
python3 verification/tools/run_regression.py     # or: bash verification/regression/run_regression.sh
```

On csun.edu the regression runs:
- VCS and Xcelium (SV + VHDL);
- UVM on VCS;
- VC Formal.

On standard hosts it runs Icarus, GHDL, ModelSim and xsim, all 5 UVM tests on
xsim, and SymbiYosys. In both cases it re-runs lint (`lint_bus_matrix.py`) and
collects the result. Output: `verification/work/regression_results.log`.
Synthesis is not part of the regression; run it with the commands under
Synthesis Results.

csun.edu, 2026-12-17 (side-band retrofit, lane AL): **123/123 PASS**.

csun.edu, 2026-12-13: **108/108 PASS** (98 from `--skip-formal` with VC Formal
collected afterwards; lint is in the 98).

Standard host, 2026-11-13: **151/151 PASS**. That is 144 directed-test rows
(4 simulators, 24 runs), 5 UVM tests on xsim, SymbiYosys and lint.

## Known Limitations

- **No bursts or pipelining:** one single transfer per slave-side grant, and
  AHB SEQ beats are handled as singles.
- **One idle cycle on a slave between grants.**
- **Wishbone transfer abort** (dropping `CYC`/`STB` before `ACK`/`ERR`) is not
  supported.
- **Decode errors use the slave-error response**: AXI4-Lite returns `SLVERR`,
  not `DECERR`.
- **The address width is fixed at 32 bits.**
- **Gate-level, STA and power results cover only the default configuration.**
