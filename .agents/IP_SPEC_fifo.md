# FIFOs — `claude_fifo_sync` (+ bus versions) — v1.1 2026-12-01

Spec version: **1.1** (see "Change log" at the end).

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
| `DEPTH` | 16 | 1 … 65535 | number of entries; **any value, not only powers of 2** |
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
| `DATA_W` | 32 | the bridge's supported widths | bus width; **entry width `W` = `DATA_W`** (D-F3, user): one `DATA` access = one whole entry, no `W` parameter |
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

---

## Change log

| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-01 | draft for review: `claude_fifo_sync` core + bus versions; async and stream to follow |
| 0.2 | 2026-12-01 | user decisions D-F1 … D-F6; bus versions in `IP/system/fifo`, entry = bus width; SRAM storage; optional ECC (new `claude_ecc_*`); `claude_<proto>_if_err` a separate block |
| 1.0 | 2026-12-01 | approved; bus versions in `IP/system/fifo` (not `IP/system/common`); D-F7, D-F8 as recommended. ECC block spec: `IP_SPEC_ecc.md` |
| 1.1 | 2026-12-01 | Timing table: one counting convention ("sampled at edge"); the prefetch write-to-not-empty latency is *n* + 2 + `RL` (v1.0 said *n* + 1 + `RL`, one edge short); throughput row points to the depth rule. Behaviour of the RTL unchanged |
