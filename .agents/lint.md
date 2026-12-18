# Step 5 — `lint` Sub-Agent

## Trigger

Step 4 complete and all directed tests passing.

## Prerequisites

- `design/rtl/verilog/` and `design/rtl/vhdl/` populated with parse-clean sources.
- `verification/lint/` directory exists.
- `verification/tools/lint_IP_NAME.py` skeleton exists from Step 1.
- `IP_COMMON_PATH` is set (sourced from `setup.sh`).
- `${IP_COMMON_PATH}/verification/tools/ip_tool_base.py` exists (provides base class).

**Standard hosts** (not csun.edu):
- `verilator` 5.0+ and `vhdl_ls` (or `vunit`) are on `$PATH`.

**On *.csun.edu** (SpyGlass by default; Verilator / GHDL from the per-user OSS CAD Suite):
- `verification/lint/spyglass/` directory exists with one static `.prj` file
  per SV top-level variant.
- `spyglass_vc` is on `$PATH` (Synopsys SpyGlass, via VC Static compat layer).
- VHDL lint runs GHDL from the per-user OSS CAD Suite when it is installed (SpyGlass has no
  VHDL-2008 path — see the SpyGlass subsection below); `--sv-tool verilator` runs the
  standard-host SV lint.

## Machine-Specific Environment: *.csun.edu

When running on `*.csun.edu`, SV lint defaults to SpyGlass. Since 2026-12-14 a per-user OSS CAD Suite (`~/tools/oss-cad-suite`, appended to PATH by
`setup.sh` via `IP/common/oss_cad_suite_csun.sh`, with the Verilator workarounds) provides
Icarus, GHDL, Verilator, Yosys and SymbiYosys on csun.edu. Defaults there stay Synopsys /
Cadence so csun results remain comparable; the open-source tools run when asked for and
a runner refuses one only when it is not installed (`shutil.which` / `OSS_CAD_SUITE_PATH`).
Switch: `CLAUDE_OSS_CSUN=1` enables it; the default is 1 since 2026-12-17 (IT installed
perl-FindBin and libatomic; the user lifted the 2026-12-15 hold). `CLAUDE_OSS_CSUN=0` leaves
csun.edu as before 2026-12-14.
Gate any Verilator / GHDL call on the binary being present, never on the host alone.
`lint_IP_NAME.py` must detect this environment the same way `run_vendor_synth.py`
does:

```python
import socket
ON_CSUN = socket.getfqdn().endswith(".csun.edu")
```

When `ON_CSUN` is `True`:
- SV lint runs via SpyGlass (`spyglass_vc`) instead of Verilator.
- VHDL lint is **skipped**, not attempted and not silently marked PASS as a
  false positive — log it explicitly as `SKIPPED` with the reason (see
  SpyGlass subsection) and do not count it as a failure. GHDL isn't
  installed on csun.edu, and the installed SpyGlass has no supported way to
  select VHDL-2008 semantics, which this repo's VHDL RTL requires.

## Common Components

Import `ip_tool_base.py` from `${IP_COMMON_PATH}/verification/tools/ip_tool_base.py`.
Do not duplicate the env-var guard, results-log writer, or subprocess runner. Include
`${IP_COMMON_PATH}/rtl/verilog/` in the verilator include path so common primitives are
resolved without extra configuration in each IP.

## Responsibilities

1. Configure `verilator --lint-only` for all SV RTL sources (standard hosts):
   - Write flags to `verification/lint/verilator.flags` (include paths, defines, top module).
   - Target all files in `design/rtl/verilog/`.
2. Configure VHDL linting for all VHDL RTL sources (standard hosts):
   - Write configuration to `verification/lint/vhdl_lint.toml`.
   - Target all files in `design/rtl/vhdl/`.
3. Zero un-waived warnings or errors are acceptable in RTL source files.
   Testbench files under `verification/` may carry documented waivers.
   A properly justified, pragma'd RTL waiver is acceptable when a tool flags
   a real but low-risk finding (e.g. a documented style deviation) — "zero
   un-waived" is the bar, not "zero waivers ever." See `waivers.md` for the
   required format.
4. For any warning that must be waived, add an entry to `verification/lint/waivers.md`:
   - File path, line number, tool + warning code, one-line justification.
   - Corresponding suppression pragma must appear in the source file at that line —
     **except** for Verilator / GHDL waivers of RTL that has already been signed off on
     csun.edu: those go in tool configuration files instead (see "Verilator and GHDL
     waivers outside the RTL" below), so the signed-off RTL is not edited.
5. Complete `verification/tools/lint_IP_NAME.py`:
   - Accepts `--lang {sv,vhdl,all}`.
   - Sources `setup.sh` environment at startup.
   - Detects `ON_CSUN`; runs Verilator/VHDL linter on standard hosts, SpyGlass
     SV-only on csun.edu (see subsection below).
   - Writes `verification/lint/lint_results.log` containing `PASS` or `FAIL`.
   - Exits non-zero on any un-waived warning or error. A `SKIPPED` language
     (VHDL on csun.edu) does not count as a failure.
6. Coordinate with the `regression` sub-agent (Step 8): `lint_IP_NAME.py` exit code
   must be propagated correctly by `regression_IP_NAME.py`.
7. **DFT checks (mandatory, user 2026-11-26; rule in `Claude_IP.md`, "Design-for-Test
   Rule").** `lint_IP_NAME.py` runs them on every host and reports them as their own
   result line (`DFT: PASS / FAIL`):
   - **Port check (Python, all hosts):** every SV and VHDL top-level and `IP_NAME_core`
     declares `test_mode_i` and `scan_en_i` as 1-bit inputs. Parse the port lists; a
     missing or misnamed port is a FAIL.
   - **Latches and loops (Verilator, GHDL):** `LATCH`, `NOLATCH`-less `always_latch`,
     `UNOPTFLAT` (combinational loop) and GHDL's latch inference warnings are never waived
     in RTL. The only latch allowed is inside the `claude_clk_gate` cell, waived once in
     `IP/common`.
   - **Unused DFT ports:** the DFT0 waiver class (unused-signal idiom) is the only accepted
     waiver for `test_mode_i` / `scan_en_i`.
   - **SpyGlass DFT (csun.edu):** run the `dft/dft_scan_ready` goal on every SV top-level
     with `test_mode_i` = 1 and `scan_en_i` as the scan enable (SGDC: `test_mode`,
     `scan_enable`, `clock -testclock`). Same parsing and noise-filter rules as the lint goal.
     If the DFT goal is not licensed, log `DFT (SpyGlass): SKIPPED (no license)`; the
     Design Compiler `dft_drc` check in Step 10 then has to pass.

8. **Math IP width rules (user 2026-11-27, `IP_SPEC_fx.md` R13).** For `IP/DSP/**` and every
   IP that instantiates `claude_fx_*` / `claude_flt_*`, width findings are **errors**:
   Verilator `WIDTHTRUNC`, `WIDTHEXPAND`, `WIDTHCONCAT`, and the SpyGlass width-mismatch rules
   on csun.edu. A waiver needs a one-line reason in `waivers.md` (for example a deliberate
   modular wrap at a non-recursive point). `lint_IP_NAME.py` reports them on their own line
   (`WIDTH (math): PASS / FAIL`).
9. **Side-band structure checks (new IP, user 2026-11-27, Python, all hosts):** the side-band
   ports exist in the standard order (`rtl.md` §4d); no clock signal is driven by anything but
   a `claude_clk_*` instance; every `claude_clk_gate` test-enable input is connected to
   `scan_en_i | test_mode_i`. Reported as `SIDEBAND: PASS / FAIL`.

10. **Parameter checks and metadata (new IP, user 2026-11-27, Python, all hosts):** every
    parameter with a range in `<ip>.ip.yaml` has an elaboration check in the SV and VHDL tops
    (`IP_SPEC_sideband.md` rule 6), and `ip_meta.py --check` passes. Reported as
    `PARAMS: PASS / FAIL`.

### SpyGlass (csun.edu only, SV lint)

SpyGlass's classic project-file interface (`spyglass_vc -project X.prj -goal
lint/lint_rtl -batch -app lint`) is what's available on csun.edu — not the
native `spyglass`/`sg_shell` binaries also present under
`/opt/synopsys/vc_static/*/SG_COMPAT/`, which have their own independent
parser with no VHDL-2008 support at all and are not worth using here either.

- One static `.prj` file per SV top-level variant under
  `verification/lint/spyglass/<top>.prj`, using **relative** `read_file`
  paths (no `search_path` equivalent exists for SpyGlass's `read_file`) —
  `spyglass_vc` must be invoked with `verification/lint/spyglass/` as `cwd`
  for these to resolve. Mirrors the per-variant static-script convention
  already used for `synthesis/yosys/*.ys`.
- Goal: `lint/lint_rtl`. Project options: `set_option enableSV yes`,
  `set_option top <variant>`.
- **`spyglass_vc`'s own exit code is not a reliable pass/fail signal** — do
  not gate on it. Parse
  `vcst_rtdb/spyglass/<top>/<top>/lint/lint_rtl/spyglass_reports/moresimple.rpt`
  instead, which lists every violation with its Rule/Severity/Message.
- Filter out translator/environment noise before deciding pass/fail — these
  appear on *every* run regardless of design content and are not RTL
  findings: `COM_OPT009`/`COM_OPT010` (`search_path`/`link_library` not set —
  expected, since full paths are given directly and no gate library is
  used) and any `PrjToTclSummary` row whose message contains "Skipped
  option" (the classic-SpyGlass-compat translator always reports skipping
  `template_info`, `overloadrules`, and `template`, unconditionally).
- To waive a genuine finding at a specific line, use SpyGlass's own inline
  pragma (verified working):
  ```systemverilog
  //spyglass disable_block <RuleName>
  ... code ...
  //spyglass enable_block <RuleName>
  ```
  Record it in `waivers.md` exactly like a Verilator/GHDL waiver.
- **VHDL has no SpyGlass path here.** The underlying VCS-based analyzer used
  by `spyglass_vc` *can* parse VHDL-2008 (`analyze -format vhdl -vcs
  {-vhdl08} {files}` works when called directly), but the classic
  `.prj`/`read_file -type vhdl` project-file interface has no supported way
  to pass that flag through (confirmed by testing `set_option vhdl2008`,
  `enableVHDL2008`, `read_file -type vhdl2008`, `-vhdl_opts`, and the
  separate native `spyglass`/`sg_shell` binaries — none work; see
  `.agents/reference_spyglass_lint.md` for the full investigation). Do not
  attempt to force this via undocumented internal-file patching in
  production scripts — it's fragile across tool versions. Log VHDL as
  `SKIPPED` on csun.edu instead.
### Verilator and GHDL waivers outside the RTL (standard hosts)

Verilator does not read SpyGlass pragmas, and adding `/* verilator lint_off */` pragmas to
RTL that SpyGlass / VCS / Xcelium / VC Formal / Design Compiler have signed off on csun.edu
would make that RTL "changed" and call for a re-run there. Keep standard-host lint waivers
out of the RTL (first used by the sram IP, 2026-11-25):

- **Verilator:** a configuration file `verification/lint/verilator_waivers.vlt` (starts with
  `` `verilator_config ``), passed by `lint_IP_NAME.py` to every Verilator run after
  `verilator.flags`. One entry per finding, narrowed by file, rule **and** signal:
  `lint_off -rule UNUSEDSIGNAL -file "*/sram_core.sv" -match "*'rst_b_n'"`. A new finding on
  another signal or file is then still reported. Port-only vendor stubs are waived whole
  with `lint_off -file "*/lint/stubs/*"`.
  - Pitfall: a comment that **starts with the word "verilator"** (`// verilator.flags
    lists ...`) is parsed as a directive and fails every Verilator run (BADVLTPRAGMA /
    syntax error) — in `.vlt` files and in `.sv` sources alike (hit 2026-11-29 and
    2026-11-30). Reword it.
  - `IP/common` components keep the same files per group:
    `verification/<group>/lint/{verilator.flags, verilator_waivers.vlt, waivers.md}`; the
    runner resolves a relative `.vlt` named in `verilator.flags` against that `lint/`
    directory (Verilator runs in the work directory). Lint runs SKIPPED, not FAIL, for a
    tool that is not on the host, so one `--lint` works on both hosts.
- **GHDL:** per-file option tables in `lint_IP_NAME.py` (e.g. `-frelaxed` for one file's
  shared variable, `-Wno-hide` for named files), each referencing a `waivers.md` class.
- `waivers.md` lists every such waiver by class (W1, W2, ...) with the matching SpyGlass rule,
  so one class covers the same finding in every tool.

7. Update `README.md` — replace the `[TBD]` placeholder in **Lint Results** with:
   - Overall result (`PASS` / `FAIL` / `SKIPPED`) for each language:

     ```markdown
     | Language | Tool       | Warnings | Waivers | Result  |
     |----------|------------|----------|---------|---------|
     | SV       | Verilator  | 0        | 0       | PASS    |
     | VHDL     | vhdl_ls    | 0        | 0       | PASS    |
     ```

     On csun.edu, use `SpyGlass` as the SV tool and mark VHDL `SKIPPED` with
     a one-line reason instead of a fabricated Warnings/Waivers row.
   - If waivers exist, list them with their justifications (testbench
     waivers are unrestricted; RTL waivers must meet the bar in item 3 above).
   - Tool versions and the date results were generated.

## Outputs

**On standard hosts:**

| Artifact | Description |
|----------|-------------|
| `verification/lint/verilator.flags` | Verilator lint flags and include paths |
| `verification/lint/verilator_waivers.vlt` | Verilator waivers by file / rule / signal (keeps signed-off RTL unchanged) |
| `verification/lint/vhdl_lint.toml` | VHDL linter configuration |
| `verification/lint/waivers.md` | Approved waivers with justifications |
| `verification/lint/lint_results.log` | `PASS` or `FAIL` |
| `verification/tools/lint_IP_NAME.py` | Completed lint runner (host-aware; SpyGlass on csun.edu) |

**On *.csun.edu:**

| Artifact | Description |
|----------|-------------|
| `verification/lint/spyglass/<top>.prj` | One static SpyGlass project file per SV top-level variant |
| `verification/lint/waivers.md` | Approved waivers, including any `//spyglass disable_block` entries |
| `verification/lint/lint_results.log` | `PASS` or `FAIL` (VHDL logged `SKIPPED`, not counted as failure) |
| `verification/tools/lint_IP_NAME.py` | Completed lint runner (host-aware; SpyGlass on csun.edu) |

## Quality Gate

**Standard hosts:**
- `lint_IP_NAME.py` exits 0 on clean RTL sources.
- `lint_IP_NAME.py` exits non-zero when a deliberate lint error is injected.
- `verification/lint/lint_results.log` contains `PASS`.

**On *.csun.edu:**
- `lint_IP_NAME.py` exits 0 for SV via SpyGlass, with VHDL logged `SKIPPED`
  (not a failure).
- Pass/fail comes from `moresimple.rpt`, filtered for known translator
  noise — not from `spyglass_vc`'s own exit code (unreliable).
- IPs with a separate-clock interface also run SpyGlass CDC
  (`cdc/cdc_verify_struct`, generated SGDC). Its benign filter is an explicit list of
  reviewed info rules, documented in `waivers.md` — never "every info row"
  (`reference_spyglass_lint.md`, CDC; sram `lint_sram.py` `_CDC_INFO_RULES`).

**All hosts:**
- The DFT checks (item 7) pass: port check PASS on every top-level and the core, no
  latches or combinational loops in RTL, and no waiver on the DFT ports other than DFT0.
- Math IP: `WIDTH (math)` passes (item 8). New IP: `SIDEBAND` passes (item 9).
- Every RTL waiver in `verification/lint/waivers.md` has a corresponding
  suppression — a pragma at that exact line in the source, or (Verilator / GHDL on
  signed-off RTL) a file + rule + signal entry in `verilator_waivers.vlt` / the GHDL
  option table — a one-line justification, and the tool + warning code that triggered it.
