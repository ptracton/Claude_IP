# Timer — VC Formal verification

Formal property verification of the timer with **Synopsys VC Formal**
(FPV). It covers all four bus top-levels (`timer_apb`, `timer_ahb`,
`timer_axi4l`, `timer_wb`) in **both SystemVerilog and VHDL-2008**: eight
proof jobs, all using the same SVA checkers.

The bus-protocol checkers, the register read-back checker, the Tcl run
script and the Python driver are shared IP components. They are documented
in [`$IP_COMMON_PATH/verification/formal/README.md`](../../../../../common/verification/formal/README.md).
This directory holds only what is specific to the timer.

## Running

```bash
source IP/system/timer/setup.sh
python3 $CLAUDE_TIMER_PATH/verification/tools/formal_timer.py --tool vcf                # all 8 jobs
python3 $CLAUDE_TIMER_PATH/verification/tools/formal_timer.py --tool vcf --proto ahb --lang vhdl
python3 $CLAUDE_TIMER_PATH/verification/tools/formal_timer.py --tool vcf --trace        # FSDB per failure
```

With `--tool auto` (the default), VC Formal is used when `vcf` is on `PATH`
(csun.edu), and SymbiYosys otherwise. `run_regression.py` makes the same
choice and collects each job's result as `formal/vcf/<top>_<lang>`.

| Output | Location |
|--------|----------|
| Summary (PASS/FAIL, per-job counts, failures, waivers) | `verification/formal/vcf/results.log` |
| Per-job run directory (`vcf.log`, `report_fv.txt`, `results.log`, `traces/`) | `verification/work/vcf/<top>_<lang>/` |

Each job takes a few minutes (VHDL longer). The default time budget is 30 minutes per
job (`--max-time`).

## Files

| File | Bound to | Contents |
|------|----------|----------|
| `timer_<proto>_fv.sv` | `timer_<proto>` | common `claude_<proto>_fv` (master rules assumed, slave rules asserted, error responses legal) + `timer_regmap_fv` |
| `timer_<proto>_fv_bind.sv` | — | bind-only module: binds the wrapper and the two block checkers into the top |
| `timer_block_binds.svh` | — | binds shared by all four tops (`timer_regfile_fv` into `timer_regfile`, `timer_core_fv` into `timer_core`) |
| `timer_regmap_fv.sv` | (via wrapper) | protocol-neutral register map (one `claude_reg_fv` per word address) |
| `../timer_regfile_fv.sv` | `timer_regfile` | register-file shadow model (shared with SymbiYosys) |
| `../timer_core_fv.sv` | `timer_core` | counter, prescaler, freeze, soft reset, event and `idle_o` (shared with SymbiYosys) |
| `timer_fv_waivers.txt` | — | waived results with justifications (none) |

The checkers use only the ports of the block they are bound to, so the SV
and VHDL builds get identical checks. The two block checkers use immediate
assertions in clocked blocks, so the SymbiYosys flow instantiates the same
files in its generated flat wrappers (`formal_timer.py --tool sby`).

## What is proven

Side-band retrofit 2026-12-16: the timer tops use the `claude_<proto>_if_err` bridges, a 4 KiB
window with the standard block at `0xFC0`, `irq_o`, `evt_underflow_o` and `idle_o`
(`doc/spec.md`). The checkers below replace the ones of the legacy `irq` / `trigger_out`
design. Results 2026-12-16 (lane AG, all 8 jobs PASS, 0 waived):

| Top-level | SV and VHDL: asserts proven | Covers covered |
|-----------|-----------------------------|----------------|
| `timer_apb`   | 89/89 | 73/73 |
| `timer_ahb`   | 91/91 | 74/74 |
| `timer_axi4l` | 97/97 | 75/75 |
| `timer_wb`    | 91/91 | 73/73 |

**Bus protocol** (per top-level, from the common checkers). The design meets
every slave rule of its protocol, with the solver acting as an unconstrained
but legal master, including the error-response rules: the bridges answer
register access errors with PSLVERR / HRESP ERROR / SLVERR / ERR_O when
`STD_CTRL.ERR_EN` = 1. See the common README for the full rule list.

**Register map** (`timer_regmap_fv`, identical on every protocol, word addresses):

| Address | Checks |
|---------|--------|
| `0x000` CTRL | EN, MODE, PRESCALE read back what was written (strobe-aware); RESTART, SNAPSHOT and bits 31:15, 13, 3:2 read 0; 0 after reset |
| `0x001` STATUS | all bits but ACTIVE[1] read 0 |
| `0x002` LOAD | all bits read back what was written; 0 after reset |
| `0x3F0`–`0x3F2` | STD_ID `0x0001_0000`, STD_VERSION `0x0000_0100`, STD_PARAMS `0x0001_0100`: constant |
| `0x3F3` STD_CTRL | DBG_FREEZE_EN, ERR_EN read back (reset 1, 1); other bits read 0 |
| `0x3F5` IRQ_ENABLE, `0x3F8` EVT_EN | bit 0 reads back; other bits 0 |
| `0x3F6` IRQ_SET | always reads 0 |
| `0x005`, `0x0FF`, `0x200`, `0x3EF`, `0x3F9`–`0x3FC`, `0x3FE`, `0x3FF` | read 0 |

**Register file** (`timer_regfile_fv`, a shadow model):
- Write and read access errors (`wr_err`, `rd_err`) = access map & `ERR_EN`; error reads 0.
- Every read returns the register's value the cycle after `rd_en` and holds it: CTRL,
  STATUS.ACTIVE, LOAD, COUNT, CAPTURE, STD_ID / VERSION / PARAMS, STD_CTRL, IRQ_STATUS,
  IRQ_ENABLE, IRQ_OVF, EVT_EN (STD_STAT: `claude_std_regs`' own harness).
- CTRL and LOAD follow byte-strobed writes; RESTART is a one-cycle pulse per write.
- `freeze` = `dbg_freeze_i & DBG_FREEZE_EN`; `soft_rst` the cycle after SOFT_RST unless
  `test_mode_i`; `evt_en` = EVT_EN[0]; `bus_act` = any access.
- IRQ_STATUS[0] sticky (set by the underflow or IRQ_SET, W1C, set wins), IRQ_OVF[0],
  both cleared by soft reset; `irq_o` = registered IRQ_STATUS & IRQ_ENABLE.

**Core** (`timer_core_fv`):
- Soft reset stops and clears the counter and pending pulses.
- EN = 0 stops the counter and freezes COUNT within one cycle.
- An enable edge loads COUNT from LOAD (LOAD = 0 acts as 1); RESTART reloads while running.
- While running, COUNT only holds or decrements by one.
- Debug freeze holds COUNT and ACTIVE and prevents an underflow.
- At underflow, repeat mode reloads and keeps running; one-shot mode stops.
- The underflow pulse and `evt_underflow_o` are one-cycle pulses;
  `evt_underflow_o` = underflow & EVT_EN.
- `idle_o`: 0 after test mode, only while stopped, only after four cycles without an access,
  and while it is 1 with no access nothing in the core changes.

**Coverage.** Every register is read, written and checked through each bus,
including error responses. Other covers show that each behaviour is reachable:
underflow in repeat mode, one-shot completion, the event and a masked event,
restart, freeze while running, soft reset while running and in test mode,
`idle_o` rising and falling, prescaled counting, IRQ_SET, `irq_o`, IRQ_OVF,
set-wins, snapshot, read and write errors.

## Waivers

None. The three earlier waivers (PSLVERR / HRESP / ERR_O tied to 0 by the old bridges) went
away with the error-capable bridges.

## Bugs found by this flow

Found when the VC Formal flow was first brought up and fixed in the RTL:

1. **VHDL `timer_core`: RESTART bypassed EN=0** (`timer_core.vhd`). The
   RESTART branch was not guarded by `ctrl_en`, as the SV version is. A write
   of RESTART together with EN=0 therefore reloaded the counter, and
   `hw_active` stayed high after the timer was disabled. Found by
   `p_active_off` / `p_count_frozen` on the VHDL top only.
2. **RESTART/SNAPSHOT pulse stretched to two cycles** (`timer_regfile.sv` /
   `.vhd`). A CTRL write whose byte-1 strobe was low, issued right after a
   RESTART or SNAPSHOT write, kept the self-clearing bit set for another
   cycle. `apply_strb` preserved the current value of the bit. Only AHB can
   issue CTRL writes on consecutive cycles, so only the AHB runs failed
   (`p_restart_clear`). Now a write can only set these bits.
3. **AHB bridge returned read data one transfer late** (common
   `claude_ahb_if.sv` / `.vhd`). `rd_en` was issued in the data phase and
   the register file's read data is registered, yet HREADY was always high.
   Every AHB read therefore returned the previous read's data. The
   directed-test BFM hid this because it samples HRDATA two cycles after the
   data phase. The bridge now inserts one wait state per read: HREADY goes
   low while `rd_en` is issued. Writes stay zero-wait.
