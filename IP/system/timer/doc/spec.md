# timer IP — Specification

## Overview

`timer_<proto>` is a programmable 32-bit down-counter for FPGA and ASIC SoC designs: an
8-bit prescaler, one-shot and repeat modes, a force-reload command and an atomic counter
snapshot. An underflow sets a sticky interrupt cause and pulses an event output. Four bus
tops share one register file and one core: `timer_apb` (APB4), `timer_ahb` (AHB-Lite),
`timer_axi4l` (AXI4-Lite) and `timer_wb` (Wishbone B4), each in SystemVerilog and VHDL-2008
with identical ports and behaviour.

Side-band retrofit (2026-12-16): the timer follows the standard side-band. The legacy
`irq` (with `CTRL.INTR_EN` / `CTRL.IRQ_MODE` and `STATUS.INTR` / `STATUS.OVF`) and
`trigger_out` (with `CTRL.TRIG_EN`) are replaced by the standard block's `IRQ_*` registers,
`irq_o`, `evt_underflow_o` and `EVT_EN`. The bridges are the error-capable
`claude_<proto>_if_err`, the register window is 4 KiB, and `ADDR_W` is no longer a
parameter.

## Sources

This file states the requirements of this block. The approved definitions it implements are
not copied here:

| Spec | Version | What it defines here |
|---|---|---|
| `.agents/IP_SPEC_sideband.md` | 1.1 | side-band ports and order, interrupts, debug freeze, `idle_o`, soft reset, register access errors, the standard register block |
| `.agents/IP_SPEC_event.md` | 1.1 | event outputs: one-cycle registered pulse, `EVT_EN` gate |
| `.agents/IP_SPEC_if_err.md` | 1.0.1 | the error-capable bus bridges `claude_<proto>_if_err` and their response timing |
| `IP/common/design/systemrdl/claude_std_regs.rdl` | — | bit layout of the standard block (`0xFC0`), `claude_ip_types.yaml` (type code `0x0001`) |

Machine-readable description: `timer.ip.yaml` (`IP/common/tools/ip_meta.py`).

## Requirements

1. A 32-bit down-counter loaded from `LOAD` on the rising edge of `CTRL.EN`, on
   `CTRL.RESTART` while running, and at every underflow in repeat mode. `LOAD` = 0 counts as
   1.
2. An 8-bit prescaler: the counter steps once every `PRESCALE` + 1 clocks.
3. Repeat mode (`CTRL.MODE` = 0) runs until `EN` is cleared; one-shot mode (`MODE` = 1) stops
   at the first underflow (`STATUS.ACTIVE` falls, `COUNT` = 0).
4. `CTRL.SNAPSHOT` latches the counter into `CAPTURE`, so software reads a wide counter
   without a race.
5. Register access errors (unmapped address, write to a read-only register, read of
   `IRQ_SET`) are answered with the bus's error response when `STD_CTRL.ERR_EN` = 1 and
   always set `STD_STAT.REG_ERR`.
6. Side-band per `IP_SPEC_sideband.md`: level `irq_o` with one sticky cause (`UNDERFLOW`),
   debug freeze, `idle_o`, soft reset, DFT ports, event output `evt_underflow_o`. No
   control-stream port, no tick input, no clock or power gating (user decision 2026-12-16).
7. Every side-band output comes from a flop.

## Parameters

| Parameter | Default | Allowed | Description |
|-----------|---------|---------|-------------|
| `DATA_W`  | 32 | 32 | Bus data width; the register file is 32 bits |
| `RST_POL` | 0  | -  | 0 = active-low; the polarity is that of the bus's own reset pin |

Each top checks `DATA_W` at elaboration (`.agents/rtl.md` §4f): SV `$error` in a `generate`
block (`$fatal` under Icarus), VHDL `assert ... severity failure` evaluated in a constant, so
the message `timer_<proto>: DATA_W = <v> out of range {32}` comes before any port-width
mismatch. `timer.ip.yaml` declares the same values; `IP/common/tools/ip_meta.py
IP/system/timer --check` elaborates the boundary values.

## Register map

Authoritative source: `design/systemrdl/timer.rdl` (includes `claude_std_regs.rdl`).
Generated: `doc/timer_regs.html`, `firmware/include/timer_regs.h`,
`design/rtl/{verilog,vhdl}/timer_reg_pkg.*` (`design/systemrdl/tools/generate_timer.py`).

Base address: configured at integration time; the timer decodes a 4 KiB window (12-bit byte
address). All registers are 32-bit, word-aligned.

| Offset | Name | Access | Reset | Description |
|--------|------|--------|-------|-------------|
| `0x000` | `CTRL` | RW | `0x0000_0000` | Control |
| `0x004` | `STATUS` | RO | `0x0000_0000` | `ACTIVE` |
| `0x008` | `LOAD` | RW | `0x0000_0000` | Reload / initial count value |
| `0x00C` | `COUNT` | RO | `0x0000_0000` | Current counter value |
| `0x010` | `CAPTURE` | RO | `0x0000_0000` | Counter snapshot (updated by `CTRL.SNAPSHOT`) |
| `0x014`–`0xFBC` | — | — | — | unmapped: access error |
| `0xFC0`… | standard block | | | `STD_ID` (`0x0001_0000`), `STD_VERSION` (`0x0001_0000`, 1.0.0), `STD_PARAMS` (`0x0001_0100`: `IRQ_W` 1, `EVT_OUT` 1), `STD_CTRL`, `IRQ_STATUS`, `IRQ_ENABLE`, `IRQ_SET`, `IRQ_OVF`, `EVT_EN`, `STD_STAT`; `EVT_MISS`, `DMA_*`, `OWNER` read 0 |

Writes to `STATUS`, `COUNT` and `CAPTURE`, and to `STD_ID` / `STD_VERSION` / `STD_PARAMS`, are
access errors and change nothing.

### CTRL (0x000)

| Bits  | Field      | Access | Reset  | Description |
|-------|------------|--------|--------|-------------|
| 31:15 | reserved   | —      | 0      | Read as zero; writes ignored |
| 14    | `SNAPSHOT` | W1 (SC) | 0     | Write 1 to latch the counter into `CAPTURE`; reads 0 |
| 13    | reserved   | —      | 0      | (was `IRQ_MODE`) |
| 12    | `RESTART`  | W1 (SC) | 0     | Write 1 to reload the counter from `LOAD` and restart the prescaler while running; reads 0 |
| 11:4  | `PRESCALE` | RW     | `0x00` | Counter steps every `PRESCALE` + 1 clocks |
| 3:2   | reserved   | —      | 0      | (were `TRIG_EN`, `INTR_EN`) |
| 1     | `MODE`     | RW     | 0      | `0` = repeat; `1` = one-shot |
| 0     | `EN`       | RW     | 0      | `1` = counting; `0` = stopped. A 0→1 change loads the counter from `LOAD` |

SC = self-clearing: the command is a one-cycle pulse; the bit always reads 0.

### STATUS (0x004)

| Bits | Field    | Access | Reset | Description |
|------|----------|--------|-------|-------------|
| 31:2 | reserved | —      | 0     | Read as zero |
| 1    | `ACTIVE` | RO     | 0     | Counter running (falls at the underflow in one-shot mode, and one cycle after `EN` is cleared) |
| 0    | reserved | —      | 0     | (was `INTR`; now `IRQ_STATUS[0]`) |

### LOAD (0x008)

32-bit reload value, byte-strobed. Loaded into the counter on the rising edge of `EN`, on
`RESTART`, and at every underflow in repeat mode. `LOAD` = 0 counts as 1.

### COUNT (0x00C)

The counter value, copied into the register every clock (one cycle behind the counter).

### CAPTURE (0x010)

The counter value latched by the last `CTRL.SNAPSHOT`. Holds its value until the next
snapshot.

## Interrupt causes

| Bit | Cause | Kind |
|---|---|---|
| 0 | `UNDERFLOW` | sticky (W1C) |

`IRQ_STATUS[0]` is set one cycle after the underflow (with `evt_underflow_o`'s pulse), by a
write of 1 to `IRQ_SET[0]`, and cleared by a write of 1 to `IRQ_STATUS[0]`; an underflow in
the same cycle as the clear wins. `IRQ_OVF[0]` is set by an underflow while `IRQ_STATUS[0]`
is still set (the old `STATUS.OVF`), W1C. `irq_o` = `IRQ_STATUS & IRQ_ENABLE`, registered:
it rises one cycle after `IRQ_STATUS[0]`, two cycles after the underflow. `IRQ_W` = 1.

## Event output

| Port | `EVT_EN` bit | Meaning | Rate |
|---|---|---|---|
| `evt_underflow_o` | 0 | counter underflow | at most one pulse every 2 clocks (`LOAD` ≤ 1, `PRESCALE` = 0) |

One clock high per underflow, from a flop, one cycle after the underflow; 0 while
`EVT_EN[0]` = 0. `IRQ_STATUS[0]` records underflows whatever `EVT_EN` holds.

## What freezes, idles and resets

- **Debug freeze** (`dbg_freeze_i` and `STD_CTRL.DBG_FREEZE_EN`, reset 1): the prescaler and
  counter hold from the same clock; no underflow, interrupt or event occurs while frozen.
  Register reads have no side effects, so reads are unchanged. An enable edge, `RESTART` or
  clearing `EN` still take effect.
- **`idle_o`**: high after four quiet cycles in a row: no bus access, counter stopped
  (`STATUS.ACTIVE` = 0), no pending enable edge, prescaler at its reload value, no pending
  pulse. Low from the cycle after a bus access or while the counter runs; 0 in test mode.
  A stopped timer needs no clock until the next bus access.
- **Soft reset** (`STD_CTRL.SOFT_RST`, not in test mode): one cycle after the write, the
  counter stops and clears, the prescaler and pending pulses clear, and `IRQ_STATUS`,
  `IRQ_OVF` and `STD_STAT.REG_ERR` clear. `CTRL`, `LOAD`, `IRQ_ENABLE`, `EVT_EN` and
  `STD_CTRL` keep their values; with `CTRL.EN` still 1 the counter restarts from `LOAD`.

## Interfaces

### Bus protocol top-levels

| Module         | Protocol    | Clock / reset | Bridge |
|----------------|-------------|---------------|--------|
| `timer_apb`    | APB4        | `PCLK` / `PRESETn` (active-low, synchronous) | `claude_apb_if_err` |
| `timer_ahb`    | AHB-Lite    | `HCLK` / `HRESETn` (active-low, synchronous) | `claude_ahb_if_err` |
| `timer_axi4l`  | AXI4-Lite   | `ACLK` / `ARESETn` (active-low, synchronous) | `claude_axi4l_if_err` |
| `timer_wb`     | Wishbone B4 | `CLK_I` / `RST_I` (active-high, synchronous) | `claude_wb_if_err` |

All tops have 12-bit byte addresses and 32-bit data.

### Side-band ports (every top, in this order after the bus ports)

| Signal | Direction | Description |
|---|---|---|
| `irq_o` | output | interrupt, level, registered (`IRQ_STATUS & IRQ_ENABLE`) |
| `dbg_freeze_i` | input | debug freeze request (CPU halted); tie 0 if unused |
| `idle_o` | output | no clock edges needed, registered |
| `evt_underflow_o` | output | event: one-cycle pulse per underflow (`EVT_EN[0]`) |
| `test_mode_i` | input | scan test mode; 0 in functional use |
| `scan_en_i` | input | scan shift enable; 0 in functional use (used by the scan flow only) |

## Timing

A register takes a write at the clock edge that samples it (`wr_en` of the register file);
"one cycle later" means the next edge.

- **Bus**: the bridges answer in the minimum cycles of each protocol (`IP_SPEC_if_err.md`).
- **Enable**: the counter holds `LOAD` and runs one cycle after `CTRL.EN` takes the write;
  `STATUS.ACTIVE` reads 1 one cycle after that.
- **Prescaler**: the counter steps every `PRESCALE` + 1 clocks while running.
- **Underflow**: in the clock where the counter is 0 and the prescaler ticks; at the next edge
  the counter reloads (repeat) or stops (one-shot) and `evt_underflow_o` pulses; `IRQ_STATUS`
  one cycle later; `irq_o` one cycle after that.
- **RESTART / SNAPSHOT**: the write starts a one-cycle pulse; the counter reloads (or
  `CAPTURE` latches the counter) at the end of the pulse, one cycle after the write.
- **COUNT / STATUS.ACTIVE**: one cycle behind the counter.
- **Soft reset**: the write starts a one-cycle pulse; the core, `IRQ_STATUS`, `IRQ_OVF` and
  `STD_STAT.REG_ERR` are cleared at the end of the pulse, one cycle after the write.
- **Maximum frequency**: synthesis-dependent; see `synthesis/` reports.

## Known limitations

- `LOAD` = 0 is clamped to 1. Software should not write 0 to `LOAD` in repeat mode for any
  other purpose.
- `CAPTURE` holds only the counter value, not a time stamp of the snapshot.
- Formal (VC Formal) proves the block properties unbounded; the open-source SymbiYosys flow
  is bounded (`--depth`).
