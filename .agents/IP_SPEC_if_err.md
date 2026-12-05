# `claude_<proto>_if_err` — error-capable register bridges — v1.0 2026-12-02

Spec version: **1.0** (see "Change log" at the end).

Location: `.agents/IP_SPEC_if_err.md` (the RTL headers point here).

Status: **approved 2026-12-02** (user: D-E1 … D-E5). Phase 0.2 (`IP_PHASE_CHECKLIST.md`, the four
`claude_<proto>_if_err` rows). Required by `IP_SPEC_sideband.md` ("Register access errors":
new IP uses these bridges, signed-off IP keeps `claude_<proto>_if`) and by `rtl.md` §4f. A
block of its own with the full flow (user 2026-12-01). First user: the FIFO bus versions
(`IP/system/fifo`, `IP_SPEC_fifo.md`).

---

## Purpose

The shipped bridges `claude_apb_if`, `claude_ahb_if`, `claude_axi4l_if` and `claude_wb_if`
turn a bus access into the flat register-file access bus (`wr_en / wr_addr / wr_data /
wr_strb`, `rd_en / rd_addr → rd_data` the next cycle) and **always answer OKAY**. They are
signed off and are **not changed**.

`claude_<proto>_if_err` is the same bridge plus two inputs from the register file, `wr_err`
and `rd_err`, which it turns into the protocol's error response:

| Protocol | Error response |
|---|---|
| APB4 | `PSLVERR` = 1 in the completing (ACCESS) cycle |
| AHB-Lite | two-cycle ERROR: `HRESP` = 1 with `HREADY` = 0, then `HRESP` = 1 with `HREADY` = 1 |
| AXI4-Lite | `BRESP` / `RRESP` = `2'b10` (SLVERR) |
| Wishbone B4 | `ERR_O` instead of `ACK_O` |

Everything else (ports, timing of OKAY accesses, the regfile access bus) is identical to the
corresponding `claude_<proto>_if` (decision D-E3). With `wr_err` and `rd_err` tied to 0 the
`_err` bridge behaves exactly like the old one; formal proves that (Verification).

```
  bus ──► claude_<proto>_if_err ──wr_en/wr_addr/wr_data/wr_strb──► IP regfile
     ◄──  (error response)      ──rd_en/rd_addr──────────────────►   (decodes the address,
                                ◄─rd_data─────────────────────────    drops forbidden accesses,
                                ◄─wr_err (with wr_en)─────────────    applies STD_CTRL.ERR_EN,
                                ◄─rd_err (with rd_data)───────────    sets STD_STAT.REG_ERR)
```

---

## The bridge does not decide what is an error

The register file does (`IP_SPEC_sideband.md`, "Register access errors"): an unmapped
address, a write to a read-only register, a read of a write-only register, a write dropped by
ownership, a register forbidden in the IP's current state. The regfile also:

- applies `STD_CTRL.ERR_EN` (reset 1): with `ERR_EN` = 0 it drives `wr_err` / `rd_err` = 0
  (the access answers OKAY, as the old bridges) — decision D-E1;
- sets the sticky `STD_STAT.REG_ERR` for every such access, whatever `ERR_EN` is;
- drives `rd_data` = 0 for a read it reports as an error (D-E5), and suppresses the read's
  side effect (no FIFO pop, no read-to-clear) and the write's effect.

The bridge maps `wr_err` / `rd_err` to the bus and nothing else. It has no `ERR_EN` input and
no knowledge of the address map, so one bridge serves every IP.

---

## Parameters

As the old bridges, with ranges now checked at elaboration (`rtl.md` §4f; the old bridges
have no checks):

| Parameter | Default | Range | Meaning |
|---|---|---|---|
| `DATA_W` | 32 | 8, 16, 32, 64 | data width of the bus and of the regfile access bus |
| `ADDR_W` | 4 | 1 … 10 | regfile **word**-address width; the regfile address is `ADDR[ADDR_W+1:2]` of the 12-bit byte address. A register IP with the standard block at `0xFC0` (`IP_SPEC_sideband.md`) uses `ADDR_W` = 10 (the whole 4 KiB window) |

Message: `claude_<proto>_if_err: <PARAM> = <v> out of range ...`. (`DATA_W` = 64 for APB4 /
Wishbone is legal here; the IP chooses what it supports.)

---

## Ports

The ports of `claude_<proto>_if` (same names, order and widths; `IP/common/design/rtl/
{verilog,vhdl}/claude_<proto>_if.*`), plus, at the end of the regfile read channel:

| Port | Dir | Width | Meaning |
|---|---|---|---|
| `wr_err` | in | 1 | the write in progress is an error; **valid in the cycle `wr_en` is high** (combinational from the regfile's decode of `wr_addr`, see "Timing") |
| `rd_err` | in | 1 | the read is an error; **valid in the cycle `rd_data` is valid**, i.e. the cycle after `rd_en` (registered by the regfile together with `rd_data`) |

Outside those cycles both inputs are ignored. An IP that never reports errors ties them to 0.
**DFT:** none (as the old bridges: AHB / AXI4-Lite / Wishbone have ordinary flops, APB is
combinational).

`wr_err` must not depend combinationally on `wr_data` or `wr_strb` (D-E2: it is a decode of
the address and the IP's state, so the bridge's error path is address → decode → response,
the same depth as the read-data path the old bridges already have).

---

## Timing per protocol

`E` = the regfile's error input for the access (`wr_err` for writes, `rd_err` for reads).
Unchanged OKAY timing is repeated for reference.

### APB4 (`claude_apb_if_err`)

| | OKAY (as `claude_apb_if`) | Error |
|---|---|---|
| write | ACCESS phase: `wr_en`, `PREADY` = 1, `PSLVERR` = 0 | same cycle: `PSLVERR` = `wr_err` |
| read | SETUP: `rd_en`; ACCESS: `PRDATA` = `rd_data`, `PREADY` = 1 | ACCESS: `PSLVERR` = `rd_err` |

Zero wait states in both cases. `PSLVERR` = `PSEL & PENABLE & E` (0 outside the completing
cycle, so a protocol checker never sees a stray error). The bridge stays combinational.

### AHB-Lite (`claude_ahb_if_err`)

| | OKAY (as `claude_ahb_if`) | Error |
|---|---|---|
| write | data phase, 1 cycle: `wr_en`, `HREADY` = 1, `HRESP` = 0 | cycle 1 (`wr_en`, `wr_err` = 1): `HREADY` = 0, `HRESP` = 1; cycle 2: `HREADY` = 1, `HRESP` = 1 |
| read | cycle 1: `rd_en`, `HREADY` = 0; cycle 2: `HRDATA` = `rd_data`, `HREADY` = 1 | cycle 1 as OKAY; cycle 2 (`rd_err` = 1): `HREADY` = 0, `HRESP` = 1; cycle 3: `HREADY` = 1, `HRESP` = 1 |

An erroring write takes 2 cycles instead of 1, an erroring read 3 instead of 2; OKAY accesses
are unchanged. `wr_en` is a single pulse (cycle 1 only), as is `rd_en`. The address phase
presented during the first ERROR cycle is not accepted (`HREADY` = 0), as AHB-Lite requires;
the master may cancel it (AHB-Lite allows cancelling the next transfer after an ERROR).
Transfers other than NONSEQ are treated as IDLE, exactly as `claude_ahb_if` (D-E3).

### AXI4-Lite (`claude_axi4l_if_err`)

| | OKAY (as `claude_axi4l_if`) | Error |
|---|---|---|
| write | `wr_en` when AW and W are both captured; `BVALID` the next cycle, `BRESP` = OKAY | `BRESP` = SLVERR (`wr_err` registered with `wr_en`, held with `BVALID`) |
| read | `rd_en` after AR; `RVALID` / `RDATA` the cycle after `rd_data`, `RRESP` = OKAY | `RRESP` = SLVERR (`rd_err` registered with `RDATA`, held with `RVALID`) |

No change in timing. `BRESP` / `RRESP` are stable while `BVALID` / `RVALID` wait for
`BREADY` / `RREADY` (AXI handshake rule; the existing `claude_axi4l_fv` checks it).

### Wishbone B4 (`claude_wb_if_err`)

| | OKAY (as `claude_wb_if`) | Error |
|---|---|---|
| write | `wr_en` in the strobe cycle; `ACK_O` the next cycle | `ERR_O` the next cycle instead of `ACK_O` (`wr_err` registered with `wr_en`) |
| read | `rd_en` in the strobe cycle; `ACK_O` and `DAT_O` = `rd_data` the next cycle | `ERR_O` instead of `ACK_O` in that cycle: `ACK_O = ack_q & !rd_err`, `ERR_O = ack_q & rd_err` for reads |

No change in timing; `ACK_O` and `ERR_O` are never high together. `RTY_O` is not provided (as
the old bridge). For reads `ACK_O` / `ERR_O` depend combinationally on `rd_err`, which comes
from a regfile flop: no path from a bus input to `ACK_O` / `ERR_O`.

---

## What stays exactly as in `claude_<proto>_if`

- The address decode (`ADDR[ADDR_W+1:2]`), byte strobes passed through, sub-word reads return
  the whole word, one regfile access per bus transfer (`wr_en` / `rd_en` single-cycle pulses),
  read-after-write ordering, AHB NONSEQ-only, Wishbone single-cycle registered feedback,
  AXI4-Lite one transaction per channel with `AWREADY` / `WREADY` / `ARREADY` tied high.
- Port names, order and widths (plus `wr_err` / `rd_err` at the end of the regfile ports), so
  an IP top changes only the module name and two connections.
- Combinational paths of the old bridges, documented in their headers (APB is fully
  combinational; `PRDATA` / `HRDATA` / `DAT_O` follow `rd_data`).

---

## Files

| File | Content |
|---|---|
| `IP/common/design/rtl/verilog/claude_{apb,ahb,axi4l,wb}_if_err.sv` | SV RTL |
| `IP/common/design/rtl/vhdl/claude_{apb,ahb,axi4l,wb}_if_err.vhd` | VHDL-2008 RTL, same ports, generics and behaviour |

New files, written to the current RTL rules (explicit `generate`, genvars declared apart,
`unused_*` sinks, two-process state machines where there is state).

---

## Verification plan (in `IP/common/verification/if_err/`, runner `verify_if_err.py`)

A group of `verify_comp.py` (decision D-E4), four components (one per protocol), full depth as
every common component, under the standard-host memory rules (10 GB cgroup cap, `--jobs 1`).

**Bench** (SV and pure-VHDL, each DUT language under each): the shared bus BFM of the protocol
(`tasks_<proto>.sv` / VHDL equivalent; they already report `bfm_err`) → DUT → a **regfile
model** (`if_err/tb/claude_regfile_model.{sv,vhd}`): `2**ADDR_W` words, a configurable map of
RW, RO, WO and unmapped words, registered reads, `wr_err` / `rd_err` decoded exactly as the
sideband rules say, an `ERR_EN` input, read data 0 on an error read. Checks: every access's
response (OKAY / error) equals the map; written data, strobes and read data; exactly one
`wr_en` / `rd_en` per transfer and none without a transfer; OKAY timing cycle-identical to the
old bridge (run side by side in the bench on the same bus, the old bridge's outputs compared
every cycle while `wr_err = rd_err = 0`); the error timing tables above (AHB: two-cycle ERROR
with the next transfer correctly held off; Wishbone: `ACK_O` / `ERR_O` exclusive).

| Test | Checks |
|---|---|
| `okay_rw` | every RW word written / read back, all strobe patterns |
| `err_unmapped` / `err_ro` / `err_wo` | each error class, read and write |
| `err_en_off` | `ERR_EN` = 0: all OKAY, reads of erroring words return 0 |
| `b2b` | back-to-back accesses mixing OKAY and error (AHB: write error then read, read error then write; AXI: AW / W in either order) |
| `random` | random map, random accesses, random bus idle / back-pressure, several seeds |
| `reset_mid` | reset during a pending error response |

Parameter sets per protocol: `DATA_W` 32 / `ADDR_W` 4 (default), `ADDR_W` 10 (full window),
`DATA_W` 8, 16, 64 where the BFM supports it.

**Formal** (VC Formal, csun.edu): the existing protocol checkers `claude_<proto>_fv` on the bus
(including `s_error_two_cycle` for AHB and `s_ack_err_excl` for Wishbone), plus a harness per
bridge: error response ⇔ `E` for the access (exact mapping, both directions); one `wr_en` /
`rd_en` per completed transfer; **equivalence with `claude_<proto>_if` under `wr_err = rd_err
= 0`** (miter: both bridges on the same inputs, all outputs equal every cycle). Mutants per
protocol: error ignored for writes, error ignored for reads, AHB ERROR in one cycle (no
`HREADY` = 0 cycle), Wishbone `ACK_O` together with `ERR_O`, AXI `RRESP` from `wr_err` — each
killed by formal and simulation.

**UVM** (xsim / VCS): the shared bus master agent (`tasks/uvm/claude_uvm_bus_pkg.sv`, which
records `err` per beat) → DUT → regfile model; scoreboard predicts OKAY / error from the map;
coverage of error class × read / write × back-to-back neighbour; tests random / error /
back-to-back / reset, plus the mutants.

**Lint** Verilator, GHDL, Yosys, SpyGlass. **Synthesis** DC (SAED90 / 32 / 14, SKY130) +
`dft_drc`, PrimeTime, gate level, for `DATA_W` 32 / `ADDR_W` 10; Vivado / Quartus. The DC
input-to-output gate is relaxed exactly where the protocol makes the path combinational (APB
throughout; the documented `rd_data` → read-data paths), as for the old bridges.

---

**Implementation note (2026-12-04, bench drivers).** The shared `tasks_<proto>.sv` BFMs are
32-bit only and return to idle after every transfer, so they cannot run the `b2b` test or the
`DATA_W` 8 / 16 / 64 sets, and there is no VHDL equivalent. The benches therefore carry their own
`DATA_W`-wide masters (APB: back-to-back SETUP after ACCESS; AHB: pipelined address / data
phases; AXI4-Lite: AW / W in either order with random skew, BREADY / RREADY back-pressure, one
transfer at a time as the bridge supports; Wishbone: STB held into the next transfer) and a
monitor per protocol that feeds a shared scoreboard (`if_err/tb/if_err_common.svh`; VHDL:
`if_err_tb_pkg.vhd` + test sequencer `if_err_seq.vhd`). The UVM bench still uses the shared
`claude_uvm_bus_pkg` agent (`if_err/uvm/`), unchanged. The AXI4-Lite bridge holds AWREADY /
WREADY / ARREADY high and keeps one transfer per channel, while the agent keeps up to 4 requests
per direction in flight, so the AXI UVM top carries a shim that withholds the READYs until the
response (one transfer per direction; legal back-pressure for the agent). Every UVM transfer is
a single full-width access (the bridges ignore HSIZE).

**Implementation note (2026-12-04, synthesis).** DC / PrimeTime / gate level synthesize
`if_err/synth/claude_<proto>_if_err_syn` (pass-through wrappers generated from the bridge's
port list; clock and reset renamed `clk` / `rst_n` for the shared scripts; Wishbone inverts
`rst_n` to `RST_I`). The input-to-output gate counts every input → output port pair reached
through logic only; the pairs below are intended and reported apart (`IN2OUT_OK`), any other
pair fails:

| Bridge | Intended combinational paths |
|---|---|
| APB4 | `PSEL` / `PENABLE` / `PWRITE` → `wr_en`, `rd_en`, `PSLVERR`; `PADDR` → `wr_addr`, `rd_addr`; `PWDATA` → `wr_data`; `PSTRB` → `wr_strb`; `rd_data` → `PRDATA`; `wr_err`, `rd_err` → `PSLVERR` |
| AHB-Lite | `HWDATA` → `wr_data`; `HWSTRB` → `wr_strb`; `rd_data` → `HRDATA`; `wr_err`, `rd_err` → `HREADY`, `HRESP` (zero added latency, D-E2) |
| AXI4-Lite | none (every output from a flop) |
| Wishbone | `CYC_I` / `STB_I` / `WE_I` → `wr_en`, `rd_en`; `ADR_I` → `wr_addr`, `rd_addr`; `DAT_I` → `wr_data`; `SEL_I` → `wr_strb`; `rd_data` → `DAT_O`; `rd_err` → `ACK_O`, `ERR_O` |

---

## Decisions (user 2026-12-02: all as recommended)

| # | Question | Decision |
|---|---|---|
| **D-E1** | Where `STD_CTRL.ERR_EN` is applied | **user: the regfile owns it, so software can turn error responses on / off.** In the **regfile** (it owns `STD_CTRL`, `STD_STAT.REG_ERR` and the read data): the bridge only maps `wr_err` / `rd_err`, stays generic and has no extra port. Alternative: an `err_en` input on the bridge |
| **D-E2** | `wr_err` timing | **user: zero added latency.** **Combinational, valid with `wr_en`** (an address / state decode in the regfile): OKAY writes keep zero added latency on every protocol, error writes on AHB take the second ERROR cycle. Alternative: registered `wr_err`, which costs one wait state on every APB / AHB / Wishbone write, OKAY or not |
| **D-E3** | Behaviour apart from errors | **user: identical, so IP can switch bridges.** **Identical to `claude_<proto>_if`** (incl. AHB NONSEQ-only, Wishbone single-cycle classic, no AXI back-pressure), proven by the formal equivalence check, so an IP can switch bridges with no other change. Alternative: also add AHB SEQ / burst handling now (a CPU burst to a register window is unusual; can be a later option) |
| **D-E4** | Verification home | **user: yes.** `IP/common/verification/if_err/`, runner `verify_if_err.py` on `verify_comp.py`, with a reusable regfile model that the FIFO bus versions and later register IP benches can also use |
| **D-E5** | Read data of an erroring read | **user: never leak data on an error.** The bridge passes `rd_data` through; the **regfile drives 0** (sideband rule "reads return 0" applies to `ERR_EN` = 0; for consistency also with `ERR_EN` = 1), so nothing stale or secret leaks on an error |

---

## Change log

| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-02 | draft for review |
| 1.0 | 2026-12-02 | approved; D-E1 … D-E5 as recommended |
| 1.0.1 | 2026-12-04 | implementation notes: benches use their own DATA_W-wide masters (shared BFMs are 32-bit, no back-to-back); synthesis wrappers and the list of intended combinational paths; UVM: one AXI transfer per direction through a bench shim |
