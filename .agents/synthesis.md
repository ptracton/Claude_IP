# Step 10 — `synthesis` Sub-Agent

## Trigger

Step 8 (regression) passes: `run_regression.py` exits 0, which covers the directed tests
(Step 4), lint (Step 5), UVM (Step 6) and formal verification (Step 7).

## Prerequisites

- `verification/work/regression_results.log` shows every entry `PASS` or `SKIP` (no `FAIL`),
  including directed tests, lint, UVM and formal.
- `design/rtl/verilog/` and `design/rtl/vhdl/` are parse-clean.

**Standard hosts** (not csun.edu):
- `synthesis/yosys/`, `synthesis/vivado/`, `synthesis/quartus/` directories exist.
- Yosys 0.36+ is on `$PATH` (from `setup.sh` via OSS CAD Suite).
- `vivado` is on `$PATH` (from `setup.sh` via Vivado 2023.2 `settings64.sh`).
- `quartus_sh` is on `$PATH` (from `setup.sh` — `/opt/intelFPGA_lite/23.1std/quartus/bin`).

**On *.csun.edu** (Vivado and Quartus are NOT available; Yosys from the per-user OSS CAD
Suite runs when asked for, see `lint.md`):
- `synthesis/designcompiler/` directory exists.
- `dc_shell` is on `$PATH` (Synopsys Design Compiler).
- 90nm PDK at `/opt/ECE_Lib/SAED90nm_EDK_10072017/SAED90_EDK/SAED_EDK90nm`.
- 32nm PDK at `/opt/ECE_Lib/SAED32_EDK`.
- 14nm PDK at `/opt/ECE_Lib/SAED14nm_EDK_03_2025`.
- SKY130 PDK at `$CLAUDE_SKY130_PDK_PATH` (exported by `setup.sh`; on csun.edu `/home/users6/pet43490/PDK/sky130A`) (SkyWater open-source PDK,
  per-user volare install — not under `/opt/ECE_Lib`). This is a stable
  symlink to the real, versioned install
  (`.../PDK/volare/sky130/versions/<hash>/sky130A`) — code should
  reference the symlink (`build_sky130_libs.SKY130_PDK`), not the versioned
  path directly, so re-fetching a version only means repointing the symlink.
  `lc_shell` must also be on `$PATH`: sky130 ships only ASCII `.lib`, and it
  needs compiling to `.db` before `dc_shell` can use it as a
  `target_library` (see the sky130 subsection below).
- `pt_shell` is on `$PATH` (Synopsys PrimeTime) — needed only for STA, run
  via the separate `synthesis/run_primetime_sta.py` (see the PrimeTime STA
  subsection below); requires the matching DC PDK to have been synthesized
  at least once first.

## Machine-Specific Environment: *.csun.edu

When running on `*.csun.edu`, the following tools are **not available**:
- Vivado / Xilinx tools
- Quartus / Intel/Altera tools
- Yosys

On this host the **only** supported synthesis tool is:
- Synopsys Design Compiler (`dc_shell` on `$PATH`)
- Plus Library Compiler (`lc_shell` on `$PATH`) — needed only for the sky130
  PDK, to pre-compile its ASCII `.lib` to `.db` (see sky130 subsection below)
- Plus PrimeTime (`pt_shell` on `$PATH`) — STA via `run_primetime_sta.py`,
  a separate script from `run_vendor_synth.py`: SAED90/32/14 (single
  corner each) and SKY130 (all three PVT corners) — see the PrimeTime STA
  subsection below

`run_vendor_synth.py` must detect this environment at startup:

```python
import socket
ON_CSUN = socket.getfqdn().endswith(".csun.edu")
```

When `ON_CSUN` is `True`:
- Skip Vivado, Quartus, and Yosys synthesis.
- Run Design Compiler for SAED90, SAED32, SAED14, **and** SKY130 (`run_vendor_synth.py`).
- Separately, run PrimeTime STA (`run_primetime_sta.py`) on whichever PDK(s)
  were just synthesized — SAED90/32/14 each get one STA run against the
  same single corner they were synthesized to; SKY130 gets three STA runs,
  one per PVT corner (`ss_100C_1v60`, `tt_025C_1v80`, `ff_n40C_1v95`),
  rechecking the one (typical-corner) netlist set against all three — see
  the PrimeTime STA subsection below.
- All Python code must work without activating a virtualenv — use only system Python packages.
  (The one exception is `volare`, now in `virtualenv/requirements.txt` for managing/fetching
  sky130 PDK versions by hand when needed — it is not imported by `run_vendor_synth.py` itself.)

## Responsibilities

### Design Compiler (csun.edu only, `synthesis/designcompiler/`)

#### `synthesis/designcompiler/synth.tcl`

The script supports all four PDKs via the `PDK_TARGET` environment variable (default: `saed90`):

| `PDK_TARGET` | Env var required | Library path |
|---|---|---|
| `saed90` | `SAED90_PDK` | `$SAED90_PDK/Digital_Standard_cell_Library/synopsys/models/saed90nm_max.db` |
| `saed32` | `SAED32_EDK` | `$SAED32_EDK/lib/stdcell_rvt/db_nldm/saed32rvt_ss0p95v125c.db` (RVT SS 0.95V 125°C) |
| `saed14` | `SAED14_EDK` | `$SAED14_EDK/SAED14nm_EDK_STD_RVT/liberty/nldm/base/saed14rvt_base_ss0p72v125c.db` (RVT SS 0.72V 125°C) |
| `sky130` | `SKY130_PDK` **and** `SKY130_STDLIB_DB` | `$SKY130_STDLIB_DB` — a pre-compiled `.db`, **not** derived from `SKY130_PDK` directly inside `synth.tcl` (see sky130 subsection below) |

Key requirements:
- Enable SystemVerilog and VHDL-2008: `set_app_var verilog_mode 2012` and `set_app_var hdlin_vhdl_std 2008`.
- Use `analyze -format sverilog` and `analyze -format vhdl` (not `read_file` — only `analyze` honors `search_path`).
- Add both SV and VHDL source tree roots to `search_path`.
- Analyze shared interface files first: `claude_apb_if.sv`, `claude_ahb_if.sv`, `claude_axi4l_if.sv`, `claude_wb_if.sv` (and their `.vhd` counterparts).
- Synthesize four SV variants and four VHDL variants. **The clock port name
  differs per protocol and must be looked up per variant for both SV and
  VHDL** — it is not a shared `clk` name (see the "SV variants synthesized
  with no clock constraint" pitfall below for what happens if you hardcode
  one):

  | Variant | Clock port (same name in both the SV and VHDL top-level) |
  |---|---|
  | `timer_apb` | `PCLK` |
  | `timer_ahb` | `HCLK` |
  | `timer_axi4l` | `ACLK` |
  | `timer_wb` | `CLK_I` |

- Use a `synth_variant` proc to avoid duplicating the elaborate/compile/report/write loop.
- Reports go to `reports/$PDK_TARGET/<variant>[_vhdl]_{area,timing}.rpt` via `redirect -append`.
- Netlists go to `netlists/$PDK_TARGET/<variant>[_vhdl].{v,sdf}`.
- SDC goes to `netlists/$PDK_TARGET/<variant>[_vhdl].sdc` via `write_sdc`,
  called **after** `create_clock`/`set_clock_transition`/`set_clock_latency`
  but before `compile` — PrimeTime STA (see below) reads this file back
  against the same netlist.
- Create output directories with `file mkdir` before the synthesis loop.
- Timing constraint: 100 MHz (`create_clock -period 10 <clk_port>`).
- Compile: `compile -map_effort low`.
- **DFT (mandatory, user 2026-11-26; rule in `Claude_IP.md`, "Design-for-Test Rule"):**
  - Functional constraints hold the test ports at 0: `set_case_analysis 0 [get_ports
    {test_mode_i scan_en_i}]`. These go in the SDC written for PrimeTime, so STA is
    functional-mode STA.
  - **Scan-readiness check per variant:** after `compile`, define
    `set_dft_signal -view existing_dft -type Constant -port test_mode_i -active_state 1`,
    `set_dft_signal -view spec -type ScanEnable -port scan_en_i -active_state 1` and the
    clock port as the test clock (`-type ScanClock`), run `create_test_protocol` and
    `dft_drc`, and write `reports/$PDK_TARGET/<variant>[_vhdl]_dft_drc.rpt`. **Gate: zero
    DRC violations** (no uncontrollable clocks or resets, no latches outside clock gates).
    A violation that a rule allows (for example a memory macro's black box, rule 5) is
    listed in `synthesis/known_issues.md`.
  - **Shared implementation (2026-12-17, user request; timer, sram, bus_matrix):**
    `IP/common/synthesis/designcompiler/claude_dft.tcl` (`claude_dft_case` before
    `write_sdc`, `claude_dft_drc <clock ports> <report>` after compile; source it with
    `source [file join [file dirname [file normalize [info script]]] ../../../../common/synthesis/designcompiler/claude_dft.tcl]`)
    and `dft_drc_check.py` (`judge_dft_drc(report, macro_cell_re)`, used by each IP's
    `run_vendor_synth.py`; the DC report gets a DFT section and fails on a violation). Not
    counted, each only when every flop is scan-ready and every listed cell / pin qualifies:
    clock-gate latches held open (TEST-505), SRAM macros (TEST-451, `macro_cell_re`) and
    floating sub-module input pins (TEST-332: `-no_autoungroup` boundary optimization leaves
    hierarchy input pins with neither driver nor load).
  - **Do not insert scan at IP level.** The IP netlists stay non-scan so gate-level
    simulation and power match the functional design. Scan insertion, compression, ATPG
    (TestMAX) and pattern simulation run on the SoC (`.agents/IP_PLAN.md` §3.9).
  - If DFT Compiler is not licensed, log `DFT DRC: SKIPPED (no license)`; the SpyGlass DFT
    goal (lint step) then has to pass.
  - Design-rule violators in STA are counted by the shared
    `IP/common/synthesis/designcompiler/drv_check.py` (max_transition / max_capacitance /
    max_fanout sections only; optional pin-exclusion regex, e.g. the sram's vendor macro
    pins); mst_if, sram and bus_matrix fail a target with any (2026-11-28).
  - First working implementation (2026-11-28, csun.edu, DFT Compiler licensed):
    `IP/common/synthesis/mst_if/designcompiler/synth.tcl` (shared bus cells with no test
    ports: only the clock as `ScanClock`, the synchronous reset is data) and
    `judge_dft_drc()` in `verify_mst_if.py` (parses `Total violations: N` and `N out of M
    sequential cells have violations`). An IP with the test ports adds the `Constant` /
    `ScanEnable` signals above.

- **IP boundary budgets (new IP, user 2026-11-27):** `set_input_delay` and `set_output_delay`
  of 40 % of the clock period on every port of each clock (both the DC and the PrimeTime SDC),
  so a SoC can connect two IPs with 20 % margin. A tighter budget may be used; a looser one needs
  a reason in `synthesis/known_issues.md`.
- **Clock gating (new IP, user 2026-11-27, `IP_SPEC_sideband.md`):**
  - Level 1: `set_clock_gating_style -sequential_cell latch -minimum_bitwidth 4
    -control_point before -control_signal scan_enable` with the gate's test-enable pin tied
    to `scan_en_i | test_mode_i` (`set_dft_signal ... -type ScanEnable` already names
    `scan_en_i`), then compile with `-gate_clock` (`compile_ultra -gate_clock` where
    licensed, otherwise `compile -gate_clock`). Write
    `reports/$PDK_TARGET/<variant>_clock_gating.rpt` (`report_clock_gating -gated -ungated`).
  - Level 2 branches (`claude_clk_gate`): each branch is a generated clock of the root
    (`create_generated_clock -combinational -source <root>` on the gate output) in both the
    DC and the PrimeTime SDC, with clock-gating setup / hold checks on every enable
    (`set_clock_gating_check`). Synthesize with `CLK_GATE_EN` = 1.
  - **Gate:** no clock-gating check violations in STA; the report lists gated / ungated flop
    counts, which go into the README synthesis table.
  - **Gate level with SDF** (user decision 2026-12-09, `IP/system/fifo/synthesis/known_issues.md`):
    STA uses an ideal clock, so the SDF simulation does too. `verify_comp.run_gls` zeroes the
    delays of the gates' AND cells (`clk_gate_*/main_gate`) in a copy of the SDF
    (`sdf_ideal_clock_gates`); the branch skew is left to clock-tree synthesis at the SoC.
    Since 2026-12-10 (user) also the wires STA does not time: gated-clock nets (INTERCONNECT
    from `main_gate`) and the post-compile test-enable net (from `u_cg_te_or`, constant in
    STA). SAED90's wire-load model gave them up to 166 ns / 137 ns.
  - **Bench sample point:** a gate-level bench samples DUT outputs no earlier than
    period - output delay (6 ns at 100 MHz with the 40 % budget), not at the falling edge,
    and drives inputs no later than the input delay (4 ns). fifo: `smp_ev` in
    `fifo_tb_common.svh`; drivers at posedge + 3 ns.
    Test mode is not functional in a clock-gated netlist (the test enable holds the gates
    open), so benches put their test-mode checks under `` `ifndef CLAUDE_POSTSYN ``.
  - **Bench clock start (every IP, user 2026-12-19):** the gate-level bench's first clock edge
    comes after the netlist has settled: clock held low until 30 ns, first edge at 35 ns
    (`directed_tests.md`, "Write SV testbenches"). An earlier edge can capture X that an
    X-pessimistic cell model (SAED90 MUX21X1) keeps through reset; a gate-level failure with
    STA met is checked for this first (`--no-sdf` passes, the first X appears at an early edge).
- **Power intent (new IP with `PWR_GATE` = 1):** load `design/upf/<ip>_<pdk>.upf` (which
  sources `<ip>_power.upf`) before compile, as the sram does (see "IPs with SRAM macros, power
  domains or several configurations" below); run VC LP static checks on the netlist; zero
  errors. Isolation clamp values must match the IP spec's clamp table.

#### `synthesis/run_vendor_synth.py` — Design Compiler section

Constants:
```python
SAED90_PDK = "/opt/ECE_Lib/SAED90nm_EDK_10072017/SAED90_EDK/SAED_EDK90nm"
SAED32_EDK = "/opt/ECE_Lib/SAED32_EDK"
SAED14_EDK = "/opt/ECE_Lib/SAED14nm_EDK_03_2025"

PDK_CONFIGS = {
    "saed90": {"label": "SAED90 (90nm)", "env_var": "SAED90_PDK", "path": SAED90_PDK},
    "saed32": {"label": "SAED32 (32nm)", "env_var": "SAED32_EDK", "path": SAED32_EDK},
    "saed14": {"label": "SAED14 (14nm)", "env_var": "SAED14_EDK", "path": SAED14_EDK},
    "sky130": {"label": "SKY130 (130nm, SkyWater open-source PDK)",
               "env_var": "SKY130_PDK", "path": build_sky130_libs.SKY130_PDK},
}
```

`run_design_compiler(synth_dir, pdk_target)`:
- Sets `PDK_TARGET=<pdk_target>` and the appropriate PDK path env var.
- For `pdk_target == "sky130"` **only**: also calls
  `build_sky130_libs.ensure_sky130_dbs(cfg["path"])` (imported from
  `IP/common/synthesis/designcompiler/`, see sky130 subsection below) and
  sets `SKY130_STDLIB_DB` to the typical-corner `.db` path it returns.
- Writes log to `designcompiler/dc_<pdk_target>_run.log`.
- Timeout: 1200 s per PDK run.

`write_dc_report(synth_dir, pdk_target, util)`:
- Writes `designcompiler/report_<pdk_target>.txt`.
- References `reports/<pdk_target>/` and `netlists/<pdk_target>/`.

CLI flags on csun.edu (`run_vendor_synth.py` — DC synthesis only; STA is a
separate script, `run_primetime_sta.py`, see below):
- `--dc` — run all four PDKs (default when no flags given).
- `--dc90` — 90nm only.
- `--dc32` — 32nm only.
- `--dc14` — 14nm only.
- `--dcsky130` — sky130 only.

### sky130 (SkyWater 130nm open-source PDK, csun.edu only)

Unlike the SAED PDKs, sky130 ships only ASCII `.lib` — no pre-compiled `.db`.
This Design Compiler build **cannot** read ASCII `.lib` directly as a
`target_library`/`link_library`: it fails with `Error: ... is not a DB file.
(DB-1)`, but critically **exits 0 anyway** and silently continues with
black-box/unmapped cells — a "PASS" result under this failure mode is bogus
(garbage cell counts, non-functional netlist). Always check the run log for
`black-box`, `unmapped components`, or `DB-1` after any sky130 run, not just
the exit code.

Also note: `dc_shell`'s own `read_lib` command fails on this host with
`Error: The read_lib command failed to run. Check the installation of
Library Compiler. (LCSH-3)` — compiling must go through the separate
`lc_shell` binary (Library Compiler), not `dc_shell`.

**This is solved once, centrally, for every IP** in
`IP/common/synthesis/designcompiler/build_sky130_libs.py` — not
re-implemented per IP:
- Compiles all three `sky130_fd_sc_hd` corners to `.db` via `lc_shell`
  (`read_lib "<ascii .lib>"` then `write_lib <libname> -output "<db path>"`
  in one batch script): `ss_100C_1v60` (worst-case), `tt_025C_1v80`
  (typical — `SKY130_SYNTH_CORNER`, used for synthesis), `ff_n40C_1v95`
  (best-case).
- Caches the compiled `.db` files in
  `IP/common/synthesis/designcompiler/sky130_lib/` (mtime-checked against
  the source `.lib`, so repeat runs across any IP skip recompiling).
- Exposes `ensure_sky130_dbs(pdk_path) -> {corner: db_path}`,
  `SKY130_PDK`, `SKY130_CORNERS`, and `SKY130_SYNTH_CORNER`.

Any IP's `run_vendor_synth.py` must import it rather than duplicate it:
```python
_IP_COMMON_PATH = os.environ.get("IP_COMMON_PATH") or str(
    Path(__file__).resolve().parent.parent.parent.parent / "common"
)
sys.path.insert(0, str(Path(_IP_COMMON_PATH) / "synthesis" / "designcompiler"))
import build_sky130_libs
```
(`IP_COMMON_PATH` is exported by `setup.sh`; the fallback derives the same
path relative to the script when it isn't set.)

`synthesis/designcompiler/synth.tcl`'s `sky130` branch reads `SKY130_STDLIB_DB`
directly as `STDLIB` — it does **not** build the library path itself from
`SKY130_PDK`, unlike the SAED branches.

`volare` (now in `virtualenv/requirements.txt`) is available for
fetching/managing future sky130 PDK versions by hand, but is not imported by
any script — the PDK install this repo points at
(`build_sky130_libs.SKY130_PDK`) was placed manually per-user on csun.edu,
not through volare's own bookkeeping (`volare ls --pdk-root <path>` returns
`[]` for it).

#### `synthesis/clean.sh`

A standalone bash script that removes all DC- and PrimeTime-generated files:
- Directories: `cksum_dir/`, `reports/`, `netlists/`, `ARCH/`, `ENTI/`, `PACK/` (DC VHDL library dirs), `alib-*/` (compile_ultra's abstract-library cache, one shared dir across whichever PDKs were synthesized — numeric suffix e.g. `alib-52` isn't stable, so this is a glob in both `clean.sh` and `run_vendor_synth.py`'s `DESIGNCOMPILER_CLEAN_DIR_GLOBS`).
- Files: `*.v`, `*.sdf`, `*.pvk`, `*.pvl`, `*.syn`, `*.mr`, `dc_saed90_run.log`, `dc_saed32_run.log`, `dc_saed14_run.log`, `dc_sky130_run.log`, `command.log`, `default.svf`, `report.txt`.
- PrimeTime: `primetime/reports/`, `primetime/.rce/`, `primetime/pt_*_run.log`,
  `primetime/pt_shell_command.log` (see PrimeTime STA subsection below for
  what is deliberately **not** removed).
- Yosys: `yosys/work/`.
- Python: `__pycache__/`.
- **Never** removes `IP/common/synthesis/designcompiler/sky130_lib/` — that
  cache is shared across every IP, not a per-IP artifact; cleaning one IP's
  synthesis outputs must not force every other IP to recompile it.

Must be called from the top-level `cleanup.sh`, in addition to
`run_vendor_synth.py --clean` **and** `run_primetime_sta.py --clean` (see
below — two separate scripts, two separate `--clean` calls).

### PrimeTime STA (csun.edu only, `synthesis/run_primetime_sta.py` + `synthesis/primetime/`)

A **separate script from `run_vendor_synth.py`** — DC synthesis and
PrimeTime STA are two distinct steps you run one after the other, not one
combined tool. STA runs against whichever PDK(s) `run_vendor_synth.py`
already synthesized (it reads their netlists + `.sdc`, does not
re-synthesize). It covers all four PDKs, not just SKY130:
- SAED90, SAED32, SAED14 — one STA run each, against the same single
  `.db` corner each EDK was already synthesized to (see the `synth.tcl` PDK
  table above — `saed90nm_max`, `saed32rvt_ss0p95v125c`,
  `saed14rvt_base_ss0p72v125c`). This is a real timing recheck of the
  gate-level netlist, not a repeat of DC's own compile-time estimate.
- SKY130 — three STA runs, one per PVT corner (`ss_100C_1v60`,
  `tt_025C_1v80`, `ff_n40C_1v95`, already compiled to `.db` by
  `build_sky130_libs.py` — see sky130 subsection above), all three
  rechecking the **one** netlist set DC produced (synthesized only to the
  typical corner). This is the one PDK here with real multi-corner
  coverage to check against — the SAED EDKs each ship a single `.db`, so
  there's no second/third corner for them, just the one STA-vs-synthesis
  cross-check.

CLI flags on `run_primetime_sta.py` (no flags at all = everything: all
three SAED targets + all three SKY130 corners):
- `--saed90` / `--saed32` / `--saed14` — one SAED target only.
- `--sky130` — SKY130, all three corners.
- `--ss` / `--tt` / `--ff` — one SKY130 corner only.
- `--clean` — remove STA outputs. **Host-agnostic and a no-op-safe on
  non-csun.edu hosts** (unlike running STA itself) so the top-level
  `cleanup.sh` can call it unconditionally, the same way
  `run_vendor_synth.py --clean` already is.

#### `synthesis/primetime/sta.tcl`

One shared script for every target (SAED or SKY130 corner) — driven
entirely by env vars set by `run_primetime_sta.py` (`PT_TARGET`, `PT_DB`,
`PT_NET_DIR`, `PT_RPT_DIR`), not command-line args, matching `synth.tcl`'s
own env-var convention. Per variant/suffix (`""` for SV, `"_vhdl"` for
VHDL):
```
read_verilog <netlist>.v
current_design <variant>
link
read_sdc <netlist>.sdc
update_timing
report_timing -max_paths 10 -delay_type max   -> reports/<target>/<variant>[_vhdl]_timing.rpt
report_qor                                     -> reports/<target>/<variant>[_vhdl]_qor.rpt
report_constraint -all_violators               -> reports/<target>/<variant>[_vhdl]_constraint.rpt
remove_design -all
```
`<target>` is `saed90`/`saed32`/`saed14` or an SKY130 corner name; `PT_NET_DIR`
points at `designcompiler/netlists/sky130/` for all three SKY130 corners and
`designcompiler/netlists/<target>/` for a SAED target (see
`netlist_pdk_for()` in `run_primetime_sta.py`). Exits 1 (rather than
erroring out) if a variant's netlist/SDC is missing. A one-time, harmless
startup message — `Error: Library Compiler executable path is not set.
(PT-063)` — appears in every `pt_shell` log; it does not affect the exit
code or the generated reports (this repo's flow never calls into LC from
PrimeTime) and should not be treated as a real failure.

#### `synthesis/run_primetime_sta.py`

```python
PT_BIN = "pt_shell"
SAED_TARGETS = {"saed90": {...}, "saed32": {...}, "saed14": {...}}  # label/desc/db per target
SKY130_CORNER_DESC = {"ss_100C_1v60": "worst-case", "tt_025C_1v80": "typical", "ff_n40C_1v95": "best-case"}
```

`run_sta(synth_dir, target)`:
- Resolves the netlist directory via `netlist_pdk_for(target)` — `"sky130"`
  for any SKY130 corner, `target` itself for a SAED target — and checks
  `designcompiler/netlists/<pdk>/*.v` exist first; if not, errors out
  pointing at the matching `run_vendor_synth.py` DC flag rather than trying
  to synthesize on the fly.
- Resolves the `.db` via `resolve_db(target)`: `build_sky130_libs.ensure_sky130_dbs()`
  for SKY130 (same shared cache as DC synthesis), or the hardcoded SAED
  `.db` path (same one `synth.tcl` used) for a SAED target — no separate
  PrimeTime-only compile step either way.
- Writes log to `primetime/pt_<target>_run.log`. Timeout: 1200 s per target.

Pass/fail (`ok` return value) reflects whether `pt_shell` **ran**
successfully (exit 0) — not whether timing was met. Timing MET/VIOLATED is
a separate field, parsed from `report_qor`'s `Critical Path Slack` /
`Total Negative Slack` lines (worst-case WNS across all 8 variants' `*_qor.rpt`
files, TNS summed across them) via `parse_pt_qor`. **Only the
`(max_delay/setup)` sections count toward WNS/TNS** — `report_qor` also has a
`(min_delay/hold)` section per clock, and taking the minimum over every
`Critical Path Slack` reports the hold slack as "WNS" (bus_matrix port bug,
2026-10-10). Report hold WNS per variant separately, plus the number of
`report_constraint -all_violators` entries (count `(VIOLATED` — PrimeTime
also prints `(VIOLATED: increase significant digits)` for rounding-level
max_capacitance violators), and written into
`write_pt_report`'s `report_sta_<target>.txt` alongside a `STATUS: PASS`
line that only ever means "STA completed" — exactly the same PASS/timing
split already used by `write_vivado_report`. A `VIOLATED` target is a real
synthesis/STA finding to record in `known_issues.md`, not a script bug.

#### High-fan-out select nets (interconnect IPs)

A wide AND-OR mux selected by a registered one-hot (e.g. bus_matrix's grant
selecting a 69-bit request field) times out on SAED90 even at small cell
counts: SAED90's wire-load models give each net a wire delay that grows much
faster than its fan-out (~0.3 ns at fan-out 2, 2.4–2.9 ns at fan-out 5–7), so
every buffer level costs 2.5–3 ns. What helped (bus_matrix, -1.25 → -0.56 ns,
and SKY130 ss +0.84 → +2.54 ns):
- `set_cost_priority -delay` before compile — by default DC fixes design
  rules first and leaves timing-critical sinks at the leaves of the buffer
  tree;
- a second `compile_ultra -incremental` pass;
- keeping decoders out of request paths in the RTL (drive a slave request
  from the registered grant, not `grant & request`).
`set_max_fanout` alone changed nothing, and `-timing_high_effort_script` is
ignored by this DC version (OPT-1342). To diagnose, run
`report_timing -nets -capacitance -transition_time -input_pins` in PrimeTime:
large `Incr` on an input pin with small cell delays is wire-load delay.

#### Design rules: make DC and PrimeTime agree (master adapters, 2026-11-28)

Reference: `IP/common/synthesis/mst_if/` and `verify_mst_if.py --dc --sta`. A netlist whose
DC run is clean can still show `max_capacitance` violators in PrimeTime; the existing IP
flows did not notice because their STA pass criteria ignore DRVs (sram SAED32: 34 on
sram_apb; bus_matrix: 13–32 per variant; open item in `IP_PHASE_CHECKLIST.md`). For new IP:
- **`set_ideal_network -no_propagate`** on the clock and reset ports. Without
  `-no_propagate` the ideal attribute propagates through combinational logic, so a net
  derived from the synchronous reset (e.g. a register load enable with fan-out ~36) is ideal
  too, DC never buffers it, and PrimeTime (which propagates differently) sees the real load.
- **SAED32:** its input pins have a capacitance *range* (AO22X1 A1 0.349 / 0.522 fF); DC sizes
  against the nominal value, PrimeTime checks max_capacitance against the top (~1.5x). Set a
  DC-only `set_max_capacitance 5.0 [current_design]` (8 fF smallest pin limit / 1.5) **after**
  `write_sdc`, so PrimeTime still signs off against the library's own limits (+5 % area).
- **SKY130:** DC can close the library's 1.5 ns `max_transition` with no margin and leave a
  high-fan-out load-enable net just over it (skid buffer VHDL variants, 1.53 ns, fan-out 17).
  Set a DC-only `set_max_transition 1.42 [current_design]` (5 %) after `write_sdc`, as the
  SAED32 capacitance margin (`IP/common/synthesis/stream/designcompiler/synth.tcl`).
- **SAED wire-load model:** fixed (top mode, chosen from the cell area after the first
  compile, then an incremental compile) and written next to the netlist for PrimeTime, as the
  sram does.
- **Pass criteria:** DC = timing met, **no design-rule violators** (count `(VIOLATED` only in
  the `max_transition` / `max_capacitance` / `max_fanout` sections: `max_leakage_power` is
  compile_ultra's unreachable 0 target, and SAED14 lists `min_capacitance` 0.00 vs 0.00 on
  dont_touch nets), no latches (`all_registers -level_sensitive`). PrimeTime = setup and hold
  met, `report_constraint -all_violators` empty, and no `Warning:` line from `check_timing`.
- **Registered outputs, checked:** when a spec says every output comes from a flop,
  `get_timing_paths -from <data inputs> -to [all_outputs]` must be empty.

#### Gate-level simulation bench timing (master adapters, 2026-11-28)

- **Drive inputs where STA assumes they arrive:** a bench that drives the DUT at the falling
  edge gives inputs 5 ns of a 10 ns cycle, while a 30 % input delay assumes 7 ns. Low-slack
  netlists (SAED90 +0.00 ns, SAED14 +1.27 ns) then fail with SDF and pass at zero delay. Drive
  at `posedge + IO_DELAY` (`mst_if_tests.sv`, event `drv`); the same failure pattern also
  shows the SDF runs are timing-sensitive.
- **The reset is an input too** (skid buffer, 2026-11-29): drive `rst_n` at the rising edge
  like the data. A falling-edge reset gave SAED90's reset fan-out 5 ns where it needs ~7 ns
  and failed with SDF only (`tb_claude_skid_buffer.sv`, `do_reset`).
- **Start the clock at 0** with its first rising edge a full period after time 0
  (`logic clk = 1'b0;` then `#(CLK_PERIOD / 2)` toggles). A clock that starts at 1 makes the
  X -> 1 at time 0 an edge, which the netlist sees and the RTL bench does not count; it broke
  SAED32 / SAED14 gate-level runs.
- **Reset checks need an initialized "previous edge was in reset" flag:** a netlist may drive
  an output from a flop's QN, which is 1 when flops power up at 0 (`+vcs+initreg+0`), and a
  synchronous reset only defines it after the first edge. An uninitialized flag skips the
  power-up edge only by accident (X at RTL).
- Compare with and without SDF (`--no-sdf`, `+delay_mode_zero`) to separate function from
  timing; the DUT needs a `+define` that instantiates the netlist without parameters.

### Yosys (`synthesis/yosys/`)

Yosys (0.60) cannot parse a package import in a module header
(`module X import pkg::*; #(...)`). Reference package items by name in
parameter defaults instead (`parameter int N = pkg::N`) so the RTL itself
reads in Yosys — the timer instead keeps a Yosys-only copy of its regfile
(`timer_regfile_synth.sv`), which can drift.

Write one `.ys` script per bus-interface variant for both SV and VHDL:

**SV variants** (`synth_IP_NAME_<proto>.ys`):
- `read_verilog -sv` all RTL sources including `claude_<proto>_if.sv`.
- `synth -top IP_NAME_<proto> -flatten`, `stat`, `write_verilog -noattr`.

**VHDL variants** (`synth_IP_NAME_<proto>_vhdl.ys`):
- Load the ghdl plugin: `plugin -i ghdl`.
- `ghdl --std=08 <interface.vhd> <common.vhd> ... <variant.vhd> -e IP_NAME_<proto>`.
- `synth -top IP_NAME_<proto> -flatten`, `stat`, `write_verilog -noattr work/IP_NAME_<proto>_vhdl_synth.v`.

**Lessons from the sram IP (Yosys 0.60, 2026-11-25):**
- The built-in SV frontend fails on ordinary SV (e.g. `r++` in a constant function). Read SV
  with the **yosys-slang** plugin instead (`plugin -i slang; read_slang <files> --top X -G ...`),
  which accepts everything VCS / Design Compiler accept; keep `read_verilog -sv` only where
  the plugin is missing.
- GHDL needs `-frelaxed` for a shared variable (the dual-clock true dual-port RAM template).
- On the ghdl plugin's dual-clock RAM, Yosys 0.60 `memory_collect` / `write_verilog` assert
  (`kernel/mem.cc` `port.clk == wport.clk`): skip the `memory` pass for those netlists, write
  RTLIL (`write_rtlil`), and count memories from `stat`'s "memories" line.

Write `synthesis/yosys/run_synth.py`:
- Invokes Yosys on each SV and VHDL variant script.
- Parses `stat` output for total cells and flip-flop count.
- Writes `synthesis/yosys/work/synthesis_report.log` with a per-variant summary table.

### Vivado (`synthesis/vivado/`)

Target device: **`xc7z010clg400-1`** (Zynq-7010, CLG400 package, speed grade -1 —
Zybo-Z7-10 board).

1. Write `synthesis/vivado/synth.tcl`:
   - Creates an **in-memory** project (`create_project -in_memory -part xc7z010clg400-1`).
   - Sets `target_language Verilog` (valid values are `Verilog` or `VHDL` — **not**
     `SystemVerilog`; SV sources are still read with `read_verilog -sv`).
   - Reads all SV RTL sources with `read_verilog -sv`.
   - **Do not** call `set_property -name {STEPS.SYNTH_DESIGN.ARGS.MORE OPTIONS} -objects
     [get_runs synth_1]` — `get_runs synth_1` returns empty in an in-memory project.
   - Writes the OOC XDC clock constraint to a temp `.xdc` file, then reads it with
     `read_xdc <file>`. **Do not** use `read_xdc - << { ... }` — stdin is not supported
     in batch mode.
   - Runs `synth_design -top IP_NAME_apb -part xc7z010clg400-1 -mode out_of_context
     -flatten_hierarchy rebuilt`.
   - Writes utilization report to `synthesis/vivado/utilization.rpt`.
   - Writes timing summary to `synthesis/vivado/timing_summary.rpt`.
2. Run via `synthesis/run_vendor_synth.py --vivado`.
3. Verify WNS ≥ 0 at 100 MHz.
4. RTL rule for XPM memories (sram 2026-11-25): an `xpm_memory_*` with
   `WAKEUP_TIME "use_sleep_pin"` needs `MEMORY_PRIMITIVE "block"` (or `"ultra"`); `"auto"` is
   rejected by DRC 40-42. Check every vendor leaf in xsim (`-L xpm`) as well as in synthesis.

### Quartus (`synthesis/quartus/`)

Target device: **`5CSEMA4U23C6`** (Cyclone V SE A4 — DE0-Nano-SoC / Arrow SoCKit).

1. Write `synthesis/quartus/synth.tcl`:
   - Loads **`package require ::quartus::project`** and **`package require ::quartus::flow`**.
   - `execute_module -tool map` belongs to `::quartus::flow` — load that package, not
     `::quartus::misc`.
   - **Do not** call `execute_flow -analysis_and_synthesis`.
   - **Do not** call `report_utilization` or `report_timing_summary`.
   - Creates the project under `synthesis/quartus/work/IP_NAME_apb/`.
   - Sets `FAMILY "Cyclone V"`, `DEVICE "5CSEMA4U23C6"`, `TOP_LEVEL_ENTITY IP_NAME_apb`.
   - Adds all SV RTL sources with `SYSTEMVERILOG_FILE` assignments.
   - Writes an SDC file if it does not exist; adds it with `SDC_FILE` assignment.
   - Runs `execute_module -tool map`.
   - Calls `project_close` before exiting.
   - **Deletes the project directory before `project_new`**: `project_new -overwrite` keeps
     the old `.qsf` file list, so a stale source list survives a re-run.
2. Run via `synthesis/run_vendor_synth.py --quartus`.
3. **Quartus Prime Lite / Standard reads SystemVerilog-2005 only** (`SYSTEMVERILOG_2009` is a
   Pro-edition value). It rejects three constructs that VCS, Xcelium, Verilator, xsim, DC,
   SpyGlass, VC Formal and Vivado accept: generate constructs without an explicit
   `generate` / `endgenerate` region, `for (genvar i = ...)`, and `localparam` in the
   parameter port list. Do not change signed-off RTL for this: give Quartus generated
   SV-2005 copies instead (`IP/common/verification/tools/quartus_sv.py`, shared since
   2026-12-18; it was sram's `synthesis/quartus/quartus_sv.py`: wraps each outermost
   `g_*`-labelled generate construct, hoists genvars to one declaration per module, turns
   header `localparam` into `parameter`; modules that already have explicit generate regions
   pass through). Users: sram `run_vendor_synth.py --quartus` (copies under
   `work/<variant>_src/`) and `verify_comp.fpga_flow` for components that set
   `fpga_quartus_sv2005` (the fifo, whose `sram` netlists include the sram macros). This
   depends on the coding-style rule that every generate block is labelled `g_*`.
4. altsyncram rules (sram 2026-11-25): with a single byte lane whose width is not a multiple
   of 8/9 (e.g. a 39-bit ECC word), do not drive `byteena` (error 272006) — tie it high and
   gate `wren` with the lane enable; a VHDL `altsyncram` component must declare the port-B
   generics (`width_b`, `widthad_b`, `numwords_b`) even in single-port mode (error 287087); in
   a common-clock true dual-port RAM gate each `wren_a/b` with that port's chip select, and
   do not connect `clock1` when every port-B register uses CLOCK0: tie it to its default
   (`1'b1` / `'1'`), else Quartus stops with 272006 ("connected clock1 port ... is unused")
   and 287078 (sram `sram_macro_dp_altera`, found by the fifo `--fpga` run 2026-12-18; the
   sram matrix only built `COMMON_CLK = 0`). Synthesize every clocking mode a leaf supports
   somewhere, not only the one the IP's own matrix uses.
5. Report ALMs from the map report's estimate; the flow summary shows N/A before the Fitter.

### `synthesis/run_vendor_synth.py` — Common

- Accepts `--vivado`, `--quartus`, `--yosys` (standard hosts); `--dc`, `--dc90`, `--dc32`, `--dc14`, `--dcsky130` (csun.edu).
- Default on standard hosts: run Vivado + Quartus + Yosys. Accept `--jobs N` (Vivado needs
  ~2-3 GB per job) and the `--cfg` / `--proto` / `--lang` filters so one netlist can be re-run.
- Default on csun.edu: run DC with all four PDKs (`--dc` behavior).
- Locates tools with `shutil.which`.
- Invokes each TCL script via `subprocess.run` with `stdout=PIPE, stderr=STDOUT`.
- Exits 0 only when all requested tools pass.

### IP/common components: Design Compiler through `synthesis/comp/` (2026-12-04)

The component runners (`verify_comp.py` `--dc` / `--sta` / `--gls`) use the shared
`IP/common/synthesis/comp/designcompiler/synth.tcl`. That script expects ports `clk` /
`rst_n`. A component with protocol port names (`PCLK`, `HRESETn`, `RST_I`, ...) synthesizes
a pass-through wrapper `<top>_syn` (`if_err/synth/`, generated from the port list).
The IN2OUT gate fails on any combinational input -> output port path. A component whose
protocol makes some paths combinational (APB, Wishbone, a bridge's `rd_data` -> read data)
lists exactly those pairs in `dc_in2out_ok` (input glob, output glob). They reach DC as
`COMP_IN2OUT_OK`; the proc `in2out_allowed` reports them as `IN2OUT_OK`, and any other pair
still fails (report `reports/<name>_in2out.rpt`). Without the key the gate is unchanged.

### Common

- All synthesis flows are batch/TCL only — no GUI, no interactive steps.
- Any synthesis warning from RTL sources must be resolved or documented in
  `synthesis/known_issues.md` (warning text, tool, line, root cause, disposition).
- Update `README.md` — **Synthesis Results** section with actual numbers and dates.
- DFT ports in the FPGA / Yosys flows: the IP-level (out-of-context) runs leave
  `test_mode_i` / `scan_en_i` as free inputs, so the reported area includes the small DFT
  logic (for example test-mode reset gating). Report that as is. SoC tops tie both ports
  to 0, and the logic disappears there.

## IPs with SRAM macros, power domains or several configurations (sram, 2026-11-25)

Lessons from the sram's Step 10; follow them for the next IP of this kind.
Reference implementation: `IP/system/sram/synthesis/` and
`IP/system/sram/synthesis/known_issues.md`.

- **RTL must parse in Design Compiler.** DC Y-2026.03 rejects SV `parameter
  string` (VER-700: use an untyped parameter) and much of VHDL-2008 (see
  `VHDL2008CodingStyle.md` "Design Compiler subset"). Elaborate every top in DC
  early, not after verification.
- **Netlist matrix.** A netlist cannot be re-parameterized: synthesize every
  configuration the IP ships (sram: base / opts / dp x 4 buses x SV / VHDL =
  24 per PDK), rename each top `<top>[_cfg][_vhdl]` after elaboration.
- **Macros.** Link the macro `.db` files with the standard cells (SAED90 one
  `.db` per macro, SAED14 one per corner, SKY130 compiled by
  `build_sky130_libs.ensure_sky130_sram_dbs`). If a vendor liberty lacks pins
  the model has, build a patched copy (`build_saed32_sram_libs.py`), never edit
  vendor files, and do not commit licensed derivatives. Count macros in the
  written netlist (a report_reference parse wraps long names).
- **Wire-load model.** The SAED libraries pick the model from total cell area,
  which macros dominate; choose it from the logic area instead (top mode, after
  a first compile) and print it. PrimeTime must apply the same model per
  netlist: it is not in the `.sdc` (written before the choice), so read it from
  DC's timing report.
- **Synthesis margin.** PrimeTime's delay calculation is slightly more
  pessimistic than DC's (about 0.03 ns on SKY130). Compile with
  `set_clock_uncertainty -setup <margin>` set **after** `write_sdc`, so STA and
  gate-level simulation see the real constraint. A Tcl `proc` needs the margin
  variable in its `global` list (a missing global silently produced no
  netlists, DC still exited 0 — check the summary, not the exit code).
- **Parallel DC jobs.** Clean only each job's own files (exact names, not a
  glob that matches other configurations), turn a crashed job into a FAIL, run
  long batches detached (`setsid nohup`) so they survive the editor session.
- **Gate-level simulation.** When the system bench cannot drive netlists
  (reference models probing internal nets, parameters not matching any netlist),
  write a dedicated gate-level body with the same BFMs and a shadow memory.
  Rename each netlist's sub-modules per instance before compiling several
  netlists together (DC names sub-designs by parameters; different logic can
  share a name). Provide `--no-sdf` with `+delay_mode_zero` (cell models carry
  their own specify / `#` delays) to separate timing from function.
- **Vendor simulation models can disagree with their liberty** — DC maps by the
  liberty. Found: SAED90 DFFSSR/SDFFSSR set/reset priority, SKY130 OpenRAM
  arbitrary 3 ns read delay. Fix in generated copies
  (`IP/common/verification/tools/pdk_cell_models.py`, `pdk_sram_models.py`) and
  document in `known_issues.md`.
- **Power intent.** Write UPF for PDKs whose macros lack sleep pins (switched
  domain per power domain, isolation on its outputs) and check it with VC LP
  (`vc_static_shell`, `enable_lp base`, `check_lp -stage upf` and `design`).
  Isolation must not share the switch's control (`PSW_ISO_SAME`): use a signal
  that brackets the switch-off (sram: "domain awake"). At RTL,
  `ISO_INST_MISSING` / `ISO_STRATEGY_UNUSED` are expected (no cells yet); count
  every other error, and cross-check parsed tag counts against the report's
  Management Summary (counts may carry a `*`). In the UPF interpreter
  `find_objects` returns names (no `get_object_name`), generate scopes are part
  of the instance name (`*u_prim`), and shell Tcl variables are visible.
- **Accepted failures** (SAED90 here) are a user decision: the report still says
  FAIL and prints a pointer (`DC_KNOWN_FAILURES`, `STA_KNOWN_FAILURES`,
  `POSTSYN_KNOWN_FAILURES`).

## Outputs

**On standard hosts:**

| Artifact | Description |
|----------|-------------|
| `synthesis/yosys/synth_IP_NAME_<proto>.ys` | Yosys SV synthesis scripts (one per variant) |
| `synthesis/yosys/synth_IP_NAME_<proto>_vhdl.ys` | Yosys VHDL synthesis scripts (one per variant) |
| `synthesis/yosys/work/synthesis_report.log` | Yosys area summary |
| `synthesis/vivado/synth.tcl` | Vivado OOC synthesis script (target: Zynq-7010) |
| `synthesis/vivado/utilization.rpt` | Vivado LUT/FF/BRAM/DSP utilization |
| `synthesis/vivado/timing_summary.rpt` | Vivado WNS/TNS timing summary |
| `synthesis/vivado/report.txt` | Human-readable Vivado summary |
| `synthesis/quartus/synth.tcl` | Quartus Analysis & Synthesis script |
| `synthesis/quartus/work/IP_NAME_apb.map.rpt` | Quartus map report |
| `synthesis/quartus/report.txt` | Human-readable Quartus summary |
| `synthesis/run_vendor_synth.py` | Python runner for all tools |
| `synthesis/clean.sh` | Removes all DC-generated outputs |
| `synthesis/known_issues.md` | Documented warnings (may be empty) |

**On *.csun.edu:**

| Artifact | Description |
|----------|-------------|
| `synthesis/designcompiler/synth.tcl` | DC script (SAED90 + SAED32 + SAED14 + SKY130, SV + VHDL) |
| `synthesis/designcompiler/dc_saed90_run.log` | Raw DC output — 90nm run |
| `synthesis/designcompiler/dc_saed32_run.log` | Raw DC output — 32nm run |
| `synthesis/designcompiler/dc_saed14_run.log` | Raw DC output — 14nm run |
| `synthesis/designcompiler/dc_sky130_run.log` | Raw DC output — sky130 run |
| `synthesis/designcompiler/report_saed90.txt` | Human-readable DC summary — 90nm |
| `synthesis/designcompiler/report_saed32.txt` | Human-readable DC summary — 32nm |
| `synthesis/designcompiler/report_saed14.txt` | Human-readable DC summary — 14nm |
| `synthesis/designcompiler/report_sky130.txt` | Human-readable DC summary — sky130 |
| `synthesis/designcompiler/reports/saed90/` | Per-variant area + timing reports — 90nm |
| `synthesis/designcompiler/reports/saed32/` | Per-variant area + timing reports — 32nm |
| `synthesis/designcompiler/reports/saed14/` | Per-variant area + timing reports — 14nm |
| `synthesis/designcompiler/reports/sky130/` | Per-variant area + timing reports — sky130 |
| `synthesis/designcompiler/netlists/saed90/` | Netlists + SDF + SDC — 90nm |
| `synthesis/designcompiler/netlists/saed32/` | Netlists + SDF + SDC — 32nm |
| `synthesis/designcompiler/netlists/saed14/` | Netlists + SDF + SDC — 14nm |
| `synthesis/designcompiler/netlists/sky130/` | Netlists + SDF + SDC — sky130 |
| `synthesis/run_vendor_synth.py` | Python runner (host-aware; DC on csun.edu) |
| `synthesis/clean.sh` | Removes all DC- and PrimeTime-generated outputs |
| `synthesis/known_issues.md` | Documented warnings (may be empty) |
| `IP/common/synthesis/designcompiler/build_sky130_libs.py` | Shared sky130 `.lib`→`.db` compiler (all IPs) |
| `IP/common/synthesis/designcompiler/sky130_lib/` | Shared compiled sky130 `.db` cache (all IPs) |
| `synthesis/run_primetime_sta.py` | Python STA runner — separate from `run_vendor_synth.py` (SAED90/32/14 + SKY130) |
| `synthesis/primetime/sta.tcl` | PrimeTime STA script (one shared script, all targets, SV + VHDL) |
| `synthesis/primetime/pt_<target>_run.log` | Raw PrimeTime output, per target |
| `synthesis/primetime/report_sta_<target>.txt` | Human-readable STA summary, per target |
| `synthesis/primetime/reports/<target>/` | Per-variant timing/QoR/constraint reports, per target |

## Quality Gate

- **New IP:** the clock-gating report exists per variant and STA has no clock-gating check
  violations; with `PWR_GATE` = 1, VC LP is clean and the UPF loads in DC and PrimeTime.
  FPGA flows synthesize with `CLK_GATE_EN` = 0 (gates pass-through) and report it.

**Standard hosts:**
- **Every design file — IP and `IP/common` alike — synthesizes in Vivado and Quartus**
  (user 2026-11-29), SV and VHDL. The pass rule is that the tool completes synthesis
  without an error. Latches are acceptable where designed as such, and warnings are not
  gated; review them, do not fail on them (a latch / critical-warning gate was tried and
  removed, 2026-11-29). `IP/common` components run it as `verify_<group>.py --fpga`
  (xc7z010 out of context, 5CSEMA4U23C6 Analysis & Synthesis, default parameters).
  `verify_comp.fpga_flow` (also used by the fifo `run_vendor_synth.py --fpga`) takes two
  optional component keys (2026-12-18): `fpga_tool_params` = {tool: fn(params) -> dict},
  merged over the netlist's parameters for that tool only (the fifo gives Quartus
  `TECH = 2`, ALTERA, for `MEM_STYLE 2`: Quartus rejects the generic dual-port model, 10028),
  and `fpga_quartus_sv2005` (Quartus reads `quartus_sv.py` copies of the SV). Components
  without the keys build exactly as before.
- Yosys completes without errors for all SV and VHDL variants. Use Yosys's own
  `read_verilog -sv` for SV where possible: it is the strictest about `rtl.md` §4g (it
  rejects `return` in a function); the `yosys-slang` plugin is the fallback for IPs that
  need it (sram).
- Vivado exits 0; `utilization.rpt` and `timing_summary.rpt` written; WNS ≥ 0 at 100 MHz.
- Quartus exits 0; `*.map.rpt` is written.
- `synthesis/run_vendor_synth.py` exits 0 with all available tools passing.

**On *.csun.edu:**
- DC exits 0 for all SV and VHDL variants under SAED90, SAED32, SAED14, and SKY130.
- `netlists/saed90/`, `netlists/saed32/`, `netlists/saed14/`, and `netlists/sky130/` all
  populated with `.v` and `.sdf` files.
- sky130 run log contains no `black-box`, `unmapped components`, or `DB-1` — exit code
  alone does not prove the sky130 run actually mapped to real cells (see sky130 subsection).
- Every generated `.sdc` contains a real `create_clock` line for its variant's actual
  clock port — an empty/missing `create_clock` means the wrong clock port name was
  used and the run silently compiled unconstrained (see Known Tcl Pitfalls below).
- `synthesis/run_vendor_synth.py` exits 0 for all four PDK runs.
- `synthesis/run_primetime_sta.py` (no flags — all six targets) exits 0 —
  this means STA **ran** successfully on every target, not that timing was
  met at every one; a `VIOLATED` target is a legitimate result to record in
  `known_issues.md`, not a gate failure.

**All hosts:**
- `synthesis/known_issues.md` exists (even if empty) and all unresolved warnings are documented.
- All scripts run non-interactively from the command line.

## Known Tcl Pitfalls

| Tool | Wrong | Correct |
|------|-------|---------|
| DC | `read_file {claude_apb_if.sv ...}` | `analyze -format sverilog {claude_apb_if.sv ...}` — only `analyze` honors `search_path` |
| DC | `read_file {timer_ahb.vhd}` | `analyze -format vhdl {timer_ahb.vhd}` |
| DC | `set_app_var search_path "path1 path2"` | `set_app_var search_path [list path1 path2]` |
| DC | `target_library`/`link_library` pointed at sky130's ASCII `.lib` | Errors `File is not a DB file (DB-1)` but **exits 0** with black-box cells; pre-compile to `.db` via `lc_shell` first (`build_sky130_libs.py`) |
| DC | `read_lib` inside `dc_shell` to compile sky130's `.lib` | Fails `Check the installation of Library Compiler (LCSH-3)` on this host; use the separate `lc_shell` binary instead |
| DC | `create_clock -period 10 clk` for every SV variant (hardcoded port name) | SV top-level clock ports are protocol-specific (`PCLK`/`HCLK`/`ACLK`/`CLK_I`), same as VHDL — hardcoding `clk` warns `Can't find object 'clk' (UID-95)` and **exits 0**, silently compiling with no clock at all (`report_timing` shows `Path Group: (none)`, unconstrained); look up the port per variant, e.g. an `sv_clocks` array mirroring `vhdl_clocks` |
| PrimeTime | Treating `pt_shell`'s `Error: Library Compiler executable path is not set. (PT-063)` as a run failure | Harmless startup message on this host, unrelated to STA; check the exit code and `report_qor`/`report_timing` content instead |
| Vivado | `set_property target_language SystemVerilog` | `set_property target_language Verilog` |
| Vivado | `read_xdc - << { ... }` (stdin, fails in batch) | Write XDC to a temp file, then `read_xdc <file>` |
| Vivado | `get_runs synth_1` in in-memory project | Omit — returns empty; pass `-mode out_of_context` directly to `synth_design` |
| Quartus | `package require ::quartus::misc` for `execute_module` | `package require ::quartus::flow` |
| Quartus | `execute_flow -analysis_and_synthesis` | `execute_module -tool map` |
| Quartus | `report_utilization` / `report_timing_summary` | Parse auto-generated `*.map.rpt` from Python |
