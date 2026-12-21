# Step 12 — `cleanup` Sub-Agent

## Trigger

All prior steps (1–11, including power analysis) complete and `verification/tools/regression_IP_NAME.py` exits 0.

**Cleanup is always the last step.** Nothing runs after it; if any earlier step is re-run
or changed afterwards, run cleanup again.

## Prerequisites

- `verification/regression/report.md` shows all tests and lint checks as `PASS`.
- `synthesis/vivado/report.txt` and `synthesis/quartus/report.txt` confirm timing closure
  at 100 MHz.
- No un-resolved items in `synthesis/known_issues.md`.

## Responsibilities

1. Run `cleanup.sh` (created in Step 1) to remove **every** tool output — after it runs,
   `git status --ignored` inside `IP_NAME/` must show nothing:
   - `verification/work/` contents (includes post-syn sims and power reports under
     `work/postsyn/<pdk>/<proto>/`, and the code coverage output of `sim_IP_NAME.py
     --coverage`: per-run `cov.vdb/` and `cov_report/`, `work/coverage/`,
     `work/coverage_merged.vdb/`, `work/coverage_urg.log`; VHDL runs add `cov_report_raw/`,
     `vhdl_const.el`, `vhdl_const_excl.txt`, `work_lib/`, `synopsys_sim.setup`, and
     `work/coverage/vhdl/`, `work/coverage_merged_vhdl.vdb/`, `work/coverage_urg_vhdl.log`).
   - Code coverage outside `work/`:
     - `verification/work.vdb/`: urg writes `<dir>.vdb` beside the directory when `-dbname`
       has no `.vdb` suffix. The runner must pass `-dbname <work>/coverage_merged.vdb`;
       cleanup still removes the stray one.
     - Hand-run coverage in the `IP_NAME/` root, `verification/` and `verification/tools/`:
       `*.vdb/`, `urgReport/` (VCS/URG); `cov_work/`, `xcelium.d/`, `xrun.log`,
       `xrun.history`, `xrun.key`, `waves.shm/`, `.simvision/` (Xcelium).
     - List all of these in `.gitignore` as well. Reference: `IP/system/sram/cleanup.sh`.
   - Formal: `python3 verification/tools/formal_IP_NAME.py --clean` — SymbiYosys run dirs,
     `verification/formal/results.log` **and** `verification/formal/vcf/results.log`
     (VC Formal). `run_formal.sh --clean` alone misses both results logs.
   - Files Synopsys tools drop into whatever directory they are launched from, in the
     `IP_NAME/` root and `verification/tools/`: `command.log`, `*_command.log`,
     `fsdb2vcdLog/`, `verdiLog/`, `novas_dump.log`, `ucli.key`, `DVEfiles/`, `csrc/`,
     `simv*`, `vcdplus.vpd`, `.rce/`. These appear when a tool is run by hand (debugging),
     not from the scripts.
   - `firmware/build/`, `firmware/obj/`, `firmware/lib/`, and the firmware runner's log
     directory (sram: `verification/firmware/fw_results.log`, recreated by `fw_sram.py`;
     missed by the sram cleanup.sh until Step 11).
   - Synthesis intermediate files in `synthesis/*/` via two calls:
     - `python3 synthesis/run_vendor_synth.py --clean` — Vivado, Quartus outputs.
     - `bash synthesis/clean.sh` — Design Compiler outputs (`reports/`, `netlists/`,
       `ARCH/`, `ENTI/`, `PACK/`, `alib-*/` (compile_ultra's abstract-library
       cache — numeric suffix not stable, glob it), `dc_saed90_run.log`,
       `dc_saed32_run.log`, `dc_saed14_run.log`, `dc_sky130_run.log`, etc.; the sram's
       `run_vendor_synth.py --clean` also removes `designcompiler/work/`). **Never** delete
       `IP/common/synthesis/designcompiler/sky130_lib/` (the shared, committed SKY130
       `.db` cache) or `IP/common/synthesis/designcompiler/saed32_lib/` (the shared
       patched SAED32 SRAM liberty cache, gitignored, rebuilt on demand) — they are
       cross-IP, not per-IP artifacts.
     - On csun.edu, also remove SpyGlass lint scratch output:
       `verification/lint/spyglass/vcst_rtdb`, `vcst_rtdb.bak`, `*.prj.tcl*`,
       `vcst_command.log`, `vcst_session.log*`, `.vcstPref`, `spyglass.out`,
       `report_hdl.txt`, `VCSOptFile.txt` — but keep the static `.prj` files.
     - `python3 synthesis/run_primetime_sta.py --clean` — PrimeTime STA
       outputs (a script separate from `run_vendor_synth.py`; `--clean` is
       host-agnostic and a safe no-op off csun.edu, so call it
       unconditionally like `run_vendor_synth.py --clean` above):
       `synthesis/primetime/reports/`, `synthesis/primetime/.rce/`,
       `synthesis/primetime/pt_*_run.log`,
       `synthesis/primetime/pt_shell_command.log` — but keep
       `synthesis/primetime/sta.tcl` and the committed
       `report_sta_<target>.txt` summaries (same convention as
       `report_sky130.txt`, not per-IP scratch).
   - Vivado journal and log files (`.jou`, `.log`, `.pb`).
   - Quartus `db/` and `incremental_db/` directories.
   - Before committing on csun.edu, check `git status` for **deleted tracked files** the
     work did not touch: the repo lives in `/tmp`, where files untouched for 10 days are
     removed (2026-11-21: 186 files; 2026-11-25: 14 bus_matrix files). Restore them with
     `git restore -- <files>`; never commit those deletions.
2. Update `.gitignore` (at the `IP_NAME/` root) to exclude:
   - All tool-generated scratch files and build artifacts.
   - Waveform databases (`.vcd`, `.fst`, `.wdb`).
   - Simulator working directories.
   - `firmware/build/`, `firmware/obj/`, `firmware/lib/`.
   - `synthesis/*/` intermediate files.
   - `verification/lint/spyglass/` scratch output (see above; not the `.prj` files).
   - Source files and final report files must **never** be excluded.
3. Verify `cleanup.sh` removes all build artifacts without touching:
   - Any source file under `design/`, `verification/testbench/`, `verification/tests/`,
     `verification/tasks/`, `firmware/src/`, `firmware/include/`, `firmware/examples/`.
   - Any report file under `verification/regression/`, `synthesis/`, `doc/`.
4. Run a final full regression from a clean state:
   - `bash cleanup.sh && python3 verification/tools/regression_IP_NAME.py`
   - Confirm `verification/regression/report.md` regenerates and shows all `PASS`.
   - Each host writes its own report (sram: `report.md` on csun.edu,
     `report_standard_host.md` on a standard host). Run the clean regression on every host
     whose flows the IP uses; the release is not clean until both reports are current.
   - Run `bash cleanup.sh` again afterwards, so the tree handed to the commit holds only
     sources and committed reports (`git status --ignored` shows nothing).
   - Do not create the tag or commit unless the user asks; the user commits and tags.
5. Finalize `README.md`:
   - Confirm every `[TBD]` placeholder has been replaced by its owning sub-agent.
     Run `grep -n "\[TBD\]" README.md` — must return zero results.
   - Verify the Overview section accurately describes the completed IP.
   - Confirm all result tables show actual numbers and dates, not placeholders.
   - Check every internal link (e.g., `doc/IP_NAME_regs.html`, `doc/uvm_arch.md`) resolves.
6. Update `doc/spec.md` with final content:
   - Complete register map (linked to `doc/IP_NAME_regs.html`).
   - Resource utilization numbers from synthesis reports.
   - Simulator and synthesis tool versions used (from `setup.sh` or tool `--version`).
   - Known limitations updated from `synthesis/known_issues.md`.
   - Planned improvements (if any).
6. Create the release tag:
   ```
   git tag -a v1.0.0 -m "Initial verified release of IP_NAME"
   ```

## Scratch-only cleanup between releases (user decision 2026-12-18)

When the user asks to clean up tool outputs in the middle of a retrofit or re-run series
(not Step 12), delete scratch only and keep every result a `--collect` reads, so the
regression reports stay reproducible without hours of re-runs:
- delete: build trees and simulator databases inside `verification/work/` and
  `IP/common/verification/*/work/`, every `synthesis/work/` and `synthesis/*/work/`,
  Quartus `db/` / `incremental_db/`, `.Xil/`, the per-run Vivado / Quartus scratch
  (`*_ooc.xdc`, `*.sdc`, `utilization.rpt`, `timing_summary.rpt`, `*_run.log`);
- keep: every `results.log`, `mutants.log`, `regression_results.log` (also inside `work/`),
  lint / firmware / formal result logs, `report*.txt`, `*.md`;
- check afterwards: each regression's `--collect` still passes; `--collect` rewrites the
  report, so copy the tracked reports first and restore them.
Do not run an IP's `cleanup.sh` for this: it removes the result logs as well, and timer's
`run_vendor_synth.py --clean` deletes `synthesis/vivado/report.txt` and
`synthesis/quartus/report.txt`, which sram and bus_matrix keep tracked (timer's are new
2026-12-17 and still untracked). 2026-12-18 run: 25.9 GB freed, 102 result files kept.

**2026-12-21 (csun.edu, user request): whole `work/` folders deleted** in fifo, sram,
bus_matrix, timer and IP/common, results logs inside them included (35 GB free afterwards).
IP/common `--collect` is unaffected; fifo, sram (and the per-run-log steps of bus_matrix /
timer) now report "results missing" until the steps are re-run, so their tracked `report.md`
must not be regenerated by `--collect` until then (handoff, 2026-12-21 session). Before deleting
whole `work/` folders, tell the user which `--collect` sources they hold and offer the
scratch-only cleanup above instead.

## Outputs

| Artifact | Description |
|----------|-------------|
| Finalized `README.md` | No `[TBD]` remaining; all sections populated with real results |
| Updated `.gitignore` | Excludes all tool scratch and build artifacts |
| Updated `doc/spec.md` | Final specification with register map, utilization, tool versions |
| Git tag `v1.0.0` | Marks the verified, clean initial release |

## Quality Gate

- `bash cleanup.sh && python3 verification/tools/regression_IP_NAME.py` exits 0.
- `git status` shows no untracked tool-generated files after a full run + cleanup.
- `grep -n "\[TBD\]" README.md` returns zero results.
- All result tables in `README.md` contain real numbers and dates.
- `doc/spec.md` contains actual utilization numbers (no "TBD" remaining in final fields).
- Git tag `v1.0.0` exists and points to a clean HEAD.
