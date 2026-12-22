# IP/common components: synthesis known issues

Shared flow: `designcompiler/synth.tcl` and `primetime/sta.tcl`, driven by
`IP/common/verification/tools/verify_comp.py` (`--dc`, `--sta`, `--gls`). An accepted
failure is listed in the component's `known_failures` entry in its runner. The result line
then reads `KNOWN:` and counts as passing. Only a timing failure is accepted:

- **dc:** "timing VIOLATED" must be the only reason.
- **sta:** setup and its setup violators only.
- **gls with SDF:** the bench failed after a clean compile and SDF annotation.

Any other reason (DRV, latches, hold, dft_drc, compile, SDF) still fails.

## claude_fifo_sync: SAED90 timing with ECC (user decision 2026-12-06)

The ECC variants miss 100 MHz on SAED90. The decision follows the sram, whose SAED90 miss
was accepted on 2026-11-25 (`IP/system/sram/synthesis/known_issues.md`). The user's
reason: "it has been a problem for a while".

First csun.edu run, 2026-12-06:

| Netlist | DC / PT setup (ns) |
|---------|--------------------|
| `claude_fifo_sync_w32d16_ecc` (SV / VHDL) | -28.75 / -34.68 |
| `claude_fifo_sync_w32d17_ecc` (SV / VHDL) | -28.32 / -32.94 |
| `claude_fifo_sync_sram_w32d256_ecc` (SV / VHDL) | -46.33 / -57.19 |

DC and PrimeTime agree. Hold is met (at least +1.45 ns). The four variants without ECC meet
timing on SAED90 (+0.01 to +0.03 ns). Every variant meets timing on SAED32, SAED14 and
SKY130.

Cause: the wire-load model. `synth.tcl` chooses one SAED model from the area after the first
compile.

- The flop ECC netlists (about 40 000 um²) get `70000`, whose resistance per unit length is
  1.1e-2, against 1.3e-3 for `35000` (8.4 times as much).
- The SRAM variants get `1000000`, because the macro area counts in the choice.
- The encode and decode trees then cost tens of ns on SAED90.

The miss comes from the wire-load estimate, not from the logic depth.

Gate-level simulation with SDF fails on the same six netlists, as a consequence of the missed
setup (`+notimingcheck`: the violating paths show up as wrong or X data). It is accepted
with them.

Scope (`verify_fifo.py`, `known_failures`):

- PDK: SAED90.
- Netlists: names containing `_ecc`.
- Flows: dc, sta, gls.

A SAED90 failure on a variant without ECC, or a new reason on these six, still fails.

## claude_std_regs: SAED90 `full` VHDL timing, fixed with `dc_timing_passes` (2026-12-08)

First csun.edu run: `claude_std_regs_syn_full_vhdl` missed 100 MHz on SAED90 by 0.12 ns (DC and
PrimeTime, 28 violators). The path is the combinational read path `rd_addr` -> `rd_val`
(an allowed input-to-output path, `dc_in2out_ok`), with a 3 ns input and a 3 ns output budget;
the SV netlist met it at +0.01 ns. User decision: try a DC fix before accepting it.

Fix (`designcompiler/synth.tcl`, opt-in per component): `"dc_timing_passes": n` in the
runner passes `COMP_TIMING_PASSES`; after the standard two compiles, up to n further
`compile_ultra -incremental` runs, **only while setup is violated**. The first one adds a
path group of the input-to-output paths (`-weight 5 -critical_range 0.5`) and a 0.5 ns
critical range. Two passes without the path group reached -0.02 ns; with it one pass gave
+0.02 ns (PrimeTime 0 violators, gate level with SDF PASS). Netlists that meet timing after
the standard compiles are not touched, so the other components' netlists are unchanged
(only `claude_std_regs` sets the key, value 3).

## claude_clk_en_frac: SAED90 input timing (user decision 2026-12-21)

First csun.edu run, 2026-12-21 (lane CB). All four netlists miss 100 MHz on SAED90. DC and
PrimeTime agree:

| Netlist | DC / PT setup (ns) | Violators | Hold (ns) |
|---------|--------------------|-----------|-----------|
| `claude_clk_en_frac_w32` | -1.11 | 32 | +2.64 |
| `claude_clk_en_frac_w48` | -1.04 | 48 | +2.51 |
| `claude_clk_en_frac_w32_vhdl` | -1.55 | 32 | +1.68 |
| `claude_clk_en_frac_w48_vhdl` | -1.62 | 48 | +1.91 |

The path runs from `num_i` / `den_i` (3 ns input delay, 30% of the period) through the
W-bit add, the compare against `den_i` and the subtract into `acc_q`. Every netlist meets
timing on SAED32 (+0.06 ns or more), SAED14 (+0.00 ns or more) and SKY130 (all three
corners, +0.02 ns or more).

The user chose to accept the failure rather than register `num_i` / `den_i`. The spec says
these cells are for FPGA first (D-C4 in `.agents/IP_SPEC_clk.md`), and SAED90 is the slowest
node. Gate-level simulation with SDF on these netlists fails as a consequence of the missed
setup, and is accepted with them.

Scope (`verify_clk.py`, `known_failures`):

- PDK: SAED90.
- Netlists: `claude_clk_en_frac_*`.
- Flows: dc, sta, gls.

A failure on any other PDK or cell, or a new reason on these netlists, still fails.
