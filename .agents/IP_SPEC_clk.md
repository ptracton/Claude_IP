# `claude_clk_*` — clock cells and clock-enable generators — v1.4 2026-12-22

Spec version: **1.4** (1.0 approved 2026-12-21; 1.1 / 1.2 / 1.3 / 1.4 = user decisions and corrections of groups 2 / 3 / 4 / 5, see "Change log").

Location: `.agents/IP_SPEC_clk.md` (all interface specs live in `.agents/`; the RTL headers
point here).

Status: approved 2026-12-21 (user: D-C1 … D-C7 as recommended; D-C3 one synchronous reset per clock; D-C4 noted "much more FPGA than ASIC"). Plan: `IP_PLAN.md` §10.3 (clock generation), §3.9 DFT rule 1,
`IP_SPEC_sideband.md` "Clock gating" (rules 1–7), `IP_PHASE_CHECKLIST.md` Phase 1 "Clock
technology cells". Scope approved by the user 2026-12-21: all of §10.3 in one round —
`claude_clk_gate`, `claude_clk_mux2`, `claude_clk_div`, `claude_clk_en_div`,
`claude_clk_en_frac`, `claude_clk_en_tick`, `claude_clk_pll`. User decisions 2026-12-21:
`claude_clk_div` ratio is a parameter only; `claude_clk_mux2` has a dedicated test clock
input.

---

## Purpose

Glue logic, no bus interface, no `claude_std_regs`, no firmware: drop-in cells that other IP
and the SoC instantiate.

- **Clock-enable generators** (`claude_clk_en_*`): plain RTL, one clock domain, a one-cycle
  enable pulse. The default way to run logic slower than its clock (UART, SPI, I2C, PWM,
  debounce, sample strobes). They create no clock, so they need no technology cells and no
  SDC beyond the domain's own clock.
- **Clock cells** (`claude_clk_gate`, `claude_clk_mux2`, `claude_clk_div`, `claude_clk_pll`):
  the only RTL allowed to gate, select, divide or generate a clock (`rtl.md` §4: "no clock
  gating, muxing or division outside `claude_clk_*` cells"). Each has per-technology leaves,
  the same pattern as the sram macros (`sram_macro.sv` + `sram_macro_<tech>.sv`): a generic
  behavioral leaf for simulation / formal / Yosys, a leaf per ASIC library that instantiates
  library cells, and FPGA leaves on vendor clock primitives. Each ships its SDC.

---

## Common conventions

### Technology selection

New shared package `claude_tech_pkg` (`IP/common/design/rtl/verilog/claude_tech_pkg.sv`,
`vhdl/claude_tech_pkg.vhd`) with the same numbering as `sram_pkg` (D-C1):

| Constant | Value | Leaf |
|---|---|---|
| `TECH_GENERIC` | 0 | behavioral (simulation, formal, Yosys; synthesizes to plain gates + a latch) |
| `TECH_XILINX` | 1 | `BUFGCE`, `BUFGMUX_CTRL` (`mux_cell`; `or_cell` = generic logic), `MMCME2_ADV` / `PLLE2_ADV` (7-series; UltraScale names alike) |
| `TECH_ALTERA` | 2 | `altclkctrl` (clock control block: `ena` for the ICG, `clkselect` for `mux_cell`; `or_cell` = generic logic), `altera_pll` |
| `TECH_SAED90` | 3 | `CGLPPRX2` (library `saed90nm_max_cg`, linked in addition), `MUX21X1`, `OR2X1` (`saed90nm`) |
| `TECH_SAED32` | 4 | `CGLPPRX2_RVT`, `MUX21X1_RVT`, `OR2X1_RVT` |
| `TECH_SAED14` | 5 | `SAEDRVT14_CKGTPLT_V5_1` (library `saed14rvt_cg_*`, linked in addition to `base`), `SAEDRVT14_MUX2_1`, `SAEDRVT14_OR2_1` |
| `TECH_SKY130` | 6 | `sky130_fd_sc_hd__sdlclkp_1`, `sky130_fd_sc_hd__mux2_1` (hd has no `clkmux2`), `sky130_fd_sc_hd__or2_1` |

Every clock cell has a parameter `TECH` (default `TECH_GENERIC`) and an elaboration check
(`<cell>: TECH = <v> out of range [0, 6]`). The wrapper selects the leaf with one `if`
generate per technology (no `else` generate: Design Compiler's VHDL-2008 subset rejects it).
ASIC leaf cells carry `set_dont_touch` in the cell's SDC so synthesis keeps the exact cell.

All ICG leaves are latch_posedge_precontrol cells (`CGLPPRX2`, `CGLPPRX2_RVT`,
`SAEDRVT14_CKGTPLT_V5_1`, `sky130_fd_sc_hd__sdlclkp_1`); the post-control `CGLPPSX2` does not
latch `te` and is not used. VHDL wrappers instantiate their leaves as components (GHDL binds
entity instantiations in untaken generates too); simulation and lint add the port-only black
boxes `IP/common/verification/clk/lint/blackbox/claude_clk_leaf_stubs.vhd` for the vendor
leaves. The SKY130 leaves are SV only (`sky130_fd_sc_hd__*` names contain `__`, not a legal
VHDL identifier; an extended identifier does not link in DC): VHDL builds use the SV leaf
(mixed language). SV wrappers name the package qualified (`claude_tech_pkg::TECH_*`), no
`import` (Yosys rejects it).

### Primitive leaves (shared by the clock cells)

The clock cells are built from three technology primitives, so each technology is written
once (D-C2):

| Primitive | Function | Generic leaf |
|---|---|---|
| `claude_clk_icg` | `gclk = clk & latch(en | te)` (pre-control: `te` is latched too, as every library cell used), latch transparent while `clk` = 0 | latch + AND (the one latch allowed in the library, waived in lint) |
| `claude_clk_mux_cell` | `clk_o = s ? clk1 : clk0`, combinational, **not** glitch-free (static selects only: test bypass) | `assign` |
| `claude_clk_or_cell` | `clk_o = a | b` | `assign` |

They are internal (not for use outside `claude_clk_*`); the four clock cells below are the
public interface.

### Ports, reset, DFT

- Port names: `clk_i` (source clock), `clk_o` (generated clock), `rst_n` (synchronous
  active-low reset of the cell's own domain, as `claude_sync`), inputs `*_i`, outputs `*_o`.
- `test_mode_i` / `scan_en_i` (DFT rule 1): gates are forced on by `te_i = scan_en_i |
  test_mode_i` (the caller ORs them, `IP_SPEC_sideband.md` rule 1); `claude_clk_mux2` and
  `claude_clk_div` take `test_mode_i` and switch to a test-controlled clock while it is 1.
- Clock-enable generators have no DFT ports (ordinary flops; rule 6).
- Every parameter range is checked at elaboration in both languages (`rtl.md` §4f), message
  `claude_clk_<x>: <PARAM> = <v> out of range [a, b]`.

---

## `claude_clk_gate` — integrated clock gate

| Parameter | Default | Range | Meaning |
|---|---|---|---|
| `TECH` | 0 | 0 … 6 | leaf |
| `CLK_GATE_EN` | 1 | 0, 1 | 0 = pass-through (`clk_o = clk_i`, no cell; `IP_SPEC_sideband.md` rule 5) |

| Port | Dir | Meaning |
|---|---|---|
| `clk_i` | in | root clock |
| `en_i` | in | functional enable, from flops on an ungated branch (sideband rule 2); sampled while `clk_i` = 0 |
| `te_i` | in | test enable (`scan_en_i | test_mode_i`), forces the clock on (latched like `en_i`) |
| `clk_o` | out | gated clock: `clk_i` when `en_i | te_i` was 1 at the rising edge (latched), else held low |

Glitch-free by construction (latch closed while `clk_i` = 1). FPGA: `BUFGCE` (`CE = en_i |
te_i`) / `altclkctrl` `ena`; FPGA builds use `CLK_GATE_EN = 0` by default (sideband rule 5).
SDC: `create_generated_clock -combinational -source clk_i clk_o`, clock-gating setup / hold
checks on `en_i` / `te_i` (`set_clock_gating_check`), `set_false_path -to clk_o` (a clock, not
a data endpoint).

---

## `claude_clk_mux2` — glitch-free 2:1 clock mux

| Parameter | Default | Range | Meaning |
|---|---|---|---|
| `TECH` | 0 | 0 … 6 | leaf |
| `SYNC_STAGES` | 2 | 2 … 4 | synchronizer flops per side |
| `RST_SEL` | 0 | 0, 1 | clock selected after reset |

| Port | Dir | Meaning |
|---|---|---|
| `clk0_i`, `clk1_i` | in | the two clocks (unrelated, any ratio) |
| `rst0_n`, `rst1_n` | in | synchronous active-low resets, one per clock domain (D-C3); may be asserted in any order |
| `sel_i` | in | 0 = `clk0_i`, 1 = `clk1_i`; asynchronous to both, a level |
| `test_clk_i` | in | test clock (user decision 2026-12-21) |
| `test_mode_i` | in | 1 = `clk_o = test_clk_i`, combinationally, synchronizers bypassed |
| `clk_o` | out | selected clock |
| `sel_o` | out | 1 while `clk1_i` drives `clk_o` (= side 1's enable, a `clk1_i`-domain flop), else 0 |

Behavior: a cross-coupled handshake. Each side has an enable chain of `SYNC_STAGES` rising-edge
flops in its own clock (user decision 2026-12-22: no falling-edge stage, the `claude_clk_icg`
latch already holds the enable through the high phase) whose input is "`sel_i` selects this
side and the other side is not busy". A side's `busy` flop (one flop, set from the same edge
as the chain) is 1 while any of its chain flops is set and for one cycle after its enable
falls, i.e. until its last gated high phase has ended; the other side samples only this flop
(a single glitch-free bit across the domains, not a multi-bit compare). The two `busy` flops
are never 1 together; the one remaining race is a `sel_i` change within a flop's
metastability window of a `busy` flop rising (the same class of event as any synchronizer
failure). Side outputs are `claude_clk_icg` gates; `claude_clk_or_cell` merges them;
`claude_clk_mux_cell` selects `test_clk_i` in test mode, and `test_mode_i` also drives both
gates' `te_i` (so scan can clock the side flops through them; `dft_drc` TEST-332 with `te_i`
tied 0). A switch takes up to `SYNC_STAGES` +
1 cycles of the old clock plus `SYNC_STAGES` + 1 of the new one, and `clk_o` is low in between
(no pulse shorter than the shorter half period of either clock). Both clocks must run during a
switch (a dead old clock blocks the switch: documented limitation, as in every glitch-free
mux). Reset (user decision 2026-12-22: the `RST_SEL` clock runs in reset): a side in reset
goes through the same handshake as a switch — the `RST_SEL` side requests (`sel_i` ignored)
and comes on once the other side is not busy, the other side turns off — so `clk_o` runs on
`RST_SEL`'s clock during reset without a runt pulse, whatever was on before, and the two
resets may be asserted in any order. The side state `en0`, `en1`, `busy0_q`, `busy1_q` is
kept at module scope under these names in both languages (the formal harness binds to it).

FPGA: Xilinx `BUFGMUX_CTRL` (glitch-free in hardware; `test_mode_i` ignored, tied 0 on FPGA);
Xilinx: `rst0_n`, `rst1_n`, `test_clk_i` ignored, `sel_o = sel_i`. Altera: the generic
structure on `altclkctrl` enables. SDC (`IP/common/synthesis/clk/claude_clk_mux2.sdc`): two
generated clocks on `clk_o` (`-combinational`, one per source, `-add`), `set_clock_groups
-physically_exclusive` between them, the three input clocks asynchronous, `sel_i` false path,
the test clock under case analysis `test_mode_i = 0` in functional mode, `clk_o` false path.

---

## `claude_clk_div` — integer clock divider

| Parameter | Default | Range | Meaning |
|---|---|---|---|
| `TECH` | 0 | 0 … 6 | leaf |
| `N` | 2 | 1 … 65535 | divide ratio (user decision 2026-12-21: parameter only); 1 = pass-through |

| Port | Dir | Meaning |
|---|---|---|
| `clk_i` | in | source clock |
| `rst_n` | in | synchronous active-low reset (`clk_i` domain); `clk_o` low in reset (odd `N`: from the falling edge after the reset edge) |
| `test_mode_i` | in | 1 = `clk_o = clk_i` (bypass, DFT rule 1) through `claude_clk_mux_cell`; static select |
| `clk_o` | out | `clk_i` / `N`, 50 % duty for every `N` ≥ 2 |

A down-counter of `clk_i` cycles (period `N`) and a flop `a_q`, high in the first
`Ha = floor(N/2)` cycles of every period (registered compare of the counter's next value).
Even `N`: `clk_o` is `a_q`. Odd `N`: `b_q`, `a_q` taken at the falling edge (no reset: it
follows `a_q`), and `clk_o = a_q | b_q` (`claude_clk_or_cell`), high for `Ha + 1/2 = N/2`
source periods (the negedge-assisted method of the plan). The divided clock comes only from
flops and library cells, never from a counter decode. The first rising edge that samples
`rst_n = 1` starts a period (`clk_o` rises with it). `N = 1`: `clk_o = clk_i`, no flops,
`rst_n` and `test_mode_i` ignored. SDC (`IP/common/synthesis/clk/claude_clk_div.sdc`):
`create_generated_clock -edges {1 N+1 2N+1}` for every `N` ≥ 2 (edge `N+1` is a falling edge
for odd `N`, no edge shift needed), case analysis `test_mode_i = 0`, `set_false_path -to
clk_o`. DFT: odd `N`'s `b_q` is not scannable (`dft_drc` D14, accepted by the user
2026-12-22: it only feeds the functional `clk_o` path, which test mode bypasses).

---

## `claude_clk_pll` — PLL / MMCM wrapper

| Parameter | Default | Range | Meaning |
|---|---|---|---|
| `TECH` | 0 | 0 … 6 | leaf |
| `NOUT` | 1 | 1 … 4 | output clocks |
| `CLKIN_PERIOD_PS` | 10000 | 1000 … 1000000 (and the leaf's input range, below) | reference period |
| `MULT` | 8 | per leaf | feedback multiplier: VCO = f(`clk_i`) × `MULT` / `DIVIN` (D-C4) |
| `DIVIN` | 1 | per leaf | reference divider |
| `DIVOUT0` … `DIVOUT3` | 8 | per leaf | `clk_o[k]` = VCO / `DIVOUT<k>`; only `k < NOUT` is checked and used |
| `SIM_LOCK_CYCLES` | 64 | 1 … 65535 | generic model only: good reference periods before `locked_o` |

Elaboration checks per leaf (user decision 2026-12-22: per-`TECH` ranges). Frequencies are
computed in integer kHz (f(`clk_i`) = 10⁹ / `CLKIN_PERIOD_PS`, truncated), the same in both
languages; a message names the value and its range.

| `TECH` | `clk_i` | PFD (f(`clk_i`) / `DIVIN`) | VCO | `MULT` | `DIVIN` | `DIVOUT<k>` |
|---|---|---|---|---|---|---|
| `TECH_XILINX` (7-series `MMCME2_ADV`, -1 grade) | 10 … 800 MHz | 10 … 450 MHz | 600 … 1200 MHz | 2 … 64 | 1 … 106 | 1 … 128 |
| `TECH_ALTERA` (Cyclone V `altera_pll`) | 5 … 800 MHz | 5 … 325 MHz | 600 … 1300 MHz | 1 … 512 | 1 … 512 | 1 … 512 |
| generic and ASIC (sanity; the hard macro's own limits are the SoC's) | any in range | — | 100 … 5000 MHz | 1 … 256 | 1 … 128 | 1 … 256 |

| Port | Dir | Meaning |
|---|---|---|
| `clk_i` | in | reference clock |
| `rst_i` | in | active-high PLL reset (vendor convention; asynchronous) |
| `pwrdn_i` | in | power down (active high; Xilinx `PWRDWN`; Altera has none: OR-ed into `rst`) |
| `clk_o[NOUT-1:0]` | out | output clocks |
| `locked_o` | out | lock indicator (asynchronous: synchronize before use) |

Leaves:

- **Generic** `claude_clk_pll_generic` — behavioral model, simulation only (not
  synthesizable; user decision 2026-12-22: the model measures `clk_i`). Each rising edge of
  `clk_i` is timed against the last one; a period within 1 % of `CLKIN_PERIOD_PS` is good.
  `locked_o` rises at the rising edge of `clk_i` that completes `SIM_LOCK_CYCLES` good
  periods in a row with `rst_i` and `pwrdn_i` low. It falls at once when `rst_i` or `pwrdn_i`
  rises, at a rising edge ending a bad period, or when `clk_i` has no rising edge for 2
  nominal periods. Outputs: low while unlocked; from the locking edge on, `clk_o[k]` rises at
  that edge and runs at period `CLKIN_PERIOD_PS` × `DIVIN` × `DIVOUT<k>` / `MULT` with a 50 %
  duty cycle, each edge placed from the locking edge (no accumulated rounding: edge n at
  t0 + n × half period, to the simulator's resolution). After locked_o falls an output ends
  its current phase and stays low (at most half its period).
- **Xilinx** `claude_clk_pll_xilinx` — `MMCME2_ADV`: `CLKFBOUT_MULT_F` = `MULT`,
  `DIVCLK_DIVIDE` = `DIVIN`, `CLKOUT0_DIVIDE_F` / `CLKOUT1..3_DIVIDE` = `DIVOUT<k>`,
  `CLKIN1_PERIOD` from `CLKIN_PERIOD_PS`, `BANDWIDTH` "OPTIMIZED", `COMPENSATION` "ZHOLD";
  feedback `CLKFBOUT` → `BUFG` → `CLKFBIN`; each used output through a `BUFG`.
- **Altera** `claude_clk_pll_altera` — `altera_pll` (`operation_mode` "normal",
  `number_of_clocks` = `NOUT`), reference and output frequencies passed as "MMMM.ffffff MHz"
  strings computed from the parameters (Quartus derives its own counters); `rst` =
  `rst_i | pwrdn_i`.
- **ASIC** (SAED90 / SAED32 / SAED14 / SKY130): `claude_clk_pll_asic`, the SoC's hard PLL
  macro (no PLL in these kits), with fixed ports `clk_i`, `rst_i`, `pwrdn_i`, `mult_i[8:0]`,
  `divin_i[7:0]`, `divout0_i[8:0]` … `divout3_i[8:0]` (the parameters as constant pins, in
  binary), `clk_o[3:0]`, `locked_o`. The SoC provides the module (a wrapper of its macro);
  this IP ships no RTL for it. For the standalone DC / PrimeTime runs (user decision
  2026-12-22) it is the pin-only Liberty model `IP/common/synthesis/clk/claude_clk_pll_asic.lib`
  (compiled with `lc_shell`; arcs `clk_i` → `clk_o[k]` only, so the generated clocks reach
  the outputs; no area, no data timing).

No test-mode port: in test the SoC muxes a test clock after the PLL (`claude_clk_mux2`). SDC
(`IP/common/synthesis/clk/claude_clk_pll.sdc`, ASIC): `clk_i` at `CLKIN_PERIOD_PS`, one
clock per output on the leaf's pin `clk_o[k]`: `create_generated_clock -source clk_i` with
`-divide_by` (DIVIN × DIVOUT<k>) / MULT or `-multiply_by` MULT / (DIVIN × DIVOUT<k>) when that is
an integer (DC / PT take only one of the two), else `create_clock` at the exact period
(`CLKIN_PERIOD_PS` × DIVIN × DIVOUT<k> / MULT; DC refuses `create_clock` on an output port),
`rst_i` / `pwrdn_i` / `locked_o` asynchronous (false paths),
`clk_o` false path as data; FPGA tools derive their own clocks from the primitive.

---

## `claude_clk_en_div` — integer clock enable

| Parameter | Default | Range | Meaning |
|---|---|---|---|
| `W` | 16 | 1 … 32 | width of `div_i` |

| Port | Dir | Meaning |
|---|---|---|
| `clk`, `rst_n` | in | clock, synchronous active-low reset |
| `en_i` | in | 0 = hold (counter frozen, no pulse) |
| `div_i` | in | `W` bits: N (pulse every N cycles); 0 and 1 = every cycle; run-time programmable |
| `tick_o` | out | 1-cycle pulse, from a flop |

A new `div_i` takes effect at the next pulse (the counter reloads from it), so a change never
gives a pulse earlier than either the old or the new period.

## `claude_clk_en_frac` — fractional (rational) clock enable

| Parameter | Default | Range | Meaning |
|---|---|---|---|
| `W` | 32 | 2 … 48 | accumulator width |

| Port | Dir | Meaning |
|---|---|---|
| `clk`, `rst_n`, `en_i` | in | as above |
| `num_i`, `den_i` | in | `W` bits each, `0 < num_i <= den_i`: average rate = `num_i / den_i` pulses per cycle, exact (D-C5) |
| `tick_o` | out | 1-cycle pulse, from a flop |

Accumulator: `acc += num`; when `acc >= den`, `acc -= den` and pulse. Jitter: one source
cycle. Example: 115200 baud x 16 from 50 MHz: `num = 1843200 / gcd`, `den = 50000000 / gcd`
→ exact. `num_i = 0` or `num_i > den_i`: no pulse / every cycle (defined, documented).

## `claude_clk_en_tick` — shared µs / ms ticks

| Parameter | Default | Range | Meaning |
|---|---|---|---|
| `CLK_HZ` | 100000000 | 1000000 … 2000000000 | clock frequency |

| Port | Dir | Meaning |
|---|---|---|
| `clk`, `rst_n`, `en_i` | in | as above |
| `tick_us_o` | out | one pulse per microsecond on average (exact: `claude_clk_en_frac` with `num = 1`, `den = CLK_HZ / 1e6` reduced; integer when `CLK_HZ` is a whole MHz) |
| `tick_ms_o` | out | every 1000th `tick_us_o` (same cycle) |

---

## Files

| File | Content |
|---|---|
| `IP/common/design/rtl/{verilog,vhdl}/claude_tech_pkg.*` | `TECH_*` constants |
| `.../claude_clk_{gate,mux2,div,pll}.*` | public clock cells (wrappers) |
| `.../claude_clk_{icg,mux_cell,or_cell}.*` | primitives (wrappers) |
| `.../claude_clk_{icg,mux_cell,or_cell}_<tech>.*`, `claude_clk_pll_<tech>.*` | leaves |
| `.../claude_clk_en_{div,frac,tick}.*` | enable generators |
| `IP/common/synthesis/clk/<cell>.sdc` | per-cell constraints (generated clocks, dont_touch, gating checks) |

Both languages for every file; every tool of `rtl.md` §4g builds the generic leaves; vendor
leaves only in their own tool (as the sram macros).

---

## Verification plan (once, in `IP/common/verification/clk/`)

Runner `verify_clk.py` on `verify_comp.py` (new group `clk`, same options: `--sim`, `--lint`,
`--formal`, `--dc`, `--sta`, `--gls`, `--coverage`, `--fpga`, `--jobs`), joins
`regression_common.py`.

**Clock checker** (new, shared, SV + VHDL bench task): measures every high and low phase of
`clk_o` and fails on any pulse shorter than the minimum the cell allows (glitch check), on a
wrong period / duty (`claude_clk_div`) or a wrong source after a switch.

| Cell | Tests |
|---|---|
| `clk_gate` | enable toggled at random phases (incl. while `clk_i` = 1): no glitch, gated count = enabled cycles; `te_i` forces on; `CLK_GATE_EN = 0` |
| `clk_mux2` | switches at random times and clock ratios (1:1, 1:7, 13:3, unrelated with jitter): no glitch, `clk_o` = new clock after the documented latency; `sel_o`; test mode; reset in either state |
| `clk_div` | `N` = 1, 2, 3, 4, 5, 7, 16, 255: period, 50 % duty, phase after reset; test bypass |
| `clk_pll` | generic model only: periods, duty, phase to `clk_i` at lock, outputs low before lock, `locked_o` after `SIM_LOCK_CYCLES`; loss of lock on `rst_i`, `pwrdn_i`, a stopped `clk_i`, a period 2 % off; jitter within 1 % keeps the lock (vendor leaves: FPGA tools on the standard host). Lint / Yosys / SpyGlass at `TECH` = SAED32 with a black-box stub of the ASIC leaf (the generic model is not synthesizable); no formal; DC + PrimeTime on the Liberty pin model (no timing paths: clocks, `check_timing`, design rules, `dft_drc`); no gate level |
| `clk_en_div` | pulse spacing for N = 0 … 5, 1000, max; `div_i` change mid-count; `en_i` |
| `clk_en_frac` | over `den` cycles exactly `num` pulses, max spacing ≤ ceil(den/num), random num / den |
| `clk_en_tick` | `CLK_HZ` = 1 MHz, 100 MHz, 33.333 MHz (non-integer): µs count over 1 ms exact, ms = 1000 µs |

**Formal** (VC Formal): enable generators (pulse counts, spacing bounds, reload rule);
`clk_div` and `clk_mux2` with VC Formal's multi-clock modelling: no `clk_o` pulse shorter than
the bound, mux mutual exclusion of the two side enables.
**Lint**: SpyGlass (+ CDC on `clk_mux2`), Verilator, GHDL; the generic ICG latch is the only
waived latch.
**Synthesis** (csun.edu): DC per ASIC PDK with the cell SDC + `dft_drc`, PrimeTime, gate-level
simulation of the clock cells with SDF (the clock checker on the netlist); Vivado / Quartus /
Yosys on the standard host (`--fpga`).

---

## Decisions (all approved by the user 2026-12-21)

| # | Question | Recommendation |
|---|---|---|
| **D-C1** | Technology numbering | a new `claude_tech_pkg` with `sram_pkg`'s values, so a SoC passes one `TECH` to both; `sram_pkg` keeps its own constants (no sram change now) |
| **D-C2** | How technology leaves are organized | three internal primitives (`icg`, `mux_cell`, `or_cell`) with per-tech leaves; the public cells are technology-independent RTL around them (7 techs x 3 small leaves, instead of 7 x 4 full cells) |
| **D-C3** | Reset of `claude_clk_mux2` | one synchronous active-low reset per clock domain (`rst0_n`, `rst1_n`, from the SoC's reset synchronizers), as every other cell uses synchronous resets; alternative: one asynchronous reset (an exception to `rtl.md`) |
| **D-C4** | `claude_clk_pll` parameters (user: the PLL will be used much more on FPGA than ASIC) | vendor-style integers (`MULT`, `DIVIN`, `DIVOUT<k>`), checked against each vendor's VCO range at elaboration; alternative: target frequencies with the divider search in HDL functions (complex, tool-dependent) |
| **D-C5** | `claude_clk_en_frac` form | rational `num / den` (exact for any rational rate, e.g. 115200 x 16 from 50 MHz); alternative: binary phase accumulator (`step / 2^W`, simpler, not exact) |
| **D-C6** | Location / flow | `IP/common` (shared primitives, `regression_common.py`), verified once like the skid buffer, not the 12-step IP flow |
| **D-C7** | Order of work | 1 enable generators, 2 primitives + `clk_gate`, 3 `clk_div`, 4 `clk_mux2`, 5 `clk_pll`; csun.edu verification after each group |

---

## Change log

| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-21 | First draft |
| 1.0 | 2026-12-21 | Approved as drafted (D-C1 … D-C7) |
| 1.1 | 2026-12-21 | Group 2 (user decisions): ICG pre-control (`gclk = clk & latch(en | te)`), SAED90 / SAED32 leaves `CGLPPRX2` / `CGLPPRX2_RVT` (SAED90 links `saed90nm_max_cg`); FPGA leaves vendor clock buffers (Xilinx `BUFGCE` / `BUFGMUX_CTRL`, Altera `altclkctrl` `ena` / `clkselect`), `or_cell` generic logic on FPGA. Corrections: SKY130 `mux2_1` (no `clkmux2_1` in hd); SKY130 leaves SV only; VHDL component instantiation + leaf black boxes; package names qualified; `clk_o` false path |
| 1.2 | 2026-12-22 | Group 3 (`claude_clk_div`). Corrections: odd `N` — `a_q` high `floor(N/2)` cycles, not `(N+1)/2` (the OR with the half-period copy adds the half period; `(N+1)/2` gave `N/2 + 1`); SDC `-edges {1 N+1 2N+1}` for every `N` (no `-divide_by` / `-edge_shift`); behaviour after reset, `N = 1` ignores `rst_n` / `test_mode_i`. User decision: `dft_drc` D14 on odd `N`'s falling-edge copy `b_q` accepted. Formal also checks the test bypass (`test_mode_i` free) |
| 1.3 | 2026-12-22 | Group 4 (`claude_clk_mux2`, user decisions): enable chains all rising-edge (the ICG latch holds the enable; no D14); the `RST_SEL` clock runs in reset. Design: one `busy` flop per side, sampled by the other side (no multi-bit cross-domain compare; covers the in-flight chain and the trailing cycle); reset through the same handshake (no overlap when the other side was on; resets in any order); `sel_o` = side 1's enable; the gates' `te_i` = `test_mode_i` (DFT). Formal: handshake invariants on the side state (bound by name) |
| 1.4 | 2026-12-22 | Group 5 (`claude_clk_pll`, user decisions): per-`TECH` parameter / frequency ranges (Xilinx 7-series MMCM, Cyclone V, generic / ASIC sanity), integer kHz checks; the generic model measures `clk_i` (lock after `SIM_LOCK_CYCLES` good periods, loss of lock on reset, power-down, a stopped or off-frequency reference); ASIC leaf with the parameters as constant pins, DC + PrimeTime on a pin-only Liberty model, no gate level. New parameter `SIM_LOCK_CYCLES`; `pwrdn_i` active high (OR-ed into Altera's `rst`); SDC clocks on the leaf's `clk_o` pins |
