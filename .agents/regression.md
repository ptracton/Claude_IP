# Step 8 — `regression` Sub-Agent

## Trigger

Steps 4–7 complete (directed tests, lint, UVM, and formal verification passing).

## Prerequisites

- On standard hosts: `verification/work/icarus/<proto>_sv/results.log` and `verification/work/ghdl/<proto>_vhdl/results.log` contain `PASS` for all 4 protocols.
- On `*.csun.edu`: `verification/work/vcs/<proto>_sv/results.log` and `verification/work/xcelium/<proto>_vhdl/results.log` contain `PASS` for all 4 protocols.
- `verification/work/formal/<proto>/results.log` contains `PASS` for all protocols.
- On standard hosts: `verification/work/xsim/uvm/results.log` contains `PASS` (UVM, Step 6).
- `verification/lint/lint_results.log` contains `PASS` (coordinate with lint sub-agent, Step 5).
- `verification/regression/` directory exists.
- `verification/tools/run_regression.py` skeleton exists from Step 1.
- `CLAUDE_<IP_NAME>_PATH` is set (sourced from `setup.sh`).

## IP/common components (2026-11-30)

The shared components are not IPs (no `setup.sh`, registers or firmware); their regression
is `IP/common/verification/tools/regression_common.py`:
- runs every component runner (`verify_stream.py`, `verify_mst_if.py`,
  `verify_mem_if.py`, ...) with the flows this host requires, or `--collect`s their
  `results.log`;
- writes `IP/common/verification/regression/report_standard_host.md` (standard hosts) or
  `report.md` (csun.edu): overall result, per component x flow table, every entry;
- FAILs a component that is missing a required flow ("not run") or whose `results.log` is
  older than any of its sources (RTL, benches, UVM, shared tasks, its runner) — the stale
  guard caught a real case on its first run.
A new common component joins `COMPONENTS` there (runner, flags per host, required flows,
source globs). Run it last on each host, after any re-run.
- The stale guard compares file modification times. An edit to a shared file
  (`verification/tasks/uvm/*`, `tasks/*`, `synthesis/comp/*`, `verify_comp.py`) makes every
  component that lists it out of date, even when the default behaviour is unchanged. Prefer
  component-local fixes. After a shared edit, re-run the affected components, or say in the
  handoff which ones are out of date and why. (2026-12-04: the DC `synth.tcl` allow-list for
  `if_err` left `ecc` and `fifo_sync` out of date. A temporary edit to `claude_uvm_bus_pkg.sv`
  was reverted to HEAD and its time restored to its sibling's, which brought five other
  components back.)
- **Formal re-runs only when design RTL changes (user 2026-12-21).** Formal reads no
  testbench, so a testbench, task, UVM or runner-script change does not make formal results
  stale. Formal is out of date only when a design RTL file it elaborates, or one of its own
  inputs (checkers, bind files, waivers), is newer than its results. Stale-guard source lists
  for the formal step must hold only those files (fifo `regression_fifo.py` is the reference).
  When a release or retrofit re-verification re-runs formal anyway and a job that passed
  before fails only on run-time limits (inconclusive depth on a loaded host) while its RTL
  cone is unchanged, do not re-run it: record the earlier pass (date, lane) with the new
  result in the README. Done 2026-12-21: fifo 4 ECC jobs (54/54 on 12-11), sram `dp_sync`
  sv/vhdl + `dp_async` vhdl (26/26 on 12-17, lane AI), IP/common if_err
  `claude_apb_if_err_syn_default_vhdl` (vcf hung in analyze; formal pass 12-12, lane X).
  IP/common: `regression_common.py` judges formal entries against `formal_sources()` (design
  RTL, the component's formal/ and synth/ files, shared checkers) and their own time (a
  `# formal-run:` line in `results.log`); a component run whose formal entries all PASS and
  are not stale starts its runner without `--formal` and keeps them (`--rerun-formal` forces
  formal). Applied 2026-12-21 after lane AW.
- Components on 2026-12-04: `skid_buffer`, `mst_if`, `mem_if`, `ecc`, `fifo_sync`,
  `if_err`. `if_err` needs `--uvm` and `--mutants` on both hosts.

## Machine-Specific Environment: *.csun.edu

When the agent is running on the host `*.csun.edu`, the following tools are
**not available** and must not be invoked:

- Icarus Verilog (`iverilog` / `vvp`)
- GHDL
- Vivado / xsim (including UVM)
- ModelSim / Questa (`vsim`)
- Altera tools
- cocotb
- The project Python virtual environment (`venv`)

On this host the **only** supported simulators are:

| Tool | Language | Command |
|------|----------|---------|
| Synopsys VCS MX | SystemVerilog and VHDL | `vcs` (on `$PATH`) |
| Cadence Xcelium | SystemVerilog and VHDL | `xrun` (on `$PATH`) |

VCS MX licenses (`VCSMXRunTime_Net`, `VCSMXCompiler_Net`) are available on this host.
Run **both** VCS MX and Xcelium for all protocol/language combinations — this
cross-validates the design against two independent simulator front-ends.

Formal verification (SymbiYosys) and linting are available on this host.

`run_regression.py` must detect this environment at startup:

```python
import socket
ON_CSUN = socket.getfqdn().endswith(".csun.edu")
```

When `ON_CSUN` is `True`:
- Skip Icarus, GHDL, ModelSim, and xsim simulations.
- Skip UVM (since it requires xsim).
- Run only VCS and Xcelium simulations, formal verification, and linting.
- All Python code must work without activating a virtualenv — use only the system Python
  packages that are available.

## Responsibilities

### 1. Complete `verification/tools/run_regression.py`

- Located in `${IP_COMMON_PATH}/verification/tools/run_regression.py`.
- Takes the IP name as the first argument (e.g., `python3 run_regression.py timer`).
- Sources `setup.sh` environment at startup (via `os.environ` / `CLAUDE_<IP_NAME>_PATH`).
- Detects the host environment at startup using `socket.getfqdn()`.
- Accepts flags: `--skip-sim`, `--skip-uvm`, `--skip-formal`, `--skip-lint`,
  `--skip-modelsim`, `--skip-xsim`.
- Runs steps in order based on host availability:
  - On standard hosts (not csun.edu):
    1. `sim_<IP_NAME>.py --sim icarus --proto all --lang sv`
    2. `sim_<IP_NAME>.py --sim ghdl --proto all --lang vhdl`
    3. `sim_<IP_NAME>.py --sim modelsim --proto all --lang sv`   ← skip if `--skip-modelsim`
    4. `sim_<IP_NAME>.py --sim modelsim --proto all --lang vhdl` ← skip if `--skip-modelsim`
    5. `sim_<IP_NAME>.py --sim xsim --proto all --lang sv`       ← skip if `--skip-xsim`
    6. `sim_<IP_NAME>.py --sim xsim --proto all --lang vhdl`     ← skip if `--skip-xsim`
    7. `uvm_<IP_NAME>.py --test <IP_NAME>_base_test`  ← **separate script, NOT a flag on sim**; skip if `--skip-uvm`
  - On `*.csun.edu`:
    1. `sim_<IP_NAME>.py --sim vcs --proto all --lang sv`
    2. `sim_<IP_NAME>.py --sim vcs --proto all --lang vhdl`
    3. `sim_<IP_NAME>.py --sim xcelium --proto all --lang sv`
    4. `sim_<IP_NAME>.py --sim xcelium --proto all --lang vhdl`
  - On all hosts:
    8. `run_formal.py --proto all`                ← skip if `--skip-formal`
    9. Lint results (read `verification/lint/lint_results.log`) ← skip if `--skip-lint`
    10. Firmware: `fw_<IP_NAME>.py` (host unit tests, mutants, compile check, cross build),
        one entry per PASS/FAIL row of `verification/firmware/fw_results.log`; SKIP rows
        (missing cross compiler) are not counted ← skip if `--skip-firmware`
        (added 2026-11-23 with sram Step 9, see `.agents/firmware.md`)
- **Standard-host variant used by the sram IP (2026-11-25, `regression_sram.py`):** the steps
  are `sim` (`sim_sram.py --sim all` = Verilator SV GENERIC + xsim SV/VHDL x GENERIC /
  XILINX / ALTERA), `lint` (Verilator + GHDL), `firmware`, and `synth`
  (`run_vendor_synth.py`: Vivado, Quartus, Yosys; one entry per netlist from the three
  `synthesis/*/report.txt`). uvm / mutants / formal are SKIP there (csun.edu flows). The
  standard-host report is written to `verification/regression/report_standard_host.md` so
  the csun.edu `report.md` is not overwritten; the csun.edu code path is unchanged.
- `--collect` rebuilds the table from the existing per-run logs without running anything.
  Use it after re-running one failed run on its own (e.g. a Verilator build OOM-killed at its
  memory cap while the desktop was short of memory) instead of repeating the whole
  regression (~80 min for sram on the standard host).
- Collects exit codes and reads `results.log` files.
- Writes `verification/work/regression_results.log` with a complete pass/fail table.
- Exits non-zero if **any** test is `FAIL`. `SKIP` (tool not installed) is neutral — not a failure.

#### SKIP vs FAIL

When a simulator tool is not installed, `sim_IP_NAME.py` writes `SKIP` as the first
line of `results.log` (not `FAIL`). The regression runner treats `SKIP` as neutral:

```python
n_skip = sum(1 for _, s in results if s in ("SKIP", "MISSING"))
n_fail = total - n_pass - n_skip   # SKIP is not counted as failure
```

This allows partial regression runs on machines that have only a subset of tools installed.

### 2. UVM result collection

UVM produces a **single** results file at `verification/work/xsim/uvm/results.log`
(first line `PASS` or `FAIL`, remaining lines are the full simulator output).

**Do NOT expand this into per-directed-test entries** — the generic sim result parser
looks for lines like `test_reset: PASS` which are not present in UVM logs, causing it to
fall back to 5 bogus per-test entries.

Instead, skip `xsim/uvm/` in the generic sim loop and collect it separately as one entry:

```python
# In the sim dir loop — skip UVM before the generic parser:
if sim_dir.name == "xsim" and run_dir.name == "uvm":
    continue

# After the sim loop — collect UVM as a single labeled entry:
uvm_work = work / "xsim" / "uvm"
if uvm_work.exists():
    status = read_result_log(str(uvm_work / "results.log"))
    entries.append(("uvm/xsim/IP_NAME_base_test", status))
```

### 3. Results table format

On standard hosts:

```
============================================================
<IP_NAME> Regression Results
============================================================
  sim/icarus/ahb_sv/test_reset          PASS
  sim/icarus/ahb_sv/test_rw             PASS
  ...
  sim/ghdl/wb_vhdl/test_timer_ops       PASS
  sim/modelsim/ahb_sv/test_reset        PASS
  ...
  sim/modelsim/wb_vhdl/test_timer_ops   PASS
  sim/xsim/ahb_sv/test_reset            PASS
  ...
  sim/xsim/wb_vhdl/test_timer_ops       PASS  (or SKIP if xsim not installed)
  formal/ahb                            PASS
  formal/apb                            PASS
  formal/axi4l                          PASS
  formal/wb                             PASS
  uvm/xsim/<IP_NAME>_base_test          PASS
  lint                                  PASS
------------------------------------------------------------
  Total: N  Pass: N  Fail: 0  Skip: 0
============================================================
REGRESSION PASSED
```

On `*.csun.edu` (VCS and Xcelium only, no UVM):

```
============================================================
<IP_NAME> Regression Results
============================================================
  sim/vcs/ahb_sv/test_reset             PASS
  sim/vcs/ahb_sv/test_rw                PASS
  ...
  sim/vcs/wb_vhdl/test_timer_ops        PASS
  sim/xcelium/ahb_sv/test_reset         PASS
  ...
  sim/xcelium/wb_vhdl/test_timer_ops    PASS
  formal/ahb                            PASS
  formal/apb                            PASS
  formal/axi4l                          PASS
  formal/wb                             PASS
  lint                                  PASS
------------------------------------------------------------
  Total: N  Pass: N  Fail: 0  Skip: 0
============================================================
REGRESSION PASSED
```

### 4. `parse_per_test_results` — defense-in-depth

Both `regression_IP_NAME.py` and `run_regression.py` call a helper that reads
`results.log` and maps test names to `PASS`/`FAIL`/`SKIP`. It must include two guards:

**Guard 1 — Downgrade stale PASS to FAIL if content contains FAIL:**
```python
if overall == "PASS" and any("FAIL" in l for l in lines[1:]):
    overall = "FAIL"
```
This catches results.log files written with a weak PASS check (e.g. `grep -q "PASS"` before
the FAIL-detection fix in `run_sims.sh`).

**Guard 2 — Treat `SKIP` as neutral (not `FAIL`):**
```python
valid_statuses = ("PASS", "FAIL", "SKIP")
overall = lines[0] if lines[0] in valid_statuses else "NO_RUN"
```

### 5. Reproducibility requirements

- No hardcoded absolute paths — all paths derived from `CLAUDE_<IP_NAME>_PATH`.
- `--skip-uvm`, `--skip-modelsim`, `--skip-xsim` allow running without those tools installed.
- Report file regenerated fresh on every run (not appended).
- Exit code 0 **only** when every non-SKIP entry is `PASS`.

### 6. `sim_IP_NAME.py` PASS/FAIL detection — simulator-specific rules

**PASS/FAIL detection for all simulator runners (Icarus, GHDL, ModelSim, xsim):**

```python
pass_marker  = f"PASS tb_IP_NAME_{proto}"
fail_markers = ["FAIL", "FATAL_ERROR"]   # FATAL_ERROR ≠ substring of "FAIL"
```

**Position-based check** — a `FATAL_ERROR` after the PASS banner is caused by process
termination (simulator kernel orphaned), not a real test failure:

```python
pass_pos = sim_out.find(pass_marker)
if pass_pos >= 0:
    pre_pass = sim_out[:pass_pos]
    passed = not any(m in pre_pass for m in fail_markers)
else:
    passed = False
```

**xsim process termination** — xsim does not reliably respond to SIGTERM. Wait up to
15 seconds for the process to exit cleanly (after `std.env.stop` is called by the
testbench), then force-kill:

```python
try:
    proc.wait(timeout=15)
except subprocess.TimeoutExpired:
    proc.kill()
    proc.wait()
```

**`run_sims.sh` PASS detection** — shell scripts must check for the specific final banner,
not bare `"PASS"` (which matches individual per-check "PASS" strings):

```bash
if [ ${rc} -eq 0 ] \
     && grep -q "PASS tb_IP_NAME_${proto}" "${log}" \
     && ! grep -q "FAIL" "${log}"; then
```

### 5. Write `verification/regression/README.md`

Include:
- Prerequisites (tools and minimum versions).
- Step-by-step instructions to run from a clean checkout.
- How to interpret the results table.
- How to add a new test.

## Outputs

| Artifact | Description |
|----------|-------------|
| `verification/tools/run_regression.py` | Completed single-command regression runner |
| `verification/work/regression_results.log` | Full pass/fail table (regenerated each run) |
| `verification/regression/README.md` | Prerequisites and usage instructions |

## Quality Gate

- `run_regression.py` exits 0 on a fully passing run (all entries `PASS` or `SKIP`).
- `run_regression.py` exits non-zero when any single test is `FAIL`.
- `regression_results.log` is regenerated fresh on every run (not appended).
- No hardcoded absolute paths.
- `uvm/xsim/IP_NAME_base_test` appears as a single entry in the table (not 5 per-test entries).
- `--skip-uvm`, `--skip-modelsim`, `--skip-xsim` skip the respective steps cleanly when tools are unavailable.
- `SKIP` entries are displayed in the summary table and counted separately; they do not cause a regression failure.
- `FATAL_ERROR` in a simulator log causes `FAIL` only when it appears *before* the PASS banner.
- A `FATAL_ERROR` appearing *after* the PASS banner (caused by process termination) does not fail the run.
- `parse_per_test_results` downgrades a claimed `PASS` to `FAIL` if any subsequent line contains `FAIL`.
