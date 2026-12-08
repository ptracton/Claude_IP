# fifo IP — Specification

## Overview

`fifo_sync_<proto>` is the FIFO register IP: a single-clock FIFO with a CPU register
interface, for software queues and mailboxes (the bus pushes and pops), TX FIFOs (the bus
pushes, hardware pops) and RX FIFOs (hardware pushes, the bus pops). Four bus tops share one
register file and one core: `fifo_sync_apb` (APB4), `fifo_sync_ahb` (AHB-Lite),
`fifo_sync_axi4l` (AXI4-Lite) and `fifo_sync_wb` (Wishbone B4), each in SystemVerilog and
VHDL-2008 with identical ports and behaviour.

The FIFO itself is the shared core `claude_fifo_sync` (`IP/common`), which is also the
"simple non-bus interface" that other IP instantiates directly.

## Sources

This file states the requirements of this block. The approved definitions it implements are
not copied here:

| Spec | Version | What it defines here |
|---|---|---|
| `.agents/IP_SPEC_fifo.md` | 1.2 | the bus versions: parameters, ports, register map, behaviour, decisions D-F1 … D-F10, implementation notes v1.2 |
| `.agents/IP_SPEC_sideband.md` | 1.1 | side-band ports and order, interrupts, debug freeze, `idle_o`, DMA request / ack, soft reset, register access errors, the standard register block |
| `.agents/IP_SPEC_if_err.md` | 1.0.1 | the error-capable bus bridges `claude_<proto>_if_err` and their response timing |
| `.agents/IP_SPEC_ecc.md` | 1.0 | the SECDED code used with `ECC_EN = 1` |
| `IP/common/design/systemrdl/claude_std_regs.rdl` | — | bit layout of the standard block (`0xFC0`), `claude_ip_types.yaml` (type code `0x0010`) |

## Requirements

1. One FIFO entry is one bus word: `DATA_W` 32 or 64 (D-F3, D-F9). APB4 is 32 only.
2. `DEPTH` 1 … 65535, any value; storage flops, inferred RAM or the sram IP's macro
   (`MEM_STYLE`), optional SECDED per entry (`ECC_EN`), as `claude_fifo_sync`.
3. `BUS_SIDE` chooses who pushes and who pops: 0 the bus does both, 1 the bus pushes and the
   native read port pops, 2 the native write port pushes and the bus pops. Native ports a mode
   does not use stay on the top: inputs ignored, outputs 0; `fifo_full` / `fifo_empty` are
   driven in every mode.
4. A push when full or a pop when empty is never a bus error: the access is dropped (a pop
   returns 0) and a sticky flag and interrupt cause are set (D-F6). An uncorrectable ECC error
   is reported, not a bus error (D-F8).
5. Register access errors (unmapped address, write to a read-only register, read of `IRQ_SET`,
   `DATA` in a direction the bus does not own) are answered with the bus's error response when
   `STD_CTRL.ERR_EN` = 1 and always set `STD_STAT.REG_ERR`.
6. Side-band per `IP_SPEC_sideband.md`: level `irq_o` with seven causes, debug freeze turning
   `DATA` reads into peeks, `idle_o`, DMA request / ack (`HAS_DMA`), soft reset, DFT ports.
   No control-stream port and no power gating (`IP_SPEC_fifo.md`, "Bus versions").
7. Every side-band output and every status output comes from a flop.

## Register map

Generated documentation: `doc/fifo_regs.html` (from `design/systemrdl/fifo.rdl`).

| Offset | Register | Access | Summary |
|---|---|---|---|
| `0x000` | `DATA` | RW / WO / RO by `BUS_SIDE` | write = push, read = pop (head), freeze = peek |
| `0x004` | `STATUS` | RO + W1C | `EMPTY`, `FULL`, `ALMOST_EMPTY`, `ALMOST_FULL`; sticky `OVERFLOW`, `UNDERFLOW`, `ECC_CORR`, `ECC_UNCORR` |
| `0x008` | `LEVEL` | RO | fill count |
| `0x00C` | `CTRL` | W1 (self-clearing) | `CLEAR`, `ECC_INJ1`, `ECC_INJ2` |
| `0x010` | `THRESH` | RW | `AE_THRESH`, `AF_THRESH` (reset `DEPTH`) |
| `0x014` | `PEEK` | RO | head without popping |
| `0x018` | `CONFIG` | RO | `DEPTH`, `BUS_SIDE`, `FWFT`, `MEM_STYLE`, `ECC_EN` |
| `0x01C` | `ECC_CNT` | RO / W1C | corrected / uncorrectable counters |
| `0xFC0`… | standard block | | `STD_ID` (type `0x0010`), `STD_VERSION`, `STD_PARAMS`, `STD_CTRL`, `IRQ_*`, `DMA_*`, `STD_STAT`; `EVT_*` / `OWNER` read 0 |

## Interrupt causes

| Bit | Cause | Kind |
|---|---|---|
| 0 | `NOT_EMPTY` | level |
| 1 | `ALMOST_FULL` | level |
| 2 | `ALMOST_EMPTY` | level |
| 3 | `OVERFLOW` | sticky (W1C) |
| 4 | `UNDERFLOW` | sticky (W1C) |
| 5 | `ECC_CORR` | sticky (W1C) |
| 6 | `ECC_UNCORR` | sticky (W1C) |

`irq_o` rises one cycle after a cause is set in `IRQ_STATUS` (two cycles after the access or
FIFO event that sets it), `IRQ_W` = 1.

## What freezes, idles and requests

- **Debug freeze** (`dbg_freeze_i` and `STD_CTRL.DBG_FREEZE_EN`): a `DATA` read returns the
  head without popping and without setting `UNDERFLOW`. Writes still push; the native side keeps
  running. No other register has a read side effect.
- **`idle_o`**: `BUS_SIDE` 0: high after eight quiet cycles in a row (no bus access, no DMA
  request or ack, no flush) at any fill level; `BUS_SIDE` 1 / 2: always 0 (native port, no
  wake path, sideband idle rules 2 and 5); 0 in test mode.
- **DMA** (`HAS_DMA` = 1): data register `DATA`; units of 1, 2, 4 or 8 entries
  (`DMA_CTRL.BURST`); `dma_tx_req_o` while at least max(unit, `TX_WM`) entries are free (the
  bus pushes), `dma_rx_req_o` while at least max(unit, `RX_WM`) entries have reached the read
  port (the bus pops). Requests drop within two cycles of the access that changes the level.

## Timing notes

- With a RAM / SRAM store or ECC an entry reaches the read port `RL` + 2 cycles after the push
  (`IP_SPEC_fifo.md` implementation notes v1.1); `LEVEL` counts it at once. Software reads
  `DATA` only while `STATUS.EMPTY` = 0.
- `CLEAR` and `SOFT_RST` take effect one cycle after the write.
