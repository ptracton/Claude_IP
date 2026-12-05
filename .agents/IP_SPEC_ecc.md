# `claude_ecc` — SECDED encoder / decoder — v1.0 2026-12-01

Spec version: **1.0** (see "Change log" at the end).

Location: `.agents/IP_SPEC_ecc.md` (the RTL headers point here).

Status: approved 2026-12-01 with the FIFO spec (`IP_SPEC_fifo.md` D-F7: "SECDED per entry with
new common `claude_ecc_enc` / `_dec`, the sram's codeword, the sram itself unchanged").
Phase 0.2 (`IP_PLAN.md` §10.5: "`claude_ecc` (SECDED, factored out of the sram)"). A block of
its own with the full flow (user 2026-12-01).

---

## Purpose

Single-error-correcting, double-error-detecting (extended Hamming) code for any stored word:
FIFOs (`claude_fifo_sync` / `_async` with `ECC_EN = 1`), and later register files, DMA
buffers, caches and the sram (when it is next revised; **the sram is not changed now** and
keeps `sram_ecc_enc` / `sram_ecc_dec`).

The codeword is **bit-identical to the sram's** for every `K` the sram supports, checked by an
equivalence run (Verification), so a memory written by one can be read by the other and the
sram can switch to these cells without a format change.

---

## Code

- `R` Hamming check bits, the smallest `R` with 2^`R` ≥ `K` + `R` + 1, plus one overall parity
  bit: `ecc_check_bits(K)` = `R` + 1.
- Data bit *j* sits at Hamming position *p(j)*: the (*j*+1)-th integer ≥ 3 that is not a power
  of two (3, 5, 6, 7, 9, …).
- Check bit *i* = XOR of the data bits whose position has bit *i* set.
- Overall parity = XOR of all data and check bits.
- **Codeword layout:** `{overall, check[R-1:0], data[K-1:0]}` (data in the low bits, so a
  memory dump shows the data unchanged). All-zero data encodes to the all-zero codeword.

| `K` | 8 | 16 | 32 | 64 | 128 | 256 | 1024 | 4096 |
|---|---|---|---|---|---|---|---|---|
| check bits | 5 | 6 | 7 | 8 | 9 | 10 | 12 | 14 |

## Decode

- `syndrome` = recomputed check bits XOR stored check bits; `parity` = XOR of every codeword bit.

| `parity` | `syndrome` | Meaning | `data_o` | `single_o` | `double_o` |
|---|---|---|---|---|---|
| 0 | 0 | no error | stored data | 0 | 0 |
| 1 | any | one bit flipped: corrected (if `syndrome` points at a data bit it is flipped back; a flipped check or parity bit leaves the data intact) | corrected | 1 | 0 |
| 0 | ≠ 0 | two bits flipped: uncorrectable | stored data, unchanged | 0 | 1 |

Three or more flipped bits are outside the code (may be miscorrected), as for any SECDED.

---

## Files and interfaces

All three are combinational (no clock, no reset, no flops): the user places registers around
them (the FIFO and the sram decode in a cycle of their own).

**`claude_ecc_pkg`** (`.sv` package / `.vhd` package): `ecc_hamming_bits(k)`,
`ecc_check_bits(k)` (elaboration-time functions of parameters only; written per `rtl.md` §4g:
result assigned to the function name, fixed loop bounds, no `while`).

**`claude_ecc_enc`**

| Parameter | Default | Range | Meaning |
|---|---|---|---|
| `K` | 32 | 1 … 4096 | data bits |

| Port | Dir | Width | Meaning |
|---|---|---|---|
| `data_i` | in | `K` | data to protect |
| `code_o` | out | `K + ecc_check_bits(K)` | codeword |

**`claude_ecc_dec`**

| Parameter | Default | Range | Meaning |
|---|---|---|---|
| `K` | 32 | 1 … 4096 | data bits |

| Port | Dir | Width | Meaning |
|---|---|---|---|
| `code_i` | in | `K + ecc_check_bits(K)` | stored codeword |
| `data_o` | out | `K` | corrected data |
| `single_o` | out | 1 | a single error was corrected |
| `double_o` | out | 1 | an uncorrectable (double) error was detected |

Ports have the same names as the sram cells, so the sram swap is a rename. The range is
checked at elaboration in both languages (`claude_ecc_enc: K = <v> out of range [1, 4096]`).
**DFT:** none (combinational; rule 3 only).

Users that want a wider word split it into several codewords (as the sram does per narrow
port word); `claude_fifo_sync` uses one codeword per entry, so `ECC_EN = 1` needs `W` ≤ 4096.

---

## Verification (in `IP/common/verification/ecc/`, runner `verify_ecc.py`)

Full depth as every common component (SV and pure-VHDL benches, each DUT language under each,
Icarus, Verilator, GHDL, xsim, ModelSim on the standard host, VCS / Xcelium / VCS-MX on
csun.edu, UVM, lint, synthesis):

| Test | Checks |
|---|---|
| `clean` | encode → decode with no error returns the data, no flags (random and corner data: 0, all ones, one-hot, walking zero) |
| `single` | every single bit position of the codeword flipped (data, check, parity): data corrected, `single_o` only |
| `double` | every pair of bit positions for `K` ≤ 32, random pairs above: data unchanged, `double_o` only |
| `zero` | all-zero data → all-zero codeword |
| `golden` | codewords match a Python reference (`claude_ecc.py`, also used by FIFO golden models) |
| `sram_equiv` | `claude_ecc_enc` vs `sram_ecc_enc` and `claude_ecc_dec` vs `sram_ecc_dec`, same stimulus, bit-exact, for the sram's widths (8 … 128 and its narrow-port codewords) |

`K` sets: 1, 2, 4, 8, 11, 26, 32, 57, 64, 120, 128, 247, 1024, 4096. Out-of-range `K` must fail
elaboration.

**Formal** (VC Formal, csun.edu; Yosys-SBY not used): for `K` 8, 32, 64: decode(encode(d) ⊕ e)
= d and the right flag for every `e` of weight 0, 1, 2 (`e` free, `d` free); equivalence with
the sram cells. Mutants: one cover-mask bit wrong, overall parity omitted, correction applied
on double — each killed.

**Lint:** SpyGlass, Verilator, GHDL. **Synthesis:** DC on SAED90 / 32 / 14 and SKY130 for
`K` 32 and 64 (combinational: reported as depth and area; a register stage before and after
for timing), PrimeTime, gate-level; Yosys / Vivado / Quartus on the standard host.

---

## Implementation notes (2026-12-01)

- RTL: `IP/common/design/rtl/{verilog,vhdl}/claude_ecc_{pkg,enc,dec}.*`. The package functions
  use fixed loops (r = 1 … 16) and assign the function name (`rtl.md` §4g); the position and
  cover tables are elaboration constants filled bit by bit (no `'0` fill: Verilator warns on a
  53 248-bit replication at `K` = 4096).
- Smoke test (scratch bench, Icarus): `claude_ecc_*` vs `sram_ecc_*`, `K` 1, 2, 4, 8, 11, 26, 32,
  57, 64, 120, 128, 247, 1024: codewords and decode outputs bit-identical; every single flip
  corrected, random double flips flagged (data passed through unchanged), 0 errors.
  Verilator `-Wall` clean and GHDL `--synth` clean at `K` 1, 32, 4096; out-of-range `K`
  stops elaboration.

## Change log

| Version | Date | Change |
|---|---|---|
| 1.0 | 2026-12-01 | approved with `IP_SPEC_fifo.md` v1.0 (D-F7) |
