# Verification of the claude stream components

Status (2026-12-05): `claude_skid_buffer` (spec `.agents/IP_SPEC_skid_buffer.md` v1.0) verified on
csun.edu (118/118, 2026-11-29) and on the standard host (118/118, incl. Verilator and UVM,
2026-11-30); results below. The csun.edu runs that compile `tasks_stream.sv` (changed after
2026-11-29 for Icarus and Verilator, see "Standard host") passed again on 2026-12-05 (56/56,
"Re-run" below). UVM on VCS 50/50 + mutants 3/3 (2026-12-05, "UVM" below).

The stream FIFO (`claude_fifo_stream`) and the format converter (`claude_stream_fmt`) join this
directory and the same runner (`COMPONENTS` in `verify_stream.py`).

## Layout

| Path | Content |
|---|---|
| `IP/common/design/rtl/{verilog,vhdl}/claude_skid_buffer.*` | the component (SV, VHDL-2008) |
| `IP/common/verification/tasks/tasks_stream.sv` | stream source / sink BFM, SV, `include`-style, Icarus-safe |
| `IP/common/verification/tasks/claude_stream_bfm_pkg.vhd` | the same BFM in VHDL-2008 (`stream_step` per edge); bit-identical beat sequences |
| `IP/common/verification/formal/claude_stream_fv.sv` | port-only stream handshake checker, source or sink role |
| `IP/common/verification/tools/claude_stream_vec.py` | `# claude stream vectors v1` reader / writer / comparator |
| `IP/common/verification/tools/verify_stream.py` | the runner (every flow below) |
| `stream/tb/tb_claude_skid_buffer.{sv,vhd}` | SV bench and pure-VHDL bench |
| `stream/formal/claude_skid_buffer_fv{,_bind}.sv` | formal harness, bound into SV and VHDL |
| `stream/formal/claude_stream_fv_waivers.txt` | reviewed formal waivers |
| `stream/coverage_waivers.txt` | reviewed per-run coverage waivers |
| `stream/lint/` | Verilator flags, SpyGlass projects (one per parameter set), `waivers.md` |
| `IP/common/synthesis/stream/{designcompiler/synth.tcl, primetime/sta.tcl}` | DC / PT scripts |

## Running

Source any IP's `setup.sh` (sets `IP_COMMON_PATH`), then:

```
python3 IP/common/verification/tools/verify_stream.py --sim all --coverage --lint --formal \
        --mutants --dc --sta --gls --jobs 3          # csun.edu, everything
python3 IP/common/verification/tools/verify_stream.py --sim local --lint --fpga --uvm   # standard host
python3 IP/common/verification/tools/verify_stream.py --sim vcs --uvm            # csun.edu: UVM on VCS
python3 IP/common/verification/tools/uvm_common.py --comp skid_buffer --set reg0 # UVM only
python3 IP/common/verification/tools/verify_stream.py --sim vcs --set keep --pair sv-vhdl
```

Results: `stream/results.log` (one line per run), work files in `stream/work/` (`--clean`).

All shared components at once, with the flows this host requires and a stale-result guard:
`python3 IP/common/verification/tools/regression_common.py` (report in
`IP/common/verification/regression/`; `--collect` only reads the results).
`--jobs` is the number of parallel tool runs; keep it at 3 or less on csun.edu.

## What is checked

Bench: `stream source BFM -> DUT -> stream sink BFM`. Pairs (bench-DUT): `sv-sv`, `sv-vhdl`
(SV bench, VHDL DUT), `vhdl-vhdl` (pure-VHDL bench). Parameter sets: `default` (DW 16, UW 2),
`dw1_uw0`, `keep` (DW 32, IW 4, HAS_KEEP 1), `dw128`, `reg0`.

- **BFMs:** every beat compared in order, field for field; handshake rules 3 (stable until
  accepted) and 5 (tvalid low in reset) and the tkeep packed rule on the DUT output. Absent
  optional inputs carry random bits, which the DUT must ignore; absent outputs must be 0
  (spec D-S1).
- **Contract monitor** (both benches), every edge, from beats held = accepted - delivered:
  `REG = 1`: `s_data_tready == (held < 2)`, `m_data_tvalid == (held > 0)`, `held <= 2`, both
  outputs 0 in reset; `REG = 0`: outputs equal inputs. This fixes latency, throughput,
  capacity and back-pressure timing exactly.
- **Tests:** `full_rate` (1 beat per clock, latency = REG), `fill_drain`, `ready_toggle`,
  `valid_gaps`, `random` (3 seeds, 30 % gaps and stalls), `sideband` (walking ones / zeros on
  every field), `reset_mid` (reset holding 0, 1, 2 beats).
- **Vector pass** (every run): 1000 random beats from `claude_stream_vec.py`, sent with random
  gaps / stalls; the delivered beats are written and compared bit-exactly in Python.
- **Mutants** (`--mutants`): three broken copies of the SV RTL (spec list); each must fail
  formal and the VCS simulation.

The SV bench drives every input, reset included, at the rising clock edge, and the clock starts
at 0 with its first rising edge a full period after time 0 (an X -> 1 at time 0 would count as
an edge): the gate-level netlists are constrained for inputs 3 ns
after the edge, and SAED90's reset fan-out needs about 7 ns (a falling-edge reset failed
SAED90 gate-level simulation with SDF, 2026-11-29).

## Results (csun.edu, 2026-11-29)

One clean run, `verify_stream.py --sim all --coverage --lint --formal --mutants --dc --sta --gls
--jobs 3`: **118/118 PASS**, 20 SKIPPED (Icarus, GHDL, xsim, ModelSim, Verilator, Yosys: not on
csun.edu).

| Flow | Result |
|---|---|
| VCS, `sv-sv` + `sv-vhdl`, 5 sets (tests + vector pass) | 10/10 |
| Xcelium, `sv-sv` + `sv-vhdl`, 5 sets | 10/10 |
| VCS-MX, pure-VHDL bench, 5 sets | 5/5 |
| Coverage, every run after waivers | 10/10 at 100.00 (SV: no waiver; VHDL: 69 waived constants, lowest urg 43.67 for `reg0`) |
| Coverage, merged | SV 100.00, VHDL 93.56 |
| SpyGlass `lint/lint_rtl`, 5 sets | 5/5, 0 findings |
| Parameter checks (VCS: 6 out-of-range sets + control) | 7/7 |
| VC Formal, 5 configurations x SV / VHDL | 10/10 (waivers above) |
| Mutants (formal and VCS both kill each) | 3/3 |
| Design Compiler, 4 variants x 4 PDKs | 16/16, 0 latches, 0 input-to-output paths, `dft_drc` clean |
| PrimeTime (SAED90/32/14, SKY130 ss/tt/ff) | 24/24, worst setup +0.020 ns (SAED90 `_dw128`) |
| Gate-level with SDF | 16/16 |

Default size: 41 flops (2 x 19 beat bits + 3); SAED32 457 um2, SKY130 1363 um2.

### Re-run (csun.edu, 2026-12-05): bench edits of 2026-11-29/30

`verify_stream.py --sim all --coverage --mutants --gls --jobs 2` with the edited
`tasks_stream.sv`: **56/56 PASS**, 5 SKIPPED (Icarus, Verilator, GHDL, xsim, ModelSim: not on
csun.edu). Same results as 2026-11-29 for every flow that compiles the file: VCS 10/10, Xcelium
10/10, VCS-MX pure-VHDL bench 5/5, coverage 10/10 at 100.00 after waivers (69 waived, 0 open,
0 unused; merged SV 100.00, VHDL 93.56), mutants 3/3 (formal and VCS both kill each),
gate-level with SDF 16/16. Formal, DC, PrimeTime and SpyGlass do not compile the file; their
2026-11-29 results stand.

## Code coverage

VCS, `line+cond+fsm+tgl+branch`, DUT module only (`-cm_noconst -cm_seqnoconst`), the bench's
tests and the vector pass merged per run. Gate 1: every run >= 90 after the reviewed waivers
(`coverage_waivers.txt`); gate 2: all runs of a DUT language merged (urg `-flex_merge
modules`, no waivers) >= 90. The SV DUT needs no waiver. The VHDL DUT's waivers are all
constants VCS does not filter out of VHDL: absent outputs (constant 0), the elaboration-time
generic checks, and under `reg0` the not-elaborated `gen_reg` branches.

## Formal

VC Formal FPV, SV and VHDL, configurations: default, `REG = 0`, `DW 1 / UW 0`,
`DW 32 / IW 4 / HAS_KEEP 1`, ready-less sink (`HAS_READY = 0`, harness only). Properties:
`claude_stream_fv` on both ports (input: source rules assumed; output: asserted), and the
harness: `a_held_max`, `a_ready_exact`, `a_valid_exact`, `a_full_rate`, `a_data` (shadow queue:
order, no loss, no duplicate, every field), `a_absent_zero`, `a_wire` (`REG = 0`),
`a_readyless_in`. Waived: `p_valid_reset` (vacuous: the flow holds reset inactive after its
reset simulation; rule 5 is checked in simulation) and, ready-less only, the stall / full
items that a sink with `tready` tied high cannot reach.

## Synthesis

DC variants: `claude_skid_buffer`, `_dw128`, each from SV and VHDL (`_vhdl`), at 100 MHz with
30 % I/O budgets, on SAED90 / SAED32 / SAED14 / SKY130; each netlist module is renamed to the
variant name. Gates: timing, no design-rule violator, no latch, no input-to-output path
(`IN2OUT 0`: REG = 1 cuts every path), clean pre-scan `dft_drc`. SAED32 keeps the shared
DC-only `max_capacitance 5.0`; SKY130 gets a DC-only `max_transition 1.42` (a VHDL load-enable
net with fan-out 17 was left at 1.53 ns of the library's 1.5 ns). PrimeTime signs off
against the library limits.

## UVM (`--uvm`, 2026-11-30)

`stream/uvm/` with the shared agents of `tasks/uvm/` (`claude_uvm_stream_pkg`: source and sink
agents, monitor with the stream output rules); runner `tools/uvm_common.py`, also run by
`verify_stream.py --uvm`. Bench `tb_skid_buffer_uvm.sv` (DUT parameters from the top, SV or
VHDL DUT), environment and tests `skid_buffer_uvm_pkg.sv`:

- Scoreboard: every delivered beat equals the next accepted one (absent outputs 0), at most
  CAP held, a reset drops what was held, nothing left at the end; in full-rate mode one beat
  per clock and latency exactly REG. Same-edge handshakes (`REG = 0`) are matched in either
  monitor order.
- Coverage: input / output handshake states, fill level 0..CAP, tlast; the random test
  requires every reachable bin.
- Tests: `skid_random_test`, `skid_full_rate_test`, `skid_backpressure_test`,
  `skid_ready_toggle_test`, `skid_reset_test`.
- Mutants (`uvm_common.py --mutants`): the three spec mutants, each killed.

Results (xsim 2023.2, `--O0`): **50/50** (5 tests x 5 parameter sets x SV / VHDL DUT),
mutants **3/3** killed. VCS Y-2026.03-SP1 (csun.edu, 2026-12-05, `uvm_common.py --sim vcs`):
**50/50**, mutants **3/3** killed. First VCS run: the runner now compiles the UVM library in
its own `vlogan -ntb_opts uvm-1.2` step first, and `cg_last` got `option.per_instance = 1`
(user-approved bench edit; without it VCS returns 0 from `get_inst_coverage()` though every
bin is hit, so `skid_random_test` failed). xsim re-run with that edit (standard host,
2026-12-07): **50/50**, mutants **3/3** killed.

## Standard host

2026-11-30, `verify_stream.py --sim local --lint --fpga --uvm`: **118/118 PASS** (UVM rows
in "UVM" above).

| Flow | Result |
|---|---|
| Icarus (OSS CAD Suite 13.0-devel), `sv-sv`, 5 sets (tests + vector pass) | 5/5 |
| Verilator 5.043 (`--binary --timing`), `sv-sv`, 5 sets (tests + vector pass) | 5/5 |
| GHDL, pure-VHDL bench, 5 sets | 5/5 |
| xsim, `sv-sv` + `sv-vhdl`, 5 sets | 10/10 |
| ModelSim, `sv-sv` + `sv-vhdl`, 5 sets | 10/10 |
| Verilator `-Wall`, GHDL analysis + synthesis, per set | 5/5, 5/5 |
| Parameter checks (Verilator + GHDL, out-of-range sets) | 6/6 |
| Yosys (SV), Yosys + GHDL plugin (VHDL), per set | 5/5, 5/5 |
| Vivado (xc7z010, OOC), Quartus (5CSEMA4U23C6), SV and VHDL | 2/2, 2/2 |

Bench fixes (`tasks/tasks_stream.sv`, shared bench code, behaviour unchanged): for Icarus, the
vector loader passed string-valued `?:` expressions as task arguments, which crashes Icarus
13.0-devel (`ivl` assertion in `draw_eval_vec4`) whenever `UW` or `IW` > 0; they are `if` /
`else` now. The same edit also removed `continue`, `return` from a task and `$fgets` into a
`string` (older Icarus rejects them). For Verilator, whose `$sscanf` returns -1 when a line has
fewer fields than the format, the loader counts the fields first (`str_n_fields`). Checked: corrupt vector lines are still reported. VCS
and Xcelium compile this file; their csun.edu sim / coverage / mutant / gate-level runs passed
again on 2026-12-05 (56/56); formal, DC, PrimeTime, SpyGlass and the pure-VHDL bench do not use it.
