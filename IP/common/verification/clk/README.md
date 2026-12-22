# Verification of the `claude_clk_*` clock cells

Status (2026-12-21): group 1 (enable generators `claude_clk_en_div`, `claude_clk_en_frac`,
`claude_clk_en_tick`) signed off on csun.edu (lanes CB / CC, committed 67a5757). Group 2
(`claude_tech_pkg`, the primitives `claude_clk_{icg,mux_cell,or_cell}` with their technology
leaves, `claude_clk_gate`) signed off on csun.edu (lane CD, 2026-12-21). Groups 3 to 5
(`claude_clk_div`, `claude_clk_mux2`, `claude_clk_pll`) are not written yet (spec decision
D-C7).

Spec: `.agents/IP_SPEC_clk.md` (v1.1; 1.0 approved 2026-12-21, 1.1 = group 2 decisions).
The cells are glue logic: no bus interface, no `claude_std_regs`, no firmware.

## Layout

| Path | Content |
|---|---|
| `IP/common/design/rtl/{verilog,vhdl}/claude_clk_en_{div,frac,tick}.*` | the enable generators (SV, VHDL-2008) |
| `IP/common/design/rtl/{verilog,vhdl}/claude_tech_pkg.*` | `TECH_*` constants (0 generic … 6 SKY130) |
| `IP/common/design/rtl/{verilog,vhdl}/claude_clk_{icg,mux_cell,or_cell}{,_<tech>}.*` | primitives (wrapper + one leaf per technology; SKY130 leaves SV only) |
| `IP/common/design/rtl/{verilog,vhdl}/claude_clk_gate.*` | the clock gate |
| `IP/common/synthesis/clk/claude_clk_gate.sdc` | the clock gate's DC / PT constraints (generated clock, gating check, dont_touch) |
| `IP/common/verification/tools/verify_clk.py` | the runner (group description; flows in `verify_comp.py`) |
| `clk/tb/tb_claude_clk_*.{sv,vhd}` | SV bench (RTL and gate level) and pure-VHDL bench per cell |
| `clk/tb/claude_clk_checker.{sv,vhd}` | shared clock checker: runt high / low phases, X / Z, rising-edge count |
| `clk/formal/claude_clk_en_*_fv{,_bind}.sv` | VC Formal harnesses, bound into the cell (SV and VHDL) |
| `clk/lint/verilator.flags`, `clk/lint/waivers.md` | Verilator lint flags; lint waivers |
| `clk/lint/blackbox/claude_clk_leaf_stubs.vhd` | port-only VHDL black boxes of the vendor / ASIC leaves (sim and lint only) |
| `IP/common/synthesis/comp/{designcompiler/synth.tcl, primetime/sta.tcl}` | shared DC / PT scripts of the `verify_comp.py` groups |

## Running

Source any IP's `setup.sh` (sets `IP_COMMON_PATH`), then:

```
python3 IP/common/verification/tools/verify_clk.py --sim local --lint --fpga --mutants   # standard host
python3 IP/common/verification/tools/verify_clk.py --sim all --coverage --lint --formal \
        --mutants --dc --sta --gls --jobs 3                                            # csun.edu
python3 IP/common/verification/tools/verify_clk.py --sim ghdl --comp clk_en_tick --set hz33m333
```

Results: `clk/results.log`; work files in `clk/work/` (`--clean`). The group is part of
`regression_common.py` (component `clk`).

## What is checked

Components and parameter sets:

| Component | Sets |
|---|---|
| `clk_en_div` | `W` 16 (default), 1, 2, 3, 32 |
| `clk_en_frac` | `W` 32 (default), 2, 3, 8, 48 |
| `clk_en_tick` | `CLK_HZ` 100 MHz (default), 1 MHz, 3 MHz, 25.000001 MHz, 33.333 MHz, 2 GHz |
| `clk_gate` | `CLK_GATE_EN` 1 (default), 0 (`pass`) |

Every bench drives the inputs at the falling edge and runs a cycle model written from the spec
at the rising edge. At every falling edge the outputs must equal the model. The spec's checks
run on top of that:

- **`clk_en_div`:**
  - reset: `tick_o` 0 in reset; a pulse in the first enabled cycle after it.
  - spacing: N = 0 … 5, 1000 and 2^W − 1 (up to 65535); every gap is max(N, 1) enabled cycles.
  - change: `div_i` changed mid-count. The running interval keeps the old length, the next one
    has the new length, and no gap is shorter than both.
  - enable: random `en_i`; gaps are counted in enabled cycles.
  - reset_mid, and 20000 random cycles (`div_i`, `en_i`, reset).
- **`clk_en_frac`:**
  - reset.
  - edge cases: num 0 gives no pulse; num = den, num > den and den = 0 pulse every cycle.
  - rate, from reset: every window of den enabled cycles holds exactly num pulses, and every gap
    is floor(den/num) or ceil(den/num). Pairs: 1/2, 1/3, 2/3, 3/7, 2/9, 5/6, 1/max (≤ 65535),
    4608/125000 (115200 × 16 from 50 MHz) and 30 random pairs.
  - enable: the same windows with random `en_i`.
  - den_drop: den lowered below the accumulator. Pulses every cycle until it drains, then the
    new rate.
  - 20000 random cycles.
- **`clk_en_tick`:**
  - The bench reduces 1e6 / `CLK_HZ` with its own gcd.
  - `tick_ms_o` comes only with `tick_us_o`.
  - 1000 `tick_us_o` from one `tick_ms_o` to the next.
  - Every microsecond gap is floor or ceil of `CLK_HZ` / 1e6.
  - Window (`CLK_HZ` a multiple of 1 kHz): every `CLK_HZ` / 1000 enabled cycles hold exactly
    1000 `tick_us_o` and one `tick_ms_o`. Two windows up to 100 MHz (one with random `en_i`),
    one window at 2 GHz. Otherwise two milliseconds under the checks.
  - reset_mid, and 20000 random cycles.
- **Formal (VC Formal, SV and VHDL).** Each harness sees only the cell's ports and has its own
  model.
  - `en_div` (W 3, 4, 6):
    - `a_model` (an up-counter model; the RTL counts down), `a_disabled`, `a_gap_max`,
      `a_gap_min`.
    - Covers: the largest interval, a `div_i` change mid-count, every cycle, a held count.
  - `en_frac` (W 3, 4, 5):
    - `a_model`, `a_disabled`.
    - `a_gap` / `a_gap_hi`: in a steady run every gap is floor or ceil of den/num.
    - `a_num0`, `a_every`.
    - Covers: the longest gap, a drain, num 0, den 0, a ceil gap.
  - `en_tick` (`CLK_HZ` 1, 3, 33.333, 100 MHz):
    - `a_model`, `a_disabled`, `a_ms_us`, `a_ms_count` (1000 µs per ms), `a_us_gap`.
    - Covers: a full gap, a tick after a held enable.
- **Mutants.** Each must be killed by formal and by simulation (VCS; Icarus where VCS is absent):
  - `en_div`: reload of N instead of N − 1; `en_i` ignored by the counter.
  - `en_frac`: a pulse only above den; the remainder dropped.
  - `en_tick`: the millisecond after 999 µs; the remainder dropped (33.333 MHz, where NUM > 1).
- **Lint:**
  - Verilator `-Wall`, GHDL analysis + synthesis, and Yosys (SV and GHDL plugin) per set.
  - SpyGlass on csun.edu.
  - Out-of-range parameters must stop elaboration: `W` 0 / 33 (`en_div`), 1 / 49 (`en_frac`),
    and `CLK_HZ` 999999 / 2000000001.
- **Synthesis:**
  - DC variants on SAED90 / 32 / 14 and SKY130 at 100 MHz, with the usual gates. Every output
    comes from a flop, so there is no input-to-output path.
    - `claude_clk_en_div_w16`, `_w32`
    - `claude_clk_en_frac_w32`, `_w48`
    - `claude_clk_en_tick_100m`, `_33m333`
  - PrimeTime; gate-level simulation of the SV benches with SDF.
  - Vivado / Quartus out of context on the standard host.

Group 2, `clk_gate` (simulation, lint and coverage on the TECH_GENERIC leaf: latch + AND):

- **Bench** (`tb_claude_clk_gate`, SV and VHDL): a model at every rising edge
  (`on = !CLK_GATE_EN | en | te`); `clk_o` checked 2.5 ns after each rising edge (= `on`) and
  after each falling edge (= 0); the clock checker (no high / low phase under 4 ns, no X / Z)
  counts the pulses, which must equal the model's. Inputs change only in [edge + 0.5,
  edge + 8.5] ns, so also while `clk_i` = 1.
  - static (each `en` / `te` combination), 3000 random cycles, burst (1000 cycles with 2 to 6
    `en` toggles 0.5 to 1.3 ns apart), `te` (200 cycles with `en` = 0), 3000 mixed cycles.
- **Mutants** (simulation, VCS): latch removed, latch open in the wrong phase, `te_i` ignored
  (default set), pass-through output stuck low (`pass`).
- **Lint:** as group 1; out-of-range `CLK_GATE_EN` = 2 and `TECH` = 7 must stop elaboration.
  Waivers: `clk/lint/waivers.md`.
- **No formal** (spec: formal covers the enable generators, `clk_div` and `clk_mux2`).
- **Synthesis:** `TECH` = the PDK, so DC maps to the library's pre-control clock-gating cell
  (`CGLPPRX2`, `CGLPPRX2_RVT`, `SAEDRVT14_CKGTPLT_V5_1`, `sky130_fd_sc_hd__sdlclkp_1`; SAED90 /
  SAED14 link their clock-gating libraries too). Constraints `claude_clk_gate.sdc`: generated
  clock on `clk_o`, gating check 0.1 ns, `set_false_path -to clk_o`. The latch inside the
  cell is not a scan flop: `dft_drc` reports only D8 on it and is judged n/a. The
  `en_i` / `te_i` → `clk_o` path (through the gate) is expected. Gate level: the SV bench
  with the checker on the netlist with SDF. Vivado (`BUFGCE`) / Quartus (`altclkctrl`) out of
  context on the standard host.

## Results

**csun.edu, 2026-12-21 (group 2: `claude_clk_gate` + primitives), PASS.**

Lane CD (`--sim all --coverage --lint --mutants --dc --sta --gls --jobs 3`, whole group):
492/492, 2 skipped (xsim, ModelSim not installed). Record copy
`~/claude_ip_logs/cd_clk_results.log`. Group 1's 426 results came out the same as in lane CC
(same 10 accepted SAED90 `en_frac` lines, `KNOWN:`). The `clk_gate` share:

| Step | Result |
|------|--------|
| Simulation | 16/16: Icarus 2, Verilator 2, GHDL 2, VCS 4 (SV and VHDL DUT), VCS-MX 2, Xcelium 4 |
| Coverage | 6/6, 100 % per run and merged (SV and VHDL) |
| Lint | Verilator, GHDL, SpyGlass 6/6; parameter checks 2/2 (`CLK_GATE_EN` 2, `TECH` 7); Yosys 4/4 |
| Mutants | 4/4, killed by the VCS simulation (no formal for the gate, spec) |
| DC | 8/8: one library pre-control clock-gating cell per PDK, WNS +6.59 … +6.99 ns, `dft_drc` n/a (latch inside the ICG cell, D8 only) |
| PrimeTime | 12/12, hold ≥ +2.97 ns |
| Gate level with SDF | 8/8 (bench + clock checker on the netlist) |

Before the record run: the post-control `CGLPPSX2` / `CGLPPSX2_RVT` failed gate level (the
cell does not latch `te_i`, so `clk_o` follows a `te_i` change in the high phase); the user chose pre-control
cells (spec v1.1). PrimeTime's unconstrained-endpoint warning on `clk_o` was removed with
`set_false_path -to clk_o` (a clock, not a data endpoint).

Open: Vivado (`BUFGCE`) / Quartus (`altclkctrl`) out of context, xsim and ModelSim on the
standard host.

**csun.edu, 2026-12-21 (group 1), PASS.**

Lane CC (`--sim all --coverage --lint --mutants --dc --sta --gls --jobs 3`): 426/426, 2
skipped (xsim and ModelSim are not installed on csun.edu).

| Step | Result |
|------|--------|
| Simulation | 128/128: Icarus 16, Verilator 16, GHDL 16, VCS 32 (SV and VHDL DUT), VCS-MX 16, Xcelium 32 |
| Coverage | 38/38, target 90 % per run and merged; merged per DUT 97.67-100 % |
| Lint | Verilator, GHDL, SpyGlass 48/48; parameter checks 6/6; Yosys 32/32 |
| Mutants | 6/6, each killed by VC Formal and by the VCS simulation |
| DC | 48/48 (4 SAED90 `en_frac` accepted, `KNOWN:`) |
| PrimeTime | 72/72 (4 SAED90 `en_frac` accepted) |
| Gate level with SDF | 48/48 (2 SAED90 `en_frac` accepted) |
| Formal (lane CB) | 20/20: every assertion proven, every cover reached, 0 waived |

Formal comes from lane CB, the first run (`--formal`, `--jobs 1`; record copy
`~/claude_ip_logs/cb_clk_results.log`). The RTL did not change after it: lane CC only
changed the benches, the runner and the waivers. Formal jobs:

- `en_div`: W 3, 4, 6.
- `en_frac`: W 3, 4, 5.
- `en_tick`: CLK_HZ 1 MHz, 3 MHz, 33.333 MHz, 100 MHz.

Each job ran on the SV and the VHDL RTL.

Fixes between the two runs:

- **Gate level:** the SV benches change their inputs at the falling edge. With a 50 % clock
  that left the netlist 5 ns, less than the 7 ns DC constrains (30 % input delay). 24
  netlists failed on that. Under `CLAUDE_POSTSYN` the bench clock is now high 2 ns, low 8 ns,
  with the same 10 ns period. RTL simulation is unchanged.
- **Coverage:**
  - The SV benches have a `wide` test (all-ones `div_i`, `den_i`, `num_i`), so every counter
    and accumulator bit toggles at W 32 / 48. The VHDL benches model these values as integers
    (32 bits) and do not run it.
  - `coverage_waivers.txt` holds the constant items: VHDL generic range checks, the
    elaboration-time `gcd_f`, the `en_div` counter at W 1 and the `en_tick` accumulator at
    1 MHz.
- **SAED90 `en_frac`:** it misses 100 MHz from `num_i` / `den_i` into `acc_q`, by -1.04 to
  -1.62 ns. The user accepted it on 2026-12-21 (`IP/common/synthesis/comp/known_issues.md`).
  It meets timing on SAED32, SAED14 and SKY130.

Open: Vivado / Quartus out of context, xsim and ModelSim on the standard host.
