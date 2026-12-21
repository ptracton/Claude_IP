# Step 4 — `directed_tests` Sub-Agent

## Trigger

Step 3 complete (`design/rtl/verilog/` and `design/rtl/vhdl/` populated and parse-clean).

## Prerequisites

- All RTL and bus adapter sources in `design/rtl/verilog/` and `design/rtl/vhdl/` are
  parse-clean.
- `verification/testbench/`, `verification/tests/`, `verification/tasks/`,
  `verification/work/` directories exist.
- `verification/tools/sim_IP_NAME.py` skeleton exists from Step 1.
- `IP_COMMON_PATH` is set (sourced from `setup.sh`).

## Machine-Specific Environment: *.csun.edu

When the agent is running on the host `*.csun.edu`, the following tools are
**not available** and must not be invoked:

- Icarus Verilog (`iverilog` / `vvp`)
- GHDL
- Vivado / xsim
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

`sim_IP_NAME.py` must detect this environment at startup:

```python
import socket
ON_CSUN = socket.getfqdn().endswith(".csun.edu")
```

When `ON_CSUN` is `True`:
- Default `--sim` to `vcs,xcelium` (not `icarus,ghdl`).
- Skip any Vivado and ModelSim output generation.
- Do not generate or reference `.do` files or Tcl project scripts (those require tools that
  are unavailable on this host).
- All Python code must work without activating a virtualenv — use only the system Python
  packages that are available.

## Common Components

**Check `${IP_COMMON_PATH}/verification/tasks/` before writing any new BFM task library.**

- Protocol BFM task libraries for AHB-Lite, APB4, AXI4-Lite, and Wishbone B4 live in
  `${IP_COMMON_PATH}/verification/tasks/` (`ahb_bfm.sv`, `apb_bfm.sv`, etc.).
  Include them directly in the testbench rather than re-implementing bus-driving logic.
- If a common BFM does not yet exist for a required protocol, write it in
  `${IP_COMMON_PATH}/verification/tasks/` so all future IPs can reuse it.
- IP-specific test stimulus and assertions belong in `verification/tests/`; generic
  protocol mechanics belong in `${IP_COMMON_PATH}/verification/tasks/`.
- All references to common tasks must use `IP_COMMON_PATH`, never a hardcoded path.

- The shared `tasks_<proto>.sv` BFMs are 32-bit and go idle after every transfer. A bench
  that needs other widths, back-to-back transfers or a VHDL twin carries its own small
  `DATA_W`-wide masters plus a monitor that feeds one shared scoreboard
  (`IP/common/verification/if_err/tb/`: `if_err_common.svh`, VHDL `if_err_tb_pkg.vhd` +
  `if_err_seq.vhd`). Record the reason in the spec's implementation notes.
- When a new design replaces a signed-off one with an added feature, run the old design on
  the same bus in the bench. Compare every output every cycle until the feature is first
  used (`if_err` benches).
- A regfile model with an address map (RW / RO / WO / unmapped, `err_en`, sticky `reg_err`,
  X outside the valid cycles, access-bus rule counters) is
  `if_err/tb/claude_regfile_model.{sv,vhd}`. Reuse it behind any `claude_<proto>_if_err`.

**Check `${IP_COMMON_PATH}/verification/tools/` for the Python base class.**

- `${IP_COMMON_PATH}/verification/tools/ip_tool_base.py` provides the env-var guard,
  results-log writer, and subprocess runner used by all tool scripts. Import it rather
  than duplicating that logic in `sim_IP_NAME.py`.

## Coding Standards

**RULE — Read both style guides in full before writing a single line of testbench code.**

- `.agents/VerilogCodingStyle.md` — lowRISC Comportable style for SystemVerilog
- `.agents/VHDL2008CodingStyle.md` — IEEE 1076-2008 VHDL style

**RULE — These documents are immutable. Do not edit, summarize, or override them.**
Every rule applies to every `.sv` and `.vhd` file produced by this step. If a style-guide
rule and any other instruction conflict, the style guide wins for all matters of code
formatting and structure.

**RULE — No silent deviations.** Any line that cannot comply must carry an inline comment
explaining why. Deviations without a comment are a quality-gate failure.

**RULE — No SystemVerilog `interface` constructs.** All testbench and BFM connections must
use explicit individual signals. Using `interface` / `modport` / `virtual interface` is a
quality-gate failure. (Icarus Verilog does not support them; keeping this rule ensures
testbenches remain portable across all supported simulators.)

**RULE — Every SV bench and design must pass on Icarus** (user 2026-11-29): the Icarus that
`setup.sh` puts in PATH, OSS CAD Suite 13.0-devel (`/opt/oss-cad-suite/bin`). One version
only; the older `/usr/bin/iverilog` (12.0) is not a target. Found on `tasks_stream.sv`:
- no string-valued `?:` as a task argument (Icarus 13 `ivl` assertion in `draw_eval_vec4`);
  select the argument with `if` / `else`.

**RULE — SV benches also run on Verilator** (user 2026-11-30; `IP/common` components and IPs
alike): `verilator --binary --timing --timescale 1ns/1ps -Wno-fatal -Wno-lint -Wno-style`
(lint is Step 5's job), parameters with `-G`, part of `--sim local`. Found on the
`IP/common` benches (Verilator 5.043, OSS CAD Suite):
- `$sscanf` returns -1 (not the number matched) when the input ends before the format does:
  count the fields first, then `$sscanf` exactly that many (`tasks_stream.sv`,
  `str_n_fields`).
- `fork ... join` inside tasks of a large bench: the generated C++ does not compile
  (`__Vfork_N__sync` not declared) unless built with `--output-split-cfuncs 0
  --output-split 0` (runner flag, `verify_mst_if.py` system test).
- A comment that starts with the word "verilator" (`// verilator ...`) is parsed as a
  directive and fails the build; reword it (also in `.vlt` waiver files).
- A nonblocking drive from a task resumed at a clock edge reaches the flops of that same
  edge (one cycle early). BFMs that sample at the edge and then drive must skew the drives:
  `` `CLAUDE_BFM_DRV; `` (`#1` on Verilator, empty elsewhere) after the last sample and
  before the first drive, as `tasks_ahb.sv` / `tasks_axi4l.sv` (and the sram bench's
  `TB_DRV`). VCS / Xcelium compile the same code as before.

**RULE — Name every `fork` branch** (`begin : g_<name> ... end`), found 2026-11-29 on
`mst_if/sys/sys_tests.sv`: Vivado xsim 2023.2 (`xelab --O0`) crashes its kernel in
`iki_vlog_create_fork_invocation` on unnamed branches. Keep xsim at `--O0`: at `--O2` it
silently mis-evaluates `case` functions whose items share a value.

## Responsibilities

Because each bus protocol is a **separate top-level entity** (`IP_NAME_ahb`,
`IP_NAME_apb`, `IP_NAME_axi4l`, `IP_NAME_wb`), there is one dedicated testbench per
top-level in both SystemVerilog and VHDL. There are no compile-time defines to select
a protocol — each testbench file explicitly names its DUT.

### 1. Write SV testbenches — one per top-level

Create one file per bus protocol under `verification/testbench/`:

| File | DUT instantiated |
|------|-----------------|
| `tb_IP_NAME_ahb.sv` | `IP_NAME_ahb` |
| `tb_IP_NAME_apb.sv` | `IP_NAME_apb` |
| `tb_IP_NAME_axi4l.sv` | `IP_NAME_axi4l` |
| `tb_IP_NAME_wb.sv` | `IP_NAME_wb` |

Each SV testbench:
- Instantiates **only** its named DUT (no DUT-selection defines).
- Drives clock and reset.
- Includes the BFM task library for its protocol from `verification/tasks/` or
  `${IP_COMMON_PATH}/verification/tasks/`.
- Calls the shared test tasks from `verification/tests/`.
- Calls `$finish(1)` on any assertion failure.
- **Starts the clock at 30 ns, first rising edge at 35 ns (standard, user 2026-12-19):**
  ```systemverilog
  initial begin
    clk = 1'b0;
    #30;
    forever #5 clk = ~clk;
  end
  ```
  (with the IP's half period in place of 5). The bench is also the gate-level bench, and with
  SDF a netlist's nets are X from time 0 until they settle (SAED90: longer than 5 ns). A flop
  that captures X at an early edge can stay X through a synchronous reset: SAED90's MUX21X1
  model outputs X on an X select even when both inputs are equal, and DC folds the reset into
  mux-based next-value logic. The timer's SAED90 gate level failed this way with STA met
  (`IP/system/timer/synthesis/known_issues.md`). Reset is asserted from time 0 and held for
  several edges after the clock starts. Every clock of a multi-clock bench starts the same way.
- Ties the DFT ports to 0 (`test_mode_i = 1'b0`, `scan_en_i = 1'b0`) from time 0. The VHDL
  benches do the same. Only a test that checks DFT behavior (for example test-mode reset
  gating or key clearing, `Claude_IP.md` "Design-for-Test Rule") may drive them, and it
  returns them to 0 before the next test.
- **New IP (user 2026-11-27):** ties every side-band input to its inactive value
  (`dbg_freeze_i`, DMA acks, `evt_*_i`, `s_ctl_tvalid` = 0; `m_ctl_tready` = 1; `qreq_n_i` = 1)
  except in the tests that exercise them, and runs the shared templates from
  `${IP_COMMON_PATH}/verification/tests/`: side-band (IRQ, freeze, idle, DMA req / ack,
  standard block, tie-off build), dual-port register (when `CTL_PORT` = 1), bus mode (streaming
  IP), Q-channel with the power-manager BFM (when `PWR_GATE` = 1), and the multi-domain gating
  test with random domain gating (several clock domains).
- **New IP with `claude_clk_gate` branches:** every test runs with `CLK_GATE_EN` = 0 and = 1,
  and the two runs must give identical outputs on every port, cycle by cycle.
- **Math IP:** expected values come only from the golden model (`claude_fx.py` /
  `claude_flt.py` based); the regression covers every supported named format, the recursive
  zero-input limit-cycle test (fx R2), and the R6 / R7 edge cases where they apply.
- **Starts with `` `timescale 1ns / 1ps ``** — every SV testbench-side file (TB
  top, BFM wrappers, memory models), not just the top. `-timescale=` on the
  command line only covers files compiled *before* the first `` `timescale ``
  directive; in the gate-level build the TB follows the standard-cell models,
  so a TB file without its own directive inherits a cell model's (SAED32 has
  `1ps/1ps`) and the TB clock runs 1000x too fast (bus_matrix, 2026-10-10:
  every SAED32 post-syn run "timed out" at 10 ns).

### 2. Write VHDL testbenches — one per top-level

**Alternative for system benches (sram reference, 2026-10-18):** when the SV bench carries
reference models, a shadow memory, a backdoor or bus matrices, verify the VHDL top-levels
with **the same SV bench** instead of a separate VHDL bench: `sim_IP_NAME.py --lang vhdl`
compiles the VHDL DUT (and the VHDL twins of any IP around it) with the SV bench, BFMs, tests
and models, mixed language. The DUT module names are the same in both languages; only the
file list changes. A `+define+VHDL_DUT` may adapt tool details (generic vector widths,
`$hdl_xmr_force`, VHPI backdoor paths) but must not select a different DUT. The VHDL runs then
meet exactly the SV targets. Tool issues and fixes: `Claude_IP.md` "VHDL DUTs". The
gold-standard per-protocol VHDL testbenches below remain the default for register-style IPs.

Create one file per bus protocol under `verification/testbench/`:

| File | DUT instantiated |
|------|-----------------|
| `tb_IP_NAME_ahb.vhd` | `IP_NAME_ahb` |
| `tb_IP_NAME_apb.vhd` | `IP_NAME_apb` |
| `tb_IP_NAME_axi4l.vhd` | `IP_NAME_axi4l` |
| `tb_IP_NAME_wb.vhd` | `IP_NAME_wb` |

Each VHDL testbench instantiates its named VHDL DUT and drives all tests.
All VHDL testbenches must `use work.ip_test_pkg.all` and call `test_start()`,
`test_done()`, and `check_eq()` from the shared test package (see item 2a below).

**RULE — Add `use std.env.all;` and end the stimulus process with `stop;` (not `wait;`).**
See `.agents/VHDL2008CodingStyle.md` §Testbench Simulation Termination for the full rule.
Without `stop;`, Vivado xsim runs forever after tests complete, then crashes with
`FATAL_ERROR` when the process runner kills it. GHDL and ModelSim are also more
robust when `stop;` is used.

#### 2a. VHDL test package — use common `ip_test_pkg`

**Do NOT create a per-IP test package.** A generic VHDL-2008 test package already exists
at `${IP_COMMON_PATH}/verification/tests/ip_test_pkg.vhd`. All four VHDL testbenches must
use it directly:

```vhdl
use work.ip_test_pkg.all;
```

The package provides `test_start`, `test_done`, and `check_eq` with the same signatures as
the old per-IP package. There is also a matching SV include file at
`${IP_COMMON_PATH}/verification/tests/ip_test_pkg.sv` — SV testbenches use
`` `include "ip_test_pkg.sv" `` (resolved via the `-I` include path set in the runner).

The package interface:

```vhdl
package ip_test_pkg is
  shared variable chk_num : integer := 0;  -- GHDL needs -frelaxed for this
  procedure test_start(name : string);
  procedure test_done(name : string);
  procedure check_eq(
    actual   : std_ulogic_vector(31 downto 0);
    expected : std_ulogic_vector(31 downto 0);
    msg      : string
  );
end package;
```

`check_eq` must:
- Increment `chk_num`
- Print a formatted line: `[N] <msg> | exp=<hex> | got=<hex> | PASS/FAIL`
- Call `report "FAIL: <msg>" severity failure` on mismatch

**GHDL shared variable constraint**: VHDL-2008 strict mode requires shared variables to
use a protected type. `chk_num : integer` is not protected. Compile GHDL with `-frelaxed`
to downgrade this to a warning. **Add `-frelaxed` to every GHDL command** (analyze,
elaborate, simulate) in `sim_IP_NAME.py`.

**Compilation order**: `ip_test_pkg.vhd` **must be analyzed before any testbench** that
uses it. In `sim_IP_NAME.py`, build a `COMMON_TESTS` path:
```python
common_tests = os.path.join(common_path, "verification", "tests")
```
and place `os.path.join(common_tests, "ip_test_pkg.vhd")` first in the VHDL file list.
For Icarus, add `common_tests` to the `-I` include dir list so SV testbenches find
`ip_test_pkg.sv`.

**Check patterns for masked STATUS bits**: use `check_eq(rdata and x"00000001", x"00000001",
"STATUS.INTR set")` rather than inline `if rdata(0) /= '1' then report...`. This ensures
`check_eq` counts the check and prints the formatted output.

**Read-only register test pattern**: Never hardcode the expected value of a hardware-updated
register (COUNT, CAPTURE, STATUS.ACTIVE) after the timer has been running. The counter value
at any given point depends on timing, safe_load_val behavior, and protocol latency. Instead,
use a **read-before/write/read-after** pattern:

```vhdl
-- Read COUNT before write attempt (save baseline)
-- ... drive bus read to 0x00C, capture rdata into saved_count ...
saved_count := HRDATA;  -- or PRDATA, RDATA, DAT_O depending on protocol

-- Attempt write to COUNT (should be ignored — it is read-only)
-- ... drive bus write of 0xFFFFFFFF to 0x00C ...

-- Read COUNT again — must equal saved value (write was ignored)
-- ... drive bus read to 0x00C, capture rdata ...
check_eq(rdata_v, saved_count, "COUNT read-only");
```

Declare `variable saved_count : std_ulogic_vector(31 downto 0);` in the process variable
declarations alongside `rdata_v` and `timeout`. This pattern is protocol-agnostic and
works regardless of what value the hardware counter currently holds.

### 3. Write reusable BFM task libraries

**First** check `${IP_COMMON_PATH}/verification/tasks/` for existing BFMs. If a
common BFM exists for the protocol, include it; do not re-implement it. If it does
not exist, write it there so future IPs benefit.

For any protocol not yet in common, create in `verification/tasks/`:
- `tasks_ahb.sv`, `tasks_apb.sv`, `tasks_axi4l.sv`, `tasks_wb.sv`

Each task library provides: `write_reg`, `read_reg`, `assert_eq`, `apply_reset`,
`burst_write`, `burst_read`.

The common BFMs are handshake-correct (they wait for READY/ACK, honour wait
states and never drop VALID before the handshake) and are configured by
defines set before the `` `include ``:
- `` `CLAUDE_BFM_ADDR_W `` — address width driven (default 12, a register
  file); an interconnect such as bus_matrix sets 32.
- `` `CLAUDE_BFM_TIMEOUT `` — cycles to wait for a response before
  `$finish(1)` (default 1000).
- `bfm_err` — set by every transfer to the error response it ended with
  (PSLVERR, HRESP, BRESP/RRESP[1], ERR), so tests can check error responses.
Wrap the include in a small `IP_NAME_<proto>_bfm` module when a TB needs more
than one master.

### 4. Write directed test files

Create in `verification/tests/` — these are protocol-agnostic test tasks called by
all four testbenches through the appropriate BFM interface:

- `test_reset.sv` — verify all registers reach reset state.
- `test_rw.sv` — single register write then read-back for every register.
- `test_back2back.sv` — back-to-back transactions without idle cycles.
- `test_strobe.sv` — byte-enable / write-strobe combinations.
- `test_IP_NAME_ops.sv` — IP-specific functional operations.

### 5. Complete `verification/tools/sim_IP_NAME.py`

- Accepts `--proto {ahb,apb,axi4l,wb,all}` and `--lang {sv,vhdl,all}`.
- Accepts `--sim {icarus,ghdl,modelsim,verilator,xsim,vcs,xcelium,all}` (`all` = the
  simulators of the current host: VCS + Xcelium on csun.edu; Verilator + xsim on a standard
  host when the IP's bench is SV-only with VHDL tops, as for the sram IP).
- Detects `ON_CSUN` at startup (see **Machine-Specific Environment** above); when true,
  rejects `icarus`, `ghdl`, `modelsim`, and `vivado` with a clear error message.
- Builds the correct file list for the selected simulator, DUT top-level, and language.
- No compile-time defines for protocol — the testbench file selects the DUT.
- Captures simulator stdout/stderr.
- Writes `verification/work/<sim>/<proto>_<lang>/results.log` with `PASS` or `FAIL`.
- Exits non-zero if any result is `FAIL`.

**GHDL flags**: add `-frelaxed` to the analyze, elaborate, and simulate commands.
`IP_NAME_test_pkg.vhd` must appear first in the VHDL file list.

**ModelSim (`vsim -c`) hangs with `subprocess.run()`**: ModelSim reads stdin
indefinitely even after the simulation completes when stdin is not a real terminal.
Do NOT use `subprocess.run()` for vsim. Use `subprocess.Popen` with
`stdin=subprocess.DEVNULL`, write stdout/stderr to a log file, and poll:

```python
proc = subprocess.Popen(
    vsim_cmd, stdout=log_fh, stderr=log_fh,
    stdin=subprocess.DEVNULL, cwd=work_dir
)
deadline = time.monotonic() + 300
pass_marker  = f"PASS tb_IP_NAME_{proto}"
fail_markers = ["FAIL", "FATAL_ERROR"]   # FATAL_ERROR not caught by "FAIL"
done = False
while time.monotonic() < deadline:
    time.sleep(1)
    with open(log_path) as fh:
        sim_out = fh.read()
    if pass_marker in sim_out or any(m in sim_out for m in fail_markers):
        done = True; break
    if proc.poll() is not None:
        break
proc.terminate()
try:
    proc.wait(timeout=10)
except subprocess.TimeoutExpired:
    proc.kill(); proc.wait()
```

**Synopsys VCS MX (SV and VHDL — csun.edu only)**

VCS MX does NOT use the same flow for SV and VHDL. `subprocess.run()` is safe for all
steps — VCS does not hang on stdin **except for the VHDL simulate step** (see below).

**SV flow — 2 steps** (`vcs -sverilog` → `./simv`):

```python
def run_vcs_sv(proto, tasks_dir, tests_dir, sv_files, work_dir, log_path):
    simv = os.path.join(work_dir, f"simv_{proto}_sv")
    incflag = f"+incdir+{tasks_dir}+{tests_dir}"
    compile_cmd = [
        "vcs", "-full64", "-sverilog",
        # -timescale: default for RTL files that lack a `timescale directive.
        # Required when any module (e.g. testbench) specifies `timescale but
        # others don't — VCS enforces agreement across the entire compile unit.
        "-timescale=1ns/1ps",
        incflag,
    ] + sv_files + ["-o", simv]

    cp = subprocess.run(compile_cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                        universal_newlines=True, cwd=work_dir)
    full_log = cp.stdout + cp.stderr
    if cp.returncode != 0:
        return False, full_log

    rp = subprocess.run([simv], stdin=subprocess.DEVNULL,
                        stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                        universal_newlines=True, cwd=work_dir)
    full_log += rp.stdout + rp.stderr
    return full_log
```

**VHDL flow — 3 steps** (`vhdlan` → `vcs` elaborate → `./simv`):

Do **NOT** use `vcs -full64 -vhdl <files>` — VCS MX parses `.vhd` files with the
Verilog parser when invoked this way and fails on VHDL comments and syntax. The correct
VHDL flow uses `vhdlan` (the dedicated VHDL analyzer) followed by a separate elaboration
step.

```python
def run_vcs_vhdl(proto, vhd_files, work_dir, log_path):
    tb_top = f"tb_IP_NAME_{proto}"
    simv   = os.path.join(work_dir, f"simv_{proto}_vhdl")
    full_log = ""

    # Step 1 — analyze VHDL into work library
    # -vhdl08: VHDL-2008 mode; required for "end package <name>",
    #          hex literals assigned to std_ulogic_vector, and
    #          conditional variable assignments inside subprograms.
    # ip_test_pkg.vhd must appear first in vhd_files (dependency order).
    vhdlan_cmd = ["vhdlan", "-full64", "-vhdl08"] + vhd_files
    ap = subprocess.run(vhdlan_cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                        universal_newlines=True, cwd=work_dir)
    full_log += ap.stdout + ap.stderr
    if ap.returncode != 0:
        return False, full_log

    # Step 2 — elaborate (design unit is a positional argument, NOT -e)
    elab_cmd = ["vcs", "-full64", tb_top, "-o", simv]
    ep = subprocess.run(elab_cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                        universal_newlines=True, cwd=work_dir)
    full_log += ep.stdout + ep.stderr
    if ep.returncode != 0:
        return False, full_log

    # Step 3 — simulate
    # stdin=DEVNULL: prevents ./simv from opening an interactive UCLI prompt
    # and hanging when stdin is not a terminal.
    rp = subprocess.run([simv], stdin=subprocess.DEVNULL,
                        stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                        universal_newlines=True, cwd=work_dir)
    full_log += rp.stdout + rp.stderr
    return full_log
```

Key VCS MX flags summary:
- `-full64` — 64-bit mode (required on csun.edu).
- `-sverilog` — enable SystemVerilog parsing (SV only).
- `-timescale=1ns/1ps` — default timescale for files that lack `` `timescale ``; VCS
  requires all modules in a compile unit to agree on timescale when any one specifies it.
- `+incdir+dir1+dir2` — include search path for `` `include `` directives (SV only).
- `vhdlan -vhdl08` — VHDL-2008 mode (conditional variable assignments, hex literals to
  `std_ulogic_vector`, `end package <name>` — all VHDL-2008 features rejected in -93 mode).
- Elaboration: `vcs -full64 <tb_top> -o simv` — the design unit is a **positional arg**
  (passing it as `-e <tb_top>` causes "No TopModule/Entity supplied" error).
- `stdin=subprocess.DEVNULL` on `./simv` — without this, VHDL simulation hangs waiting
  for the UCLI interactive prompt.

**Cadence Xcelium (SV and VHDL — csun.edu only)**

Xcelium also uses different flows for SV and VHDL. For SV, `xrun` (single step) works.
For VHDL, `xrun` does **not** expose the VHDL-2008 flag needed by the design, so the
3-step `xmvhdl` → `xmelab` → `xmsim` flow is required.

**SV flow — 1 step via `xrun`**:

```python
def run_xcelium_sv(proto, tasks_dir, tests_dir, sv_files, work_dir, log_path):
    top = f"tb_IP_NAME_{proto}"
    incflag = f"+incdir+{tasks_dir}+{tests_dir}"
    xrun_cmd = [
        "xrun", "-64", "-access", "+rwc",
        # -timescale: default for RTL files that lack a `timescale directive.
        # xmelab requires all modules to agree on timescale when any specifies it.
        "-timescale", "1ns/1ps",
        "-log", log_path,
        "-work", "work",
        "-sv", incflag,
    ] + sv_files + ["-top", top]

    subprocess.run(xrun_cmd, stdin=subprocess.DEVNULL,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                   cwd=work_dir)
    # xrun writes its own log to log_path; read it for PASS/FAIL detection.
```

**VHDL flow — 3 steps** (`xmvhdl` → `xmelab` → `xmsim`):

Do **NOT** try to pass VHDL-2008 flags through `xrun` for VHDL — the flags that work
for `xmvhdl` directly (`-V200X`) are not recognized by `xrun` (`-v2k8` and `-2008` are
also rejected). Use the 3-step flow which gives direct access to `xmvhdl` options.

```python
def run_xcelium_vhdl(proto, vhd_files, work_dir, log_path):
    tb_top   = f"tb_IP_NAME_{proto}"
    elab_log = os.path.join(work_dir, "elab.log")
    full_log = ""

    # Step 1 — xmvhdl: VHDL-2008 analysis
    # -V200X:        VHDL-200X (2008) + VHDL-93 features.  Required for
    #                "end package <name>", hex literals → std_ulogic_vector,
    #                and conditional variable assignments in subprograms.
    # -INC_V200X_PKG: implicitly include *_additions packages so that
    #                to_hstring(STD_ULOGIC_VECTOR) is visible without an
    #                explicit "use ieee.std_logic_1164_additions.all".
    #                In Xcelium, to_hstring is in std_logic_1164_additions,
    #                NOT in std_logic_1164 itself (even in -V200X mode).
    # -WORK:         must be uppercase for xmvhdl (unlike xrun's -work).
    # ip_test_pkg.vhd must appear first in vhd_files (dependency order).
    vhdl_cmd = [
        "xmvhdl", "-64", "-WORK", "work", "-V200X", "-INC_V200X_PKG"
    ] + vhd_files
    ap = subprocess.run(vhdl_cmd, stdin=subprocess.DEVNULL,
                        stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                        universal_newlines=True, cwd=work_dir)
    full_log += ap.stdout + ap.stderr
    if ap.returncode != 0:
        return False, full_log

    # Step 2 — xmelab: elaborate
    elab_cmd = ["xmelab", "-64", "-access", "+rwc", "-log", elab_log, tb_top]
    ep = subprocess.run(elab_cmd, stdin=subprocess.DEVNULL,
                        stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                        universal_newlines=True, cwd=work_dir)
    try:
        with open(elab_log, errors="replace") as fh:
            full_log += fh.read()
    except OSError:
        full_log += ep.stdout + ep.stderr
    if ep.returncode != 0:
        return False, full_log

    # Step 3 — xmsim: simulate
    sim_cmd = ["xmsim", "-64", "-log", log_path, tb_top]
    subprocess.run(sim_cmd, stdin=subprocess.DEVNULL,
                   stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                   universal_newlines=True, cwd=work_dir)
    try:
        with open(log_path, errors="replace") as fh:
            full_log += fh.read()
    except OSError:
        pass
    return full_log
```

**CLE-10 / ERR-3 cosmetic messages**: when a VHDL-2008 `stop` statement (from
`std.env`) terminates the xmsim simulation, Xcelium emits:

```
Error: Message for 'CLE-10' has occurred (ERR-3)
Error: Message for 'CLE-10' has occurred (ERR-3)
```

These are **not real errors**. They are Xcelium's C-runtime layer noticing that the
simulation subprocess exited with its internal "stop called" exit code. They appear
*after* the PASS banner in the log and use mixed-case `"Error:"` (not `"ERROR"`), so
they do not trip the all-caps fail-marker check. Filter them from displayed output:

```python
display_log = "\n".join(
    ln for ln in full_log.splitlines()
    if "CLE-10" not in ln and "ERR-3" not in ln
)
```

Key Xcelium flags summary:
- `-64` — 64-bit mode (required on csun.edu).
- `-access +rwc` — full read/write/connect access (avoid access errors on shared variables).
- `-timescale 1ns/1ps` — default timescale for SV files lacking `` `timescale `` (xrun only).
- `-log <path>` — xrun/xmsim write their log file here; read it for PASS/FAIL detection.
- `-work work` / `-WORK work` — compiled library location (`-work` for xrun/xmelab,
  `-WORK` uppercase for xmvhdl).
- `xmvhdl -V200X` — VHDL-2008 mode (not `-v2k8`, not `-2008` — both rejected by xmvhdl).
- `xmvhdl -INC_V200X_PKG` — auto-includes `std_logic_1164_additions` so `to_hstring`
  is visible; do not add `use ieee.std_logic_1164_additions.all` to source (not portable).
- Add `"ERROR"` to `fail_markers` — Xcelium uses it for elaboration errors that do not
  contain `"FAIL"`. Use case-sensitive matching: `"Error:"` (CLE-10) will not match.

**Fail-marker rule**: always check for both `"FAIL"` and `"FATAL_ERROR"`.
`"FATAL_ERROR"` does not contain the substring `"FAIL"`, so a single `fail_marker = "FAIL"`
will silently miss simulator kernel crashes.

**Position-based PASS/FAIL determination**: A `FATAL_ERROR` that appears *after* the
PASS banner in the log is caused by our process termination (simulator kernel orphaned),
not a real test failure. Evaluate pass/fail based on position:

```python
pass_pos = sim_out.find(pass_marker)
if pass_pos >= 0:
    pre_pass = sim_out[:pass_pos]
    passed = not any(m in pre_pass for m in fail_markers)
else:
    passed = False
```

**ModelSim do-file**: write only `run -all\n` — do NOT include `quit -f`. With
`stdin=subprocess.DEVNULL`, `quit -f` triggers a crash ("Unexpected EOF on RPC channel")
because vsim's internal IPC tries to read from the closed stdin pipe. Omitting it is safe:
`run -all` returns naturally when the simulation reaches `std.env.stop`.

**Verilator (standard hosts, SV bench) — lessons from the sram IP (2026-11-13 / 11-25)**

- `verilator --binary --timing --vpi`; one build per protocol / technology, `+test=` selects
  the test at run time. Use the OSS CAD Suite Verilator (5.043), i.e. source `setup.sh`
  first: a distribution `/usr/bin/verilator` (Debian 5.020) rejects nonblocking assignment
  to an array inside a `for` loop (`BLKLOOPINIT`, e.g. a simulation-only X fill).
- Large benches need a memory cap and serial builds: wrap build and run in
  `systemd-run --user --scope -p MemoryMax=8G -p MemorySwapMax=0` (env override), run
  Verilator jobs in their own single-worker pool, and report rc -9 / 137 as "memory cap".
  An OOM kill at the cap means the build itself is too big for its job count: one g++ on a
  large generated file can take ~4 GB (sram AXI4-Lite: 191 MB of C++, largest file 40 MB,
  killed with 4 and with 2 jobs). Limit the compile with Verilator's `--build-jobs` per
  bench (sram: `VERILATOR_BUILD_JOBS_PROTO`, AXI4-Lite 1 job, peak 4.8 GB) and keep `-j`
  for Verilator's own threads. A pass on one try is not proof — it can be scheduling luck.
  Treat a `make ... Terminated` in the compile log as a memory-cap kill too.
- With `--timing`, drive bench signals a small delay after the clock edge (a nonblocking
  assignment from a process resumed by the edge reaches flops on that same edge).
- Backdoor via VPI needs the leaf arrays public (`verification/testbench/*.vlt`) and the
  path retried under Verilator's `TOP.` root.
- (2026-12-17, csun.edu) A comment line whose text starts with "Verilator" (`// Verilator ...`)
  is read as a metacomment in `.vlt` and in `.sv` / `.svh` files: BADVLTPRAGMA / syntax error.
  Reword such comments.
- (2026-12-17) Verilator 5.043 can emit C++ that does not compile ("'vlProcess' was not
  declared") when a task with timing controls is inlined into the last split piece of a long
  `initial` block (sram `reset_all` inside `test_sideband`). `/*verilator no_inline_task*/` is
  not a fix when the task writes module variables (`IMPURE`). The sram skips that test under
  `` `ifdef VERILATOR `` and prints a SKIPPED row, so the omission stays visible (user decision).
- A runner's build timeout must kill the whole process group (`start_new_session=True`,
  `os.killpg`): `subprocess.run(timeout=)` kills only the direct child and leaves
  `verilator_bin` / `cc1plus` running (`sim_sram.py` `_run`). Large builds need a per-bench
  limit (sram AXI4-Lite: about 3.5 h on csun.edu, limit 6 h).

**Vivado xsim (standard hosts, SV bench around SV and VHDL tops) — sram IP 2026-11-25**

xsim (Vivado 2023.2, free) is the free mixed-language simulator, and the only one here that
runs the FPGA technology leaves: XILINX with `-L xpm` (precompiled XPM), ALTERA with
Quartus' `altera_mf.v` (SV tops) or `altera_mf.vhd` compiled into library `altera_mf` (VHDL
tops; xsim does not apply Verilog port defaults when a VHDL component binds a Verilog
module, so the Verilog model leaves unused altsyncram ports undriven). Limits found, and
the bench rule for each — keep the work-around under `` `ifdef XILINX_SIMULATOR `` so the
csun.edu simulators see unchanged code:

| xsim limitation | Bench rule |
|---|---|
| No VPI | DPI backdoor off (`+define+TB_NO_BACKDOOR`); backdoor checks SKIPPED |
| No SV write or force into a VHDL object (43-4618/4619), no force on a port connected to VHDL (43-4289) | No fault injection with a VHDL top (`BF_OK = 0`, the stuck-bit sections log SKIPPED); a tech whose vendor model itself forces such a port (XPM with a VHDL top) is SKIP, not FAIL |
| No `force` of a bit-select of a variable; a released variable keeps its forced value until its driver changes | One permanent, masked force of the whole read-data variable from its source (`force x = src ^ mask;` with the mask changed by the test) |
| Kernel crash on a second `fork` in one task frame whose branches declare automatic variables | Move each concurrent fork into its own helper task |
| Kernel crash when a fork branch ends while its `join_none` children still run | Fork plain task calls directly (`fork t(a); t(b); join_none`); do not nest a `join_none` inside a `join` branch |

Remember that `wait fork` waits for immediate children only; threads forked by a child are
not waited for.

### ModelSim GUI .do files (for interactive waveform viewing)

In addition to the batch-mode runner in `sim_IP_NAME.py`, provide GUI `.do` files so the
user can open ModelSim and see waveforms without running the Python script.

**RULE — Split every testbench into two `.do` files.** Place both under
`verification/modelsim/`:

| File | Purpose |
|------|---------|
| `tb_IP_NAME_<proto>.do` | Compile RTL + TB, call `vsim`, source the wave file, `run -all` |
| `tb_IP_NAME_<proto>_wave.do` | `add wave` commands only — loadable independently from the GUI |

The main `.do` must source the wave file with:
```tcl
do [file join [file dirname [info script]] tb_IP_NAME_<proto>_wave.do]
```

**Wave file format** — match the format ModelSim saves when you use File > Save Format:

```tcl
onerror {resume}
quietly WaveActivateNextPane {} 0
add wave -noupdate -divider {Clock & Reset}
add wave -noupdate -radix binary    /tb_IP_NAME_<proto>/clk
add wave -noupdate -radix binary    /tb_IP_NAME_<proto>/rst_n
add wave -noupdate -divider {<Protocol> Bus}
add wave -noupdate -radix hexadecimal /tb_IP_NAME_<proto>/<BUS_SIG>
...
add wave -noupdate -divider {DUT: regfile}
add wave -noupdate -radix hexadecimal /tb_IP_NAME_<proto>/u_dut/u_regfile/clk
add wave -noupdate -radix hexadecimal /tb_IP_NAME_<proto>/u_dut/u_regfile/rst_n
add wave -noupdate -radix hexadecimal /tb_IP_NAME_<proto>/u_dut/u_regfile/wr_en
add wave -noupdate -radix hexadecimal /tb_IP_NAME_<proto>/u_dut/u_regfile/wr_addr
add wave -noupdate -radix hexadecimal /tb_IP_NAME_<proto>/u_dut/u_regfile/wr_data
add wave -noupdate -radix hexadecimal /tb_IP_NAME_<proto>/u_dut/u_regfile/wr_strb
add wave -noupdate -radix hexadecimal /tb_IP_NAME_<proto>/u_dut/u_regfile/rd_en
add wave -noupdate -radix hexadecimal /tb_IP_NAME_<proto>/u_dut/u_regfile/rd_addr
add wave -noupdate -radix hexadecimal /tb_IP_NAME_<proto>/u_dut/u_regfile/rd_data
add wave -noupdate -radix hexadecimal /tb_IP_NAME_<proto>/u_dut/u_regfile/hw_count_val
...  (all regfile ports and internal _q registers)
TreeUpdate [SetDefaultTree]
WaveRestoreCursors {{Cursor 1} {0 ps} 0}
quietly wave cursor active 0
configure wave -namecolwidth 217
configure wave -valuecolwidth 100
configure wave -justifyvalue left
configure wave -signalnamewidth 0
configure wave -snapdistance 10
configure wave -datasetprefix 0
configure wave -rowmargin 4
configure wave -childrowmargin 2
configure wave -gridoffset 0
configure wave -gridperiod 1
configure wave -griddelta 40
configure wave -timeline 0
configure wave -timelineunits ps
update
WaveRestoreZoom {0 ps} {624750 ps}
```

Key rules:
- Use `-noupdate` on every `add wave` command.
- Use `{Braces}` for divider names with spaces.
- Show all regfile **ports** (not just internal register names) plus the internal `_q` storage signals.
- End with `TreeUpdate`, `WaveRestoreCursors`, and `WaveRestoreZoom` as ModelSim expects.

**Path setup** in the main `.do` — use env var with fallback to script location:
```tcl
if {[info exists env(CLAUDE_IP_NAME_PATH)]} {
    set TIMER $env(CLAUDE_IP_NAME_PATH)
} else {
    set TIMER [file normalize [file dirname [info script]]/../..]
}
```

### Vivado GUI simulation projects (for interactive waveform viewing)

**RULE — Always create Vivado simulation projects for every bus interface.** This is
mandatory, not optional. Place all files under `verification/vivado/`:

| File | Purpose |
|------|---------|
| `create_project_<proto>.tcl` | Creates the Vivado project; run once to generate the `.xpr` |
| `wave_<proto>.tcl` | Adds waveform groups; sourced automatically at simulation start |

Projects target **`xc7z010clg400-1`** (Zynq-7010) — the same part used for synthesis.
Generated project files go under `verification/vivado/work/<proto>/` (gitignored).

#### `create_project_<proto>.tcl` structure

```tcl
# create_project_<proto>.tcl — Vivado project for IP_NAME <PROTO> simulation
# Usage:
#   vivado -mode tcl -source create_project_<proto>.tcl
#   or: source create_project_<proto>.tcl  (from the Vivado Tcl console)

set script_dir [file normalize [file dirname [info script]]]

if {[info exists ::env(CLAUDE_IP_NAME_PATH)]} {
    set ip_dir $::env(CLAUDE_IP_NAME_PATH)
} else {
    set ip_dir [file normalize "${script_dir}/../.."]
}
if {[info exists ::env(IP_COMMON_PATH)]} {
    set common_dir $::env(IP_COMMON_PATH)
} else {
    set common_dir [file normalize "${ip_dir}/../../common"]
}

set rtl_dir   "${ip_dir}/design/rtl/verilog"
set tasks_dir "${common_dir}/verification/tasks"
set tests_dir "${ip_dir}/verification/tests"
set tb_dir    "${ip_dir}/verification/testbench"
set work_dir  "${ip_dir}/verification/vivado/work/<proto>"
set wave_tcl  "${script_dir}/wave_<proto>.tcl"

create_project tb_IP_NAME_<proto> "${work_dir}" -part xc7z010clg400-1 -force
set_property simulator_language Mixed [current_project]
set_property target_language Verilog  [current_project]

add_files -norecurse [list \
    "${rtl_dir}/IP_NAME_reg_pkg.sv" \
    "${rtl_dir}/IP_NAME_regfile.sv" \
    "${rtl_dir}/IP_NAME_core.sv"    \
    "${rtl_dir}/IP_NAME_<proto>_if.sv" \
    "${rtl_dir}/IP_NAME_<proto>.sv" \
]
foreach f [get_files -of_objects [get_filesets sources_1] -filter {FILE_EXT == ".sv"}] {
    set_property file_type SystemVerilog $f
}

add_files -norecurse -sim_only "${tb_dir}/tb_IP_NAME_<proto>.sv"
set_property file_type SystemVerilog [get_files tb_IP_NAME_<proto>.sv]

set_property top              tb_IP_NAME_<proto> [get_filesets sim_1]
set_property top_lib          xil_defaultlib     [get_filesets sim_1]
set_property include_dirs     [list "${tasks_dir}" "${tests_dir}"] \
                              [get_filesets sim_1]
set_property -name {xsim.simulate.runtime}    -value {1ms}         -objects [get_filesets sim_1]
set_property -name {xsim.simulate.custom_tcl} -value "${wave_tcl}" -objects [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "Project created: ${work_dir}/tb_IP_NAME_<proto>.xpr"
```

#### `wave_<proto>.tcl` structure

```tcl
# wave_<proto>.tcl — Vivado xsim wave configuration for IP_NAME <PROTO> testbench
# Sourced automatically via xsim.simulate.custom_tcl.
# Can also be sourced manually from the Vivado Tcl console.

add_wave_divider "Clock & Reset"
add_wave /tb_IP_NAME_<proto>/clk
add_wave /tb_IP_NAME_<proto>/rst_n          ;# use RST_I for Wishbone

add_wave_divider "<Protocol> Bus"
add_wave /tb_IP_NAME_<proto>/<BUS_SIG>
add_wave -radix hex /tb_IP_NAME_<proto>/<BUS_DATA_SIG>
# ... all bus signals

add_wave_divider "IP Outputs"
add_wave /tb_IP_NAME_<proto>/irq
add_wave /tb_IP_NAME_<proto>/trigger_out

add_wave_divider "DUT: regfile ports"
add_wave /tb_IP_NAME_<proto>/u_dut/u_regfile/clk
add_wave /tb_IP_NAME_<proto>/u_dut/u_regfile/rst_n
add_wave /tb_IP_NAME_<proto>/u_dut/u_regfile/wr_en
add_wave -radix hex /tb_IP_NAME_<proto>/u_dut/u_regfile/wr_addr
add_wave -radix hex /tb_IP_NAME_<proto>/u_dut/u_regfile/wr_data
add_wave -radix hex /tb_IP_NAME_<proto>/u_dut/u_regfile/wr_strb
add_wave /tb_IP_NAME_<proto>/u_dut/u_regfile/rd_en
add_wave -radix hex /tb_IP_NAME_<proto>/u_dut/u_regfile/rd_addr
add_wave -radix hex /tb_IP_NAME_<proto>/u_dut/u_regfile/rd_data
# ... all hw_* and ctrl_* output ports

add_wave_divider "DUT: regfile storage"
add_wave -radix hex /tb_IP_NAME_<proto>/u_dut/u_regfile/ctrl_q
add_wave -radix hex /tb_IP_NAME_<proto>/u_dut/u_regfile/status_q
add_wave -radix hex /tb_IP_NAME_<proto>/u_dut/u_regfile/load_q
add_wave -radix hex /tb_IP_NAME_<proto>/u_dut/u_regfile/count_q
# ... any additional _q registers

add_wave_divider "DUT: core internals"
add_wave /tb_IP_NAME_<proto>/u_dut/u_core/ctrl_en
# ... key internal state signals (counters, flags, pulses)
```

Key rules for wave files:
- Use `add_wave_divider "Name"` (plain string, no braces).
- Use `add_wave -radix hex` for multi-bit data/address signals.
- Cover all regfile **ports** and internal `_q` storage signals.
- Cover key core internals: counter values, prescaler, `tick`, interrupt/trigger pulses.
- For Wishbone, replace `rst_n` with `RST_I` at the TB level (the regfile port is still `rst_n`).

#### How to use (for README)

Always add an **Interactive Simulation (GUI)** section to the IP `README.md` documenting:

1. Create project (once): `vivado -mode tcl -source verification/vivado/create_project_apb.tcl`
2. Open: `File > Open Project > verification/vivado/work/apb/tb_IP_NAME_apb.xpr`
3. Run: `Flow > Run Simulation > Run Behavioral Simulation`
4. Re-run after changes: **Restart** then **Run All** in xsim toolbar
5. Reload waves: `source /path/to/verification/vivado/wave_apb.tcl`

### 5b. Code coverage (csun.edu, VCS) — part of `sim_IP_NAME.py`

`sim_IP_NAME.py` must have a `--coverage` option in this step, not later (Tools With Each
Step Rule in `Claude_IP.md`). The reference implementation is
`IP/system/sram/verification/tools/sim_sram.py`. Copy `COV_METRICS`, `cov_hier()`, the `-cm`
additions in `run_vcs()` and `merge_coverage()`:

- **Compile and simulate:** `-cm line+cond+fsm+tgl+branch -cm_dir <run>/cov.vdb`.
- **Compile only:** `-cm_hier <run>/cov_hier.cfg`, which includes the IP's top-levels
  (`+moduletree IP_NAME_<proto>`) and excludes vendor or third-party models (`-moduletree ...`).
  Testbench code is not counted.
- **Merge:** `urg -full64 -lca -flex_merge modules -format both -report
  verification/work/coverage ...`, then write `verification/work/coverage/summary.txt`.
  - **Never a plain merge across benches.** Different protocol tops or technologies are
    different designs, and plain urg keeps only the first design's instances (`CMR-VCINF`) while
    returning 0.
  - `-flex_merge modules` needs `-lca`.
- Coverage is VCS only. Xcelium (`-coverage all` / IMC) is not set up.
- Report the per-module table, not just the total: modules that no run instantiates are
  missing from the report, not shown at 0%.
- **VHDL DUTs:** VCS does not filter constants out of VHDL toggle coverage. Copy
  `vhdl_toggle_el()`, `_vhdl_toggle_fix()` and the split SV / VHDL merge from `sim_sram.py`
  (the SV twin's Unreachable bits become VHDL toggle exclusions; a VHDL coverage run also runs
  its SV twin). VHDL `+moduletree` needs `-lca -cm_hier_enable_moduletree_vhdl` and upper-case
  entity names. Details: `Claude_IP.md` "VHDL DUTs".

Run it with `--proto all --lang all --tech all --coverage --jobs 10` and put the per-run and
merged tables in the README Simulation Results section. Target (user, 2026-10-18): 90% score
for every component in every bus x language x technology run (`coverage/per_run.txt`).

### 6. Run and verify

**Standard environment** (any host other than `*.csun.edu`):

Run Icarus Verilog (SV) and GHDL (VHDL) for all four protocols. All eight combinations
must produce `PASS` before marking this step complete:

```
verification/work/icarus/ahb_sv/results.log    → PASS
verification/work/icarus/apb_sv/results.log    → PASS
verification/work/icarus/axi4l_sv/results.log  → PASS
verification/work/icarus/wb_sv/results.log     → PASS
verification/work/ghdl/ahb_vhdl/results.log    → PASS
verification/work/ghdl/apb_vhdl/results.log    → PASS
verification/work/ghdl/axi4l_vhdl/results.log  → PASS
verification/work/ghdl/wb_vhdl/results.log     → PASS
```

**`*.csun.edu` environment**:

Run both Synopsys VCS MX and Cadence Xcelium for all four protocols and both languages.
All sixteen combinations must produce `PASS` before marking this step complete:

```
verification/work/vcs/ahb_sv/results.log         → PASS
verification/work/vcs/apb_sv/results.log         → PASS
verification/work/vcs/axi4l_sv/results.log       → PASS
verification/work/vcs/wb_sv/results.log          → PASS
verification/work/vcs/ahb_vhdl/results.log       → PASS
verification/work/vcs/apb_vhdl/results.log       → PASS
verification/work/vcs/axi4l_vhdl/results.log     → PASS
verification/work/vcs/wb_vhdl/results.log        → PASS
verification/work/xcelium/ahb_sv/results.log     → PASS
verification/work/xcelium/apb_sv/results.log     → PASS
verification/work/xcelium/axi4l_sv/results.log   → PASS
verification/work/xcelium/wb_sv/results.log      → PASS
verification/work/xcelium/ahb_vhdl/results.log   → PASS
verification/work/xcelium/apb_vhdl/results.log   → PASS
verification/work/xcelium/axi4l_vhdl/results.log → PASS
verification/work/xcelium/wb_vhdl/results.log    → PASS
```

On csun.edu, do **not** invoke `sim_IP_NAME.py --sim icarus`, `--sim ghdl`, or
`--sim modelsim` — those simulators are not installed and the script must reject them
with a descriptive error message when `ON_CSUN` is `True`.

### 7. Update `README.md`

Replace the `[TBD]` placeholder in **Simulation Results** with a table of every
test × protocol × simulator × language combination and its result.
Include the simulator versions and the date the results were generated.

**Also record the code coverage results (standard, user rule 2026-10-18):** the measurement
scope, target and status, the per-run table (`verification/work/coverage/per_run.txt`), the
merged per-module table (`summary.txt`), metrics below 90%, and what is not covered and why.
Generate the tables from those files. See "Code Coverage → Recording results" in
`Claude_IP.md`; `IP/system/sram/README.md` is the reference layout. Refresh the coverage
tables whenever the simulation results are refreshed.
7. Update `README.md` — replace the `[TBD]` placeholder in **Simulation Results** with a
   table of every test run, the simulators used, the language tested, and the result:

   ```markdown
   | Test              | Simulator | Language | Result |
   |-------------------|-----------|----------|--------|
   | test_reset        | icarus    | SV       | PASS   |
   | test_reset        | ghdl      | VHDL     | PASS   |
   | test_rw           | icarus    | SV       | PASS   |
   | test_back2back    | icarus    | SV       | PASS   |
   | test_strobe       | icarus    | SV       | PASS   |
   | test_IP_NAME_ops  | icarus    | SV       | PASS   |
   ```

   Include the simulator version and the date the results were generated.

## Outputs

| Artifact | Description |
|----------|-------------|
| `verification/testbench/tb_IP_NAME_ahb.sv` | AHB-Lite SV testbench |
| `verification/testbench/tb_IP_NAME_apb.sv` | APB4 SV testbench |
| `verification/testbench/tb_IP_NAME_axi4l.sv` | AXI4-Lite SV testbench |
| `verification/testbench/tb_IP_NAME_wb.sv` | Wishbone B4 SV testbench |
| `verification/testbench/tb_IP_NAME_ahb.vhd` | AHB-Lite VHDL testbench |
| `verification/testbench/tb_IP_NAME_apb.vhd` | APB4 VHDL testbench |
| `verification/testbench/tb_IP_NAME_axi4l.vhd` | AXI4-Lite VHDL testbench |
| `verification/testbench/tb_IP_NAME_wb.vhd` | Wishbone B4 VHDL testbench |
| `verification/tasks/tasks_<proto>.sv` | Reusable SV BFM task library (if not in common) |
| `verification/tests/test_*.sv` | Directed SV test files |
| `verification/tools/sim_IP_NAME.py` | Completed simulation runner |
| `verification/work/<sim>/<proto>_<lang>/results.log` | `PASS` / `FAIL` per combination (icarus/ghdl on standard hosts; vcs/xcelium on csun.edu) |
| `verification/work/coverage/summary.txt` | Merged VCS code coverage per module definition (`--coverage`, csun.edu) |
| `verification/modelsim/tb_IP_NAME_<proto>.do` | ModelSim GUI compile+sim script (4 files) |
| `verification/modelsim/tb_IP_NAME_<proto>_wave.do` | ModelSim waveform config (4 files) |
| `verification/vivado/create_project_<proto>.tcl` | Vivado project creation script (4 files) |
| `verification/vivado/wave_<proto>.tcl` | Vivado xsim waveform config (4 files) |

## Quality Gate

- **Standard hosts**: all eight `results.log` files (4 protocols × 2 languages, icarus + ghdl)
  contain `PASS`.
- **`*.csun.edu`**: all sixteen `results.log` files (4 protocols × 2 languages × 2
  simulators: vcs + xcelium) contain `PASS`.
- `sim_IP_NAME.py --proto all --lang all` exits non-zero when a deliberate assertion
  failure is injected into any testbench.
- On csun.edu, `sim_IP_NAME.py --sim icarus` (or `--sim ghdl` or `--sim modelsim`) prints a
  clear error and exits non-zero without attempting to invoke the unavailable tool.
- No testbench or task code resides in `design/rtl/`.
- On csun.edu, `sim_IP_NAME.py --coverage` runs and writes
  `verification/work/coverage/summary.txt` (SV), `coverage/vhdl/summary.txt` (VHDL) and
  `coverage/per_run.txt`. `coverage_urg.log` shows a `-flex_merge modules` merge with no
  `CMR-VCINF` (dropped instance) warnings. Every module of every run in `per_run.txt` scores
  at least 90.
- Every reported result comes from `sim_IP_NAME.py`, not from scratch scripts.
- New IP: the shared side-band template (and the dual-port, bus-mode, Q-channel and
  multi-domain templates where they apply) pass; `CLK_GATE_EN` = 0 and = 1 runs match.
- The README Simulation Results section holds the current coverage tables (per run and merged
  per module, SV and VHDL), the target and its status. The target is 90% score for every
  component in every bus x language x technology run (user, 2026-10-18).
- No compile-time DUT-selection defines in any testbench — DUT is named explicitly. (A
  shared SV bench may use `VHDL_DUT` for tool details only; see item 2.)
- All four `verification/modelsim/tb_IP_NAME_<proto>.do` files exist and reference their
  corresponding `_wave.do` files.
- All four `verification/vivado/create_project_<proto>.tcl` files exist, target
  `xc7z010clg400-1`, set `xsim.simulate.custom_tcl` to the corresponding `wave_<proto>.tcl`,
  and include the correct RTL + TB sources with `include_dirs` for tasks and tests.
- All four `verification/vivado/wave_<proto>.tcl` files exist and cover Clock/Reset,
  bus signals, IP outputs, regfile ports, regfile storage, and core internals.
- `README.md` contains an **Interactive Simulation (GUI)** section documenting both
  ModelSim and Vivado usage.
