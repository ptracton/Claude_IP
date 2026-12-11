# FIFO register IP: VC Formal verification

Formal property verification of `fifo_sync_<proto>` with **Synopsys VC Formal**
(FPV). It covers all four bus top-levels (`fifo_sync_apb`, `fifo_sync_ahb`,
`fifo_sync_axi4l`, `fifo_sync_wb`) in **SystemVerilog and VHDL-2008**, and
each top in several configurations, all with the same SVA checkers.

The bus-protocol checkers, the register read-back checker (`claude_reg_fv`),
the Tcl run script and the Python driver (`claude_vcf.py`) are shared IP
components. They are documented in
[`$IP_COMMON_PATH/verification/formal/README.md`](../../../../../common/verification/formal/README.md).
This directory holds only what is specific to the FIFO. The block checkers
`fifo_core_fv.sv` and `fifo_regfile_fv.sv` live one level up and are shared
with the SymbiYosys flow (see `../../../README.md`, "Formal Verification").

## Running

```bash
source IP/system/fifo/setup.sh
python3 $CLAUDE_FIFO_PATH/verification/tools/formal_fifo.py --tool vcf                    # every job
python3 $CLAUDE_FIFO_PATH/verification/tools/formal_fifo.py --tool vcf --proto ahb --lang vhdl --cfg both
python3 $CLAUDE_FIFO_PATH/verification/tools/formal_fifo.py --tool vcf --trace            # FSDB per failure
```

With `--tool auto` (the default), VC Formal is used when `vcf` is on `PATH`
(csun.edu), and SymbiYosys otherwise. The VC Formal flow is in
`verification/tools/formal_fifo_vcf.py`.

| Output | Location |
|--------|----------|
| Summary (per-job counts, failures, waivers; last line `OVERALL: PASS/FAIL`) | `verification/formal/vcf/results.log` |
| Per-job run directory (`vcf.log`, `report_fv.txt`, `results.log`, `traces/`) | `verification/work/vcf/<job>/` |
| Per-job configuration (`fifo_fv_cfg.svh`, VHDL `generics.txt`) | `verification/work/vcf/formal_cfg/<job>/` |

Jobs are named `fifo_sync_<proto>_<cfg>_<lang>`: 4 protocols x 2 languages x
7 configurations, less the 64-bit configuration on APB (APB4 is 32-bit only),
for 54 jobs in all. The default time budget is 30 minutes per job
(`--max-time`).

## Configurations

| Name | Parameters (others at their defaults) | Exercises |
|------|---------------------------------------|-----------|
| `both` | DEPTH 4, HAS_DMA 1 | bus push and pop, flop array, DMA requests |
| `d1` | DEPTH 1 | the one-entry FIFO |
| `push` | BUS_SIDE 1, FWFT 1, MEM_STYLE 1, ECC_EN 1, DEPTH 4, HAS_DMA 1 | native FWFT reader, RAM, ECC |
| `push_std` | BUS_SIDE 1, FWFT 0, ECC_EN 1, DEPTH 3 | native standard reader, ECC |
| `pop` | BUS_SIDE 2, MEM_STYLE 1, ECC_EN 1, DEPTH 3, HAS_DMA 1 | native writer, RAM, ECC, RX DMA |
| `w64` | DATA_W 64, ECC_EN 1, DEPTH 2, HAS_DMA 1 | 64-bit data (not APB) |
| `sram` | MEM_STYLE 2, ECC_EN 1, DEPTH 4, HAS_DMA 1 | the sram two-port macro (generic model); VC Formal only |

The first six are also the SymbiYosys configurations (`formal_fifo.py --list`).
DEPTH is kept small so the solver fills the FIFO and the tracked-entry check
completes (`fifo_core_fv`: DEPTH + read latency + 1 < 16).

## Files

| File | Bound to | Contents |
|------|----------|----------|
| `fifo_<proto>_fv.sv` | `fifo_sync_<proto>` | common `claude_<proto>_fv` (master rules assumed, slave rules asserted) + `fifo_regmap_fv` |
| `fifo_<proto>_fv_bind.sv` | n/a | bind-only module: binds the wrapper and the two block checkers |
| `fifo_block_binds.svh` | n/a | binds shared by all four tops (`fifo_regfile_fv` into `fifo_regfile`, `fifo_core_fv` into `fifo_core`) |
| `fifo_regmap_fv.sv` | (via wrapper) | protocol-neutral register map (one `claude_reg_fv` per word address) |
| `../fifo_regfile_fv.sv` | `fifo_regfile` | register file behaviour (shared with SymbiYosys) |
| `../fifo_core_fv.sv` | `fifo_core` | FIFO behaviour (shared with SymbiYosys) |
| `fifo_fv_waivers.txt` | n/a | waived results with justifications (bounded-proof, depth >= 32) |

The configuration reaches the checkers through `fifo_fv_cfg.svh`
(`` `define FIFO_FV_<PARAM> ``), which the runner writes for each job, and
reaches the RTL top through `-pvalue+` (SV) or a `-gfile` generics file
(VHDL). The checkers use only the ports of the block they are bound to, so the
SV and VHDL builds get identical checks.

`fifo_core_fv` uses a free constant `pick` to choose the tracked entry
(SymbiYosys `anyconst`; here an undriven variable held stable by an
assumption). It assumes the configuration facts that `fifo_regfile_fv`
asserts (`a_g_act`, `a_g_cfg`, `a_g_pulse`). The assume-guarantee pair is
sound because both checkers are bound in every job.

## What is proven

**Bus protocol** (per top-level, from the common checkers). The design meets
every slave rule of its protocol, with the solver acting as an unconstrained
but legal master, including the error responses of the `claude_<proto>_if_err`
bridges. See the common README for the rule list.

**Register map** (`fifo_regmap_fv`, identical on every protocol):

| Word address | Checks |
|--------------|--------|
| 0x001 STATUS, 0x002 LEVEL | reserved bits read 0 |
| 0x003 CTRL | write-1 pulses: always reads 0 |
| 0x004 THRESH | read-back of AE / AF (strobe-aware); reset {DEPTH, 0} |
| 0x006 CONFIG | constant (the parameters) |
| 0x007 ECC_CNT | reads 0 with ECC_EN = 0; upper bits 0 otherwise |
| 0x3F0..0x3F2 STD_ID / VERSION / PARAMS | constants (`fifo_reg_pkg`) |
| 0x3F3 STD_CTRL | DBG_FREEZE_EN / ERR_EN read-back, reset 0x9; SOFT_RST reads 0 |
| 0x3F5 IRQ_EN | read-back of [6:0] |
| 0x3F6 IRQ_SET | reads 0 |
| 0x3FA DMA_CTRL | read-back of [27:0] with HAS_DMA = 1; 0 otherwise |
| 0x008, 0x0FF, 0x200, 0x3EF, 0x3F8, 0x3FC, 0x3FE, 0x3FF | unmapped or unused: read 0 |

**Register file** (`fifo_regfile_fv`): DATA writes push (data and strobes) and
DATA reads pop, except a peek or a debug-freeze read. Register access errors
(`wr_err`, `rd_err`) equal the access-map error ANDed with ERR_EN. The cycle
after a read, `rd_data` matches the model (DATA / PEEK the head; STATUS, LEVEL,
THRESH, CONFIG, ECC_CNT; 0 for CTRL, unmapped and error reads) and holds until
the next read. THRESH follows strobed writes and is kept by the soft reset.
`clr_req` is CTRL.CLEAR or SOFT_RST (gated by test mode) the cycle after the
write; `ecc_inj` is CTRL.ECC_INJ1 / 2 likewise. `irq_o` is the registered OR of
the enabled causes: the level causes, and the sticky causes with W1C, IRQ_SET,
set-wins and the soft-reset clear. Guarantees for the core checker:
`a_g_act`, `a_g_cfg`, `a_g_pulse`.

**Core** (`fifo_core_fv`): LEVEL equals the number of accepted pushes minus
accepted pops, within 0..DEPTH. `full`, `empty`, almost-full and almost-empty
(thresholds clipped) match the model, and so do the native `full` / `empty`
pins. Overflow and underflow pulse exactly on rejected pushes and pops. Data
comes out in order: a tracked entry is read back bit for bit at its turn, on
the FWFT head or after the read latency, unless a 2-bit error was injected into
it. ECC: delivering the tracked entry pulses the uncorrectable event (and, with
BUS_SIDE 1, the `fifo_ecc_uncorr` pin) exactly when it was 2-bit injected, and
the corrected event exactly when it was 1-bit injected. DMA requests are
registered: TX = TX_EN and free >= max(unit, TX_WM); RX = RX_EN and
ready >= max(unit, RX_WM). An acknowledge with no request outstanding is
flagged as an error. `idle_o` is 8 quiet cycles in a row (0 in test mode).
While it is 1 and no input is active, no state-dependent output changes at the
next edge. Outputs a configuration does not use stay at 0.
`a_not_both` (`full` and `empty` never together) is checked in every configuration
(see "Findings").

**Coverage.** Each behaviour is shown reachable: push, pop, full, overflow,
underflow, flush, freeze, access errors, soft reset, set-wins, IRQ, ECC
inject / corrected / uncorrectable, DMA TX / RX and acknowledge error, idle,
the tracked entry, a read of every register, and every cover of the common
protocol checkers. `c_set_wins` (a sticky STATUS event in the same cycle as
its W1C write) is compiled only for BUS_SIDE 1 / 2. With BUS_SIDE 0 the bus access
itself causes every event, and only AXI4-Lite can also write STATUS in that cycle.
The set-wins rule is asserted in every configuration.

## Waivers

`fifo_fv_waivers.txt`: bounded-proof waivers (user decision 2026-12-09, following
`claude_fifo_sync`).

| Property | Waived result | Why |
|----------|---------------|-----|
| `a_order_fwft`, `a_order_std` | inconclusive at depth >= 32 | the tracked-entry proof needs storage lemmas the checker does not state; no counterexample to depth 32 (= 2 x 2**SQ); bench and UVM scoreboards |
| `a_ecc_corr`, `a_ecc_unc` | inconclusive at depth >= 32 | same tracked-entry harness; bench ECC tests |

| `a_order_*`, `a_ecc_*` on the ECC configurations (`push`, `push_std`, `pop`, `sram`, `w64`) | inconclusive at depth >= 20 | the ECC read pipeline: 30 min reached depth 16 to 27, and 4 h on `push` / `push_std` only 23 / 24, so 32 is out of reach; 20 > 2**SQ, every sequence number reached (user decision 2026-12-09; weaker than `claude_fifo_sync`'s 32) |

A shallower inconclusive result still fails, and a falsified one is never waived. `push_std`
and `w64` run with a 1 h limit (`formal_fifo_vcf.py` `CFG_MAX_TIME`). `formal_fifo.py --tool
vcf --rejudge` judges the earlier runs again with the current waivers.

## Findings

**`full` and `empty` together.** With a prefetch stage (MEM_STYLE 1 / 2 or
ECC_EN = 1 on a FWFT core) and DEPTH < 2 + read latency, a push into the empty
FIFO raises `full` before the entry reaches the head and drops `empty`. For
those cycles both flags are high. This follows from the documented timing of
`claude_fifo_sync` (the level counts the prefetch stage). It contradicts the
general wording "`full` and `empty` are never high together" in
IP_SPEC_fifo.md. The SymbiYosys flow found it. Fixed by user decision D-F11
(2026-12-08): `claude_fifo_sync` rejects DEPTH < 2 + read latency with a prefetch
stage, so the overlap cannot occur and `c_full_empty` was removed.

## Status

csun.edu, 2026-12-10 (VC Formal Y-2026.03-SP1): **54/54 PASS**, OVERALL PASS in
`verification/formal/vcf/results.log`: 4 protocols x SV / VHDL x 7 configurations (no `w64`
on APB), 30 min per job, `push_std` and `w64` 1 h (`formal_fifo_vcf.py` `CFG_MAX_TIME`).
Inconclusive counts as FAIL unless a waiver in `fifo_fv_waivers.txt` covers it at or above
its depth floor (user decisions 2026-12-09: ECC configurations `push`, `push_std`, `pop`,
`sram`, `w64` >= 20; others >= 32). No counterexample in any job.

The record is built with `python3 verification/tools/formal_fifo.py --tool vcf --rejudge`,
which judges every job report under `verification/work/vcf/` again with the current waivers.
Each run writes `results.log` for its own jobs only. Three AHB jobs (`push_sv`,
`push_std_sv`, `push_std_vhdl`) reached only depth 19 while other heavy jobs ran in parallel
(load about 8 on 8 CPUs); run alone they reached the floor and passed (2026-12-10).
