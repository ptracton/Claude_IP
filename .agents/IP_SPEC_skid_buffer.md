# `claude_skid_buffer` — 2-entry stream register slice — v1.1 2026-11-29

Spec version: **1.1** (see "Change log" at the end).

Location: `.agents/IP_SPEC_skid_buffer.md` (all interface specs live in `.agents/`; the RTL
headers point here).

Status: approved 2026-11-29 (user accepted all four recommendations D-S1 … D-S4), Phase 0.2
of `.agents/IP_PLAN.md` (§10.4, §3.3). Implemented and verified on csun.edu 2026-11-29
(118/118, `IP/common/verification/stream/README.md`); the standard-host run (`verify_stream.py
--sim local --lint --fpga`) is still open. The stream rules it implements are in
`IP_SPEC_stream.md` (v1.2); this file adds nothing to them, it only fixes how the component
meets them.

---

## Purpose

`claude_skid_buffer` cuts every combinational path through a claude stream connection while
keeping full throughput. It is what `REG_IN = 1` and `REG_OUT = 1` mean in
`IP_SPEC_stream.md` ("Boundary registering"):

- `s_data_tready` comes from a flop (the `REG_IN` requirement);
- `m_data_tvalid` and the whole payload come from flops, and `m_data_tready` goes only
  into flops (the `REG_OUT` requirement);
- one beat per clock in every valid / ready pattern; latency 1 cycle.

One component does both jobs, so a block instantiates the same cell on its input and on its
output. It is also usable on its own as a pipeline stage between two blocks of a chain (it
has the chain port names, rule 1 of "Streaming block structure").

First users: the DSP shell and every streaming block (`REG_IN` / `REG_OUT`),
`claude_fifo_stream`, `claude_stream_fmt`, the stream switch.

```
             ┌─────────────────────── claude_skid_buffer ───────────────────────┐
             │                                                                  │
s_data_tdata ┼──┬──────────────────────────►┐                                   │
 (+ payload) │  │                           │mux──► [ main ] ───────────────────┼─► m_data_tdata (+ payload)
             │  └──► [ skid ] ─────────────►┘        main_valid ──────────────────┼─► m_data_tvalid
             │                                                                  │
s_data_tready◄── [ s_ready ]  ◄── control (EMPTY / ONE / TWO) ◄──────────────────┼── m_data_tready
             │                                                                  │
             └──────────────────────────────────────────────────────────────────┘
```

---

## Parameters

The stream interface parameters of `IP_SPEC_stream.md`, once (input and output have the same
format: the cell never changes the data), plus `REG`.

| Parameter | Default | Range | Meaning |
|---|---|---|---|
| `DW` | 16 | 1 … 4096 | `tdata` width |
| `UW` | 2 | 0 … 64 | `tuser` width (0 = no `tuser`) |
| `IW` | 0 | 0 … 16 | `tid` width (0 = no `tid`) |
| `HAS_KEEP` | 0 | 0, 1 | `tkeep` present; 1 needs `DW` a multiple of 8 |
| `REG` | 1 | 0, 1 | 1 = 2-entry skid buffer (below); 0 = pass-through wires, no flops (latency 0, combinational both ways) |

`REG = 0` lets a block instantiate the cell unconditionally and pass `REG_IN` / `REG_OUT`
straight to it, instead of writing its own generate around it.

Every range is checked at elaboration in both languages (`rtl.md` §4f), with these
messages: `claude_skid_buffer: <PARAM> = <v> out of range [a, b]`, and
`claude_skid_buffer: HAS_KEEP = 1 needs DW a multiple of 8`.

Format parameters (`FMT`, `W`, `FRAC_W`, …) are not needed: the cell moves bits and never
looks at them.

---

## Ports

| Port | Dir | Width | Meaning |
|---|---|---|---|
| `clk` | in | 1 | clock (one domain; the cell never crosses clocks) |
| `rst_n` | in | 1 | synchronous active-low reset |
| `s_data_tvalid` | in | 1 | input beat valid |
| `s_data_tready` | out | 1 | input beat accepted (from a flop when `REG = 1`) |
| `s_data_tdata` | in | `DW` | |
| `s_data_tlast` | in | 1 | |
| `s_data_tuser` | in | `UW_P` | `UW_P = max(UW, 1)`, see below |
| `s_data_tid` | in | `IW_P` | `IW_P = max(IW, 1)` |
| `s_data_tkeep` | in | `KW_P` | `KW_P = HAS_KEEP ? DW/8 : 1` |
| `m_data_tvalid` | out | 1 | output beat valid (from a flop when `REG = 1`) |
| `m_data_tready` | in | 1 | output beat accepted |
| `m_data_tdata` | out | `DW` | from a flop when `REG = 1` |
| `m_data_tlast` | out | 1 | " |
| `m_data_tuser` | out | `UW_P` | " |
| `m_data_tid` | out | `IW_P` | " |
| `m_data_tkeep` | out | `KW_P` | " |

Names and clock / reset follow the existing common primitives (`claude_sync`:
`clk`, `rst_n`) and the stream chain names (`s_data_*` / `m_data_*`).

**Absent optional signals** (`UW = 0`, `IW = 0`, `HAS_KEEP = 0`). SystemVerilog cannot remove
a port by parameter, and the stream spec's "no port" cannot be written portably in either
language. Convention for this cell **and every later stream component** (decision D-S1, approved): the port is still present, 1 bit wide; the input is ignored (sunk into an
`unused_*` signal, `rtl.md` §4h) and the output is driven 0. No flop is spent on it. A
block that has no such signal leaves the input open or tied to 0 and ignores the output.

**DFT:** no `test_mode_i` / `scan_en_i` ports, the same as the bus cells
(`IP_SPEC_mem_bus.md`): no clocks, generated resets, oscillators, memories or secrets.
Rule 3 (no latches, no loops) and rule 6 (ordinary flops) are all that apply.

---

## Behavior (`REG = 1`)

### Storage

Two payload registers, each holding one whole beat (`tdata`, `tlast`, `tuser`, `tid`,
`tkeep`):

- **main**: drives `m_data_*`. `m_data_tvalid` = main is full.
- **skid**: catches the one beat that arrives in the cycle the output stalls, because
  `s_data_tready` was already high (it is registered, so it cannot drop in the same cycle).

A third flop, `s_ready_q`, drives `s_data_tready` directly (no gate after it).

### State machine (two-process form, `rtl.md` §4h)

`s_xfer = s_data_tvalid & s_data_tready`, `m_xfer = m_data_tvalid & m_data_tready`.

| State | Meaning | `m_data_tvalid` | `s_data_tready` |
|---|---|---|---|
| `EMPTY` | nothing held | 0 | 1 |
| `ONE` | main full, skid empty | 1 | 1 |
| `TWO` | main and skid full | 1 | 0 |

| From | Condition | Action | To |
|---|---|---|---|
| `EMPTY` | `s_xfer` | main ← input | `ONE` |
| `ONE` | `s_xfer & m_xfer` | main ← input | `ONE` |
| `ONE` | `s_xfer & !m_xfer` | skid ← input; `s_ready_q` ← 0 | `TWO` |
| `ONE` | `!s_xfer & m_xfer` | — | `EMPTY` |
| `TWO` | `m_xfer` | main ← skid; `s_ready_q` ← 1 | `ONE` |
| any | otherwise | hold | same |

(In `TWO`, `s_data_tready` is 0, so `s_xfer` cannot happen.)

### Properties

| Property | Value |
|---|---|
| Latency | 1 cycle (a beat accepted at edge *n* is offered from edge *n*; it can leave at edge *n* + 1) |
| Throughput | 1 beat per clock whenever `m_data_tready` is high; never lower than the sink allows |
| Capacity | 2 beats |
| Back-pressure | `s_data_tready` drops one cycle after the output stalls with a beat in main and a new beat accepted; rises one cycle after the output moves again |
| `s_data_tready` vs `s_data_tvalid` | independent (flop), rule 4 of the stream handshake |
| `m_data_tvalid` vs `m_data_tready` | independent (flop), rule 2 |
| Ordering | strict FIFO; no beat lost or duplicated (stream spec: "Blocks never lose or duplicate data") |
| `tlast`, `tuser`, `tid`, `tkeep` | carried with their beat, unchanged |
| Combinational paths | none between `s_*` and `m_*`. `m_data_tready` reaches only flop enables and the skid / main mux selects |
| Area | 2 × (`DW` + 1 + `UW` + `IW` + `KW`) payload flops + 3 control flops (2-bit state, `s_ready_q`; `m_data_tvalid` is state bit 0) |

`m_data_tvalid` must come from a flop, not a state decode. The encoding is therefore
chosen so that it is one state bit (`ONE` = `01`, `TWO` = `11`, `EMPTY` = `00`, bit 0 =
`m_data_tvalid`), and `s_ready_q` is its own flop (it equals `!state[1]`, but a separate
flop keeps `s_data_tready` free of any gate).

### Reset

While `rst_n` is low: state `EMPTY`, `m_data_tvalid` = 0 (stream rule 5) and
`s_data_tready` = 0, so no beat is taken while the cell is in reset. `s_data_tready` rises
at the first edge after reset is released.

Every flop is reset, payload included (payload to 0), as in all the existing RTL: the
outputs are never X in Icarus / GHDL, and the cost is a reset term on 2 beats.

### Ready-less streams (`HAS_READY = 0`)

No parameter is needed. A ready-less sink ties `m_data_tready` to 1; the cell then never
leaves `ONE` / `EMPTY`, `s_data_tready` stays 1 after reset (the "ready-less sink holds
`tready` high" rule is met by the cell's own input) and the cell is a plain 1-cycle pipeline
register. A ready-less source ignores `s_data_tready`, which is never 0 in this case.

### Clock gating and power

The payload registers load only on their enable (main: a load, skid: a capture), so Design
Compiler can gate them. There is no `idle_o`; the cell is idle whenever `m_data_tvalid` is
0, which the enclosing block reports in its own `idle_o`.

---

## Behavior (`REG = 0`)

`m_data_* = s_data_*` (forward signals), `s_data_tready = m_data_tready`. `clk` and `rst_n`
are unused (sunk into `unused_*`). Latency 0. The enclosing block's README lists the
combinational paths, as for any `REG_IN` / `REG_OUT` = 0 boundary.

---

## Files

| File | Content |
|---|---|
| `IP/common/design/rtl/verilog/claude_skid_buffer.sv` | SV RTL |
| `IP/common/design/rtl/vhdl/claude_skid_buffer.vhd` | VHDL-2008 RTL, same ports, generics and behavior |

Both are built by every tool of `rtl.md` §4g (Icarus, Verilator, GHDL, Yosys, xsim,
ModelSim, VCS, Xcelium, Vivado, Quartus, Design Compiler).

---

## Verification plan (once, in `IP/common/verification/stream/`)

The stream spec's "Verification" section says the shared stream checker, BFMs and vector
tools are built with their first users. The skid buffer is the first, so they are built here
(decision D-S2):

**Shared stream infrastructure (new, reused by `claude_fifo_stream` and `claude_stream_fmt`):**

- `IP/common/verification/formal/claude_stream_fv.sv`: port-only checker, either role
  (`SRC_IS_ENV` like `MASTER_IS_ENV`): rules 2, 3 and 5, `tkeep` packed rule, ready-less
  sink holds `tready` high.
- SV BFM tasks (no `interface`, Icarus-safe) in `IP/common/verification/tasks/tasks_stream.sv`
  and the VHDL equivalent: a source driving beats from a vector file or a generated sequence
  with fixed or random `tvalid` gaps (holding the beat stable while stalled), and a sink with
  fixed or random `tready` back-pressure that writes or compares a vector file. Own xorshift32
  PRNG, as in `claude_mem_model` (Icarus and xsim cannot share `$urandom` seeding).
- `IP/common/verification/tools/claude_stream_vec.py`: reader / writer for the
  `# claude stream vectors v1` format.
- Runner `IP/common/verification/tools/verify_stream.py`, same structure and options as
  `verify_mst_if.py` (`--sim`, `--lint`, `--formal`, `--dc`, `--sta`, `--gls`, `--coverage`,
  `--fpga`, `--jobs`), one component list so the FIFO and format converter join later.

**Simulation** (SV bench and pure-VHDL bench, each DUT language under each, as for the
master adapters): source BFM → DUT → sink BFM, a scoreboard comparing every field of every
beat in order, and a cycle monitor.

| Test | Checks |
|---|---|
| `full_rate` | sink always ready: 1 beat per clock, `s_data_tready` never drops after reset, latency exactly 1 |
| `fill_drain` | sink stalls: exactly 2 beats accepted, then `s_data_tready` = 0; release: drains in order, `s_data_tready` back after 1 cycle |
| `ready_toggle` | `m_data_tready` alternating 1 / 0 with a continuous source (worst case for the skid path) |
| `valid_gaps` | random source gaps, sink always ready |
| `random` | random gaps and random back-pressure, long run, several seeds |
| `reset_mid` | reset while holding 0, 1 and 2 beats: outputs idle in reset, no stale beat after |
| `sideband` | `tlast` / `tuser` / `tid` / `tkeep` patterns carried with their beat |
| `reg0` | `REG = 0`: identical beats, latency 0 |

Parameter sets: default (`DW` 16, `UW` 2), `DW` 1 with `UW` 0, `DW` 32 with `IW` 4 and
`HAS_KEEP` 1, `DW` 128, `REG` 0. Out-of-range parameters must fail elaboration (as
`verify_mst_if.py` checks).

**Coverage** (VCS / urg, `--coverage`): 90 % per run after reviewed waivers, as for the
master adapters.

**Formal** (VC Formal on csun.edu): `claude_stream_fv` assumes on the input and asserts on
the output, plus an end-to-end checker (ordering, no loss, no duplication, every field
carried) with a tracked-beat counter; `m_data_tready` = 1 for ever ⇒ `s_data_tready` = 1 for
ever after reset (full throughput); never more than 2 beats held. Mutants (as in `mst_if`):
`s_data_tready` from state decode with no skid capture, skid not drained first, `tlast`
from the wrong entry — each must be killed.

**Lint:** SpyGlass (lint + the structural check that no `s_*` → `m_*` or `m_*` → `s_*`
combinational path exists when `REG = 1`) on csun.edu; Verilator and GHDL on the standard
host.

**Synthesis** (decision D-S3): Design Compiler on SAED90 / 32 / 14 and SKY130 with
`dft_drc`, PrimeTime, gate-level simulation, as `verify_mst_if.py` already does, for two
sizes (`DW` 16 default, `DW` 128); Yosys / Vivado / Quartus on the standard host
(`--fpga`). Expected: no timing path from an input to an output port.

---

## Decisions (all four recommendations approved by the user 2026-11-29)

| # | Question | Recommendation |
|---|---|---|
| **D-S1** | How "no port" (`UW = 0`, `IW = 0`, `HAS_KEEP = 0`) is written in RTL, for this cell and every later stream component | keep the port at 1 bit, ignore the input, drive the output 0 (above). Alternative: one flat payload port that the user packs, which drops the stream signal names |
| **D-S2** | Build the shared stream verification pieces (`claude_stream_fv`, stream BFMs SV + VHDL, vector reader / writer, `verify_stream.py`) now, with this cell | yes: the stream spec names this cell as their first user, as `claude_mem_model` was built with the APB master adapter |
| **D-S3** | Synthesis depth for a common primitive | the full csun.edu flow already wired in for the master adapters (DC + `dft_drc`, PT, gate-level), two sizes |
| **D-S4** | Lighter variants (forward-only: 1 entry, only `m_*` registered; reverse-only: only `tready` registered) | not now. The stream spec only needs the full slice; add them later behind a `MODE` parameter if a block needs the area |

## Implementation notes (2026-11-29)

The approved text above is unchanged; this records how it was built.

- RTL: `IP/common/design/rtl/{verilog,vhdl}/claude_skid_buffer.*`. Flop count = 2 x (`DW` + 1 +
  `UW` + `IW` + `KW`) + 3 (41 at the defaults). The state encoding is explicit in both languages
  (`EMPTY` 00, `ONE` 01, `TWO` 11; bit 0 = `m_data_tvalid`).
- VHDL port widths of the optional signals use integer arithmetic, not a function:
  `UW + 1 / (UW + 1)` = max(UW, 1), `HAS_KEEP * (DW / 8) - HAS_KEEP downto 0` for tkeep.
- Verification: `IP/common/verification/stream/README.md` (runner `verify_stream.py`). Shared
  pieces built with this cell (D-S2): `tasks_stream.sv`, `claude_stream_bfm_pkg.vhd`,
  `claude_stream_fv.sv`, `claude_stream_vec.py`. The BFMs drive random bits on absent optional
  inputs, so D-S1 ("ignored") is tested, not assumed.
- Formal holds the reset inactive after its reset simulation, so `p_valid_reset` (rule 5) is
  vacuous there and checked in simulation instead.
- Synthesis: SKY130 needs a DC-only `max_transition 1.42` (5 % margin), like the sram's
  SKY130 `max_capacitance` derate; PrimeTime signs off against the library's 1.5 ns.

---

## Change log

| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-11-29 | draft for review |
| 1.0 | 2026-11-29 | approved; D-S1 … D-S4 as recommended |
| 1.1 | 2026-11-29 | implemented; status, "Implementation notes"; csun.edu verification 118/118 (no change to the approved behavior) |
