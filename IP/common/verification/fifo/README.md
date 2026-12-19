# Verification of `claude_fifo_sync` (native interface)

Status (2026-12-06): standard-host flows (2026-12-01) and csun.edu flows (2026-12-06, first
run) pass; results below. The RTL pointer refactor and the bench / runner edits from the
csun.edu run still need a standard-host re-run (`.agents/handoff.md`, "Standard host: re-run
queue").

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

### csun.edu (2026-12-11, re-run after D-F11)

`verify_fifo.py --sim all --coverage --lint --formal --mutants --uvm --jobs 2` (no DC / PT /
gate level: D-F11 adds only elaboration checks, same netlist): **313/313 PASS**, 86 skipped
(standard-host tools), 4 h 50 min.

| Flow | Result |
|---|---|
| VCS, Xcelium (`sv-sv` + `sv-vhdl`), VCS-MX (`vhdl-vhdl`), 26 sets incl. `ecc_fwft_ram_d4` | 52/52, 52/52, 26/26 |
| Code coverage, per run and merged | 54/54 (lowest per run 94.24 %; merged SV DUT 98.86 %, VHDL DUT 99.16 %) |
| SpyGlass, parameter checks (two new D-F11 out-of-range cases) | 26/26 (0 findings), 13/13 |
| VC Formal, 6 configurations x SV / VHDL | 12/12. Bounded `a_order` (floor 32): ECC DEPTH 3 (depth 44 SV), FWFT + RAM DEPTH 5, FWFT + RAM + ECC DEPTH 4 SV |
| Mutants: VC Formal and VCS | 4/4 killed by both |
| UVM on VCS, UVM mutants | 70/70, 4/4 |

The run of 2026-12-09 had ended 311/315. Two causes:
- **Coverage:** a stale coverage database of the set `ecc_fwft_d1`, removed on 2026-12-08, was
  still in `work/` and was merged with current-RTL line numbers. Fixed in
  `verify_comp.coverage_flow`: a set the component no longer defines is ignored with a NOTE.
- **Formal:** three ECC standard-read jobs stopped at depth 27–31 (floor 32) with three jobs in
  parallel, with no counterexample. They now get 1 h (`formal_max_time` `*_ecc_en1`, user
  decision 2026-12-11).

### csun.edu (2026-12-06, first run)

The full run `verify_fifo.py --sim all --coverage --lint --formal --mutants --dc --sta --gls --uvm
--jobs 2` (run 4, after the fixes below) gave **449/451 PASS**, 86 skipped (standard-host
tools). The 2 failures were formal on the FWFT + RAM + ECC configuration, below the
bounded-proof floor.
That configuration then moved to DEPTH 4 (user decision), and formal was run again
(`--formal`, run 6, and `--formal-job` for the one job that lost out to CPU sharing, run 7):
**12/12 configurations x SV / VHDL PASS**.

| Flow | Result |
|---|---|
| VCS (`sv-sv` + `sv-vhdl`), Xcelium (`sv-sv` + `sv-vhdl`), 26 sets | 52/52, 52/52 |
| VCS-MX, pure-VHDL bench (`vhdl-vhdl`), 26 sets | 26/26 |
| Code coverage (VCS / urg), per run (gate: each run, after waivers) | 52/52 (lowest 94.8 %); merged SV DUT 98.86 %, VHDL DUT 99.50 % (target 90) |
| SpyGlass (SV), parameter checks | 26/26 (0 findings, no waiver on the pointers), 11/11 |
| VC Formal, 6 configurations x SV / VHDL | 12/12 (runs 6 and 7). Proven outright: flops DEPTH 3, FWFT DEPTH 4, FWFT + RAM + ECC DEPTH 4, SRAM + ECC. `a_order` bounded (waiver floor 32), every other assertion proven: FWFT + RAM DEPTH 5 (depth 54 / 57), ECC DEPTH 3 (depth 33 / 32) |
| Mutants (4): VC Formal and VCS | 4/4 killed by both (every one by `a_order`) |
| Design Compiler, 4 PDKs x 5 variants x SV / VHDL | 34/40 + 6 SAED90 ECC known (accepted) |
| PrimeTime (SAED90 / 32 / 14, SKY130 ss / tt / ff) | 54/60 + 6 SAED90 ECC known |
| Gate level with SDF (SV bench), 4 PDKs | 34/40 + 6 SAED90 ECC known |
| UVM on VCS: 7 sets x SV / VHDL DUT x 5 tests; UVM mutants | 70/70; 4/4 killed |

Accepted, user decisions 2026-12-06:
- **SAED90 timing with ECC:** the three ECC variants miss 100 MHz on SAED90 (DC / PT
  -28 to -57 ns), because of the wire-load model that their area selects.
  - Details: `IP/common/synthesis/comp/known_issues.md`.
  - The runner reports these lines as `KNOWN:` (`known_failures` in `verify_fifo.py`).
  - Only a setup failure, or a gate-level bench failure caused by it, is accepted.
- **Bounded proof of `a_order`:** `formal/formal_waivers.txt` waives an inconclusive
  `a_order` on the RAM, SRAM and ECC configurations only when the search reached depth 32
  with no counterexample. The black-box harness cannot state what is stored in those read
  pipelines.
  - The flop configurations prove `a_order`.
  - So does FWFT + RAM + ECC at DEPTH 4; at DEPTH 5 it reached only depth 26 / 27 in 4 h.

Fixed on the way:
- **RTL** (user: refactor, don't waive):
  - The storage and output-buffer pointers use the two-process form.
  - `empty_d` is decoded per read path.
  - The `W528` pragma on `unused_a_rdata` wraps the port connection, where SpyGlass reports
    it. Behaviour is unchanged.
- **Synthesis** (shared comp `synth.tcl`, `drv_check.py`):
  - SAED32 compiles against `max_capacitance` 4.9 and reports against 5.0.
  - DC writes the nets on the SRAM macro pins (`<name>_macro_nets.rpt`).
  - The DC, PrimeTime and `dft_drc` judges leave out vendor macro-pin limits and TEST-451
    macro black boxes, as the sram does.
- **Coverage:** VCS-MX instruments VHDL if-generate branches that are not elaborated. The
  runner drops them using the `vhdl_generates` map (and fails if such code is ever covered).
  `coverage_waivers.txt` (reviewed) holds only items that are constant by construction.
- **Formal harness:**
  - `c_corr` is only checked with ECC.
  - In the DIRECT FWFT path, `a_empty_direct` replaces `a_visible`, which was vacuous there.
  - The sequence counters are now 4 bits.
  - New lemmas `l_seq`, `l_tvalid` and `l_due` are proven and then assumed
    (`formal_assume_proven`).
- **Formal runner** (`verify_comp.py`):
  - `formal_max_time` sets a per-configuration time limit (4 h for FWFT + RAM + ECC).
  - The longest jobs start first.
  - At most `cpu_count / 4` formal jobs run at once.
  - `--formal-job` re-runs only the named jobs.
- **UVM:** the covergroup sets `option.per_instance = 1` (the same as the skid buffer,
  user-approved class of edit).
- **Mutants:** `wrap_off_by_one` now targets the two-process pointer code.

### Standard host (2026-12-01; re-run 2026-12-07, 2026-12-08)

2026-12-18, after the 2026-12-11 csun.edu changes (shared DC `synth.tcl`, `verify_fifo.py`) and the 2026-12-18 `verify_comp.py` `fpga_flow` change (new optional keys, unused here): same command through `regression_common.py --comp fifo_sync`, **388/388 PASS**, 0 skipped, 27 min.

2026-12-08, after the D-F11 parameter rule (`IP_SPEC_fifo.md` v1.3: FWFT with RAM / SRAM / ECC
needs `DEPTH` >= 2 + `RL`, so `full` and `empty` are never high together; set `ecc_fwft_d1`
replaced by `ecc_fwft_ram_d4`, two new `param-check` cases): same command with `--jobs 2`,
**388/388 PASS**, 0 skipped, 17 min, peak 1.6 GB. No logic change.

2026-12-07, on the refactored RTL (two-process pointers, `empty_d`, W528 idiom) with the
csun.edu UVM / mutant edits above: same command, **386/386 PASS**, 0 skipped, 27 min, system
memory peak +2.0 GB over baseline. Every row of the table below repeated with the same count
(Yosys / Vivado / Quartus incl. RAM inference on the refactored RTL).

2026-12-01: one run, `verify_fifo.py --sim local --lint --fpga --uvm --mutants` (sequential, 10 GB cgroup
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
