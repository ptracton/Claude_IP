# Verification of the claude stream components

Status (2026-11-29): `claude_skid_buffer` (spec `.agents/IP_SPEC_skid_buffer.md` v1.0) verified on
csun.edu; results below. Standard-host tools (Icarus, GHDL, xsim, ModelSim, Verilator, Yosys,
Vivado, Quartus) have not run this code yet: the runners are written, see "Standard host".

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
python3 IP/common/verification/tools/verify_stream.py --sim local --lint --fpga   # standard host
python3 IP/common/verification/tools/verify_stream.py --sim vcs --set keep --pair sv-vhdl
```

Results: `stream/results.log` (one line per run), work files in `stream/work/` (`--clean`).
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

## Standard host

Not run yet (no such tools on csun.edu): `--sim local` (Icarus `sv-sv`, GHDL `vhdl-vhdl`,
xsim / ModelSim `sv-sv` + `sv-vhdl`), `--lint` (Verilator `-Wall` and GHDL synthesis per
parameter set, Yosys SV and GHDL plugin, parameter checks), `--fpga` (Vivado, Quartus). The
code was reviewed against `rtl.md` 4g and the Icarus-safe bench rules.
