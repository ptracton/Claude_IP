# Verification of the `claude_clk_*` clock cells

Status (2026-12-22): group 1 (enable generators `claude_clk_en_div`, `claude_clk_en_frac`,
`claude_clk_en_tick`) signed off on csun.edu (lanes CB / CC, committed 67a5757). Group 2
(`claude_tech_pkg`, the primitives `claude_clk_{icg,mux_cell,or_cell}` with their technology
leaves, `claude_clk_gate`) signed off on csun.edu (lane CD, 2026-12-21). Group 3
(`claude_clk_div`) signed off on csun.edu (lane CE, 2026-12-22). Group 4 (`claude_clk_mux2`)
signed off on csun.edu (lane CF, 2026-12-22; groups 1-4 committed f1d130d). Group 5
(`claude_clk_pll`) signed off on csun.edu (lane CG, 2026-12-22).

Spec: `.agents/IP_SPEC_clk.md` (v1.4; 1.0 approved 2026-12-21, 1.1 … 1.4 = groups 2-5).
The cells are glue logic: no bus interface, no `claude_std_regs`, no firmware.

## Layout

| Path | Content |
|---|---|
| `IP/common/design/rtl/{verilog,vhdl}/claude_clk_en_{div,frac,tick}.*` | the enable generators (SV, VHDL-2008) |
| `IP/common/design/rtl/{verilog,vhdl}/claude_tech_pkg.*` | `TECH_*` constants (0 generic … 6 SKY130) |
| `IP/common/design/rtl/{verilog,vhdl}/claude_clk_{icg,mux_cell,or_cell}{,_<tech>}.*` | primitives (wrapper + one leaf per technology; SKY130 leaves SV only) |
| `IP/common/design/rtl/{verilog,vhdl}/claude_clk_gate.*` | the clock gate |
| `IP/common/design/rtl/{verilog,vhdl}/claude_clk_div.*` | the integer clock divider |
| `IP/common/design/rtl/{verilog,vhdl}/claude_clk_mux2.*` | the glitch-free clock mux |
| `IP/common/design/rtl/{verilog,vhdl}/claude_clk_pll{,_generic,_xilinx,_altera}.*` | the PLL wrapper, its behavioral model (simulation only) and the vendor leaves (the ASIC leaf is the SoC's macro: no RTL) |
| `IP/common/synthesis/clk/claude_clk_{gate,div,mux2,pll}.sdc` | the cells' DC / PT constraints (generated clock, gating check / case analysis, dont_touch) |
| `IP/common/synthesis/clk/claude_clk_pll_asic.lib` | pin-only Liberty model of the PLL macro (standalone DC / PT only; compiled into `clk/work/pll_lib`) |
| `IP/common/verification/tools/verify_clk.py` | the runner (group description; flows in `verify_comp.py`) |
| `clk/tb/tb_claude_clk_*.{sv,vhd}` | SV bench (RTL and gate level) and pure-VHDL bench per cell |
| `clk/tb/claude_clk_checker.{sv,vhd}` | shared clock checker: runt high / low phases, X / Z, rising-edge count |
| `clk/formal/claude_clk_{en_*,div,mux2}_fv{,_bind}.sv` | VC Formal harnesses, bound into the cell (SV and VHDL) |
| `clk/lint/verilator.flags`, `clk/lint/waivers.md` | Verilator lint flags; lint waivers |
| `clk/lint/blackbox/claude_clk_leaf_stubs.vhd` | port-only VHDL black boxes of the vendor / ASIC leaves (sim and lint only) |
| `clk/lint/blackbox/claude_clk_pll_{asic,xilinx,altera}.sv` | port-only SV stubs of the PLL's non-generic leaves (lint and parameter checks only) |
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
| `clk_div` | `N` 2 (default), 1, 3, 4, 5, 7, 16, 255 |
| `clk_mux2` | `SYNC_STAGES` / `RST_SEL` 2 / 0 (default), 3 / 1 (`ss3_rst1`), 4 (`ss4`); bench clocks (`T0_PS` / `T1_PS` / `JIT_PS`): 10 / 10 ns, 10 / 70 ns (`r1_7`), 13 / 3 ns (`r13_3`), 10 / 7.3 ns ± 0.8 ns jitter (`jitter`), 7 / 11 ns (`ss3_rst1`), 4 / 9 ns ± 0.5 ns (`ss4`) |
| `clk_pll` | reference / `MULT` / `DIVIN` / `DIVOUT<k>` / `SIM_LOCK_CYCLES`: 10 ns / 8 / 1 / 8 / 64 (default); 4 outputs 8, 3, 5, 16 (`n4`: 100, 266.7, 160, 50 MHz); 8 ns / 7 / 2 / 3, lock 1 (`frac`: 145.8 MHz); 100 ns / 64 / 1 / 64, 5, lock 16 (`slow`); 1 ns / 4 / 1 / 2, 3, 7, lock 100 (`fast`: 2 GHz, 1.33 GHz, 571 MHz); 10 ns / 10 / 1 / 10, 4, 5, 20 (`xil`, MMCM-like) |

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

Group 3, `clk_div` (simulation, lint and coverage on the generic mux / OR leaves):

- **Bench** (`tb_claude_clk_div`, SV and VHDL): a model from the spec at every rising edge
  (period counter k, 0 at the first edge after reset; `a = k < N / 2`); `clk_o` checked
  2.5 ns after every rising edge (= `a`, or-ed with the last cycle's `a` for odd `N`) and
  every falling edge (= `a`), so every phase has its exact length to a half period; test
  mode: `clk_o = clk_i`; the clock checker (no phase under 4 ns, no X / Z) and the pulse
  count. Tests: reset, a run of 6 N cycles (at least 400), reset at random points of the
  period (50 times, 1 to 3 cycles), test mode (entered and left in reset, then with the
  counter running), another run. rst_n changes 1 ns after a rising edge (gate level: 50 %
  clock, odd `N` uses the falling edge).
- **Formal** (VC Formal, `N` 2, 3, 4, 5, 7, SV and VHDL; clock `clk_i`, both edges):
  `a_first` (sampled at the falling edge: the high half) and `a_second` (at the rising edge:
  the low half) against the same model, `test_mode_i` free (1: `clk_o` follows `clk_i`).
  Covers: a full period, a period start, a test-mode high half.
- **Mutants** (formal and VCS): odd `N` without the half-period copy, the copy on the rising
  edge, period `N + 1`, `a_q` a cycle short, the test bypass stuck off.
- **Lint:** as group 1; out-of-range `N` = 0, 65536 and `TECH` = 7 stop elaboration.
- **Coverage:** VCS-MX instruments the VHDL if-generates a set does not elaborate; the runner
  drops them (`vhdl_generates`). Waived (`coverage_waivers.txt`): the generic range check and
  the elaboration-time `clog2` / `max1` of the counter width.
- **Synthesis:** `claude_clk_div_n2`, `_n3`, `_n255` (and `_vhdl`) on the four PDKs; the
  generated clock `-edges {1 N+1 2N+1}`, `test_mode_i` case analysis 0, `clk_o` false path.
  `dft_drc`: odd `N`'s falling-edge copy `b_q` is D14 (not scannable), accepted by the user
  2026-12-22 (`lint/waivers.md`); every other flop is a scan cell. Gate level: the SV bench
  on the netlist with SDF. Vivado / Quartus out of context (`N` 3) on the standard host.

Group 4, `clk_mux2` (simulation, lint and coverage on the generic leaves):

- **Bench** (`tb_claude_clk_mux2`, SV and VHDL): clk1_i's half periods move by up to the
  jitter at random. Every high phase of `clk_o` must be one source's high phase: it rises
  with a rising edge of `clk0_i`, `clk1_i` or `test_clk_i` (its owner) and falls with that
  clock's next falling edge. The clock checker: no low phase shorter than the shortest half
  period less the jitter, no X / Z. Settled (`sel_i`, the resets, `test_mode_i` unchanged for
  one switch time with margin, (`SYNC_STAGES` + 3) × 2 slow periods): the owner is the
  selected clock (both resets: `RST_SEL`'s; test mode: `test_clk_i`), `sel_o` the selected
  side, and `clk_o` keeps running. Tests: both resets from time 0; 20 switches held; 30
  switches toggled back once or twice before they complete; 12 resets (both, `rst0_n`
  alone, `rst1_n` alone) from a settled state or mid-switch; test mode (entered and left with
  the checks paused: a static select) with `sel_i` moving underneath; 150 random switches.
  The VHDL bench's clocks are in ps: VCS-MX runs it at `TIME_RESOLUTION` 1 PS (component
  key `vcs_vhdl_time_res`; at the default 1 NS its delays round and the run hangs).
- **Coverage:** VHDL waivers for the `stages()` range guard, the generic range check and,
  per set, the reset arms of the `RST_SEL` value the set does not use (`ss3_rst1` covers
  `RST_SEL` 1, the others 0).
- **Formal** (VC Formal, `SYNC_STAGES` / `RST_SEL` 2 / 0, 3 / 1, 4 / 0, SV and VHDL; `clk0_i`
  fixed and `clk1_i` a random clock, resets `rst0_n` / `rst1_n`): the harness binds to the
  side state (`en0`, `en1`, `busy0_q`, `busy1_q`, same names in both languages).
  `a_excl0` / `a_excl1` (never both busy), `a_en0` / `a_en1` (enable implies busy),
  `a_trail0` / `a_trail1` (busy clears only after its enable was 0 a cycle), `a_sel_o`,
  `a_test0` / `a_test1` (test mode: `clk_o = test_clk_i`). Covers: a switch to `clk1_i` and
  back, a request held off by the other side, test mode with a side on. Resets are held
  inactive after the reset state, so reset during a run is the benches' job.
- **Mutants:** side 1 not waiting for side 0, `busy` without the trailing cycle, `sel_o` from
  side 0, the test bypass stuck off (formal and VCS); reset without the handshake (VCS only:
  formal holds the resets).
- **Lint:** as group 1; out-of-range `SYNC_STAGES` 1 / 5, `RST_SEL` 2, `TECH` 7.
- **Synthesis:** `claude_clk_mux2` and `_ss3_rst1` (and `_vhdl`): two library clock-gating
  cells, two generated clocks on `clk_o` (physically exclusive), the input clocks
  asynchronous, `sel_i` false path, `test_mode_i` case analysis 0; `dft_drc` with both
  functional clocks as scan clocks: 0 violations, every flop scan-ready, the two gates
  reported as library clock-gating cells (`te_i` = `test_mode_i`). Gate level: the SV bench (10 / 10 ns clocks) on the
  netlist with SDF. Vivado (`BUFGMUX_CTRL`) / Quartus (`altclkctrl`) on the standard host.

Group 5, `clk_pll` (the generic model; the vendor leaves build on the standard host):

- **Bench** (`tb_claude_clk_pll`, SV and VHDL): the bench drives `clk_i` itself. Lock:
  `locked_o` rises at a rising edge of `clk_i`, exactly the (`SIM_LOCK_CYCLES` + 1)-th since
  the reference became good (reset or power-down released, or `clk_i` restarted), and every
  output rises at that instant. Outputs: every period `CLKIN_PERIOD_PS` × `DIVIN` ×
  `DIVOUT<k>` / `MULT` and every high phase half of it (± 2 ps); no rising edge while
  `locked_o` = 0; low half a period after `locked_o` falls; the clock checker. Loss of lock:
  at the instant `rst_i` or `pwrdn_i` rises (at a random phase of `clk_i`); 2 nominal periods
  after the last rising edge of a stopped `clk_i`; at a rising edge within 3 periods of a
  +2 % and a −2 % frequency step, and no lock while the step lasts; never under 0.4 %
  per-edge jitter (200 periods). 7 locks per run. The VHDL bench ends by event starvation;
  VCS-MX runs it at `TIME_RESOLUTION` 1 PS.
- **No formal:** the generic leaf is a simulation model (spec).
- **Mutants** (simulation): lock one period early, 5 % tolerance (a 2 % step unnoticed), no
  stopped-clock watchdog, output half periods 0.1 % off, reset acting only at a clock edge,
  outputs running after unlock.
- **Lint:** the wrapper at `TECH` = SAED32 with the port-only stub of the ASIC leaf
  (Verilator, GHDL, Yosys, SpyGlass; the generic model is not synthesizable). Parameter
  checks: the generic / ASIC limits (`TECH` 4) one by one, `TECH` 7, and the Xilinx
  (`TECH` 1: VCO low / high, `DIVOUT` 129, `clk_i` below 10 MHz) and Altera (`TECH` 2: VCO
  high, PFD above 325 MHz) limits through the vendor-leaf stubs.
- **Synthesis** (user decision 2026-12-22): the wrapper (default and `_n4`, SV and VHDL, 4
  PDKs) with `claude_clk_pll_asic` linked as the pin-only Liberty model; constant
  configuration pins; one clock per output on the leaf pin `clk_o[k]`: a generated clock of
  `clk_i` (`-divide_by` or `-multiply_by`) when the ratio is an integer either way, else a
  clock at the exact period (`_n4` has all three kinds). No timing paths: judged on design
  rules, `check_timing`, `dft_drc`, and no SDC command error in the DC log (with no slack, a
  clock that failed to take would pass silently: the first SDC hit UID-251). No gate level. Vivado (`MMCME2_ADV`) / Quartus (`altera_pll`) on the standard
  host.

## Results

**csun.edu, 2026-12-22 (group 5: `claude_clk_pll`), PASS.**

Lane CG (`--sim all --coverage --lint --mutants --dc --sta --gls --jobs 3`, whole group, no
formal: the PLL has none and the group 1-4 RTL is unchanged): 1036/1036, 2 skipped (xsim,
ModelSim not installed). Record copy `~/claude_ip_logs/cg_clk_results.log`. Groups 1-4 came
out as in lane CF (863: CF's 869 less `clk_mux2`'s 6 formal jobs; the same accepted SAED90
`en_frac` lines). The `clk_pll` share, 173:

| Step | Result |
|------|--------|
| Simulation | 48/48 (generic model, sets default / n4 / frac / slow / fast / xil): Icarus 6, Verilator 6, GHDL 6, VCS 12 (SV and VHDL DUT), VCS-MX 6 (1 PS resolution), Xcelium 12 |
| Coverage | 28/28 (wrapper and model, 12 runs and 4 merged); the model 100 %; VHDL wrapper range checks and their constant functions waived |
| Lint | Verilator, GHDL, SpyGlass 18/18 (wrapper at `TECH` 4 with the leaf stubs); parameter checks 21/21 (generic / ASIC, Xilinx and Altera ranges, each failing on its own message); Yosys 12/12 |
| Mutants | 6/6, killed by the VCS simulation (lock edge, tolerance, watchdog, output period, reset, outputs while unlocked) |
| DC | 16/16 (default and `_n4`, SV and VHDL, 4 PDKs) on the pin-only Liberty model: no timing paths, every output clock created (generated `-divide_by` / `-multiply_by` and own-period), no SDC command error, `dft_drc` no sequential cells |
| PrimeTime | 24/24 (no paths; `check_timing` clean) |
| Gate level | none (user decision: black-box macro) |

Open: Vivado (`MMCME2_ADV`) / Quartus (`altera_pll`) builds of the vendor leaves, xsim and
ModelSim on the standard host.

**csun.edu, 2026-12-22 (group 4: `claude_clk_mux2`), PASS.**

Lane CF (`--sim all --coverage --lint --formal --formal-job 'claude_clk_mux2*' --mutants --dc
--sta --gls --jobs 3`, whole group): 869/869, 2 skipped (xsim, ModelSim not installed).
Record copy `~/claude_ip_logs/cf_clk_results.log`. Groups 1-3 came out as in lane CE (706:
CE's 716 less `clk_div`'s 10 formal jobs, not re-run, RTL unchanged; the same 10 accepted
SAED90 `en_frac` lines). The `clk_mux2` share, 163:

| Step | Result |
|------|--------|
| Simulation | 48/48: Icarus 6, Verilator 6, GHDL 6, VCS 12 (SV and VHDL DUT), VCS-MX 6 (1 PS resolution), Xcelium 12 |
| Coverage | 14/14, 100 % per run and merged (VHDL: constant-generic items waived, see "What is checked") |
| Lint | Verilator, GHDL, SpyGlass 18/18; parameter checks 4/4 (`SYNC_STAGES` 1, 5, `RST_SEL` 2, `TECH` 7); Yosys 12/12 |
| Formal | 6/6 (`SYNC_STAGES` / `RST_SEL` 2 / 0, 3 / 1, 4 / 0, SV and VHDL): 9/9 assertions proven, 4/4 covers reached |
| Mutants | 5/5: four killed by VC Formal and by the VCS simulation, `reset_no_handshake` by the VCS simulation (formal holds the resets) |
| DC | 16/16 (default and `_ss3_rst1`, SV and VHDL, 4 PDKs); `dft_drc` 0 violations, every flop a scan cell, the two gates library clock-gating cells |
| PrimeTime | 24/24 |
| Gate level with SDF | 16/16 |

Open: Vivado (`BUFGMUX_CTRL`) / Quartus out of context, xsim and ModelSim on the standard host.

**csun.edu, 2026-12-22 (group 3: `claude_clk_div`), PASS.**

Lane CE (`--sim all --coverage --lint --formal --formal-job 'claude_clk_div*' --mutants --dc
--sta --gls --jobs 3`, whole group): 716/716, 2 skipped (xsim, ModelSim not installed).
Record copy `~/claude_ip_logs/ce_clk_results.log`. Groups 1 and 2 came out as in lane CD
(492; the same 10 accepted SAED90 `en_frac` lines). The `clk_div` share, 224:

| Step | Result |
|------|--------|
| Simulation | 64/64: Icarus 8, Verilator 8, GHDL 8, VCS 16 (SV and VHDL DUT), VCS-MX 8, Xcelium 16 |
| Coverage | 18/18, 100 % per run and merged (VHDL: 3 constant items waived in every run) |
| Lint | Verilator, GHDL, SpyGlass 24/24; parameter checks 3/3 (`N` 0, 65536, `TECH` 7); Yosys 16/16 |
| Formal | 10/10 (`N` 2, 3, 4, 5, 7, SV and VHDL): every assertion proven, every cover reached |
| Mutants | 5/5, each killed by VC Formal and by the VCS simulation |
| DC | 24/24 (`_n2`, `_n3`, `_n255`, SV and VHDL, 4 PDKs); odd `N`: `dft_drc` D14 on `b_q_reg` accepted (user 2026-12-22), every other flop a scan cell |
| PrimeTime | 36/36 |
| Gate level with SDF | 24/24 |

Open: Vivado / Quartus out of context (`N` 3), xsim and ModelSim on the standard host.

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
cell does not latch `te_i`, so `clk_o` follows a `te_i` change in the high phase); the user
chose pre-control cells (spec v1.1). PrimeTime's unconstrained-endpoint warning on `clk_o` was
removed with `set_false_path -to clk_o` (a clock, not a data endpoint).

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
