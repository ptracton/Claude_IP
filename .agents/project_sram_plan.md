---
name: SRAM IP plan (IP/system/sram) — started 2026-10-15
description: Status, architecture as built, PDK macro facts, decisions and step plan for the configurable SRAM wrapper IP
type: project
---

# SRAM IP — plan and status

Built following the timer (gold standard) through the 12-step flow. The big
difference from the timer: SRAM is a **memory slave**, not a register-file
peripheral, so it uses the new shared `claude_<proto>_mem_if` adapters (§3)
instead of the `claude_*_if` register bridges.

## 0. Status snapshot (2026-10-17)

| Step | State |
|---|---|
| 0 — shared memory-bus adapters (IP/common) | **Done.** 32/32 PASS: lint 4/4, sim 20/20, formal 8/8, no waivers |
| 1 — `IP/system/sram` skeleton | **Done.** setup.md quality gate all PASS |
| 2 — SystemRDL | **Skipped by design** (no register block, D2) |
| 3 — RTL SV + VHDL, all options | **Done.** Scratch smoke tests PASS on GENERIC + all 4 PDKs, both languages |
| 3b — macro tiling rework (§11) | **Done 2026-10-17** (D11 = A); uncommitted |
| 3c — asymmetric / dual-clock DP (§12) | **Done 2026-10-17**, uncommitted (§12.9) |
| 4 — directed tests | **Done 2026-10-18**, uncommitted (§13.7): one SV bench, 12 tests, SV and VHDL tops (mixed language), 4 buses × 5 techs × VCS/Xcelium, 80/80 PASS; coverage ≥ 90 per module per run (SV min 92.95, VHDL min 93.00). Standard host 2026-11-25 (§20): Verilator 4/4, xsim 20/20 (+4 SKIP) incl. XILINX / ALTERA |
| 5 — formal (§ in handoff) | **Done 2026-11-15**: VC Formal 26/26 SV + VHDL (re-run 2026-11-25) |
| 6 — UVM (§14) | **Done 2026-11-23**: 1440/1440, mutants 9/9 (re-run on the Step 10 RTL) |
| 7 — regression (§15) | **Done 2026-11-23** (`regression_sram.py`; `--collect` not regenerated after Step 10). Standard-host steps added 2026-11-25 (§20, `report_standard_host.md`) |
| 8 — lint (§16) | **Done 2026-11-23**: SpyGlass 20 lint + 4 CDC, 24/24 (re-run 2026-11-25). Standard host 2026-11-25: Verilator 20/20, GHDL 40/40 (§20) |
| 9 — firmware (§17) | **Done 2026-11-23**: host 124/124, mutants 22/22. Standard host 2026-11-25: host 152/152, mutants 22/22, ARM / RV32 cross build PASS (text 2000 / 2228 B) |
| 10 — synthesis (§18) | **Done 2026-11-25 on csun.edu**: DC 96 netlists, STA, gate-level 24/24, UPF / VC LP 12/12. Committed 7ba3fa7. Standard host 2026-11-25 (§20): Vivado 24/24 (100 MHz met), Quartus 24/24, Yosys 24/24 |
| 11 — cleanup / release tag | **Done on the standard host 2026-11-25** (§21): cleanup.sh + clean regression 513/513, spec finalized. Left: user commit + `v1.0.0` tag; csun.edu clean regression (`report.md`) |
| 12 — power (§19) | **Done 2026-11-25**: PrimePower 36/36 (SAED90 skipped; SAED32 macro power not valid) |

Status table updated 2026-11-25 (the paragraphs below are the history from Step 4; the step
sections hold the details). Step 0 results: `IP/common/verification/mem_if/results.log`.

**Open items (pruned 2026-11-25):**
- Step 11 is done on the standard host (§21); left: the user's commit and `git tag -a v1.0.0`.
- csun.edu: regenerate `regression_sram.py --collect` (report.md predates the Step 10 RTL;
  every flow was re-run on it individually). Optional re-runs after §20: VCS + Xcelium
  directed sims (bench edits), SpyGlass apb_xilinx / apb_altera (leaf edits).
- csun.edu housekeeping, user to decide: two untracked lc_shell scratch files in
  `IP/common/synthesis/designcompiler/sky130_lib/` (`compile_lib.tcl`, `lc_output.txt`;
  .gitignore?); the old `/tmp/pet43490/PDK` tree (and `sky130_fd_sc_hd.damaged_2026-10-14`).
- Not requested: per-bank macro clock gating (power, §19); SymbiYosys formal and UVM on xsim
  (standard host, §20.5).
- Outside the sram: the timer's setup.sh adds duplicate PATH entries when re-sourced.

**Resolved (where):**
- 3b/3c scratch benches and smoke testbenches -> the Step 4 system bench (§13; dp configs in
  `test_dp`), nothing left in a scratchpad.
- AHB / AXI4-Lite / WB tops only elaborated -> functional in Step 4 (80/80).
- Default synthesized configs vs 3c -> Step 10 synthesizes base / opts / dp (dp = opts +
  WIDTH_B 8, COMMON_CLK 0; two-clock STA, §18).
- Power entry / wake counts -> checked against the SAED32-LP databook in Step 10 (README
  "Power Management").
- SKY130 TT-only macro liberty -> Step 10: TT macros with SS / TT / FF cells, results
  approximate for macro paths (`synthesis/known_issues.md`, spec Known Limitations).
- UPF for SAED90 / SAED14 / SKY130 -> Step 10, VC LP 12/12.
- XILINX / ALTERA leaves never elaborated -> §20 (xsim + Vivado / Quartus, four leaf fixes).
- No open-source tools on csun.edu -> §20 runs them on the standard host.

## 1. PDK macro facts (verified 2026-10-15, csun.edu)

| PDK | Single-port family | Two-port family | Byte mask | Power pins | Liberty corners vs DC/STA stdcells |
|---|---|---|---|---|---|
| SAED90 | `SRAM<w>x<d>_1rw` (width x depth) | `SRAM<w>x<d>` w 4/8/16/22/32/39, d 16..128 | no | none | `_max` / `_typ` .db ✔ |
| SAED32 | `SRAMLP1RW<d>x<w>` (lib/sram_lp) | `SRAMLP2RW<d>x<w>` d 16..128 | no | SD, LS, DS (2RW: SD, LS1/2, DS1/2) + VDDL | `ss0p95v125c_i0p95v`, `tt1p05v25c_i1p05v` ✔ |
| SAED14 | `SRAM1RW<d>x<w>` d 4..512 | `SRAM2RW<d>x<w>` d 4..512 | no | none | `ss0p72v125c`, `tt0p8v25c` ✔ |
| SKY130 | OpenRAM `sky130_sram_*_1rw1r_*`, port 1 unused | same macros, port 1 (read-only) = port B | yes (`wmask0`) | none | TT only for the named macros |
| Xilinx / Altera | `xpm_memory_spram` / `altsyncram` | `xpm_memory_tdpram` / altsyncram BIDIR | yes | XPM `sleep` / none | n/a |

Pin polarities and behaviour (checked against the models and the databooks):
- SAED90 and SAED32: `CSB` and `WEB` are active low and `OEB` = 0. Read data is registered
  on `CE` and holds until the next read.
- SAED32-LP: LS/DS/SD take effect only while deselected. SD wipes the contents (X), DS forces
  O = 0 and LS holds O.
- SAED14 `SRAM1RW`: `CSB` is **active high** (databook "Primary Chip Select, Active High").
  O is 0 after any non-read cycle.
- SAED14 `SRAM2RW`: `CSB` is **active low**. Simultaneous same-address writes are undefined.
- SAED14 `SRAM1RW32x8`: `I` is **32 bits** in both the model and the liberty. The leaf
  zero-extends the 8-bit data.
- SAED14 `SRAM2RW16x16`: O is 5 bits (vendor bug). That size is never chosen.
- SKY130: `csb0` / `web0` are active low. dout is valid about 3 ns after the falling edge and
  goes X 1 ns after the next rising edge, so the simulation clock period must exceed
  ~8 ns. Set `VERBOSE = 0`.

Vendor simulation-model bugs are fixed in generated copies by
`IP/common/verification/tools/pdk_sram_models.py`; the vendor files are never edited:
- SAED14: `*_ud` registers are never declared and the outputs are never driven (1RW and 2RW).
- SKY130: `mem` is used before it is declared.

SAED90 and SAED32 models are used as shipped. Use `model_files(pdk, work_dir)` to get the
file list.

## 2. Architecture (as built, Steps 3, 3b and 3c)

```
 sram_<proto> / sram_<proto>_dp            (apb, ahb, axi4l, wb; wiring only, generated)
 ├── claude_<proto>_mem_if  (IP/common; one per port, port B WIDTH_B wide)
 └── sram_core
     ├── sram_port      x1 / x2   checks, ECC per codeword (sram_ecc_enc/dec), RMW, response
     ├── sram_cdc       port B on its own clock (COMMON_CLK = 0): permission handshake
     │                  per domain, claude_sync / claude_pulse_sync (IP/common)
     ├── sram_pwr_ctrl  per domain RUN -> enter -> sleep -> wake -> (clear) -> RUN
     ├── sram_clr       clear engine (clr_req_i, after reset with ECC, after shutdown)
     ├── sram_bist      March C- (BIST_EN)
     └── sram_array     NUM_BANKS banks; dual port with different widths: R slices per bank
         └── sram_macro / sram_macro_dp     TECH dispatcher, any W x D
             └── sram_macro[_dp]_<tech>     ASIC: ROWS x COLS of vendor primitives (§11);
                                            generic / xilinx / altera: one inferred memory
```

- Files: 34 SV + 34 VHDL-2008 twins in `design/rtl/{verilog,vhdl}` (`sram_cdc` new in
  Step 3c), plus the transaction-level reference model `design/behavioral/sram_model.sv`.
  The model watches the memory bus and predicts every response (single port only, so far).
- Generated files, with their generators in the session scratchpad (b804bca1):
  - the 8 ASIC leaves: `gen_leaves.py`;
  - the 16 tops: `gen/gen_tops_{sv,vhd}.py` + `gen/tops_spec.py`.
  The repo files are the source of truth. Move the generators into
  `verification/tools/` if they are to be kept (Step 11).
- TECH selection: a `TECH` parameter dispatches through a generate block. Only the selected
  branch is elaborated (verified on VCS and Xcelium, SV and VHDL), so a host only needs its
  own macro library.
- Tiling (§11): `sram_pkg::prim_width/prim_depth[_dp]` pick one primitive size per ASIC
  wrapper; `tile_rows` / `lane_of` help. SAED byte lanes use x8 columns; SKY130 and the
  FPGA/generic leaves use native masks.
- Default 32 x 1024 with byte enables:
  - SAED90 / SAED32: 1 row x 4 columns of `8x1024` / `1024x8`.
  - SAED14: 2 rows x 4 columns of `512x8`.
  - SKY130: 2 rows x 1 column of `32x512`.
- Dual port (§12):
  - Port B width `WIDTH_B` (power-of-two ratio, same capacity, little-endian).
  - ECC codewords at the narrow width (`sram_pkg::ecc_cw / stored_width /
    stored_lanes`).
  - `COMMON_CLK` = 1 (one clock, A-then-B serialization) or 0 (separate
    clocks, `sram_cdc`).
  - Port B always runs on `clk_b`. RTL never muxes or derives a clock.
- Array ownership: BIST, then the clear engine, then the bus port(s). A pending engine stalls
  new grants (with separate clocks: withdraws port B's permission) and starts once the ports
  are idle. BIST and the clear engine never overlap (fixed a deadlock: a clear is still
  allowed while BIST waits for power).
- VHDL conventions: one-bit options are `natural` generics (for mixed-language binding).
  Derived widths come from package functions. SV derived parameters are localparams. VHDL-2008
  generic defaults may reference earlier generics (`WIDTH_B := WIDTH`; VCS and Xcelium accept
  it).

## 3. Shared code added to IP/common (Step 0)

- Why: the register bridges `claude_*_if` cannot serve a memory. They have a 12-bit address,
  no back-pressure, no error response and no AHB SEQ support, and the AXI bridge can read and
  write in the same cycle.
- Spec: `IP/common/design/rtl/mem_bus.md` (req/gnt/we/addr/be/wdata -> rvalid/rdata/err).
  One request is outstanding at a time. wdata is don't-care on reads; this was relaxed after
  formal showed AHB/AXI legitimately change it.
- RTL: `claude_{apb,ahb,axi4l,wb}_mem_if` (SV + VHDL).
  - AHB adds HSIZE byte lanes, bursts and BUSY, and has HREADY in plus HREADYOUT out.
  - AXI4-Lite serializes reads and writes round robin.
- Formal: `claude_mem_fv.sv` (`INITIATOR_IS_DUT`) and `claude_mem_xfer_fv.sv` (`WRITES` /
  `READS`), plus harnesses in `verification/mem_if/formal/`.
- Simulation: `verification/mem_if/tb/`, with a random-stall memory model.
- Runner: `verification/tools/verify_mem_if.py --lint --sim all --formal`.
- BFM: `tasks_ahb.sv` gains HSIZE plus sized and INCR4 burst tasks behind
  `CLAUDE_BFM_AHB_HSIZE`. Timer and bus_matrix are unchanged; both re-ran 16/16.
- Also new: `verification/tools/pdk_sram_models.py` (§1). `.agents/Claude_IP.md` and
  `verification/formal/README.md` document the memory adapters.

## 4. Default synthesized configuration

A netlist can't be re-parameterized, so DC/STA/post-syn/power use the RTL defaults:
`WIDTH=32, DEPTH=1024 (4 KB), BYTE_EN=1, PWR_GATE=1`, other options off (D5). Two extra
netlists cover the options: ECC + BANK_PG + BIST (single port), and dual port. Directed
simulations sweep a config matrix on GENERIC and on each PDK's macro models.

## 5. Step plan (timer flow; Synopsys order per bus_matrix: DC -> STA -> postsyn -> power -> formal last)

| Step | Work | State |
|---|---|---|
| 0 | Common `claude_<proto>_mem_if` SV+VHDL, fv checkers, BFM burst tasks; re-run timer + bus_matrix | done |
| 1 | `IP/system/sram/` tree from timer: setup.sh, cleanup.sh, README, spec, tool skeletons | done |
| 2 | RDL | skipped (D2) |
| 3 | RTL SV + VHDL, all options, 16 tops, behavioral model | done |
| 3b | Macro tiling rework: each `sram_macro[_dp]_<tech>` builds any W x D from primitives with generate (§11) | done |
| 3c | Dual port with different widths and clocks (§12) | done |
| 4 | Directed tests, SV + VHDL x 4 protos x single/dual: rw, byte enables, back2back, March sweep, AHB bursts, errors, power retention/loss/wake, clear, ECC (corr/uncorr/RMW), BIST (incl. fault injection), dual-port conflicts, config sweep incl. small DEPTHs (exercises SAED14 32x8); reference model as checker; backdoor preload/peek tasks. Also, from 3b/3c: tiler sweep (`macro/tb_macro.sv`), different widths and separate clocks on **every** protocol (AHB/AXI pipelining catches the surviving narrow-slice mutant), dual-clock `sram_model`, port-B-during-engine monitor | done |
| 5 | Formal (VC Formal): protocol checkers, `claude_mem_fv` with `INITIATOR_IS_DUT=0` on the core, symbolic-address data integrity with byte merge, power FSM legality, dual-port conflict ordering (incl. A waiting for B's RMW — not hit in smoke). From 3c: `sram_cdc` handshake ("port B never uses the array while an engine runs or pins are on"; the four-phase mutant survived simulation), codeword-lane write-back | done 2026-11-15: 13 jobs x SV/VHDL 26/26 PASS; data/err in ECC + dual-port jobs bounded (user decision), see `verification/formal/vcf/README.md` |
| 6 | UVM (VCS): random R/W + power-mode sequences, `sram_model` scoreboard | done 2026-11-23: 1440/1440, committed 805dd88 (§14) |
| 7 | Regression runner/report | done 2026-11-23 (uncommitted): `regression_sram.py` (§15) |
| 8 | Lint: SpyGlass (csun) / Verilator + VHDL lint on a standard host (needs black-box stubs for the macros). From 3c: SpyGlass CDC on the separate-clock dual port (waive the `claude_sync` first stage); documented deviations: plain `always` (SV) / shared variable (VHDL) in the generic dual-clock RAM | done 2026-11-23 (uncommitted): SpyGlass 20 lint + 4 CDC configs clean (§16) |
| 9 | Firmware: memory tests (March, walking 1s) + power-mode helpers; no register driver | done 2026-11-23 (uncommitted): host tests 124/124, mutants 22/22, cross build not run (no compilers on csun) (§17) |
| 10 | Synthesis: Yosys/Vivado/Quartus; DC x 4 PDKs with macro .db; UPF; PrimeTime with macro libs; post-syn sim using `pdk_sram_models.py` | |
| 11 | Docs, cleanup, tag | |
| 12 | PrimePower: per-mode power (RUN vs LS vs DS vs SD leakage) — the headline result | |

## 6. Decisions (user, 2026-10-15)
- D1 SKY130: install the OpenRAM `sky130_sram_macros` via volare. Done (§7).
- D2 Power control: **side-band ports only. No register block, no RDL.**
- D3 BYTE_EN=0 with partial strobes: **configurable** via `PARTIAL_WR_ERR` (1 = bus error,
  0 = write the full word).
- D4 Access in DEEP_SLEEP / SHUTDOWN: **bus error**. LIGHT_SLEEP auto-wakes with wait states.
- D5 Default synthesized config: **WIDTH=32, DEPTH=1024**, BYTE_EN=1, PWR_GATE=1.
- D6 Buses: **APB4, AHB-Lite, AXI4-Lite, Wishbone B4** (no full AXI4).
- D7 **Option A**: new `claude_<proto>_mem_if` memory adapters; the register bridges are
  untouched.
- D8 FPGA: use the vendor primitive (XPM / altsyncram) when the tool is installed, else
  GENERIC (§8).
- D9 Features 1–5 always present. ECC, BANK_PG, BIST and DUAL_PORT are optional parameters
  (§9).
- D10 SKY130 PDK lives outside /tmp, at the path in a new env var `CLAUDE_SKY130_PDK_PATH`
  exported by each IP's setup.sh (no `$HOME` fallback in Python) (§7).

## 7. SKY130 PDK and SRAM macros
- Location: `/home/users6/pet43490/PDK/sky130A` is a stable symlink to
  `.../PDK/volare/sky130/versions/0fe599b2.../sky130A`. It was moved out of /tmp on
  2026-10-15 after /tmp cleanup wiped the stdcells twice (2026-10-03, 2026-10-14).
- Env var: `CLAUDE_SKY130_PDK_PATH`, set by timer, bus_matrix and sram setup.sh on csun.
  `build_sky130_libs.SKY130_PDK` reads only this variable.
- Re-verified: timer `--dcsky130` gives 737 cells; STA ss +1.39 / tt +5.64 / ff +7.23 ns,
  identical to before.
- Macros in `libs.ref/sky130_sram_macros/`: `sky130_sram_1kbyte_1rw1r_32x256_8`,
  `sky130_sram_2kbyte_1rw1r_32x512_8`, `sky130_sram_1kbyte_1rw1r_8x1024_8`, and the older
  `sram_1rw1r_32_256_8_sky130`.
- volare is `~/.local/bin/volare` on csun.

## 8. FPGA vendor primitives
- XILINX: `xpm_memory_spram` (single port) and `xpm_memory_tdpram` (dual, common clock).
  Byte writes; `sleep` = LS|DS|SD with `WAKEUP_TIME="use_sleep_pin"`.
- ALTERA: `altsyncram` SINGLE_PORT and BIDIR_DUAL_PORT (M10K, Cyclone V). Byte enables;
  `clocken0` = chip select (no true sleep).
- GENERIC: a behavioral leaf written for block-RAM inference.
- In VHDL the vendor components are declared locally, with no `library xpm` / `altera_mf`
  clause, so the files analyze on any host.
- `INIT_FILE` maps to `MEMORY_INIT_FILE` / `init_file` / `$readmemh` (VHDL: textio hread).
- **TODO:** the Step 4/10 scripts must pick XILINX/ALTERA automatically when `vivado` /
  `quartus_sh` is on PATH. Synthesis reports must show BRAM/M10K, not LUTs/FFs.

## 9. Feature set (as implemented)

Always present:
- **`READ_LATENCY`** 1 | 2: an optional output register (s2 stage).
- **Clear engine:** `clr_req_i` / `clr_done_o`, one word per cycle, unselected domains skipped
  a whole domain at a time.
  - Runs automatically after a SHUTDOWN wake (before RUN is acknowledged) and after reset
    when ECC_EN.
  - Bus requests stall while it is pending.
- **Out-of-range address:** bus error.
- **Status:** `pwr_mode_ack_o` (per domain), `busy_o`, `clr_done_o`, and `err_irq_o`
  (registered pulse).
  - *Changed from plan:* there is no `pwr_state_o`; `pwr_mode_ack_o` plays that role.
- **Backdoor tasks** (preload / peek / poke): **still to do**, in Step 4 verification code
  (never RTL).

Optional parameters (default off), each verified in the smoke matrix:
- **`ECC_EN`:** SECDED **extended Hamming** (*changed from plan:* not Hsiao). Partial writes
  become a read-modify-write, written back in the response cycle.
  - Uncorrectable read: bus error. `ecc_corr_o` / `ecc_uncorr_o` are registered pulses.
  - *Changed from plan:* no saturating counters.
  - `ecc_inj_i[0]` / `[1]` flip stored bit 0, or bits 0 and 1, on the next **port-A** write.
- **`BANK_PG`:** one power domain per bank. *Changed from plan:* banks come from the
  `NUM_BANKS` parameter, not from tiling rows. Needs PWR_GATE. Other banks keep working.
- **`BIST_EN`:** March C- on the raw stored words, `bist_start_i` -> `bist_done_o`,
  `bist_fail_o`, `bist_fail_addr_o`.
  - Holds every domain in RUN while running, and leaves the array all-zero.
  - Detects a forced stuck-at bit at the correct word.
- **`DUAL_PORT`:** separate tops `sram_<proto>_dp` (ports `A_*` / `B_*`, each with its own
  clock and reset pins since Step 3c) on two-port macros.
  - Port B may have a different width / depth and clock (§12): `WIDTH_B`, `BYTE_EN_B`,
    `PARTIAL_WR_ERR_B`, `READ_LATENCY_B`, `COMMON_CLK`.
  - **Changed from plan:** with `COMMON_CLK = 1`, same-word conflicts are **serialized A
    then B**, not "A wins". B waits a cycle when either access writes, and a port waits for
    the other port's pending read-modify-write, so no write is dropped.
  - With `COMMON_CLK = 0`, same-word collisions are undefined. `TECH_SAED14` cannot use
    it.
  - SKY130 port B is read-only: writes get a bus error.
  - SAED90 ECC uses 39-bit two-port macros directly.

## 10. Progress log
### Step 0 — shared memory-bus adapters (2026-10-15)
- Spec: `IP/common/design/rtl/mem_bus.md` (mem_req/gnt/we/addr/be/wdata -> rvalid/rdata/err).
  One request is outstanding at a time. wdata is don't-care on reads, relaxed after formal
  showed AHB/AXI legitimately change it during a waiting read.
- RTL (SV + VHDL): `claude_{apb,ahb,axi4l,wb}_mem_if` in IP/common/design/rtl.
  - AHB port has HSIZE, HREADY (in) + HREADYOUT (out), bursts/BUSY.
  - AXI serializes R/W round robin.
- BFM: `tasks_ahb.sv` gains HSIZE and write_sized/read_sized/burst_incr4_{write,read}, behind
  `CLAUDE_BFM_AHB_HSIZE`. It is unset for timer/bus_matrix, so they are unchanged. Timer 16/16
  and bus_matrix 16/16 VCS+Xcelium re-ran PASS after the change.
- Formal: `claude_mem_fv.sv` (INITIATOR_IS_DUT) and `claude_mem_xfer_fv.sv` (WRITES/READS
  params) in IP/common/verification/formal; per-adapter harness+bind in
  IP/common/verification/mem_if/formal. All 8 jobs PASS, no waivers.
  - Formal found two issues during development; both are fixed: the wdata hold rule was too
    strict, and the per-direction AXI checks were vacuous.
- Sim: IP/common/verification/mem_if/tb (SV TB per proto, VHDL DUT mixed-language).
  Random-stall memory model with protocol checks, plus a DATA_W 8/16/64 elaboration and lane
  check. 20/20 PASS; 3/3 planted mutants detected.
- Lint: SpyGlass lint_rtl clean on all 4 SV adapters (fixed: unused PENABLE waiver, AHB
  state_d double-assign).
- Final combined run (`--lint --sim all --formal`): 32/32 PASS.
- NOT done: Icarus/GHDL/Verilator/SymbiYosys (no such tools on csun).
### Step 1 — IP/system/sram skeleton (2026-10-15)
- Tree follows the Claude_IP.md layout, without design/systemrdl (no registers, D2) and with
  design/upf/ added. Empty dirs hold .gitkeep; removed once a dir has content.
- setup.sh is the timer's: CLAUDE_SRAM_PATH, IP_COMMON_PATH, and CLAUDE_SKY130_PDK_PATH on
  csun. Its `_path_prepend` is idempotent (setup.md gate: no duplicate PATH entries).
- cleanup.sh is the timer's, but calls later-step tools only if they exist.
- doc/spec.md was written from the plan; README skeleton added.
- Tool skeletons sim/lint/formal/uvm/regression_sram.py have an env guard and the final CLI,
  and write FAIL + exit 1 until their step. Quality gate (setup.md) all items PASS.
### Step 2 — skipped by design (no register block, D2)
### Step 3 — RTL (2026-10-15)
- 33 SV + 33 VHDL files (twins) plus `design/behavioral/sram_model.sv`. Hierarchy and
  conventions are in §2 (superseded for tiling by §11); decisions are recorded in spec.md as *[Step 3]* and in §9.
- PDK quirks and model fixes: §1.
- Bugs found and fixed during Step 3:
  - BIST/clear deadlock while waiting for power.
  - TB race on ECC pulse counting.
  - ECC reads of uninitialized words → clear-on-reset.
  - Glitchy combinational status pulses → registered.
  - VHDL reserved word `access` → `do_access`.
  - SAED14 32x8 I width.
- Verified with scratch smoke testbenches (VCS; not the Step 4 deliverables):
  - Single-port APB top, SV + VHDL: GENERIC x 7 option sets; SAED90/32/14/SKY130 at default,
    ECC, no-BE and all options. Reference model 0 mismatches.
  - BIST fault injection detected.
  - Dual-port APB top, SV + VHDL: GENERIC (+ECC), SAED90 (+ECC on 39-bit macros), SAED32,
    SAED14, SKY130 (B read-only). Same-word holds exercised (17 / 25 cycles).
  - Xcelium elaborates all 16 tops (8 SV, 8 VHDL).
- Style: no line over 100 columns, no tabs, no trailing spaces in any RTL file.
- README (architecture, parameters, interfaces, power) and spec.md updated.

## 11. Macro tiling rework (Step 3b, 2026-10-17; implemented, see §11.9)

### 11.1 Problem (user review, 2026-10-17)
Each `sram_macro[_dp]_<tech>` drops in **one** vendor cell picked by a size `if`
chain. It `$fatal`s on any MAC_W x MAC_D that is not exactly one catalogue cell,
so it cannot be used as a memory of the configured size. The tiling into rows and
columns is buried in `sram_array`, mixed with banking. The user wants the macro
wrappers themselves to build a memory of the requested width and depth from as
many primitives as needed, with generate statements:
- **Width:** primitives side by side. Example: 16 bits wide = two 8-bit
  primitives in parallel.
- **Depth:** primitives stacked. Example: 2048 deep = two 1024-deep primitives,
  with the upper address bit selecting the bank (row).

### 11.2 Target hierarchy
```
sram_array                    banks only: NUM_BANKS power domains, bank decode + read mux
└── sram_macro / sram_macro_dp        TECH dispatcher; now any W x D
    └── sram_macro[_dp]_<tech>        W x D memory for that tech:
        ├── g_row[r]  (ROWS = D / PRIM_D)   chip select from addr[AW-1:PRIM_AW]
        │   └── g_col[c] (COLS = ceil(W / PRIM_W))  wdata/rdata/wbe slices
        │       └── vendor cell, picked by PRIM_W x PRIM_D (existing size chain)
        └── registered row select -> read mux
```

### 11.3 Wrapper interface (all techs, SP and DP, SV and VHDL)
- Parameters: `W` (any width >= 1, e.g. 39 with ECC), `D` (power of two >= 2),
  `NLANES` (write lanes, divides W), `INIT_FILE` (GENERIC/FPGA only).
  *Changed:* `MAC_W`/`MAC_D` become `W`/`D`, and `wbe_i[MAC_W/8]` becomes
  `lane_we_i[NLANES]`. Byte enables only exist for widths that are a multiple of
  8, so lanes are the general form (ECC words are 1 lane, D3 still holds).
- Ports otherwise unchanged: `clk, cs_i, we_i, addr_i[$clog2(D)], wdata_i[W],
  lane_we_i, ls_i, ds_i, sd_i, rdata_o[W]` (DP: `a_*`, `b_*`, shared sleep pins).
- Timing contract unchanged: rdata valid in the cycle after a read and held until
  the next read of the same wrapper.

### 11.4 Primitive selection (sram_pkg, SV + VHDL twins)
`macro_width/depth[_dp]` are renamed `prim_width/prim_depth[_dp](tech, w, nlanes, d)`
and now take the wrapper's own W x D (not the bank). Rules carried over:
- **PRIM_W:** mask-less SAED cells use 8 when NLANES > 1 or W % 32 != 0, else 32.
  SKY130 uses 32 when W % 32 == 0, else 8. SAED90 DP keeps the native 39.
- **PRIM_D:** the deepest catalogue cell <= D (fewest rows). If D is smaller than
  the smallest cell: one row, top address bits tied to 0.
- **Derived:** `ROWS = max(1, D / PRIM_D)`, `COLS = ceil(W / PRIM_W)`. The top
  column is zero-padded and its unused read bits are dropped.
- **New elaboration checks:** D is a power of two. On mask-less techs, every
  column lies inside one write lane (implicit today). The size chain still
  `$fatal`s if no cell exists, but that is now unreachable for legal W x D.

Worked examples (single port, BYTE_EN=1 unless noted):

| TECH | W x D | PRIM | ROWS x COLS |
|---|---|---|---|
| SAED32 | 16 x 1024 | 1024x8 | 1 x 2 (the user's width example) |
| SAED32 | 8 x 2048 | 1024x8 | 2 x 1 (the user's depth example, addr[10] selects) |
| SAED32 | 32 x 1024 (default) | 1024x8 | 1 x 4 (same as today) |
| SAED32 | 32 x 4096 | 1024x8 | 4 x 4 |
| SAED32 | 32 x 1024, BYTE_EN=0 | 512x32 | 2 x 1 |
| SAED14 | 32 x 1024 | 512x8 | 2 x 4 (same as today) |
| SAED90 | 39 x 256 (ECC) | 256x8 | 1 x 5 (one padded) |
| SKY130 | 32 x 2048 | 32x512 | 4 x 1 |
| SAED90 DP | 32 x 1024 | 128x8 | 8 x 4 |

### 11.5 Per-tech plan
- **SAED90, SAED32, SAED14, SKY130 (SP and DP):** rewrite as tilers (§11.2).
  - The vendor-cell size chain moves inside `g_row/g_col` unchanged. Pin
    polarities, the SAED14 32x8 zero-extend and the SKY130 VERBOSE=0 setting are
    kept as they are.
  - Read mux: `rd_row_q` is updated only on a read (SAED14 drives O=0 after
    non-reads; the others hold). Per port in DP.
  - Sleep pins fan out to every primitive in the wrapper (one wrapper = one bank
    = one power domain).
  - SKY130 DP: port B stays read-only (row decode for B uses `addr1`/`csb1`).
- **GENERIC, XILINX, ALTERA:** keep **one** inferred array / `xpm_memory_*` /
  `altsyncram` of W x D, because these primitives already accept any size and
  the tool cascades block RAMs itself. Hand tiling would block BRAM cascade
  optimizations. Changes are only the W/D/NLANES interface (XPM/altsyncram
  byte-write width = W / NLANES; GENERIC per-lane write loop). See D11.
- **sram_array:** drops rows/columns and keeps banks. One wrapper of
  MW x (DEPTH / NUM_BANKS) per bank, bank select = top index bits, a registered
  bank-read mux, and `lane_we_i` passed straight through (the `lane_of` byte
  mapping moves into the ASIC tilers).
- **Dispatchers** `sram_macro[_dp]`: parameter rename only.

### 11.6 Verification for 3b (before Step 4 resumes)
- **Scratch smoke**, rebuilt on the existing APB SP and DP benches, SV and VHDL,
  VCS. Reference model must show 0 mismatches. Sweep:
  - W in {8, 16, 32, 64} plus ECC (39 / 72).
  - D in {16, 32, 64, 512, 1024, 2048, 4096}.
  - BYTE_EN 0 and 1, NUM_BANKS 1 and 2.
  - Every tech: GENERIC + 4 PDKs, SP and DP.
- **Directed checks:** last word of row r vs first word of row r+1 (row-decode
  aliasing); byte enables that straddle columns; a read in row r followed by a
  write in another row (read mux holds); sleep with more than one row (all
  primitives see LS/DS/SD).
- **Structure check:** count primitive instances in the elaborated hierarchy
  (VCS `-debug_access` / Xcelium `-hier`) and compare with ROWS x COLS from
  §11.4. A small script will print the table so the user can eyeball it.
- Regression: default config still elaborates on Xcelium for all 16 tops.
  Default-config tiling is unchanged (table above), so later DC area should not
  move.
- Mutants: swap row select bits, drop the padded column write, register the
  read mux on every cycle. Each must be caught by the sweep.

### 11.7 Files touched
- **SV + VHDL twins:**
  - `sram_pkg`, `sram_array`, `sram_macro`, `sram_macro_dp`.
  - The 14 tech leaves: `sram_macro[_dp]_{generic,xilinx,altera,saed90,saed32,saed14,sky130}`.
- **Docs:** README §Tiling and hierarchy, spec.md byte-enable/tiling table, and
  this plan's §2 and §9.
- **No new files** unless D11 picks option B.

### 11.8 Decision (user, 2026-10-17)
- **D11 = A.** Tiling lives in each ASIC tech leaf. FPGA/GENERIC stay single
  inferred instances ("let Vivado/Quartus deal with it").
- Options as presented:
- **D11: where the row/column logic lives.**
  - **A (recommended):** inside each ASIC `sram_macro[_dp]_<tech>`, as the user
    described. Each wrapper is a standalone W x D memory for its tech, at the cost
    of about 40 duplicated lines of decode and mux in 8 SV + 8 VHDL files.
  - **B:** one shared tiler in `sram_macro[_dp]`, plus per-tech single-cell
    `sram_prim[_dp]_<tech>` files (the current leaves, renamed). Less
    duplication, but the tech files stay single instances.
  - Also confirm: FPGA/GENERIC stay single inferred instances (§11.5).

### 11.9 Implementation log (2026-10-17)
- **sram_pkg (SV + VHDL):** `macro_*` renamed `prim_width/prim_depth[_dp]`, which
  now take the wrapper's own W x D. Added `tile_rows` and `lane_of`. Removed
  `round_up8` (no longer used). Non-tiled techs return w and d.
- **ASIC wrappers (8 SV + 8 VHDL):** rewritten as tilers. They are generated by
  a scratch script (`gen_leaves.py`, session scratchpad b804bca1) from the same
  cell catalogues and pin quirks as before. The output files are the source of
  truth. Instances are named `u_prim` under `g_row[r].g_col[c].g_<w>x<d>`.
  Elaboration checks: D power of two, NLANES divides W, and a column (SAED) or
  byte (SKY130) does not cross a lane.
- **GENERIC / XILINX / ALTERA (SV + VHDL):** still one inferred memory each,
  now with a W/D/NLANES interface:
  - per-lane write loop;
  - XPM `BYTE_WRITE_WIDTH = W / NLANES`;
  - altsyncram `width_byteena = NLANES`, `byte_size = W / NLANES` (8 with one
    lane).
  XPM and altsyncram are still unelaborated (no Vivado/Quartus on csun).
- **Dispatchers:** `MAC_W/MAC_D/wbe_i` became `W/D/NLANES/lane_we_i`.
- **sram_array:** banks only. One wrapper of MW x DEPTH/NUM_BANKS per bank, the
  top index bits select the bank, and there is a registered bank read mux.
  BIST force paths change: `u_array.g_bank[k].g_sp.u_macro.g_<tech>.u_leaf...`.
- **Verification (scratch, VCS):** `macro/tb_macro.sv` + `run_macro.py` unit-test
  `sram_macro[_dp]` directly. The sweep covers 5 techs x (13 SP + 8 DP) configs:
  - W 8..72 (incl. 39 ECC), D 2..4096, NLANES 1/2/4/8;
  - ascending fill, read-all, 3000 random lane-write/read ops (both ports for
    DP), and LS/DS retention on SAED32 and GENERIC.
  A `bind` counter in the expected vendor cell checks the elaborated primitive
  count against an independent Python copy of the selection rules.
  **SV 105/105 PASS, VHDL 105/105 PASS.**
- **Full-core APB smoke** (`smoke/run_core.py`; the Step 3 benches rebuilt with
  a DEPTH define and the new BIST force path). Matrix: GENERIC + 4 PDKs x
  {default, ECC, no-BE, all} x DEPTH {256, 1024, 4096}, GENERIC extras
  (bank-PG, BIST, RL2, BIST fault), DP {default, ECC} x DEPTH {512, 1024, 4096}.
  **SV 84/84, VHDL 83/83 PASS** (VHDL omits the BIST fault force). Every SP run
  has the reference model at 0 mismatches.
- **Xcelium:** all 16 tops elaborate (8 SV, 8 VHDL).
- **Mutants** (SAED32 SP tiler, run on the saed32 sweep): 4/5 caught.
  - Caught: unregistered read mux, row CS ignores the row, lane off-by-one,
    address shift.
  - Survived: "row register updates on writes too". This mutant is
    equivalent: read data is only defined in the cycle after the read (SAED14
    already zeroes O after non-reads), and the mutant changes the mux only
    after that cycle. Not a test gap.
- **Not done:** lint (Step 8), XPM/altsyncram elaboration (no Vivado/Quartus on
  csun), and synthesis checks that DC infers the same cells (Step 10).

## 12. Asymmetric, dual-clock dual port (Step 3c, 2026-10-17, implemented)

### 12.1 Requirement (user, 2026-10-17)
In the dual-port configuration, ports A and B can have **different widths,
different depths and different clocks**.

### 12.2 Facts checked
- **Separate clocks:** every two-port primitive already has one clock pin per
  port, and each port has its own always block in the models:
  SAED90 `SRAM<w>x<d>` (CE1/CE2), SAED32 `SRAMLP2RW` (CE1/CE2), SAED14
  `SRAM2RW` (CE1/CE2), SKY130 1rw1r (clk0/clk1). Today both pins are tied to
  `clk`.
- **Different widths:** no ASIC primitive supports them (both ports have the
  same width), so they must be built in RTL. XPM `xpm_memory_tdpram` supports
  different widths and `CLOCKING_MODE="independent_clock"` natively.
  altsyncram supports mixed width and dual clock (clock0/clock1), with
  M10K restrictions to confirm on a Quartus host.
- **Core today assumes one clock:** same-word conflicts are serialized A then B
  (§9). The clear engine, BIST and power FSMs stall both ports
  combinationally. One `clk`/`rst_n`, and the tops have one PCLK/PRESETn.

### 12.3 Proposed array organisation (different widths)
- **Same capacity on both ports:** `WIDTH_A x DEPTH_A == WIDTH_B x DEPTH_B`,
  and the ratio `R = WIDE / NARROW` is a power of two. DEPTH_B is derived from
  WIDTH_B (D12).
- **Little-endian packing:** narrow word `j` is bits `[(j % R)*N +: N]` of wide
  word `j / R` (N = narrow width). This is the XPM / altsyncram convention.
- **Physical layout:** R **slices**, each N wide and DEPTH_wide deep. Each slice
  is an ordinary two-port W x D memory, tiled into rows x columns exactly as in
  §11.
  - Wide port: same address to every slice; slice k carries data bits
    `[k*N +: N]`.
  - Narrow port: slice = `addr % R`, slice address = `addr / R`. Its write
    enables only reach that slice, and a registered slice select (in the
    narrow port's clock domain) drives its read mux.
- **Banks:** the top address bits are the same for both ports (`j/R` keeps
  them), so NUM_BANKS and BANK_PG still work.
- **Symmetric case:** R = 1 gives today's structure with no added logic.

### 12.4 Proposed clocking (different clocks)
- **Clocks and resets:** `clk_a`/`rst_a_n` and `clk_b`/`rst_b_n` reach the
  array; each port's row/slice registers run on its own clock. The tops get
  `A_PCLK`/`A_PRESETn` and `B_PCLK`/`B_PRESETn` (and the same for AHB, AXI and
  WB).
- **Side-band control domain:** power, clear, BIST, status, ECC pulses and
  IRQ run on `clk_a` (D15). Port B crosses the boundary through synchronizers
  and four-phase handshakes:
  - **Engine ownership:** clear/BIST raise `own_req` (A to B). B stops
    granting and returns `own_ack` once idle; the engine starts after the
    synced ack. B resumes when `own_req` drops.
  - **Power:** a B request to a domain in LIGHT_SLEEP raises a synced wake
    request. B waits for the synced RUN status. In DEEP_SLEEP / SHUTDOWN, B
    returns a bus error using the synced mode, and its in-flight state must
    drain before the A-side FSM asserts the sleep pins (B-idle handshake).
  - Every crossing uses `claude`-style 2-FF synchronizers (to add to
    IP/common if missing) with a VC/SpyGlass CDC waiver list.
- **Same-word collisions (D13):** the A-then-B serialization cannot work
  across asynchronous clocks.
  - Proposal: parameter `COMMON_CLK`. With 1 (the default, today's behaviour)
    the serialization is kept. With 0, same-word access in overlapping cycles
    is **undefined**, as on any true dual-port RAM: write/write gives an
    undetermined value, and a read during a write returns old or new data.
  - Collisions are flagged by a simulation-only checker; the RTL does not
    detect them.
  - ECC read-modify-write on one port racing a write on the other is also a
    collision.

### 12.5 ECC with different widths (D14)
- **Proposal:** codewords at the narrow granularity. Each N-bit slice word
  carries its own check bits (stored width N + ecc(N) per slice). The narrow
  port encodes and decodes one codeword. The wide port uses R encoders and
  decoders in parallel; correctable/uncorrectable is the OR over the R
  codewords. A narrow write never needs a read-modify-write of the wide word.
- **Cost:** more check bits than one wide codeword (32-bit A with 8-bit B:
  4 x 5 = 20 bits instead of 7).
- **Alternative:** disallow ECC when WIDTH_A != WIDTH_B.

### 12.6 Per-port options
BYTE_EN, PARTIAL_WR_ERR and READ_LATENCY become per port (`*_B` parameters
default to the A value). Out-of-range checks use each port's own depth. SKY130
port B stays read-only.

### 12.7 Work list
1. sram_pkg: B-side derived widths, ratio, and slice/ECC sizing (SV + VHDL).
2. `sram_macro_dp_<tech>`: separate clocks, plus the R-slice wrapper (or the
   slice loop in `sram_array`; to decide during implementation, keeping
   leaves per D11). Two-clock ports on the leaves.
3. GENERIC DP: two always blocks, one per clock (dual-clock inference
   template). XPM: `independent_clock` with asymmetric widths. altsyncram:
   width_a/width_b, clock0/clock1.
4. sram_core / sram_port: B on clk_b; CDC block (`sram_cdc`); handshakes for
   engine ownership, wake and idle; COMMON_CLK serialization kept.
5. The 8 `_dp` tops: per-port clocks/resets and B widths. The four
   `claude_<proto>_mem_if` adapters are already width-generic; B uses its own
   instance.
6. `sram_model`: dual-clock, per-port widths, collision-aware.
7. Verification: the tiler unit test with two unrelated clocks (e.g. 20 ns /
   27 ns; SKY130 needs > 8 ns on each) and R in {1, 2, 4}, both wider sides.
   Core smoke with async clocks covering engines, wake and errors from B. CDC
   lint. Formal of the handshakes in Step 5.
8. Docs: README, spec, and this plan's §2 and §9 (the "A then B" text becomes
   COMMON_CLK-only).

### 12.8 Decisions (user, 2026-10-17): all as recommended
- **D12** equal capacity, power-of-two ratio. **D13** COMMON_CLK parameter.
- **D14** narrow-granularity ECC codewords. **D15** side-band on clk_a.
- Options as presented:
- **D12:** equal capacity with power-of-two ratio (recommended), or different
  capacities?
- **D13:** collision policy with independent clocks (COMMON_CLK parameter,
  recommended).
- **D14:** ECC with different widths: narrow-granularity codewords
  (recommended), or not allowed.
- **D15:** side-band control on clk_a with CDC to B (recommended), or a
  separate control clock.

### 12.9 Implementation log (2026-10-17)
- **New finding: SAED14 `SRAM2RW` is not per-port clocked.** CE1 clocks both
  ports' writes and CE2 both ports' reads; liberty arcs and the model agree.
  `TECH_SAED14` therefore needs `COMMON_CLK = 1`, and `sram_core` stops
  elaboration otherwise. The leaf ties CE1 = CE2 = a_clk. SAED90, SAED32 and
  SKY130 liberty/models are per port (CE1/CE2, clk0/clk1).
- **No clock muxing or derived clocks in RTL.** Port B always runs on
  clk_b / B_<clock>. `COMMON_CLK = 1` is a contract that both clock pins are
  driven by the same clock. Reason: in VHDL, `b_clk <= clk` adds a delta
  cycle, which races flops on the copy against flops on the original. A
  clock mux is also bad for synthesis and STA.
- **IP/common, new:** `claude_sync` (N-flop level synchronizer) and
  `claude_pulse_sync` (toggle pulse synchronizer), SV + VHDL.
- **sram_pkg:** `ecc_cw`, `stored_width`, `stored_lanes`. The VHDL
  `mem_width` and `num_lanes` are removed.
- **sram_port:** generic `CW`; one SECDED encoder/decoder per codeword, one
  write lane per codeword. A whole-codeword write needs no read-modify-write,
  and a read-modify-write only writes back the strobed codewords.
- **sram_cdc (new):** per-domain four-phase allow/hold handshake (allow only
  changes when allow == hold; quiet = !allow & !hold). Also crosses err
  (A to B), wake/busy (B to A) and three pulses. Every crossing is registered
  at its source.
- **sram_core:** `WIDTH_B`, `BYTE_EN_B`, `PARTIAL_WR_ERR_B`,
  `READ_LATENCY_B`, `COMMON_CLK`; `clk_b` / `rst_b_n`.
  - COMMON_CLK: today's serialization, with indices compared at wide-word
    granularity.
  - Separate clocks: `dom_want` (RUN, staying RUN, no engine pending); B's
    wake is masked by `dom_wakeable`; domain busy / engine idle wait for
    `b_quiet`.
- **sram_array:** R slices per bank, wide port to all slices, narrow port to
  one (registered slice select on its own clock), lanes expanded per slice;
  the bank/slice read registers are per port clock.
- **DP leaves:** `a_clk` / `b_clk`.
  - GENERIC: two clocked processes on a shared array (SV plain `always`,
    VHDL shared variable; both documented deviations).
  - XPM: `independent_clock`. altsyncram: clock1 / clocken1. Neither is
    elaborated yet (no Vivado/Quartus on csun).
- **Tops (8 DP, SV + VHDL):** regenerated with the updated
  `gen/gen_tops_{sv,vhd}.py` (session scratchpad b804bca1). Clocks
  `A_<clk>/A_<rst>/B_<clk>/B_<rst>`, the B bus is `WIDTH_B` wide, and there
  are new parameters. The SP tops only tie `clk_b`/`rst_b_n`.
- **Verification (scratch, VCS):**
  - Tiler sweep: plus 16 dual-clock configs (A 20 ns / B 27 ns, disjoint
    halves), giving **SV 121/121, VHDL 121/121**.
  - Core matrix, plus `smoke/tb_dp2.sv`:
    - widths 32/8, 8/32, 32/32, 64/16, 16/64, 32/16, 16/32;
    - async and sync; ECC; no byte enables on A; BIST.
    - Sequence: fills/cross reads, then 3000 concurrent ops on interleaved
      byte ownership (no lost updates, codeword-lane write-back), then
      LS/DS/SD and clear driven from A while B accesses, then ECC pulses
      from B crossing to clk_a, then BIST while B reads.
    - Results: **SV 122/122, VHDL 121/121** (38 dp2 runs each, 28 async).
- **tb_dp2 strengthened after weak mutant results (2/6 at first):**
  - Hot-word phase: both ports on one wide word, 2500 ops each.
  - Port-B writes during a clear, checked against `clr_done` timing.
  - White-box monitor (SV DUT): port B never selects the array while a
    clear/BIST pass runs or sleep pins are on.
  - dp2 rerun: **SV 38/38, VHDL 38/38**.
- **Mutants (`mut3c/run_mut3c.sh`, GENERIC dp2): stable 4/6 over 3 runs.**
  - Caught: RMW writes back all codewords, CDC quiet ignores hold, slice
    order reversed, want ignores engines.
  - Survive:
    - (a) No four-phase rule in `sram_cdc`: needs a want pulse shorter than
      the sync round trip. **Step 5 formal target:** "B never accesses the
      array while an engine runs or pins are on".
    - (b) Narrow-port read mux on the live slice select: equivalent under
      APB (address held through the response). **Step 4:** DP benches on
      AHB/AXI, where the next address can arrive in the response cycle.
- **Xcelium:** all 16 tops elaborate (SV + VHDL).
- **Not done:**
  - CDC lint (SpyGlass CDC, Step 8).
  - XPM / altsyncram dual clock and mixed width: unelaborated (no
    Vivado/Quartus on csun).
  - `sram_model` is still single-clock, same width; DP checking is
    tb_dp2's own scoreboard.

## 13. Step 4 — directed tests, SV AHB system bench first (2026-10-17)

### 13.1 Request (user, 2026-10-17)
Start Step 4. Reach the memories through the **bus_matrix IP** (repair it as needed).
Instantiate several SRAMs of different widths and depths; cover at least **8, 16, 24, 32
and 64 bits**. Show the ECC, power and BIST side-band working; inject and detect single-
and double-bit errors. Dual port: different settings on A and B. Demonstrate pipelines,
RMW, aligned and unaligned access, and bursts. **SystemVerilog + AHB first** as the
model; the other protocols and VHDL follow it.

### 13.2 Findings before starting
- **bus_matrix AHB drops HSIZE.** The target adapter ignores it, and the initiator has
  no HSIZE output, so a slave behind the matrix only sees HWSTRB. That is wrong for
  `claude_ahb_mem_if`: its byte lanes come from HSIZE/HADDR (a 64-bit slave tied to word
  size would only enable 4 lanes), and classic AHB-Lite slaves without HWSTRB need HSIZE.
  **Repair:** the target turns HSIZE/HADDR into the transfer's lane mask (`core_be` =
  mask, ANDed with HWSTRB on writes). The initiator rebuilds HSIZE from `core_be`: a
  naturally aligned block of 2^k lanes gives k; a full or sparse mask gives the bus
  size. The protocol-neutral core is untouched. New ports `M_HSIZE` / `S_HSIZE`.
- bus_matrix core, arbiter, decoder and AHB adapters are DATA_W-generic (8/16/24/64
  work); the README's "DATA_W = 32 only" is stale.
- The matrix runs every beat as a single transfer (one outstanding beat per master,
  one idle arbitration cycle per slave). Bursts work, but the SRAM's zero-gap AHB
  pipelining is only visible with a master connected straight to an SRAM, so the bench
  has one such instance.
- **24-bit words:** `sram_port` decodes the word index from `addr[OffW +: IdxW]` with
  `OffW = $clog2(WIDTH/8)`, so the word stride is the next power of two (4 bytes for
  24-bit), not `WIDTH/8` as spec.md says. The RTL is right (the AHB size and address
  rules need power-of-two strides); **spec.md and README are fixed**.

### 13.3 Bench architecture (`verification/testbench/tb_sram_ahb.sv`)
Five `bus_matrix_ahb` instances, one per data width, each with a 64 KB window per slave
(`S_MASK = 0xFFFF_0000`; the SRAM sees `HADDR[15:0]`, so addresses past the SRAM but in
the window test the SRAM's own range error, and unmapped addresses test the matrix's):

| Matrix | Clock | Masters | Slaves |
|---|---|---|---|
| X32 | clk_a | CPU + DMA (round robin) | s32 (32x1024 default) · s32e (32x512 ECC, BIST, BANK_PG x2, RL2) · dp0.A (32-bit, ECC, async) |
| X8 | clk_b | 1 | s8 (8x2048 RL2) · dp0.B (8-bit, own clock) |
| X16 | clk_a | 1 | s16 (16x4096 BYTE_EN=0, partial = error) · s16w (16x64 BYTE_EN=0, partial = full write) · dp1.A (16-bit, BIST) |
| X24 | clk_a | 1 | s24 (24x256 ECC) · s24b (24x128 BANK_PG x4) |
| X64 | clk_a | 1 | s64 (64x512 ECC, RL2, BIST) · dp1.B (64-bit, RL2, common clock) |
| none | clk_a | 1 | s32p (32x256): direct, zero-gap AHB pipelining |

dp0: 32/8, COMMON_CLK = 0 (8-bit ECC codewords). dp1: 16/64, COMMON_CLK = 1, B with
RL2. On SKY130 port B is read-only (the bench expects errors); on SAED14 dp0 uses
COMMON_CLK = 1. The same bench runs with `+define+TECH=<n>` on GENERIC and every PDK.

Files:
- `sram_tb_ahb_master.sv`: a DATA_W-parameterized AHB master BFM with single sized
  transfers, pipelined INCR/WRAP/INCRx bursts of any length, optional BUSY cycles, and
  per-beat responses.
- `sram_tb_pkg.sv`: slave table (master, base, width, depth, options), byte-level
  shadow memory shared by both ports of a dual port, address→storage mapping (power-of-
  two strides, little-endian narrow/wide packing).
- `tests/test_*.sv`: included in the bench, timer style. Each test loops over the slave
  table, so every configuration runs every test that applies to it.
- Checkers: every read is compared against the shadow at the master. `sram_model`
  (extended to dual port and two clocks) watches every SRAM's memory bus as a second,
  independent checker; its mismatch count must be 0.
- Backdoor peek/poke (GENERIC only, hierarchical into the leaf arrays) for preload and
  for flipping arbitrary stored bits (data and check bits).

### 13.4 Tests
| Test | Covers |
|---|---|
| test_reset | every SRAM answers after reset; ECC arrays read zero |
| test_params | first/last/primitive-row boundary words, address walking 1s, full-array sweep on small arrays; range error (SRAM) and decode error (matrix) |
| test_access | byte/half/word/dword at every offset (aligned and sub-word unaligned), sparse HWSTRB, 24-bit lanes, BYTE_EN = 0 error vs full write |
| test_burst | INCR4/8/16, WRAP4/8/16, INCR undefined length, BUSY cycles, reads and writes, through the matrix and direct |
| test_pipeline | READ_LATENCY 1 vs 2 cycle counts, back-to-back write→read of one word, zero-gap direct bursts |
| test_contention | CPU and DMA on one SRAM and on different SRAMs at once |
| test_ecc | ecc_inj 1-bit (corrected, `ecc_corr_o`) and 2-bit (HRESP ERROR, `ecc_uncorr_o`, `err_irq_o`); rewrite heals; RMW on clean, single-error and double-error words; backdoor flips of every stored bit position (GENERIC) |
| test_power | LS auto-wake with wait states, DS → error then data kept, SD → data lost and auto-clear, per-bank modes with the other bank working, `busy_o`, `pwr_mode_ack_o` sequencing; clear engine |
| test_bist | BIST pass on every BIST instance, contents afterwards; stuck-at fault → `bist_fail_o` and the failing address |
| test_dp | A writes / B reads and back with different widths (little-endian), separate clocks with both ports busy on different words, common-clock same-word order (A then B), B side-band effects (power error, LS wake from B), ECC via the narrow port, SKY130 read-only B |

### 13.5 Runner
`verification/tools/sim_sram.py` (replacing the Step 1 skeleton): `--sim vcs|xcelium
--proto ahb --lang sv --tech generic|saed90|saed32|saed14|sky130|all`. It writes
`verification/work/results.log`. Other protocols and VHDL are added after the AHB SV
bench is reviewed.

### 13.6 Work list
1. bus_matrix AHB HSIZE repair (SV + VHDL), its tb drives HSIZE, re-run its SV/VHDL sims
   (VCS + Xcelium) and the AHB VC Formal proofs; note that the synthesis/STA/power reports
   predate the change.
2. `sram_model`: dual port, two clocks, WIDTH_B, power-of-two strides.
3. BFM, package, bench, tests; GENERIC first, then the 4 PDKs.
4. sim_sram.py; README / spec (24-bit stride, simulation results); plan §0 / §5.

### 13.7 Progress log (2026-10-17 / 18)
Paused and resumed via `.agents/handoff.md`, which holds the full state.
- **bus_matrix AHB HSIZE repair** (SV): `M_HSIZE` / `S_HSIZE`; the initiator rebuilds HSIZE
  from the lanes and the address offset. A bench-found bug in that rebuild is fixed. The VHDL
  mirror and re-verification are still to do.
- **SRAM RTL fix:** an all-zero-strobe write to an 8-bit SRAM wrote the word (sram_port
  lane enables, SV + VHDL).
- **sram_model:** dual port, two clocks, per-codeword faults, `set_fault()`.
- **Bench:**
  - `tb_sram_{ahb,apb,axi4l,wb}.sv` plus the shared `sram_tb_body.svh`;
  - BFMs share `sram_tb_master_common.svh`;
  - 12 SRAMs (widths 8/16/24/32/64, 2 dual ports) behind 5 bus matrices, plus 2 attached
    directly.
  - Tests done: reset, params, access, burst, pipeline, contention, ecc. Stubs: power, clear,
    bist, dp.
- **Backdoor:** user chose the DPI/VPI helper (`IP/common/verification/dpi/claude_backdoor.c`)
  because VCS rejects `$deposit` on `always_ff` variables.
- **`sim_sram.py`** implemented (user RULE: tools in the same step):
  - VCS + Xcelium, `--proto`, `--tech`, `--test`, `--waves`, `--jobs`;
  - `--coverage` (VCS, urg `-lca -flex_merge modules`).
- **Results:** `--sim all --proto all --tech all`: **40/40 PASS**.
- **Coverage baseline:** total 66.5 (line 78.5, cond 69.4, toggle 82.0, FSM 25.0, branch 77.7).
  Weakest: sram_pwr_ctrl 22, sram_bist 25, sram_core 56, sram_clr 58, sram_cdc 79,
  claude_axi4l_mem_if 81 (FSM 40, single-outstanding BFM). No targets agreed yet.
- The coverage flow and its issues are documented for every agent in `Claude_IP.md` (Code
  Coverage), `directed_tests.md` (§5b) and `reference_vcs_tools.md`.

#### 13.7.1 Coverage push (2026-10-18, user target: 90% per component, each tech and bus)
- **New tests:**
  - test_power, test_clear, test_bist (stuck-at fault via force at two addresses), test_dp
    (width packing, concurrency, same-word races, port B under the side-band, clear, ECC RMW from
    B);
  - test_reset_busy (reset during BIST / clears / stalled reads / power transitions, then clear
    and check);
  - every instance gets a power cycle and a clear;
  - non-ECC / non-BIST instances check that `ecc_inj_i` / `bist_start_i` are ignored;
  - read-only ports run walks and range errors.
- **New bench instances:**
  - dp2: 32/32 ECC, common clock, BANK_PG x2; on X32 with A on the CPU and B on the DMA;
  - dp3: deep 8-bit dual port on X8, so the two-port leaves get several primitive rows;
  - BIST on dp0;
  - s16w now `PWR_GATE = 0`.
- **Runner:** `-cm_noconst -cm_seqnoconst`; per-run reports (`coverage/per_run.txt`).
- **Result:** 40/40 PASS; every module of every bus x technology run >= 92.95; run totals
  94.3-95.6.
- **Bench and expectation fixes found on the way** (no RTL bugs):
  - `sram_clr` deliberately merges a request that arrives during a pass;
  - a port-B read on its own clock may complete before a clear (CDC handshake latency);
  - pulses from an async port B merge in `claude_pulse_sync`;
  - RL2 also delays write responses.
- **Not covered:** XILINX/ALTERA leaves (no vendor simulation libraries on csun). Xcelium runs
  are functional only.
- 2026-10-18: README Simulation Results written (bench, tests, 40-run matrix, per-run and merged
  coverage tables, bugs found). spec.md corrected: a 24-bit word has a 4-byte stride, READ_LATENCY
  also delays write responses, async port-B pulses can merge. Xcelium coverage: collection works
  (`-coverage all -covfile`) but csun.edu has no IMC to report it.
- 2026-10-18: **VHDL top-levels verified** with the same SV bench (mixed language), all 4 buses x
  5 techs x VCS/Xcelium: 80/80 PASS with SV. VHDL coverage >= 93.00 per module per run (VCS
  toggle constants mapped from the SV twin). Mixed-language tool issues and handling: see
  `.agents/Claude_IP.md` "VHDL DUTs" and README Simulation Results. bus_matrix VHDL HSIZE mirror
  done; its formal harness (M_HSIZE) still open.
- 2026-11-07: Step 4 follow-ups. bus_matrix AHB formal harness has HSIZE (found and fixed an
  unaligned-HADDR bug in `bus_matrix_ahb_ini`, SV + VHDL); bus_matrix AHB DC/PT/postsyn/power
  re-run. AXI4-Lite bench master gained a pipelined mode; `test_pipeline` shows R/W overlap
  (66 vs 128 cycles for 16w+16r at RL1). Details: `.agents/handoff.md`. Step 4 closed; next
  Step 5.
- 2026-11-13: **Verilator on the standard host (salvage)**, SV tops, GENERIC: 4/4 PASS
  (`sim_sram.py --sim verilator --proto all`), comparison counts equal to VCS/Xcelium
  (117,663 / 117,492 / 118,360 / 117,492). Bench: `TB_DRV` 1 ns drive skew
  (`sram_tb_drv.svh`), `sram_model` known-bit mask (two-state), `TB_NO_BACKDOOR` hook,
  `sram_tb.vlt` (public leaf arrays). Backdoor C: C linkage, `TOP.` retry, trailing `[N]`
  via `vpi_handle_by_index`. **RTL (SV only):** `sram_ecc_enc`/`sram_ecc_dec` take
  elaboration-time position tables (O(K) constant functions; generate + reduction XOR)
  instead of calling `ecc_data_pos()` per bit in `always_comb` - Verilator evaluated it at
  run time (ECC ~3000x slower) and `--unroll-count 2048` ran it out of memory (> 10 GB,
  OOM-killed). Checked: positions equal `ecc_data_pos` for j = 0..1012; SECDED (clean /
  every single corrected / every double flagged / zero codeword) 0 errors for K = 1..120
  (Icarus). Runner: 8 GB `systemd-run` MemoryMax scope (`SRAM_VERILATOR_MEM`), 4 g++ jobs,
  Verilator runs serial. Peak: Verilator 0.9-1.9 GB alloced; AXI4-Lite build ~29 min.
  To do on csun: VCS/Xcelium regression + coverage, SpyGlass, DC for the ECC RTL edit and
  the backdoor change.
- 2026-11-15: **Step 5 formal done** (VC Formal, `formal_sram.py`): 13 jobs x SV/VHDL, 26/26
  PASS. Full proofs except a_data/b_data (+ a_err_rule/b_err_rule in core_opts and
  dp_sync_wide_b, port-A t_gnt_bounded in core_opts) in the ECC and dual-port jobs: no CEX,
  depth 14-37 (t_gnt 172-180), waived as inconclusive per user decision. RTL fixes (SV + VHDL):
  sram_clr `init_q` (clear-on-reset could leave a domain uninitialised), sram_core `a_yield`
  (port-B starvation by port-A RMW); VHDL sram_ecc_enc/dec position tables. Shared driver:
  report row regex (depths / inconclusive waivers), job-scoped waivers, `assume_proven`.
  Findings 1-10 in the formal README. To do on csun after the RTL edits: VCS/Xcelium
  regression + coverage, SpyGlass, DC (sram_clr, sram_core, VHDL ECC, SV ECC of 11-13).

## 14. Step 6 — UVM (planned 2026-11-21)

### 14.1 Decisions (user, 2026-11-21: all as recommended)
- **D-U1 DUT configs:** three presets, one DUT per run, `--cfg`:
  `base` = 32x1024 defaults (single port); `full` = 32x1024 ECC + BANK_PG (2 banks) + BIST,
  READ_LATENCY 2; `dp` = dual port A 32 / B 8 (equal capacity), COMMON_CLK 0 (A 10 ns, B 13.7 ns;
  SAED14: COMMON_CLK 1, one clock), SKY130 port B read-only. These are the configs DC/PT/power use.
- **D-U2 scoreboard:** UVM class predictor at the protocol bus (data, errors, power/clear/BIST/ECC
  effects) **and** the existing `sram_model` on the memory bus as a second, independent checker
  (its `n_mismatch` reported through UVM at the end).
- **D-U3 matrix:** VCS + Xcelium, SV + VHDL tops (mixed language), 5 techs, 4 protocols, 3 cfgs.
  `uvm_sram.py` runs any combination; the default regression runs all of them, `--jobs <= 3`.
- **D-U4 coverage:** functional covergroups at 100% (bins excluded per cfg, not per run), plus the
  existing 90%-per-module VCS code-coverage target, both in the README.

### 14.2 Bench (`verification/tasks/uvm/`, bus_matrix layout)
- `tb_sram_uvm.sv`: clocks, resets, one DUT chosen by defines (`SRAM_PROTO_*`, `SRAM_CFG_*`,
  `TECH`, `VHDL_DUT`), one SV interface per bus port (`sram_<proto>_if`, data fixed 64 bits,
  low bits used), `sram_sb_if` for the side band, `sram_model` bound to the memory bus,
  BIST fault force (as in Step 4).
- `agents/bus/`: one protocol-neutral `sram_bus_item` (port, we, addr, size, strb, data, AHB
  burst kind/beats/BUSY, idle cycles, response) and four drivers/monitors (APB, AHB incl. INCR/WRAP
  bursts and BUSY, AXI4-Lite pipelined with random BREADY/RREADY and the same-word hazard rule,
  WB classic). The agent picks the pair from `sram_uvm_cfg.proto`. Monitors emit one item per beat
  with start/end time.
- `agents/sb/`: side-band driver (power mode per domain, clr_req, ecc_inj, bist_start, fault
  knob) and monitor (acks, done/irq/ecc pulses, busy).
- `env/`: `sram_scoreboard` (byte shadow per port-normalised storage byte; power error from the
  requested mode; SD -> unknown, wake from SD -> zero; clear / BIST -> zero; ECC fault state per
  codeword; err_irq / ecc pulse checks on single-clock cfgs; overlap of a transfer with a
  contents-changing side-band event = ambiguous, counted, not compared), `sram_coverage`,
  virtual sequencer.
- `sequences/`: random R/W (sizes, strobes, OOR, back-to-back, bursts), power walks (random
  mode per domain with traffic), clear, ECC inject (port A locked), BIST (+ fault), dual-port
  epochs (address space split between ports per epoch, so separate clocks never touch the same
  word at once; ownership swaps at a barrier), stress (all at once).
- `tests/`: `sram_smoke_test`, `sram_random_test`, `sram_power_test`, `sram_clear_test`,
  `sram_ecc_test`, `sram_bist_test`, `sram_dp_test`, `sram_stress_test` (cfg-gated: a test whose
  feature is absent reports SKIP).
- Mutation check per the template: scratch DUT copies (drop an error response, leak an address
  bit, skip SD content loss) must make the tests fail.

### 14.3 Runner `verification/tools/uvm_sram.py`
`--sim vcs|xcelium|all --proto .. --lang sv|vhdl|all --tech .. --cfg base|full|dp|all
--test <name>|all --seed N --seeds K --coverage --waves --jobs N` (safe_jobs cap). One compile per
(sim, proto, lang, tech, cfg), every test/seed from it. File lists, defines, macro models and
coverage hier from `sim_sram.py` (imported, not copied). Results:
`verification/work/uvm/<sim>/<proto>_<lang>_<tech>_<cfg>/<test>_s<seed>.log`, summary
`verification/work/uvm/results.log` (first line PASS/FAIL), functional coverage from urg
(VCS) per run and merged.

### 14.4 Log
- 2026-11-21 **repo hit by /tmp aging**: systemd-tmpfiles (`q /tmp 10d`) had deleted 186
  tracked, unmodified files (sram tb/tests, most of the timer, LICENSE, README); restored from
  HEAD (`git ls-files -d | xargs git checkout HEAD --`). Untracked/ignored outputs older than 10
  days may be gone. Recommend moving the repo out of /tmp.
- 2026-11-21 **csun re-run of Step 4 after the Step 5 RTL edits** (first full run since 11-07):
  80/80 FAIL at first. (1) Xcelium could not parse the VHDL: `COVER` (Step 5 position tables in
  `sram_ecc_enc/dec.vhd`) is a PSL keyword in VHDL-2008 -> `COVER_C`; `and idx_q(..)` on
  `unsigned` in `sram_clr.vhd` (Xcelium numeric_std has no unsigned reduction) -> on
  `std_ulogic_vector(..)`. No functional change. (2) `test_clear` "s24b busy_o during the pass":
  the Step 5 LS-thrash fix keeps the LS domain awake, so a pass that skips DS/SD domains is
  shorter than DEPTH; the check is now ">= words of the cleared domains". (3) `test_reset_busy`
  R3: with ECC the reset clear skips a DS domain and (Step 5 `init_q`) clears it once it may
  wake, so busy_o is high right after the RUN ack; the test now waits for idle and reads the
  domain (zero, no ECC error). After (1)-(3): **80/80 PASS** (VCS + Xcelium, SV + VHDL, 5 techs).
  Coverage regression found: `sram_ecc_dec` (SV) scores 75.7 in the PDK runs (cond 53 %), 91.4 on
  GENERIC: the Verilator-salvage rewrite (11-13) has one condition `parity && syndrome == POS[j]`
  per data bit, and only GENERIC (backdoor flips) makes single errors beyond bits 0/1. Open
  (needs a user decision; see handoff).
- 2026-11-21 **Step 6 UVM built** (`verification/tasks/uvm/`, `uvm_sram.py`, `uvm_mutants.py`):
  bench per §14.2; one interface type for all four protocols; scoreboard sorts monitor input by
  time (side band first); `sram_model` gained `B_MODE_GUARD` (port B power error either way near
  a mode change, separate clocks; default 0 = old behaviour) and `set_stuck()` (read-path stuck
  bit for the ECC sweep; inert unless called). Read-path fault knob generalised (any data bit,
  either value) for single- and double-error sweeps over every data position. Mutation check:
  9/9 mutants killed (`work/uvm/mutants/results.log`).

- 2026-11-23 full matrix 1352/1440 -> bench fixes (AXI irq by `t_rsp`, `sram_model` COMMON_CLK,
  WB stray STB) -> **1440/1440**, Step 4 80/80. Committed by the user (805dd88). Step 6 done.

## 15. Step 7 — regression runner (2026-11-23)
`verification/tools/regression_sram.py` replaces the Step 1 skeleton (wrapper
`verification/regression/run_regression.sh`). csun.edu: sim (VCS+Xcelium, coverage), UVM full
matrix (coverage), mutants, formal, lint; standard host: Verilator sim + lint. `--collect` reports
on existing results; `--skip-<step>`; `--jobs` (default 3). Entries: per directed test (960), per
UVM run (1440), per mutant, per formal job, lint, coverage targets (per directed run / UVM build
>= 90, functional 100 per config). Missing expected results = FAIL; report lists source
timestamps. Outputs `verification/regression/report.md` (tracked, like the timer's) and
`work/regression_results.log`. Checked: `--collect` 2598/2599 (lint skeleton FAIL, expected);
fed the 2026-11-21 failing UVM results -> 88 FAIL; a flipped test line and missing runs -> FAIL.
Not done: a full (non-collect) run — ~4-5 h; the sub-runners were all run individually this
week (sim/UVM 2026-11-23, mutants 11-21, formal 11-15).

## 16. Step 8 — lint (2026-11-23)
User decisions: lint every top with **all options on** (not the defaults: unused-option findings only);
waivers as **RTL pragmas** + `waivers.md`.
- `lint_sram.py`: csun = SpyGlass `lint/lint_rtl` on 20 configs (8 tops GENERIC all options; apb sp/dp on
  SAED90/32/14, SKY130, XILINX, ALTERA) + `cdc/cdc_verify_struct` on the 4 dp tops, COMMON_CLK 0 (SGDC
  generated: clocks A/B, sync resets). One dir per config (`verification/lint/spyglass/<cfg>/`, .prj/.sgdc
  tracked) so 3 run in parallel (`safe_jobs`). Vendor cells black-boxed: FPGA stubs hand-written
  (`verification/lint/stubs/`), PDK stubs generated from our wrappers' instantiations + `PrimW/PrimD`
  branches into `work/lint_stubs/` (no vendor content). Standard host: Verilator (-f verilator.flags, -G)
  + GHDL — written, **not run** (expect Verilator UNUSEDSIGNAL pragmas for single-port port-B nets).
- First run: 11-57 findings per config. Fixed: dead `stored_overall` in `sram_ecc_dec.sv` (SV only).
  Waived (65 pragma blocks, `waivers.md` W1-W6): single-port port B, config-only signals (dom_want, b_idle,
  a_rd_slice_q, clr_busy read by formal), uniform leaf power pins, vendor outputs, INIT_FILE string,
  $readmemh initial, dual-clock RAM W415, sram_clr W415a, CDC convergence of independent handshake bits
  (dp_async formal), AHB 8-bit port dp_mask_q reset check.
- Final: 24/24 PASS (~6 min). Directed sims 8/8 (4 buses SV GENERIC, VCS+Xcelium) PASS after the RTL
  edits, identical counts. Gate: injected unused signal -> FAIL rc 1. Regression --collect 2599/2599.
- SpyGlass tips: `set_option param {top.P=V ...}` works; report path uses the project name
  (`vcst_rtdb/spyglass/<prj>/<top>/<goal>/...`); CDC needs `reset ... -sync` (without it every
  crossing becomes Ac_unsync02); Setup_clockreset01 'Resets' fires with sync-only resets.
- 2026-11-23 20:4x: CDC filter tightened: only the reviewed info rules (`_CDC_INFO_RULES`) are
  dropped (was every CDC info row); waivers.md "CDC report filter". Re-run 24/24 PASS, same counts.

## 17. Step 9 — firmware (2026-11-23)
User decisions: side band through **integrator hooks** (`sram_hooks_t` callbacks; no address map,
D2 holds); verification = **host unit tests on csun + timer-style cross build** on a standard host.
- `firmware/include/sram.h`, `src/sram_memtest.c` (addr bus, walking 1s/0s, address-in-address,
  March C- with background arg, byte lanes, `sram_test_all`), `src/sram_sideband.c` (set/get mode,
  set_mode_all in parallel, domain_range, wait_idle, clear, BIST, ECC inject), `src/sram_access.h`
  (8/16/32-bit accessors; common platform.h has only 32-bit, left untouched), CMakeLists.txt +
  build.sh (from the timer, libsram.a), `examples/sram_example.c` (one assumed sysctl register).
- Hardware facts used: clear engine skips DS/SD domains -> `sram_clear` refuses unless all RUN/LS;
  `ecc_inj_i` re-arms every cycle it is high -> hook is a pulse; busy_o covers pending clear and BIST
  from the cycle after the pulse -> done = busy low (pulse hooks must return after the pulse reached
  the IP); sleep-to-sleep goes through RUN; SD wake acks RUN only after the zeroing pass.
- `firmware/test/`: fault model (stuck, transition, addr stuck/short, decoder multi-access, coupling
  rise/fall, NPSF, bridge, lane full/swap/half-low, last-word-only) + fake side band (delays in hook
  calls). `verification/tools/fw_sram.py`: host / mutants / compile / cross -> `verification/firmware/
  fw_results.log`; regression step `firmware` (collect 2749/2749).
- First mutation run: 9/22 mutants survived (no fault exercised addr-bus phases, walking 0s, bit 31,
  M5, complement pass, halfword, last word, checkerboard in test_all) -> new faults + checks; one
  mutant (`lanes_no_halfword`) was equivalent (later RD16 checks cover it), replaced by
  `lanes_no_upper_half`. Final: host 124/124, mutants 22/22, compile 3/3, cross SKIP x2.
- Open: cross build + sizes (csun `/tmp/pet43490/CrossCompilers` deleted by /tmp aging; reinstall
  outside /tmp or run on a standard host); ASan/UBSan (csun gcc 11.5 lacks libasan/libubsan);
  CMakeLists never configured yet.

## 18. Step 10 — synthesis (started 2026-11-24)

### 18.1 Decisions (user, 2026-11-24)
- DC matrix: **every config on every bus**: base / opts / dp x 4 buses x SV + VHDL = 24 netlists
  per PDK, 96 DC runs. opts = ECC_EN, BANK_PG (2 banks), BIST_EN, READ_LATENCY 2 (lint OPTS);
  dp = opts + WIDTH_B 8, COMMON_CLK 0 (SAED14: COMMON_CLK 1, its SRAM2RW needs it).
- DP netlist: **asymmetric + two clocks** (clk_a / clk_b asynchronous clock groups; SAED14 one
  clock on both pins).
- SKY130: **TT macro .db at every stdcell corner** (OpenRAM ships only TT 1.8 V 25 C); flag SS/FF
  macro timing as approximate in synthesis/known_issues.md.
- Order: **DC -> STA -> postsyn**, UPF last.
- RTL for DC (user-approved): SV `parameter string INIT_FILE` -> untyped `parameter INIT_FILE`
  (DC VER-700), and untyped localparams in the XPM/altsyncram leaves.
- VHDL rewritten to the DC Y-2026.03 subset (user-approved "rewrite to DC subset"): this DC rejects
  unary reductions, else/elsif/case generate, maximum/minimum, `when` inside processes, reading out
  ports, `?=` on vectors (boolean), 2008 textio hread, function calls in port-map actuals, generic
  defaults referring to other generics. Changes: sram_pkg red_xor/red_or/red_and/max_nat/pick
  (names chosen to avoid Xcelium's IEEE 2008 xor_reduce/or_reduce, which made them ambiguous);
  if/elsif/else generate chains -> separate if-generates (tech chains gen_saed90..gen_generic,
  sram_array gen_dp/gen_sp, else branches <label>_n); WIDTH_B/READ_LATENCY_B default 0 and
  BYTE_EN_B/PARTIAL_WR_ERR_B default 2 = "same as port A" (resolved *_C constants; ports use
  pick()); sram_ecc_dec `?=` -> per-bit hit signal; SAED14 SRAM1RW32x8 I via i32 signal; GENERIC
  leaf INIT_FILE file loop in `-- pragma translate_off/on`. Bench VHDL backdoor path updated
  (gen_sp / gen_generic). User asked: rewritten forms are VHDL-93 constructs, OK for GHDL/Vivado/
  Quartus — must still be checked on the standard host.

### 18.2 Flow
- `synthesis/designcompiler/synth.tcl`: one dc_shell per PDK x cfg (env PDK_TARGET, SRAM_CFG),
  work dir `designcompiler/work/<pdk>_<cfg>`, 100 MHz, 3 ns IO budget (B_* pins on clk_b), max
  fanout 16, compile_ultra + incremental. Macro libs: SAED90 per-macro SRAM*_max.db, SAED32
  saed32sramlp_ss0p95v125c_i0p95v, SAED14 saed14sram_ss0p72v125c, SKY130 OpenRAM TT .db compiled
  by IP/common/.../build_sky130_libs.py `ensure_sky130_sram_dbs()` (new).
- SAED wire-load: auto selection used total area incl. macros -> largest WLM ("1000000") and 12 ns
  NAND2 nets (-9.3 ns). Now top mode, WLM chosen from logic area (total - macro) after pass 1.
- `synthesis/run_vendor_synth.py`: --dc/--dc90/... --cfg --proto --lang --jobs (default 3)
  --report; report_<pdk>.txt with macro instance count from the netlist (0 = FAIL).

### 18.3 Findings
- SAED90 base (READ_LATENCY 1): SRAM8x1024_1rw CE->O is 7.00 ns at max corner; with 3 ns output
  budget PRDATA misses by 0.20 ns. Constraint decision for the user (pending full results).
- SAED32: vendor sram_lp liberty lacks SD/LS/DS (LEF + Verilog have them) -> all 3 SAED32 DC jobs
  failed at link. User approved a patched copy: IP/common/synthesis/designcompiler/
  build_saed32_sram_libs.py (cache saed32_lib/): adds the pins (CSB cap, no arcs), drops the
  inconsistent min_capacitance on O/O1/O2 and adds related_pin CE/CE1/CE2 to their internal_power
  (current lc_shell rejects the unmodified vendor .lib: 106 errors). Diff-checked: no timing value
  changed. Runner passes SAED32_SRAM_DB. Link check OK (SRAMLP1RW1024x8, SRAMLP2RW128x8);
  SAED32 DC to re-run after the matrix.
- SAED90 dp VHDL: DC internal assertion VER-37 at sram_array.vhd:301 (sram_macro_dp instance);
  replay: elaborate sram_array -parameters {TECH=3,MW=52,DEPTH=1024,NUM_BANKS=2,NLANES=4,
  DUAL_PORT=1,MW_B=13,DEPTH_B=4096,NLANES_B=1,COMMON_CLK=0}. Cause (replay A/B): the generic-map
  actual `INIT_FILE => slice_init` (function returning an unconstrained string). Fixed with
  `constant SLICE_INIT_C : string := slice_init;` (replay elaborates OK). Needs VHDL sim re-run
  and SAED90 dp DC re-run.
- SAED90 dp SV: -3.59 ns (not analysed yet).
- VHDL re-verification after the rewrite: Step 4 VHDL 40/40 PASS (VCS 20 + Xcelium 20).
- VHDL formal after the rewrite: 13/13 PASS; asserts/covers/waived identical to Step 5 on all 11
  jobs in the vcf README table (ecc 15/15, top_wb 31/31 fully proven). Some later jobs may have
  read sram_array.vhd before/after the SLICE_INIT_C edit (equivalent; INIT_FILE unused in formal).
- SpyGlass SV lint after the untyped INIT_FILE edit (19:04): 24/24 PASS, 0 findings (20 lint + 4 CDC).
  README "Lint Results" still lists the "INIT_FILE string" deviation -> update in docs.

### 18.4 Full first DC matrix (2026-11-24 19:3x, before the RMW change)
SAED14 24/24 MET (+0.2..+3.2); SAED32 (patched lib) 24/24 MET (+3.5..+3.7); SKY130 base/dp MET,
opts 0/8 (-0.81..-0.95: ECC RMW macro->dec->merge->enc->macro in one cycle); SAED90 base 2/8
(-0.20 macro 7 ns -> PRDATA), opts -6.5..-7.2 (RMW), dp SV -3.2..-3.6 (macro + ECC decode before the
RL2 register), axi4l_dp -46 (WLM 70000 + DELLN cells), dp VHDL built after the VER-37 fix.

### 18.5 RTL timing changes (user, 2026-11-24): "Register the RMW" + "RTL fixes only" for SAED90
- sram_port (SV + VHDL): new s2 stage (HasS2 = READ_LATENCY 2 or ECC&&BYTE_EN): rd_q = raw word at
  the array output + s2 copies of the request. Response stage x = s2 for RL2 and RMW, s1 otherwise.
  RL2: decode in s2 (register now AHEAD of the decoder; mem_rdata_o combinational from rd_q).
  RMW: decode/merge/encode/write-back in s2 for both latencies -> RL1 RMW responds 1 cycle later
  (bus allows variable latency, mem_bus.md). Grant blocked while s2 RMW; busy_o/idle_o/rmw_pend_o/
  rmw_idx_o/dom_busy_o cover s2. Status pulses stay "registered, one cycle after the response"
  (RL2 reads: one cycle later than before).
- sram_model: per-entry lat (READ_LATENCY, +1 for RMW with RL1) via acc_rmw from access().
- uvm_mutants.py anchors irq_wr_err / ecc_no_uncorr updated (x_valid / x_err / x_we).
- Smoke: VCS APB SV + VHDL GENERIC 12/12, comparison counts unchanged (121127 / 54396).
- Running: full Step 4 (VCS + Xcelium, 80), formal SV+VHDL (26). Then: UVM matrix, SpyGlass, uvm
  mutants, DC re-run all PDKs.
- spec.md / README updated for the new pipeline and the VHDL sentinel defaults.
- Re-verification of the RMW/RL2 change: Step 4 80/80 PASS (VCS + Xcelium, SV + VHDL, all techs);
  UVM full matrix 1440/1440 PASS (2026-11-24 22:05). Formal (26, --jobs 1) in progress: core_ecc
  SV/VHDL a_err_rule now inconclusive at depth 23 (no counterexample; Step 5 proved it there) ->
  user chose "waive as bounded" (sram_fv_waivers.txt core_ecc a_err_rule); core_ecc to re-run.
  core_opts SV 50/52 (2 waived, was 49/52 3 waived), VHDL 49/52; dp_sync 49/51 both langs.
- 2026-11-25 06:5x: DC re-run all PDKs started (detached setsid, --jobs 2) on the new RTL.
- 2026-11-25 07:0x: the 2026-11-24 formal run (--jobs 1) was killed at 22:54 with the previous
  editor session (VC Formal "exit code 3, termination trapped", 12/26 done, parent was the old
  Claude process). The first DC re-run lost saed90 base to a runner race: the base job's stale-report
  glob `sram_apb_*.rpt` also matched opts/dp reports another thread was deleting
  (FileNotFoundError), and the exception would have skipped every report. Fixed in
  run_vendor_synth.py: exact report/netlist names (DC_REPORTS, missing_ok) and a crashed job
  becomes a FAIL. Relaunched DETACHED (setsid nohup verification/work/step10_detached.sh):
  formal all 26 --jobs 2 (step10_rmw_formal2.log) + DC all PDKs --jobs 1 (dc_rmw_run.log);
  summary in verification/work/step10_detached.log.

### 18.6 Results on the new RTL (2026-11-25)
- DC (dc_rmw_run.log, 09:45): SAED32 24/24, SAED14 24/24, SKY130 24/24 MET (SKY130 opts -0.9 ->
  +0.00..+0.08). SAED90 2/24: base -0.20 (RL1 macro read -> bus; axi4l meets), opts -1.07..-1.61,
  dp APB/AHB/WB -1.03..-1.46, axi4l_dp -37.9 / -36.6 (logic area ~37k -> WLM "70000").
  SAED90 violations are spread: BIST compare, RMW write-back (rd_q -> dec -> merge -> enc -> macro,
  ~12 ns), pwr/clr -> macro controls, read data -> bus.
  User 2026-11-25: "Accept + document" -> known_issues.md section; run_vendor_synth.py
  DC_KNOWN_FAILURES prints the pointer under STATUS in report_saed90.txt (still FAIL).
- Formal (step10_rmw_formal2.log, 09:56): 23/26; core_ecc_sv, core_opts_sv/vhdl FAIL on the
  Step 10 helper lemmas sram_port_fv a_s1_rd_ok / a_s2_rd_ok (inconclusive 21-25).
  Fix: sram_leaf_fv a_word_ok (CLR param; after the reset clear every lane ok_q set, during the
  pass every word below idx_q) reading sram_core.u_clr.{init_q,active_q,idx_q} by upward XMR
  (whole init_q vector: VCF ignores a bit-select XMR into VHDL, SM_IGN_CHX). formal_sram.py emits
  SRAM_FV_LEAF_CLR / SRAM_FV_LEAF_CLR_BIND (leaf ECC, 1 bank, no BIST). core_ecc SV + VHDL: 43/44,
  a_err_rule + a_s1/a_s2_rd_ok + a_word_ok PROVEN, only a_data bounded (2026-11-15 waiver) ->
  the Step 10 core_ecc a_err_rule waiver was removed. sram_port_fv is now bound only with
  SRAM_FV_LEAF_CLR_BIND; core_opts returns to its pre-Step-10 property set (re-run pending).
- core_opts re-run with sram_port_fv unbound (12:31): SV + VHDL 49/52, 3 waived (2026-11-15 waivers)
  -> formal 26/26 PASS on the Step 10 RTL. README results table updated (2026-11-25). The
  c_rvalid_wait waiver text now says "without read-modify-write" (core_ecc / dp_sync_wide_b reach
  it: the registered RMW responds a cycle later).
- SpyGlass SV lint (lint_sram.py --lang sv, 12:01-12:4x): 24/24 PASS, 0 findings. waivers.md W5 /
  README note INIT_FILE untyped.
- Remaining Step 10: uvm_mutants.py; PrimeTime STA runner (SKY130 TT macro at SS/FF; SAED90 known
  failure); post-syn sim (pdk_sram_models.py); UPF; FPGA/Yosys on the standard host.
- PrimeTime STA (2026-11-25): new synthesis/run_primetime_sta.py + primetime/sta.tcl (24 netlists x
  saed90/32/14 + sky130 ss/tt/ff; macro .db as synth; DC's per-netlist WLM parsed from its timing
  report because synth.tcl picks it after write_sdc; setup + hold; STA_RESULT lines; DC WNS column).
  First run: SKY130 SS 5 opts netlists -0.001..-0.027 (DC +0.00..+0.02, PT ~0.03 ns more pessimistic,
  RMW write-back path). User: "Synthesis margin, re-run DC" -> synth.tcl SYN_MARGIN 0.2
  (set_clock_uncertainty -setup after write_sdc; DC reports include it). First margin run failed:
  SYN_MARGIN missing from synth_variant's global list (Tcl error, no netlists, DC exit 0) and the STA
  summary re-read stale pt logs -> both fixed (global; run_sta deletes its log first).
  Final (13:10): DC SAED32/14/SKY130 24/24, SAED90 2/24; STA SAED32, SAED14, SKY130 SS/TT/FF 24/24
  setup+hold (worst setup +3.53/+0.42/+0.18/+1.28/+1.42, hold >= +0.06), SAED90 accepted.
  DRC rows (macro-pin vendor limits) not part of PASS, documented in known_issues.md.
- Post-syn sim (2026-11-25): sim_sram.py --postsyn (run_vcs_postsyn / run_postsyn, --no-sdf diagnostic
  with +delay_mode_zero) + testbench/sram_tb_postsyn_body.svh (tb_sram_<proto> +define+SRAM_POSTSYN;
  u_base/u_opts/u_dp netlists via +define+PS_*; direct masters; shadow-memory checks, 2448 per run).
  Netlist sub-modules renamed __base/__opts/__dp (DC name clashes across netlists).
  Findings: (1) SKY130 OpenRAM model DELAY=3 ns after negedge -> BIST compare samples X at gate level;
  pdk_sram_models.model_files(gate_level=True) sets 0.6 ns (liberty 0.36-0.51). (2) SAED90 cell
  models DFFSSRX1/2, SDFFSSRX1/2 reset-priority vs liberty set-priority -> sram_axi4l_dp_vhdl write
  loop even at zero delay; new IP/common/verification/tools/pdk_cell_models.py fixed copy.
  Final: 24/24 PASS (SAED32, SAED14, SKY130 x 4 buses x SV/VHDL netlists), SAED90 8 KNOWN with SDF,
  8/8 PASS --no-sdf. Timer / bus_matrix SAED90 postsyn not re-checked for the SSR cell bug.
- UPF (2026-11-25, user: "UPF + VC LP checks", no DC/STA with UPF): design/upf/sram_power.upf (shared,
  Tcl-parameterized by SRAM_VDD/SWITCHED/NPD/NUM_BANKS[/MACRO_PG]) + sram_<pdk>.upf wrappers (load_upf
  [info script] dir). PD_TOP always-on; PD_MEM<d> = u_macro wrappers of domain d (find_objects *u_macro,
  bank match); SW_MEM<d> ctrl u_core/dom_sd[d] (on when low); ISO_MEM<d> clamp 0, signal
  u_core/dom_awake[d] sense low (separate from switch control: VC LP PSW_ISO_SAME), location parent;
  PST all-on + every off combination. SAED32: one always-on domain. SAED14: connect_supply_net on the
  single-rail macros' VDD/VSS (UPF_CSN_SRM). Runner verification/tools/lp_sram.py (vc_static_shell,
  enable_lp base, check_lp -stage upf + design; RTL-expected ISO_INST_MISSING / ISO_STRATEGY_UNUSED
  filtered; tag counts cross-checked against the Management Summary after a "*"-suffix parse bug).
  Result 12/12 PASS (4 PDKs x base/opts/dp). Negative check: no isolation -> 78 ISO_STRATEGY_MISSING.
  README Power Management + Synthesis Results, spec power modes updated.
- uvm_mutants.py (2026-11-25 16:02, vcs apb SV GENERIC, Step 10 RTL incl. updated irq_wr_err / ecc_no_uncorr anchors): 9/9 KILLED -> PASS.
- Power cycle counts (2026-11-25): SAED32-LP databook Table 1.10 (lib/sram_lp/doc, Rev 1.0.2):
  tLSI 1.8, tDSI/tSDI 2.5, tLSFCRS 1.8, tDSFCRS/tSDFCRS 50 ns (setups 0.4-1.3, holds 0.5). sram_pwr_ctrl
  holds count+1 cycles: enter 4 (50 ns), LS 2 (30 ns), DS 8 (90 ns, valid <= 180 MHz), SD 16 (170 ns,
  <= 340 MHz). User: "Keep, document limit" -> comments in sram_pkg (SV/VHDL), README table, spec note.
  Open item from §0 closed. Step 10 left: Vivado/Quartus/Yosys on the standard host.

## 19. Step 12 — power (PrimePower, 2026-11-25)
- `sim_sram.py --power`: gate-level run (postsyn bench, SDF) with `+saif` -> VCS backward SAIF per
  netlist (`$set_toggle_region(u_base, u_opts, u_dp)`, start after the post-reset clear, report at
  the end); PrimePower per netlist: typical std cells + typical macros, DC .sdc without its
  SS-library `set_wire_load_model` line + DC's model by name, `read_saif -strip_path`, averaged
  `report_power` (overall, hierarchy 3 levels, top cells, top nets, annotation).
- PASS = pt_shell clean, reports non-empty, SAIF >= 99 %. Negative macro group -> "invalid", not
  counted (SAED32-LP vendor liberty: input-pin internal_power negative, leakage 0).
- Results (verification/work/power/results.log): 36/36 PASS, 100 % annotation, SAED90 SKIP.
  SAED14 total 9.0 / 11.3 / 19.9 mW; SKY130 11.2-11.8 / 38.6-39.2 / 53.0-53.9 mW; SAED32 logic
  0.12-0.46 / 0.70-1.05 / 0.95-1.48 mW (base / opts / dp). Macros > 95 % (clock energy on every
  edge, free-running macro clocks: OpenRAM 13.8 pJ per clk0 rise in every state). Follow-up
  candidate: per-bank macro clock gating.

## 20. Standard host: open-source / free-tool flows (2026-11-25)

User request: "Finish the SRAM IP for the free/open source tools on this PC. Try not to make
changes that need to be re-verified on the *.csun.edu domain machines." Host: OSS CAD Suite
(Verilator 5.043, GHDL 6.0-dev, Yosys 0.60 + slang + ghdl plugins, SymbiYosys), Vivado
2023.2 (xsim), Quartus Prime Lite 23.1std.1, ModelSim ASE, arm-none-eabi-gcc 13.2.1,
riscv-none-elf-gcc 15.2.0.

### 20.1 Results
- Firmware (`fw_sram.py`): host 152/152 (gcc 13.3 with ASan/UBSan), mutants 22/22, compile 3/3,
  cross ARM Cortex-M33 + RV32 PASS; `libsram.a` text 2000 B (ARM) / 2228 B (RV32), data/bss 0.
- Lint (`lint_sram.py`): Verilator 20/20, GHDL 40/40. Waivers outside the RTL:
  `verification/lint/verilator_waivers.vlt` (file + rule + signal, W1-W5 classes) and
  `_GHDL_WAIVERS` (`-frelaxed` for the shared-variable RAM W5; `-Whide` W7). Negative check
  done (planted unused signal FAILs; beware Verilator's default `--unused-regexp *unused*`).
- Directed sims: Verilator SV GENERIC 4/4; new `run_xsim` in `sim_sram.py`: SV + VHDL (mixed)
  x GENERIC / XILINX (XPM, `-L xpm`) / ALTERA (altera_mf.v for SV, altera_mf.vhd into library
  altera_mf for VHDL) x 4 buses = 20/20 PASS + 4 SKIP (XILINX with a VHDL top: XPM forces its
  read data, XSIM 43-4289). `--sim all` on a standard host = verilator + xsim; Verilator runs
  queue one at a time in their own pool (xsim keeps --jobs).
- Synthesis (`run_vendor_synth.py --vivado/--quartus/--yosys`, now with --jobs and
  --cfg/--proto/--lang filters): Vivado 24/24 (BRAM, WNS +0.57..+4.63), Quartus 24/24 (M10K),
  Yosys 24/24 (memories).
- Regression: standard-host steps sim (verilator + xsim), lint, firmware, synth; report
  `verification/regression/report_standard_host.md` (csun keeps report.md; csun code path,
  STEPS and entry order unchanged).
- **Final standard-host regression 2026-11-25: 513/513 PASS** (sim 288/288 = Verilator 4 x 12 +
  xsim 20 x 12, lint, firmware 152/152, synth 72/72; uvm / mutants / formal SKIP, csun only).
  The full run's Verilator AXI4-Lite build was OOM-killed at the 8 GB cap (desktop also out of
  memory); re-run alone it passed (13 min build), then `regression_sram.py --collect`.
  Verilator per-run counts (121,109-121,977) match VCS GENERIC again; the README's Nov-13
  counts predated the test_ecc growth of 4467ddf / 5f39b32. Source setup.sh first: Debian's
  /usr/bin/verilator 5.020 rejects the macro models' X fill (BLKLOOPINIT).

### 20.2 RTL changes (FPGA leaves only; no csun.edu flow elaborates them)
1. `sram_macro[_dp]_xilinx` SV + VHDL: `MEMORY_PRIMITIVE "auto"` -> `"block"` (XPM DRC 40-42:
   sleep pin needs block / ultra).
2. `sram_macro_dp_altera` SV + VHDL: `wren_a/b` gated with `a_cs_i` / `b_cs_i` (COMMON_CLK
   clocks both ports on either chip select; the array's shared we_i wrote the other bank).
3. `sram_macro[_dp]_altera` SV + VHDL: NLANES = 1 -> byteena tied high, lane enable gates wren
   (Quartus 272006 for a driven byteena at width 39 / 13).
4. `sram_macro_altera.vhd`: component declares width_b / widthad_b / numwords_b (Quartus 287087).
SpyGlass black-boxes the vendor cells; apb_xilinx / apb_altera (sp + dp) lint configs would
see only the small wrapper logic change (2, 3) — optional SpyGlass re-run on csun.

### 20.3 Bench changes (directed bench only; semantics unchanged on VCS / Xcelium)
- `sram_tb_body.svh`: `XILINX_SIMULATOR` BF_BODY (one permanent masked force of arr_rdata from
  `u_array.a_bank_rdata[...]`: xsim rejects bit-select force on a variable and keeps a
  released variable's forced value until its driver changes); xsim + VHDL_DUT: no fault
  injection, `BF_OK = 0` (1 elsewhere).
- `test_ecc.sv`, `test_bist.sv`: stuck-bit sections under `if (BF_OK)` (else a SKIPPED row).
- `test_dp.sv`: the two concurrent A/B forks moved into `dp_both_busy()` (xsim kernel fault on
  a second fork in one task frame whose branches declare automatics).
- `test_reset_busy.sv`: stalled reads forked as plain calls (`stalled_read()`), `wait fork`
  removed. Finding: the old `wait fork` was a no-op (reads were grandchildren), and a reset
  drops a read the AXI4-Lite adapter has accepted, so that BFM thread waits forever unseen.
  Equivalent behaviour kept; optional csun re-run of `sim_sram.py` VCS + Xcelium to confirm.

### 20.4 Tool work-arounds outside the RTL
- Quartus Lite: SV-2005 only -> `synthesis/quartus/quartus_sv.py` (moved to
  `IP/common/verification/tools/` 2026-12-18) writes copies with explicit
  generate regions (per outermost `g_*` construct; whole-body wrapping breaks localparam
  resolution), hoisted genvars, header localparam -> parameter. `synth.tcl` deletes the
  project dir first (`project_new -overwrite` kept the old .qsf file list). ALMs from the map
  report's estimate (summary says N/A before the Fitter).
- Yosys: SV via `read_slang` (built-in frontend fails on `r++`); VHDL dp skips the memory
  pass and writes RTLIL (memory_collect / write_verilog assert on the ghdl plugin's dual-clock
  RAM).

### 20.5 Not done on this host
- Open-source formal (SymbiYosys): the formal flow is VC Formal (csun.edu, 26/26); the SVA
  checkers were not ported.
- UVM in xsim: the UVM matrix is VCS / Xcelium (csun.edu, 1440/1440); not ported.
- SKY130 / SAED macro models: not installed here, so Verilator / xsim do not run the PDK techs.
- ModelSim ASE / Icarus / GHDL simulation: the bench is SV with VHDL tops; xsim covers the
  free mixed-language path.

## 21. Step 11 — cleanup and release (2026-11-25, standard host)

User: "do step 11 cleanup and I will manage commit" (no commit / tag by the agent).
- `cleanup.sh` now also removes `verification/firmware/` (holds only `fw_results.log`, which
  `fw_sram.py` recreates). After it, `git status --ignored` in `IP/system/sram` is empty and no
  tracked or new source changed.
- `.gitignore`: `*.wdb`, `*.jou`, `*.pb`, `.Xil/`, `xsim.dir/`, `webtalk*`. No tracked file ignored.
- README: no TBD, links resolve. `doc/spec.md` final: Register Map (none, D2), Timing (bus
  latencies, achieved clock per target), Resource Utilization (DC per PDK, FPGA, Yosys), Tools
  and Versions (DC / PrimeTime versions not recorded in the reports), Known Limitations,
  Planned Improvements (none committed).
- Clean regression 20:15-21:19: 501/513 — only the AXI4-Lite Verilator build, OOM-killed at
  the 8 GB cap. Root cause: 191 MB of generated C++ in 64 files (largest 40 MB); one g++ on
  such a file takes up to ~3.7 GB, so two at once reach the cap (killed with 4 jobs 2 of 3
  builds, with 2 jobs once; the one pass with 4 jobs was scheduling luck). Fix (user chose
  option 1): `sim_sram.py` `VERILATOR_BUILD_JOBS_PROTO = {"axi4l": 1}` passed as Verilator
  `--build-jobs` (Verilator's `-j 4` kept for conversion); build-failure message now names
  the memory cap when make's jobs were Terminated / Killed. Re-run: PASS, peak 4.8 GB,
  ~17 min conversion + ~32 min compile. `--collect`: **513/513 PASS**. Standard-host only;
  nothing csun.edu runs changed.
- Then `cleanup.sh` again: the tree holds only sources and committed reports.
- Left for the user: commit, `git tag -a v1.0.0 -m "Initial verified release of sram"`.
  Left for csun.edu: clean regression there so `verification/regression/report.md` is
  current (predates the Step 10 RTL).
