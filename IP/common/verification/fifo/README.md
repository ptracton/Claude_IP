# Verification of `claude_fifo_sync` (native interface)

Status (2026-12-01): RTL and verification written on the standard host; standard-host flows
being run (results below). **csun.edu flows not run yet** (VCS / Xcelium / VCS-MX, coverage,
SpyGlass, VC Formal, formal mutants, Design Compiler, PrimeTime, gate level, UVM on VCS):
queued in `.agents/handoff.md`, "csun.edu: DO THESE FIRST".

Spec: `.agents/IP_SPEC_fifo.md` (v1.1). The bus versions (`fifo_sync_<proto>`,
`IP/system/fifo`) are verified by that IP's own flow.

## Layout

| Path | Content |
|---|---|
| `IP/common/design/rtl/{verilog,vhdl}/claude_fifo_sync.*`, `vhdl/claude_fifo_pkg.vhd` | the component |
| `IP/common/verification/tools/verify_fifo.py` | the runner (group description; flows in `verify_comp.py`) |
| `fifo/tb/tb_claude_fifo_sync.{sv,vhd}` | SV bench (RTL and gate level) and pure-VHDL bench |
| `fifo/tb/sram_macro_dp_sim.vhd` | VHDL simulation stand-in for the sram's `sram_macro_dp` dispatcher (generic model only; synthesis uses the real one) |
| `fifo/formal/claude_fifo_sync_fv{,_bind}.sv` | VC Formal harness (SV and VHDL DUT) |
| `fifo/uvm/` | UVM bench (`tb_fifo_uvm.sv`, `fifo_uvm_if.sv`, `fifo_uvm_pkg.sv`) |
| `fifo/lint/verilator.flags` | Verilator lint flags |
| `IP/common/synthesis/comp/` | shared DC / PT scripts (`COMP_MACROS` / `PT_MACROS` for the SRAM style) |

## Running

Source any IP's `setup.sh`, then (the runner caps itself at 10 GB of RAM in a cgroup and
defaults to `--jobs 1` on the standard host):

```
python3 IP/common/verification/tools/verify_fifo.py --sim local --lint --fpga --uvm --mutants   # standard host
python3 IP/common/verification/tools/verify_fifo.py --sim all --coverage --lint --formal \
        --mutants --dc --sta --gls --uvm --jobs 3                                           # csun.edu
python3 IP/common/verification/tools/verify_fifo.py --sim ghdl --set ecc_fwft_ram           # one run
```

Results: `fifo/results.log`; work files in `fifo/work/` (`--clean`).

## What is checked

Parameter sets (`verify_fifo.py` `SETS`): DEPTH 1, 2, 3, 16, 17, 1000 (RAM); W 1, 8, 16, 32,
129, 1024; FWFT 0 / 1 x MEM_STYLE 0 / 1 / 2 (generic sram macro model) x ECC_EN 0 / 1,
including the corner cases DEPTH 1 with FWFT, FWFT prefetch with DEPTH 3 (below the full-rate
depth), ECC with W 1.

- **Benches (SV and VHDL, identical):** a reference model checked at every clock: count,
  full, empty (FWFT 0: count = 0; FWFT 1: rd_data valid, prefetch latency bounded by the
  spec), almost_full / almost_empty (threshold of the previous cycle), overflow / underflow,
  rd_data (FWFT 0: the entry popped RL edges earlier, held, 0 after reset / clr; FWFT 1: the
  head, 0 while empty), ecc_corr / ecc_uncorr (one pulse per delivered entry with an injected
  error, at the spec's time). Ignored inputs (test_mode_i, scan_en_i, ecc_inj without ECC) get
  random bits. Directed tests: fill_drain, overflow_underflow, simul_full, simul_empty,
  full_rate (180 pops in 180 cycles where the spec promises one per clock), thresholds,
  latency (write into an empty FIFO -> not empty after exactly WLAT edges), ecc, clr_mid,
  reset_mid, random (3 seeds x 3 traffic mixes, thresholds changed at run time).
  Bench timing: inputs change at the rising edge (Verilator: 1 ns later, `CLAUDE_TB_DRV`,
  as the shared BFMs), the SV monitor checks at the falling edge.
- **Formal (VC Formal, SV and VHDL):** count = pushes - pops, count <= DEPTH, full / empty
  consistent, never both, sticky flags exact, FWFT entry visible within WLAT, tracked entry
  (a free sequence number) comes back bit for bit as the pop with the same number (order, no
  loss, no duplicate), no uncorrectable pulse with single-bit injection only. Configurations:
  DEPTH 3 standard, DEPTH 4 FWFT, DEPTH 5 FWFT RAM, DEPTH 3 ECC, DEPTH 5 FWFT RAM ECC, DEPTH 4
  SRAM ECC; W 8.
- **Mutants (spec):** pointer wrap one entry early, full decoded from the pointers, FWFT prefetch
  ignoring reads in flight, ECC decoder bypassed. Each must be killed by formal, by simulation
  and by a UVM test.
- **UVM (`fifo/uvm/`):** driver at the falling edge, monitor at the rising edge, scoreboard with
  the benches' model; coverage of fill level x access, refused accesses. Tests
  `fifo_random_test` (100 % of the coverage bins), `fifo_full_rate_test`,
  `fifo_fill_drain_test`, `fifo_clr_reset_test`, `fifo_ecc_test`; sets default, d3, fwft,
  fwft_ram, ecc, ecc_fwft_ram, sram; DUT SV and VHDL.
- **Lint:** Verilator `-Wall`, GHDL analysis + synthesis, Yosys (SV, GHDL plugin) per set;
  SpyGlass on csun.edu; out-of-range parameters (W, DEPTH, FWFT, MEM_STYLE, TECH, ECC_EN,
  W with SRAM / ECC, CW) must stop elaboration.
- **Synthesis:** DC variants W 32 x DEPTH 16 / 17, with and without ECC (flops), and W 32 x 256
  SRAM with ECC (per-PDK macro, `TECH` set by the runner), SV and VHDL, the usual gates;
  PrimeTime; gate-level simulation with SDF (sram macro models from `pdk_sram_models.py`).
  Vivado / Quartus: flops, and MEM_STYLE 1 must infer RAM (block / distributed RAM, Quartus
  memory bits).

## Results

### Standard host (2026-12-01)

One run, `verify_fifo.py --sim local --lint --fpga --uvm --mutants` (sequential, 10 GB cgroup
cap, peak 1.6 GB, 27 min): **386/386 PASS**, 0 skipped.

| Flow | Result |
|---|---|
| Icarus, Verilator (`sv-sv`), 26 sets each | 26/26, 26/26 |
| GHDL (pure-VHDL bench), 26 sets | 26/26 |
| xsim, ModelSim (`sv-sv` + `sv-vhdl`), 26 sets each | 52/52, 52/52 |
| Verilator `-Wall`, GHDL analysis + synthesis, per set | 26/26, 26/26 |
| Parameter checks (Verilator + GHDL, out-of-range sets) | 10/10 |
| Yosys (SV), Yosys + GHDL plugin (VHDL), per set | 26/26, 26/26 |
| Vivado / Quartus, flops + RAM (inference checked) + RAM ECC FWFT, SV and VHDL | 6/6, 6/6 |
| UVM (xsim), 7 sets x SV / VHDL DUT x 5 tests | 70/70 |
| UVM mutants (4) | 4/4 killed |
| Simulation mutants (Icarus; formal kill on csun.edu) | 4/4 killed |

Found and fixed on the way (all in the benches / runner, no RTL behaviour change): bench races
at the clock edge (drive skew under Verilator, falling-edge monitor), ModelSim `-G` hitting
every generic of a name (now path-qualified), Quartus rejecting a VHDL generic whose default
uses an earlier generic (the derived `CW` generic removed; ports use the expression).
