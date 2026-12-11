# FIFOs — `claude_fifo_sync` (+ bus versions) — v1.3 2026-12-08

Spec version: **1.3** (see "Change log" at the end).

Location: `.agents/IP_SPEC_fifo.md` (all interface and component specs live in `.agents/`; the
RTL headers point here).

Status: **approved 2026-12-01** (user: D-F1 … D-F8). Phase 0.2 of `.agents/IP_PLAN.md` (§10.4). This version
covers `claude_fifo_sync` and its bus versions. `claude_fifo_async` (§10.4) gets its own
section in a later version of this file and reuses the same native port names, storage
options, ECC, register map and bus wrappers (only the core and the clocking change).
`claude_fifo_stream` (stream wrapper, packet mode) follows after both.

User requirements (2026-12-01):
- Every FIFO is tested **with each of the usual bus interfaces (APB4, AHB-Lite, AXI4-Lite,
  Wishbone B4) and with a simple non-bus interface**, because a FIFO does not always sit on
  a bus. The same holds for `claude_fifo_async`.
- The non-bus FIFO allows any entry width; the bus versions' entry width is the bus width.
- Optional **ECC** on the stored entries, with register (flop) storage and with SRAM storage.

Depends on two blocks that are specified and verified on their own (each its own Phase 0.2
row, full flow):
- **`claude_<proto>_if_err`**: error-capable register bridges (APB4, AHB-Lite, AXI4-Lite,
  Wishbone). Spec: `.agents/IP_SPEC_if_err.md` (v1.0, approved 2026-12-02). Needed by the bus
  versions only.
- **`claude_ecc_enc` / `claude_ecc_dec`** (plan §10.5, "factored out of the sram"): SECDED
  encoder / decoder in `IP/common`, bit-identical codewords to the sram's
  `sram_ecc_enc` / `sram_ecc_dec` (checked by an equivalence run), so the sram can switch to
  them in a later revision. **The sram is not changed now.** Needed only when `ECC_EN = 1`.

---

## Purpose and structure

```
 Native (no bus):          wr_en/wr_data/full ──► claude_fifo_sync ──► rd_en/rd_data/empty

 Bus version (one per protocol, like the timer):
   bus ──► claude_<proto>_if_err ──► fifo_regfile ──┬── push side ─┐
                                        ▲           │              ▼
                                        │           │       claude_fifo_sync
                                        │           │              │
                                        └── status ─┴── pop side ◄─┘
                                       (BUS_SIDE picks which side(s) the bus owns;
                                        the other side is a native port on the top)
```

1. **`claude_fifo_sync`** (`IP/common`, primitive): one clock, the native interface below.
   This is the "simple non-bus interface", and what other IP instantiates (UART TX/RX FIFOs,
   `claude_fifo_stream`, DMA buffers, …).
2. **Bus versions in `IP/system/fifo`** (D-F1, user): the FIFO register IP. Tops `fifo_sync_apb`,
   `fifo_sync_ahb`, `fifo_sync_axi4l`, `fifo_sync_wb` (SV and VHDL), each = an error-capable
   bridge + `fifo_regfile` + `claude_fifo_sync`, with no logic in the top (the timer pattern).
   Parameter `BUS_SIDE` chooses who pushes and who pops:

   | `BUS_SIDE` | Push | Pop | Typical use |
   |---|---|---|---|
   | `0` BOTH (default) | bus (write `DATA`) | bus (read `DATA`) | software queue / mailbox, loopback test |
   | `1` PUSH | bus | native port | CPU → hardware (a TX FIFO) |
   | `2` POP | native port | bus | hardware → CPU (an RX FIFO) |

   The later `fifo_async_<proto>` tops live in the same place and share `fifo_regfile`; the
   bus side is in the bus clock, the native side in its own clock.

---

## `claude_fifo_sync` (native)

### Parameters

| Parameter | Default | Range | Meaning |
|---|---|---|---|
| `W` | 32 | 1 … 65536 (`MEM_STYLE = 2`: 1 … 128) | entry width. Any value; the upper bound only exists so elaboration can check it (D-F3) |
| `DEPTH` | 16 | 1 … 65535 | number of entries; **any value, not only powers of 2**. With FWFT prefetch (`FWFT` = 1 and `MEM_STYLE` 1 / 2 or `ECC_EN` = 1): ≥ 2 + `RL` (3, or 4 with ECC), so `full` and `empty` are never high together (D-F11) |
| `FWFT` | 0 | 0, 1 | 0 = standard read (data after `rd_en`, see Timing); 1 = first-word fall-through (head shown while `!empty`, `rd_en` acknowledges it) |
| `MEM_STYLE` | 0 | 0, 1, 2 | storage (D-F4): 0 = flops; 1 = inferred two-port RAM (synchronous read); 2 = SRAM macro through the sram IP's `sram_macro_dp` |
| `TECH` | `GENERIC` | `sram_pkg::TECH_*` | `MEM_STYLE = 2` only: which macro (generic model, Xilinx, Altera, SAED90 / 32 / 14, SKY130); ignored otherwise |
| `ECC_EN` | 0 | 0, 1 | SECDED on every stored entry (D-F7), any `MEM_STYLE` |

`CW = $clog2(DEPTH + 1)` is the width of the fill count and the thresholds (a full FIFO's
count `DEPTH` must fit). `SW = W + (ECC_EN ? ecc_check_bits(W) : 0)` is the stored width.
Every range is checked at elaboration in both languages (`IP_SPEC_sideband.md` rule 6):
`claude_fifo_sync: <PARAM> = <v> out of range [a, b]`.

### Storage styles (D-F4)

| `MEM_STYLE` | What is built | When to use |
|---|---|---|
| 0 flops | an array of `DEPTH × SW` flops with a write decoder and a read mux | small FIFOs; any tool, any technology |
| 1 inferred RAM | plain RTL two-port RAM, written so FPGA tools map it to block / distributed RAM; Design Compiler (no memory compiler) builds it from flops | FPGA FIFOs of medium / large depth |
| 2 SRAM | `sram_macro_dp` from `IP/system/sram` (used as is, not modified): port A writes, port B reads, one clock (`COMMON_CLK = 1`). Macro depth = `DEPTH` rounded up to a power of 2; only `DEPTH` entries are used | ASIC FIFOs large enough for a real memory; FPGA vendor RAM primitives |

With `MEM_STYLE = 2` the FIFO's file list includes the sram package and macro wrappers, and
the sram's macro restrictions apply (SKY130: port B read-only, which is how the FIFO uses it;
SAED14: common clock, which `claude_fifo_sync` always has). The power pins of the macro
(`ls_i`, `ds_i`, `sd_i`) are tied inactive; power modes are not offered on the FIFO.

### Ports

| Port | Dir | Width | Meaning |
|---|---|---|---|
| `clk` | in | 1 | clock |
| `rst_n` | in | 1 | synchronous active-low reset |
| `clr` | in | 1 | synchronous flush: empties the FIFO and clears the sticky flags; thresholds unaffected |
| `wr_en` | in | 1 | push `wr_data` (ignored while `full`) |
| `wr_data` | in | `W` | |
| `full` | out | 1 | no room (from a flop) |
| `rd_en` | in | 1 | pop (ignored while `empty`) |
| `rd_data` | out | `W` | `FWFT = 0`: entry popped by an accepted `rd_en`, held until the next pop; `FWFT = 1`: the head entry while `!empty`, 0 while empty. Corrected data when `ECC_EN = 1` |
| `empty` | out | 1 | nothing to read (from a flop). With `FWFT = 1` this is "`rd_data` not valid" |
| `count` | out | `CW` | fill level, 0 … `DEPTH` (from a flop) |
| `af_thresh` | in | `CW` | `almost_full` = `count >= af_thresh` |
| `ae_thresh` | in | `CW` | `almost_empty` = `count <= ae_thresh` |
| `almost_full` | out | 1 | from a flop (follows a threshold change one cycle later) |
| `almost_empty` | out | 1 | from a flop |
| `overflow` | out | 1 | sticky: a `wr_en` was seen while `full` (cleared by `clr` or reset) |
| `underflow` | out | 1 | sticky: a `rd_en` was seen while `empty` |
| `ecc_inj` | in | 2 | `ECC_EN = 1`: `[0]` arms a 1-bit, `[1]` a 2-bit error on the next accepted write (as the sram's `ecc_inj_i`); ignored otherwise |
| `ecc_corr` | out | 1 | pulse (registered) with the `rd_data` that was corrected; 0 when `ECC_EN = 0` |
| `ecc_uncorr` | out | 1 | pulse (registered) with `rd_data` that had an uncorrectable error; 0 when `ECC_EN = 0` |

Thresholds are ports (not parameters), so they are programmable at run time as §10.4 asks;
a block that wants fixed values ties them to constants. The ECC ports are present in every
configuration (the D-S1 convention of `IP_SPEC_skid_buffer.md`: inputs ignored, outputs 0
when unused). **DFT:** with `MEM_STYLE` 0 / 1 no test ports are needed. With `MEM_STYLE = 2`
the macro is a memory, so the core has `test_mode_i` / `scan_en_i` and follows the sram's
DFT handling of its macros (§3.9 rule for memories, the same waivers); the IP spec of the
sram is the reference.

### Behavior

- **Pointers** `wr_ptr`, `rd_ptr` in 0 … `DEPTH − 1`, each wrapping from `DEPTH − 1` to 0 by an
  explicit compare (this is what lets `DEPTH` be any value). Fill level is a separate counter
  (`count`), so `full` = (`count == DEPTH`) and `empty` = (`count == 0`) are registered from
  the next-count value, not decoded from the pointers.
- **Accepted** write: `wr_en & !full`; accepted read: `rd_en & !empty` (`!empty` of the
  FIFO's internal storage; in FWFT mode, of the output register). Both in the same cycle are
  always allowed when neither flag blocks them; the count is unchanged.
- **Full and a read in the same cycle:** the write is still refused (the flag is the
  registered one; no `rd_en` → `full` combinational path). **Empty and a write in the same
  cycle:** the read is refused. Both are the usual registered-flag FIFO behaviour; the
  testbench checks them.
- A refused write sets `overflow`, a refused read sets `underflow`; data and pointers are
  unchanged.

### ECC (`ECC_EN = 1`, D-F7)

- Each entry is encoded by `claude_ecc_enc` on write and decoded by `claude_ecc_dec` on read
  (SECDED: single-bit errors corrected, double-bit errors detected). The codeword is the
  sram's layout (`{overall parity, check bits, data}`).
- **No read-modify-write and no clear engine are needed:** the FIFO always writes whole
  entries, and only entries that were written are ever read, so an uninitialized (never
  reset) storage word is never decoded.
- The decoder sits after the storage read register, in its own cycle (as in the sram: the
  macro access and the decoder never share a cycle). This adds one cycle of read latency with
  `ECC_EN = 1` (Timing); FWFT hides it from the reader except at the first word.
- An uncorrectable entry is still delivered (its data bits as stored) and popped, with
  `ecc_uncorr`; the FIFO never stalls on an ECC event. The enclosing block decides what to do.
- Error injection flips data bit 0 (1-bit) or bits 0 and 1 (2-bit) of the codeword on the next
  accepted write, as the sram does, so benches and firmware can test the reporting path.

### Timing

Read latency `RL` = 1 (`MEM_STYLE` 0 / 1 / 2, `ECC_EN = 0`) or 2 (`ECC_EN = 1`). "Sampled at
edge *n* + *k*" = the output first shows the change at the *k*-th rising edge after edge *n*
(it changed right after edge *n* + *k* − 1). (v1.1: one convention for the whole table; v1.0
counted the prefetch case one edge short.)

| | `FWFT = 0` | `FWFT = 1` |
|---|---|---|
| `rd_data` after an accepted `rd_en` at edge *n* | sampled at edge *n* + `RL` (`RL` = 1: the popped entry is on `rd_data` in the cycle right after the pop edge) | — (already shown) |
| write at edge *n* into an empty FIFO → `empty` low | sampled at edge *n* + 1 | `MEM_STYLE 0`, `ECC_EN 0`: *n* + 1; otherwise *n* + 2 + `RL` (prefetch into the output buffer) |
| read at edge *n* → `full` low | sampled at edge *n* + 1 | sampled at edge *n* + 1 |
| throughput | 1 push and 1 pop per clock (`DEPTH` ≥ 2) | 1 push and 1 pop per clock (prefetch: `DEPTH` ≥ `RL` + 3, see "Implementation notes") |
| combinational paths | none from any input to `full` / `empty` / `count` / `almost_*` / sticky / ECC flags; `FWFT = 1`, `MEM_STYLE 0`, `ECC_EN 0`: `rd_data` is a mux of flops by `rd_ptr` (no input in the path) | same |

With `FWFT = 0` and `RL = 2`, back-to-back pops are still one per clock (pipelined). With
`FWFT = 1` and a prefetch stage, the prefetched entries count towards `count` and capacity is
still exactly `DEPTH`.

### Reset and clear

While `rst_n` is low (or for one cycle on `clr`): `count` = 0, `empty` = 1, `full` = 0,
`almost_empty` = 1, `almost_full` = (`af_thresh == 0`) one cycle later, sticky flags 0,
pointers 0, `rd_data` = 0, ECC pulses 0, armed injection cleared. **The storage array is not
reset** (D-F5, user): RAM / SRAM cannot be, and a flop array reset costs `SW × DEPTH` reset
terms. `rd_data` and the FWFT output register are reset and forced to 0 while empty, so no X
reaches an output in Icarus / GHDL / Verilator.

### Power

Storage writes only on an accepted write and the read register loads only on an accepted
read, so Design Compiler can gate both; the SRAM macro is selected only on an access. No
`idle_o` on the primitive; the enclosing block uses `empty` (and its own activity) for its
`idle_o`.

---

## Bus versions (`fifo_sync_<proto>`, `IP/system/fifo`)

### Parameters

| Parameter | Default | Range | Meaning |
|---|---|---|---|
| `DATA_W` | 32 | 32, 64 (D-F9; APB4: 32 only, the bridge's limit) | bus width; **entry width `W` = `DATA_W`** (D-F3, user): one `DATA` access = one whole entry, no `W` parameter |
| `DEPTH`, `FWFT`, `MEM_STYLE`, `TECH`, `ECC_EN` | as the core | | passed through (`MEM_STYLE = 2` needs `DATA_W` ≤ 128) |
| `BUS_SIDE` | 0 | 0, 1, 2 | BOTH / PUSH / POP (above) |
| `HAS_DMA` | 0 | 0, 1 | DMA request / ack ports (`IP_SPEC_sideband.md`) |

No `CTL_PORT` (the control-stream port is not offered; D11 does not list the FIFO) and no
`PWR_GATE`.

### Ports (sideband rule 4 order)

Bus ports of the protocol (as `timer_<proto>`); native side `fifo_wr_en`, `fifo_wr_data`,
`fifo_full` (used when `BUS_SIDE = 2`) and `fifo_rd_en`, `fifo_rd_data`, `fifo_empty` (used
when `BUS_SIDE = 1`), all `DATA_W` wide; `irq_o`, `dbg_freeze_i`, `idle_o`; `dma_tx_req_o`,
`dma_tx_ack_i`, `dma_rx_req_o`, `dma_rx_ack_i`; `test_mode_i`, `scan_en_i`. The native ports
the chosen `BUS_SIDE` does not use are present, inputs ignored and outputs driven 0 (D-S1
convention). `fifo_full` / `fifo_empty` are driven in every mode, for hardware that only
watches the level. With `BUS_SIDE = 1` and `ECC_EN = 1` the native reader also gets
`fifo_ecc_uncorr` (pulse with `fifo_rd_data`).

### Register map (12-bit window, standard block at `0xFC0`)

| Offset | Register | Access | Contents |
|---|---|---|---|
| `0x000` | `DATA` | WO / RO / RW by `BUS_SIDE` | write = push (all `DATA_W` bits); read = pop. Read while empty returns 0 and sets `UNDERFLOW`; write while full is dropped and sets `OVERFLOW` |
| `0x004` | `STATUS` | RO + W1C | `[0] EMPTY`, `[1] FULL`, `[2] ALMOST_EMPTY`, `[3] ALMOST_FULL` (levels); `[8] OVERFLOW`, `[9] UNDERFLOW`, `[10] ECC_CORR`, `[11] ECC_UNCORR` (sticky, W1C) |
| `0x008` | `LEVEL` | RO | `[15:0]` fill count |
| `0x00C` | `CTRL` | RW | `[0] CLEAR` (write 1, self-clearing: flush); `[4] ECC_INJ1`, `[5] ECC_INJ2` (write 1, self-clearing: arm an error on the next push) |
| `0x010` | `THRESH` | RW | `[15:0] AE_THRESH` (reset 0), `[31:16] AF_THRESH` (reset `DEPTH`) |
| `0x014` | `PEEK` | RO | head entry without popping (0 while empty) |
| `0x018` | `CONFIG` | RO | `[15:0] DEPTH`, `[17:16] BUS_SIDE`, `[18] FWFT`, `[20:19] MEM_STYLE`, `[21] ECC_EN` |
| `0x01C` | `ECC_CNT` | RO / W1C | `[15:0]` corrected count, `[31:16]` uncorrectable count (saturating; write 1s to clear) |
| `0xFC0`… | standard block | | `IP_SPEC_sideband.md`; unused registers read 0 |

- A write to a read-only register or a `DATA` access in a direction the bus does not own is a
  register access error: `wr_err` / `rd_err` to the bridge when `STD_CTRL.ERR_EN` = 1, and
  `STD_STAT.REG_ERR` either way (sideband "Register access errors"). Full / empty accesses are
  **not** bus errors, only flags (D-F6, user). An uncorrectable ECC error on a `DATA` read is
  not a bus error either: it is reported by `STATUS.ECC_UNCORR` and the interrupt (D-F8).
- **Interrupt causes** (`IRQ_STATUS` / `IRQ_ENABLE` / `IRQ_SET`, `irq_o` = any enabled):
  `[0] NOT_EMPTY`, `[1] ALMOST_FULL`, `[2] ALMOST_EMPTY` (level-following); `[3] OVERFLOW`,
  `[4] UNDERFLOW`, `[5] ECC_CORR`, `[6] ECC_UNCORR` (sticky).
- **Debug freeze:** with `STD_CTRL.DBG_FREEZE_EN` = 1 and `dbg_freeze_i` high, a `DATA` read
  returns the head **without popping** (the `rd_peek` rule); writes still push. The native side
  keeps running.
- **DMA** (`HAS_DMA = 1`): `dma_tx_req_o` = room for `DMA_CTRL.BURST` entries (bus pushes);
  `dma_rx_req_o` = `count >= BURST` (bus pops); watermarks `TX_WM` / `RX_WM`; rules 1–7 of the
  sideband DMA section.
- **`idle_o`:** high when no bus access is in progress and the FIFO is empty, or (`BUS_SIDE`
  1 / 2) when the native side has no request pending; documented exactly in the IP README.
- **`STD_CTRL.SOFT_RST`** = `CLEAR` plus the register defaults.
- **Read data timing on the bus:** the regbus returns `rd_data` the cycle after `rd_en`. The
  regfile serves `DATA` reads from the FWFT head of the core (the regfile always instantiates
  the core with an internal FWFT stage when the bus pops, independent of the `FWFT`
  parameter, which then only affects the native pop port). With `ECC_EN = 1` or a RAM / SRAM
  store the head is prefetched, so the bus read still completes in one cycle.

### Bridges (D-F2, user)

The sideband spec requires new IP to use the error-capable bridges `claude_<proto>_if_err`.
They are a block of their own with the full flow (spec `.agents/IP_SPEC_if_err.md`, SV + VHDL,
simulation on every simulator, UVM, formal with the protocol checkers plus error-response
properties, lint, synthesis, STA, gate-level, documentation). They are built and signed off
before the bus versions of the FIFO. The signed-off `claude_<proto>_if` files are **not
touched**.

---

## Files

| File | Content |
|---|---|
| `IP/common/design/rtl/{verilog,vhdl}/claude_fifo_sync.{sv,vhd}` | core |
| `IP/common/design/rtl/{verilog,vhdl}/claude_ecc_{pkg,enc,dec}.*` | SECDED (own block, see above) |
| `IP/common/design/rtl/{verilog,vhdl}/claude_<proto>_if_err.*` | error-capable bridges (own block) |
| `IP/system/fifo/design/systemrdl/fifo.rdl` | register map (includes the shared `claude_std_regs.rdl`, new) |
| `IP/system/fifo/design/rtl/{verilog,vhdl}/fifo_regfile.*`, `fifo_sync_{apb,ahb,axi4l,wb}.*` | regfile and tops |
| `IP/system/fifo/firmware/` | C driver (`claude_fifo.h` / `.c`), cross-compiled for Cortex-M33 and RISC-V |

---

## Verification plan

**Core, once, in `IP/common/verification/fifo/`** (runner `verify_fifo.py`, same options as
`verify_stream.py`; joins `regression_common.py` and `uvm_common.py`; full depth as for every
common component: SV and pure-VHDL benches, each DUT language under each, Icarus, Verilator,
GHDL, xsim, ModelSim on the standard host, VCS / Xcelium / VCS-MX on csun.edu, UVM):

| Test | Checks |
|---|---|
| `fill_drain` | fill to `full` (exactly `DEPTH` accepted), drain to `empty`, order kept |
| `overflow` / `underflow` | refused access changes nothing, sets the sticky flag; `clr` clears |
| `simul_full` / `simul_empty` | write + read in the same cycle when full / empty (the refused side) |
| `full_rate` | push and pop every cycle for a long run, count steady |
| `thresholds` | `almost_*` at every threshold edge, threshold changed at run time |
| `random` | random push / pop, several seeds, scoreboard on data and on every flag every cycle |
| `clr_mid` / `reset_mid` | flush and reset at 0, partial and full |
| `fwft` | the Timing table, every storage style, `ECC_EN` 0 and 1 |
| `ecc` | injected 1-bit errors corrected with `ecc_corr`, 2-bit errors flagged with `ecc_uncorr`, data and order unaffected, at full rate |

Parameter sets: `DEPTH` 1, 2, 3 (non power of 2), 16, 17, 1000; `W` 1, 8, 32, 129, 1024;
`FWFT` 0 / 1 × `MEM_STYLE` 0 / 1 / 2 (generic macro model) × `ECC_EN` 0 / 1. Out-of-range
parameters must fail elaboration.

**Formal** (VC Formal, csun.edu): no overflow / underflow of the storage, ordering and no
loss / duplication (tracked-entry counter), `count` matches the pushes minus the pops, flags
match `count`, `full` and `empty` never together; with ECC, any single flipped stored bit is
corrected and any double is flagged. Mutants: off-by-one wrap at `DEPTH − 1`, `full` from
pointers instead of the count, FWFT prefetch not counted, decoder bypassed — each must be
killed. **Coverage** 90 % after waivers. **Lint** SpyGlass / Verilator / GHDL.
**Synthesis**: DC on SAED90 / 32 / 14 and SKY130 + `dft_drc`, PrimeTime, gate-level, for
flops (`W` 32 × `DEPTH` 16, `W` 32 × `DEPTH` 17, each with and without ECC) and SRAM
(`W` 32 × `DEPTH` 256 with ECC, per-PDK macro); Yosys / Vivado / Quartus with `MEM_STYLE` 1
checked to infer block / distributed RAM and `MEM_STYLE` 2 with the vendor primitive.

**Bus versions, in `IP/system/fifo/verification/`** (the 12-step flow, as the timer): one
bench per protocol driving the shared BFMs (`tasks_apb.sv`, `tasks_ahb.sv`, `tasks_axi4l.sv`,
`tasks_wb.sv` and VHDL equivalents), each `BUS_SIDE`, with a native-side driver / checker for
`BUS_SIDE` 1 and 2; register reset / access tests from the rdl; error responses with `ERR_EN`
1 and 0; debug freeze peek; DMA handshake; interrupts; ECC injection and counters. Firmware
tests through the C driver on both CPU targets. Synthesis and STA as the timer.

---

## Implementation notes (2026-12-01, RTL written; formal verification not yet run)

The approved text above is unchanged except where noted here.

- RTL: `IP/common/design/rtl/{verilog,vhdl}/claude_fifo_sync.*`, plus `claude_fifo_pkg.vhd`
  (`fifo_clog2`, `fifo_cw`: the VHDL port widths; SV uses
  `$clog2`). `CW` is not a parameter (v1.1 implementation): the count and threshold ports
  are `$clog2(DEPTH+1)` (SV) / `fifo_cw(DEPTH)` (VHDL) bits wide and `CW` is an internal
  constant, because Quartus rejects a VHDL generic whose default uses an earlier generic.
- **FWFT throughput:** with the prefetch (every FWFT configuration except flops without ECC)
  an entry spends `RL + 2` cycles from the write edge to the earliest pop, and the registered
  `full` keeps the steady fill at `DEPTH − 1` under continuous push and pop. One entry per
  clock therefore needs **`DEPTH` ≥ `RL + 3`** (4 without ECC, 5 with ECC); below that the
  rate is (`DEPTH` − 1) / (`RL` + 2). Standard reads (`FWFT = 0`) are full rate from
  `DEPTH` = 2. Measured (scratch model bench, Icarus): `DEPTH` 4 + ECC 80 %, 5 + ECC 100 %.
- **ECC pulses:** `FWFT = 0`: in the first cycle the entry is on `rd_data`. `FWFT = 1`: in the
  cycle **after the entry is popped** (a registered pulse cannot be earlier without a
  combinational `rd_en` path). The bus regfile counts them either way.
- **`clr` and `rd_data`:** with `FWFT = 0`, `rd_data` keeps the last popped entry while the
  FIFO is empty ("held until the next pop"); "forced to 0 while empty" in "Reset and clear"
  applies to `FWFT = 1`. `clr` (like reset) sets `rd_data` to 0 in both modes.
- `test_mode_i` / `scan_en_i` are on the core in every configuration (uniform interface), unused
  (DFT0). The SRAM style follows the sram IP, whose macros have no test-mode bypass.
- `ECC_EN = 1` needs `W` ≤ 4096 (one codeword per entry, `IP_SPEC_ecc.md`).
- `MEM_STYLE = 2`: SV instantiates `sram_macro_dp`; VHDL binds it through a component
  declaration, so builds of the other styles need no sram files. The sram's VHDL dispatcher
  instantiates every technology leaf directly, so a VHDL SRAM-style build compiles all leaves
  (as the sram flow does).
- Smoke test (scratch model bench, not the Step 5 bench): SV on Icarus, all 12
  `MEM_STYLE` x `FWFT` x `ECC_EN` combinations; VHDL under xsim (mixed language), the 8
  flop / RAM combinations; `DEPTH` 1, 2, 3, 4, 5, 17; random and full-rate traffic, ECC
  injection; every flag and every entry checked each cycle against a queue model: 0 errors.
  Verilator `-Wall` clean in every configuration (SRAM style with the sram SV models); GHDL
  `--synth` clean for the flop / RAM styles.

## Implementation notes v1.2 (2026-12-07, bus versions, Steps 1-3)

The approved text above is unchanged except where noted here. The user reviewed these notes
on 2026-12-07: the standard-block layouts, `SOFT_RST` and `PEEK` choices are approved, the
standard block became the shared RTL block `claude_std_regs`, and `idle_o` was redefined
(below).

- **Hierarchy** (rtl.md "exactly three submodules"): each top is `claude_<proto>_if_err` +
  `fifo_regfile` + `fifo_core`. `fifo_core` holds `claude_fifo_sync` and the functional logic
  outside the registers (`BUS_SIDE` routing, overflow / underflow events, DMA requests,
  `idle_o`). The diagram in "Purpose and structure" shows the same blocks with the core
  unwrapped.
- **Standard block**: registers from `IP/common/design/systemrdl/claude_std_regs.rdl` (new,
  shared), implemented by the shared RTL block `claude_std_regs` (`IP/common/design/rtl`, SV
  and VHDL; user 2026-12-07: shared now, so it is verified once in `IP/common` and not again
  in every IP). `fifo_regfile` instantiates it with `IRQ_N` = 7, `IRQ_STICKY` = `0x78`,
  `HAS_DMA` passed through and the halt / frame / event features off. Bit layouts the
  sideband spec leaves open are fixed in that file: `STD_VERSION` `[23:16]` major,
  `[15:8]` minor, `[7:0]` patch; `STD_PARAMS` `[0] HAS_DMA`, `[1] CTL_PORT`, `[2] HAS_BD`,
  `[3] BUS_PORT`, `[4] CLK_GATE_EN`, `[5] PWR_GATE`, `[6] RET_REGS`, `[15:8] IRQ_W`,
  `[23:16]` event outputs, `[31:24]` event inputs; `DMA_CTRL` `[0] TX_EN`, `[1] RX_EN`,
  `[3:2] BURST` (1, 2, 4, 8), `[15:4] TX_WM`, `[27:16] RX_WM`; `DMA_STAT` `[0] TX_ACK_ERR`,
  `[1] RX_ACK_ERR` (W1C), `[31:16]` level (approved 2026-12-07).
- **FIFO `STD_ID` options** `[15:0]`: `[1:0] BUS_SIDE`, `[2] FWFT`, `[4:3] MEM_STYLE`,
  `[5] ECC_EN`, `[6]` `DATA_W` = 64, `[7] HAS_DMA`. `STD_VERSION` = 0.1.0 until sign-off.
- **Unused standard registers** (`EVT_EN`, `EVT_MISS`, `OWNER`, `0xFF8` / `0xFFC`, and
  `DMA_CTRL` / `DMA_STAT` with `HAS_DMA` = 0) read 0 and ignore writes with no error.
  Unused `STD_CTRL` fields (`FREEZE_ACTION`, `HALT_REQ`, `ABORT`) read 0; `HALTED` and
  `FRAME_ERR` are always 0 (no frames). Addresses `0x020`-`0xFBC` are unmapped (error).
- **`SOFT_RST`** follows the sideband rule: core flush plus every status register cleared
  (`STATUS` sticky bits, `IRQ_STATUS` sticky bits, `IRQ_OVF`, `ECC_CNT`, `DMA_STAT`,
  `STD_STAT`); configuration (`THRESH`, `IRQ_ENABLE`, `STD_CTRL`, `DMA_CTRL`) is kept. This
  reads "register defaults" above as the status registers (approved 2026-12-07). `SOFT_RST_BUSY` is
  high for the one cycle the flush takes. The flush (`CLEAR` or `SOFT_RST`) reaches the core
  one cycle after the write and is gated by `test_mode_i` (DFT rule 2). `CLEAR` alone leaves
  the sticky `STATUS` bits (W1C) as they are.
- **`STATUS` and `IRQ_STATUS`** keep separate sticky copies of the same events (one for
  polling, one for the interrupt). Overflow / underflow events are the refused accesses
  (`wr_en & full`, `rd_en & empty`, bus or native); the core's own sticky flags are not used.
  `IRQ_SET` sets only the sticky causes `[6:3]`; `IRQ_OVF` exists for `[6:3]`.
- **Thresholds**: `THRESH` fields store what was written (16 bits); the core gets
  `min(value, DEPTH)`, so `AF_THRESH` above `DEPTH` acts as `DEPTH`.
- **`DATA` writes** push all `DATA_W` bits (strobes ignored); other registers honour the
  byte strobes. `ECC_CNT` is cleared bitwise by writing 1s; an increment in the same cycle
  still counts.
- **`PEEK` with `BUS_SIDE` = 1 and `FWFT` = 0** reads 0: the core runs in standard-read mode
  there and has no visible head (approved 2026-12-07).
- **Bus read after a push** (`BUS_SIDE` 0): with a RAM / SRAM store or ECC the head reaches
  the read port `RL` + 2 cycles after the write (Implementation notes v1.1), while `LEVEL`
  counts the entry at once. Software reads `DATA` only while `STATUS.EMPTY` = 0;
  `STATUS.EMPTY` is the head-valid flag.
- **DMA**: `dma_tx_req_o` = `TX_EN` and free entries >= max(`BURST`, `TX_WM`) (bus pushes:
  `BUS_SIDE` 0, 1); `dma_rx_req_o` = `RX_EN` and readable entries >= max(`BURST`, `RX_WM`)
  (`BUS_SIDE` 0, 2), where readable = `count` minus the pushes of the last 4 cycles, so a
  burst never reaches an entry still in the prefetch pipeline. Both registered; they drop
  two cycles after the access that changes the level. An ack while no request is
  outstanding sets `DMA_STAT.*_ACK_ERR`.
- **`idle_o`** (registered, 0 in test mode; user 2026-12-07): `BUS_SIDE` 0: high after 8
  quiet cycles in a row at any fill level, a quiet cycle having no bus access, no DMA
  request or ack and no flush. Eight cycles cover the delayed effects of the last access:
  prefetch pipeline (`RL` + 2 <= 4), DMA ready-count history (4) and registered request,
  status and interrupt registers. A FIFO holding data needs no clock; gating keeps state and
  every access arrives through the bus or DMA, which the power manager ungates first.
  `BUS_SIDE` 1 / 2: `idle_o` = 0 (sideband idle rules 2 and 5): the native port is sampled
  every cycle and has no wake path, so an "empty" rule would lose a native push into a gated
  FIFO. This replaces "Bus versions / `idle_o`" above.

## Implementation notes v1.2, Step 4 (2026-12-07, bus-version benches)

The verification plan above ("Bus versions") is met with these departures and rules:

- **Bus masters**: each bench `tb_fifo_sync_<proto>.sv` has its own small `DATA_W`-wide
  master (driver + falling-edge monitor), not the shared `tasks_<proto>.sv` BFMs: those are
  32-bit, and D-F9 needs 64-bit `DATA` / `PEEK`, back-to-back transfers, response
  back-pressure and per-transfer scoreboard hooks (`directed_tests.md` allows this for a
  bench that needs other widths, as the `if_err` benches).
- **VHDL tops**: verified with the same SV bench, mixed language (`directed_tests.md`,
  "Alternative for system benches", as the sram IP), not with VHDL twins of the benches.
  The bench carries a reference model (queue with ECC classes, register model, native-side
  driver and checker, idle window), and a VHDL copy would be a second model to keep in step.
  Only the DUT file list changes; the VHDL runs meet the SV targets. GHDL / VCS-MX have no
  FIFO runs (GHDL lints the VHDL RTL; the core has its own pure-VHDL bench in `IP/common`).
- **Model timing** (`fifo_tb_common.svh` header): the model is updated in the cycle of the
  regfile's `wr_en` / `rd_en`. A bus pop is predicted accepted only for an entry pushed at
  least 6 cycles earlier (`RL` + 2 <= 4 edges to the read port); a younger one is a bench
  error except for DMA bursts (the request only counts entries already at the read port).
  Registers that move with the FIFO (`STATUS`, `LEVEL`, `IRQ_*`, `ECC_CNT`, `DMA_STAT`) are
  compared in a settled state (native side held, 10 quiet cycles); pins, `idle_o` (exact
  8-cycle window), native data and `fifo_ecc_uncorr` are checked every cycle. `IRQ_OVF` is
  judged against the pending bit of the start of the cycle: an `IRQ_SET` or W1C in the same
  cycle as the event does not count (the RTL compares with the registered state).
- **Quality gate**: 11 RTL mutants (`sim_fifo.py --mutants`: freeze, reset value, strobes,
  `ERR_EN`, sticky / ECC cause order, idle window, DMA burst unit, head, native ECC flag,
  test-mode flush gate) must each fail the bench.

## Implementation notes v1.2, Step 5 (2026-12-08, lint)

- **Runner** `verification/tools/lint_fifo.py`: the shared IP/common back ends
  (`verify_comp.lint_flow`: Verilator `-Wall`, GHDL `-a` + `--synth`, Yosys SV and GHDL
  plugin, SpyGlass on csun.edu) on every top and every parameter set of `sim_fifo.py`, plus
  the FIFO's DFT, side-band and parameter checks (`lint.md` items 7, 9, 10). With
  `MEM_STYLE = 2` the file list uses IP/common's lint black box of `sram_macro_dp` (the sram
  is signed off and linted by its own flow).
- **Two missing range checks**, added to the RTL (no behaviour change for legal values):
  `DATA_W = 64` on APB elaborated although this spec allows 32 only there (check in
  `fifo_sync_apb`, SV and VHDL), and `FWFT = 2` elaborated with `BUS_SIDE` 0 / 2, because the
  core then runs with `FWFT = 1` and `claude_fifo_sync` never sees the parameter (check in
  `fifo_core`). Out-of-range cases now checked: `DATA_W` 16 / 48 (APB: also 64), `DEPTH` 0 /
  65536, `BUS_SIDE` 3, `FWFT` 2, `MEM_STYLE` 3, `TECH` 7, `ECC_EN` 2, `HAS_DMA` 2.
- **Waivers**: SpyGlass `W528` on the `unused_*` sinks (D-S1 convention), Verilator
  `UNUSEDPARAM` on `RST_POL` and the generated `FIFO_ADDR_W`; pragmas in the RTL
  (`verification/lint/waivers.md`). No waiver on the DFT ports.

## Implementation notes v1.2, Step 6 (2026-12-08, UVM)

- **Environment** `IP/system/fifo/verification/tasks/uvm/`: shared bus master agent
  (`claude_uvm_bus_pkg`) on all four protocols; `fifo_uvm_pkg.sv` (model and scoreboard
  ported from the Step 4 bench model, native-side driver, `cg_xfer`, five tests); one top per
  protocol; SV or VHDL DUT. Runner `verification/tools/uvm_fifo.py` on the shared
  `verify_comp.uvm_flow` / `uvm_mutant_flow` (xsim standard host, VCS csun.edu). Seven of
  the 17 `sim_fifo.py` sets (every `BUS_SIDE`, `FWFT` on the native reader, each storage
  style, ECC, DMA, `DEPTH` 1 / 4 / 16 / 17, 32 / 64 bits).
- **Ordering of the bus side against the native side**: the AXI4-Lite and Wishbone bridges
  write the regfile one cycle before BVALID / ACK_O, while the monitor reports a write at its
  completion. The scoreboard processes each native-side sample one cycle late, after the bus
  beats that completed on the same edge. With `BUS_SIDE` 1 on AXI4-Lite the bench holds
  BREADY high, since a random stall moves the report by any number of cycles; B back-pressure
  is covered by the `claude_axi4l_if_err` UVM.
- **`CTRL` with `CLEAR` and `ECC_INJ_*` in one write** drops the arm (the flush clears it on
  the same edge, `claude_fifo_sync` `p_inject`). Not a bug: a flush discards the arm along
  with the data. The model follows the RTL. Open: the `CTRL` description (`fifo.rdl`,
  `doc/spec.md`) does not say so yet.
- **Coverage gate**: every reachable kind x level bin of `cg_xfer` plus the event counters;
  the unreachable bins are listed in `fifo_scoreboard::reachable` and the README.
- **Mutants**: the `sim_fifo.py` mutants except `clr_in_test_mode`: the UVM tops tie
  `test_mode_i` to 0 (functional mode only); the directed benches kill it.
- No RTL change in this step.

## Implementation notes v1.2, Step 7 (2026-12-08, formal)

- **Checkers** `IP/system/fifo/verification/formal/fifo_core_fv.sv` and `fifo_regfile_fv.sv`:
  ports only, immediate assertions in clocked blocks, so the same files serve SymbiYosys
  (flat wrappers generated by `formal_fifo.py`, since Yosys ignores `bind`) and VC Formal
  (`vcf/`, bound, plus the common protocol checker and the register-map checker
  `fifo_regmap_fv`). The tracked entry is chosen by a free constant (`anyconst` / an undriven
  variable assumed stable).
- **Assume-guarantee**: `fifo_core_fv` assumes three regfile-side facts (`m_act`, `m_cfg`,
  `m_pulse`: strobes come with `bus_act`; configuration changes only after an access;
  `clr_req` / `ecc_inj` pulse only after an access). `fifo_regfile_fv` asserts them
  (`a_g_*`). Only `a_idle_hold` needs them. Both checkers are present in every run.
- **Results**: SymbiYosys 46/46 (4 protocols x BMC / cover x 6 configurations, no 64-bit on
  APB, depth 20), formal mutants 11/11. VC Formal (54 jobs, SV and VHDL, plus an `sram`
  configuration) queued for csun.edu.
- **Finding, decided as D-F11 (2026-12-08, parameter rule in `claude_fifo_sync`)**: with a prefetch
  stage (`MEM_STYLE` 1 / 2, or `ECC_EN` = 1 with FWFT) and `DEPTH` < 2 + `RL`, `full` and
  `empty` are high together after a push into the empty FIFO. The level counts the entry
  while it is still on its way to the head, which takes *n* + 2 + `RL` edges (Timing table).
  So "`full` and `empty` never together" (Formal paragraph above) holds only for
  `DEPTH` >= 2 + `RL` or without prefetch. The core's own formal configurations all had
  `DEPTH` >= that bound. Resolved by D-F11: `claude_fifo_sync` now rejects those configurations,
  and `fifo_core_fv` asserts `a_not_both` unconditionally (`c_full_empty` removed).
- **Cover scope**: `c_set_wins` (sticky STATUS event in the W1C write's cycle) exists only for
  `BUS_SIDE` 1 / 2. With `BUS_SIDE` 0, APB / AHB / Wishbone cannot make the event and the
  STATUS write in one cycle. The rule itself is asserted everywhere.
- No RTL change in this step.

## Implementation notes v1.2, Step 8 (2026-12-08, regression)

- **Runner** `IP/system/fifo/verification/tools/regression_fifo.py` (wrapper
  `verification/regression/run_regression.sh`): steps sim, sim-mutants, lint, uvm, uvm-mutants,
  formal, formal-mutants, each by its own runner; on csun.edu sim adds `--coverage`, formal uses
  VC Formal, and the SymbiYosys mutants run only where `sby` exists. Firmware and synthesis join
  at Steps 9 / 10.
- **Checks per step**: every `PASS:` / `FAIL:` line is an entry; the expected count comes from
  the runners' own lists (sets, tests, configurations, mutants), so a partial log fails; the
  log's verdict line must agree; the log must be newer than every source of the step (RTL of
  all sets, benches, tests, UVM files, checkers, runner).
- **Result** standard host: 1126/1126 PASS, 137 min at `--jobs 2`, 1.1 GB peak; after D-F11
  1138/1138 (lint + 12 out-of-range cases), 156 min (formal 74 min: `pop` / `w64` at DEPTH 4).
- **Found by the stale check**: the recorded UVM mutants 40/40 (09:02) predated a
  `fifo_uvm_pkg.sv` edit (09:18); re-run 40/40. Sim / sim mutants predated the Step 5 RTL range
  checks; re-run unchanged.
- No RTL change in this step.

## Implementation notes v1.3, Step 9 (2026-12-08, firmware)

- **One driver** `IP/system/fifo/firmware/src/fifo.c` + `include/fifo.h` for all four bus
  versions (same register map). `fifo_init(&dev, base)` instead of `fifo_init(base)`
  (firmware.md minimum): the handle carries the build parameters read once from `CONFIG` /
  `STD_ID` options, which every data call needs (direction, width, ECC, DMA). Identification
  writes nothing until `STD_ID` type, major version and options-vs-`CONFIG` agree.
- **Refusals**: pushes / pops on a side the bus does not own, pops while `STATUS.EMPTY`,
  pushes while `FULL`, ECC / DMA calls without the feature and narrow / wide `DATA` calls of
  the wrong width return an error with no bus access, so driver use never causes a register
  error, `OVERFLOW` or `UNDERFLOW`. `fifo_read_buf` checks `EMPTY` per entry (`LEVEL` counts
  the prefetch pipeline); `fifo_write_buf` sizes bursts from `LEVEL`.
- **64-bit `DATA`**: one entry per access and strobes ignored, so a 64-bit instance needs a
  single 64-bit bus access; the driver uses `MMIO_READ64` / `MMIO_WRITE64` when the platform
  defines them, else the 64-bit calls return `FIFO_ERR_UNSUPPORTED` (the common `platform.h`
  is not widened for one IP).
- **CTRL**: `CLEAR` and `ECC_INJ*` are never written together; any flush also drops an armed
  injection (`claude_fifo_sync` clears `inj_q` on `clr`).
- **Verification** `verification/tools/fw_fifo.py` (regression step `firmware`): host test
  against a register-file model 116/116 (sanitizers), 47/47 driver mutants killed, compile
  checks, ARM Cortex-M33 / RISC-V 32 builds; `.text` 1456 / 1524 B, no data / bss.

## Implementation notes v1.3, Step 10 (2026-12-09, synthesis, csun.edu)

- **Matrix** D-F12: `base`, `opts`, `push`, `sram` x 4 buses x SV / VHDL, 32 netlists per
  PDK; runner `IP/system/fifo/synthesis/run_vendor_synth.py` (`--dc`, `--gls`, `--fpga`) and
  `run_primetime_sta.py`, on the `verify_comp` back ends with this IP's `synth.tcl` /
  `sta.tcl`. Results: README "Synthesis Results"; details `synthesis/known_issues.md`.
- **Results:** DC 128/128, PrimeTime 192/192 (SKY130 SS / TT / FF), gate level with SDF
  128/128 (2026-12-10: 104 PASS, 24 SAED90 known). SAED32, SAED14 and SKY130 clean on every
  netlist; SAED90 misses 100 MHz on 28 / 32 (accepted, user 2026-12-09, `known_failures` for
  dc / sta / gls).
- **Clock gating** (first IP with it): 95-99 % of flops gated (`sram` 86-91 %); `TE` =
  `scan_en_i | test_mode_i` through one top-level OR placed after compile.
- **Fixes:** SKY130 input fanout (`set_fix_multiple_port_nets -feedthroughs`); gate-level
  SAED32 SSR flop model (`pdk_cell_models.py`), clock-gate AND delays zeroed in the
  gate-level SDF (user: "GLS clock = STA clock"), SKY130 SRAM read delay from the SDF
  (`pdk_sram_models.py`); bench test-mode checks under `` `ifndef CLAUDE_POSTSYN `` (test
  mode is not functional in a clock-gated netlist without scan).
- **SAED90 gate level (2026-12-10, user):** gated-clock and test-enable wire delays (wire-load
  model, up to 166 ns, not timed by STA) zeroed in the gate-level SDF; benches sample outputs
  at 6 ns (`smp_ev`, the SDC output budget) instead of the falling edge.
- **Open:** Vivado / Quartus / Yosys (`--fpga`, standard host); standard-host directed sims
  after the bench sample-point change.

## Decisions

| # | Question | Decision |
|---|---|---|
| **D-F1** | Where things live | **user 2026-12-01:** core in `IP/common`; bus versions in `IP/system/fifo` |
| **D-F2** | Bridges | **user 2026-12-01:** build `claude_<proto>_if_err`, as a block of its own with the full flow |
| **D-F3** | Widths | **user 2026-12-01:** bus versions: entry = bus width; native: any width |
| **D-F4** | Storage styles | flops, inferred RAM and SRAM (the sram IP's macros, reused unchanged) all now; ECC request (2026-12-01) covers flops and SRAM |
| **D-F5** | Reset the storage array | **user 2026-12-01:** no; outputs forced 0 while empty |
| **D-F6** | Push when full / pop when empty on the bus | **user 2026-12-01:** sticky flags and interrupt causes only, never a bus error |
| **D-F7** | ECC | **user 2026-12-01:** SECDED per entry with new common `claude_ecc_enc` / `_dec` (sram's codeword, sram itself unchanged), any storage style, decoder in its own cycle (+1 read latency), injection as the sram, errors reported not acted on |
| **D-F8** | Uncorrectable ECC error on a bus `DATA` read | **user 2026-12-01:** not a bus error; `STATUS.ECC_UNCORR` + interrupt (a pop has already happened, and a bus error would make a DMA abort mid-burst) |
| **D-F9** | Bus widths of the bus versions | **user 2026-12-07:** `DATA_W` 32 and 64. `DATA` / `PEEK` are `DATA_W` wide; every other register keeps its 32-bit layout in `[31:0]` and reads 0 above. 8 / 16 fail elaboration |
| **D-F10** | `STD_ID` layout (first IP with the standard block; convention for all IP) | **user 2026-12-07:** `[31:16]` type code from the shared registry `IP/common/design/systemrdl/claude_ip_types.yaml` (`fifo_sync` = `0x0010`), `[15:0]` IP-specific instance options |
| **D-F11** | `full` and `empty` high together (FWFT prefetch, `DEPTH` < 2 + `RL`, found in Step 7) | **user 2026-12-08:** never allowed; RTL change as a parameter rule (not a write-through bypass): `claude_fifo_sync` (SV + VHDL, every user incl. the bus versions) stops elaboration for `FWFT` = 1 with `MEM_STYLE` 1 / 2 or `ECC_EN` = 1 and `DEPTH` < 3 + `ECC_EN`. Timing and logic unchanged. Sets moved: native `ecc_fwft_d1` -> `ecc_fwft_ram_d4`; bus `d3_ram_ecc` -> `d4_ram_ecc`, formal `pop` and `w64` DEPTH 4 |
| **D-F12** | Step 10 netlist matrix (bus versions) | **user 2026-12-08:** four configurations x 4 buses x SV / VHDL (32 netlists per PDK): `base` = RTL defaults (`DATA_W` 32, `DEPTH` 16, `BUS_SIDE` 0, flops, no ECC / DMA); `opts` = `DATA_W` 64 (APB 32), `DEPTH` 17, `ECC_EN` 1, `HAS_DMA` 1; `push` = `BUS_SIDE` 1, `FWFT` 1, `MEM_STYLE` 1, `DEPTH` 64, `ECC_EN` 1; `sram` = `BUS_SIDE` 2, `MEM_STYLE` 2 (per-PDK / vendor macro), `DEPTH` 256, `ECC_EN` 1. Covers every `BUS_SIDE`, all storage styles, ECC, DMA, 64-bit and a non-power-of-2 depth |

---

## Change log

| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-01 | draft for review: `claude_fifo_sync` core + bus versions; async and stream to follow |
| 0.2 | 2026-12-01 | user decisions D-F1 … D-F6; bus versions in `IP/system/fifo`, entry = bus width; SRAM storage; optional ECC (new `claude_ecc_*`); `claude_<proto>_if_err` a separate block |
| 1.0 | 2026-12-01 | approved; bus versions in `IP/system/fifo` (not `IP/system/common`); D-F7, D-F8 as recommended. ECC block spec: `IP_SPEC_ecc.md` |
| 1.1 | 2026-12-01 | Timing table: one counting convention ("sampled at edge"); the prefetch write-to-not-empty latency is *n* + 2 + `RL` (v1.0 said *n* + 1 + `RL`, one edge short); throughput row points to the depth rule. Behaviour of the RTL unchanged |
| 1.2 | 2026-12-07 | D-F9 (`DATA_W` 32 / 64), D-F10 (`STD_ID` layout, type registry); implementation notes for the bus versions; review: layouts, SOFT_RST, PEEK approved, standard block moved to the shared `claude_std_regs`; `idle_o` redefined (BUS_SIDE 0: 8 quiet cycles at any level; 1 / 2: 0). Step 4 notes: own `DATA_W` bus masters, VHDL tops under the SV bench, model timing, mutants. Step 5 notes (2026-12-08): lint runner, range checks for APB `DATA_W` and `FWFT` added. Step 6 notes (2026-12-08): UVM environment, bus / native ordering, `CLEAR` + `ECC_INJ` behaviour. Step 7 notes (2026-12-08): formal checkers, assume-guarantee, `full` + `empty` together for small `DEPTH` with prefetch (open). Step 8 notes (2026-12-08): regression runner, stale-result check |
| 1.3 | 2026-12-08 | D-F11: `DEPTH` ≥ 2 + `RL` with FWFT prefetch (parameter rule in `claude_fifo_sync`), so `full` and `empty` are never high together; Step 7 finding closed. Step 9 notes: firmware driver, handle-based init, 64-bit access rule |
