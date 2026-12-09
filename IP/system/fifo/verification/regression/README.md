# FIFO register IP (`fifo_sync_<proto>`): regression

One command runs every verification step of the IP for the current host and reports one
PASS / FAIL table: [`verification/tools/regression_fifo.py`](../tools/regression_fifo.py).

## Prerequisites

| Host | Tools |
|------|-------|
| Standard host | Python 3.8+; OSS CAD Suite (Icarus Verilog, Verilator, GHDL, Yosys 0.60 + SymbiYosys + boolector); Vivado 2023.2 (xsim); ModelSim Intel FPGA 21.1 |
| csun.edu | Python 3 (system, no venv); VCS / VCS-MX, Xcelium, SpyGlass, VC Formal |

`IP/system/fifo/setup.sh` puts the OSS CAD Suite and the vendor tools on `PATH` and sets
`CLAUDE_FIFO_PATH` / `IP_COMMON_PATH`. The host is detected from its name (`*.csun.edu`).

## Running from a clean checkout

```bash
source IP/system/fifo/setup.sh
python3 $CLAUDE_FIFO_PATH/verification/tools/regression_fifo.py            # every step of this host
bash $CLAUDE_FIFO_PATH/verification/regression/run_regression.sh           # the same
python3 $CLAUDE_FIFO_PATH/verification/tools/regression_fifo.py --collect  # report only, run nothing
python3 $CLAUDE_FIFO_PATH/verification/tools/regression_fifo.py --skip-uvm --skip-uvm-mutants
```

Options: `--collect`; `--skip-<step>` for each step below; `--jobs N` (default 2 on the
standard host because of its memory, 3 on csun.edu); `--clean`.

A full standard-host run takes about 2.5 hours. Run it detached (`setsid` / `nohup`) and
re-run a single failed step with its own runner, then `--collect`.

| Step | Standard host | csun.edu |
|------|---------------|----------|
| `sim` | `sim_fifo.py --sim all`: Icarus, Verilator (SV tops); xsim, ModelSim (SV + VHDL tops, SV bench) | `--sim all --coverage`: VCS, Xcelium; VCS code coverage |
| `sim-mutants` | `sim_fifo.py --mutants` (Icarus) | the same (VCS) |
| `lint` | `lint_fifo.py` (Verilator, GHDL, DFT / sideband / parameter checks) | the same (SpyGlass) |
| `uvm` | `uvm_fifo.py` (xsim) | the same (VCS) |
| `uvm-mutants` | `uvm_fifo.py --mutants` | the same |
| `formal` | `formal_fifo.py --tool sby` (SymbiYosys) | `--tool vcf` (VC Formal) |
| `formal-mutants` | `formal_fifo.py --tool sby --mutants` | the same if `sby` is on `PATH`, else SKIP |
| `firmware` | `fw_fifo.py`: host unit test against the register model, 47 mutants, compile checks, ARM / RISC-V cross builds | the same (cross rows SKIPPED without the compilers) |

Synthesis (Step 10) is added when its runner exists. The `firmware` step's age check uses the
firmware files and `fw_fifo.py` only: the driver is tested against the register model, not
the RTL.

## Results

| File | Contents |
|------|----------|
| `verification/regression/report_standard_host.md` | standard-host report: overall result, per-step table, failures, every entry |
| `verification/regression/report.md` | the same for csun.edu (neither host overwrites the other's report) |
| `verification/work/regression_results.log` | the console table |

The first line of each report is `PASS` or `FAIL`. The exit status is 0 only when every
counted entry passes.

## Reading the table

Every `PASS: ...` / `FAIL: ...` line of a step's result files is one entry. `SKIPPED: ...`
lines (for example the `ip_meta.py` parameter check, until that tool exists) are listed but
not counted. A step also FAILs on these extra entries:

| Entry | Meaning | What to do |
|-------|---------|------------|
| `<step>/<file>` `missing` | the step's result file does not exist | run the step |
| `<step>/<file>` `n of m entries` | fewer entries than the runner's own lists expect (sets, configurations, mutants, tests): a partial run | re-run the full step |
| `<step>/<file>` `overall verdict FAIL` | the file says FAIL but no entry failed | read the step's log |
| `<step>/stale` | a source of the step (FIFO RTL, the IP/common RTL it uses, benches, tests, UVM, checkers, its runner) is newer than its results | re-run the step |
| `<step>/runner` | the runner exited non-zero without a failing entry (crash, timeout) | read the console output |

The expected counts come from the runners (`sim_fifo.SETS`, `uvm_fifo.SETS` / `TESTS`,
`formal_fifo.CFGS`, `sim_fifo.MUTANTS`). Adding a set, test or configuration there updates
the regression with no change here.

## Adding a test

- **Directed test:** write it as a task `test_<name>()` in one of the
  `verification/tests/test_*.sv` files (a new file also needs an `` `include `` in each
  `tb_fifo_sync_<proto>.sv`), and call it from the test sequence at the end of
  `verification/testbench/fifo_tb_common.svh`. Each run's result line covers every test of
  the bench.
- **Parameter set:** add it to `SETS` in `sim_fifo.py` (and to `uvm_fifo.SETS` for UVM).
- **UVM test:** add the class to `fifo_uvm_pkg.sv` and its name to `uvm_fifo.TESTS`.
- **Formal configuration:** add it to `formal_fifo.CFGS`.
- **Mutant:** add it to `sim_fifo.MUTANTS` (used by the sim, UVM and formal mutant runs).
- **Firmware check / mutant:** a `CHECK(...)` in `firmware/test/test_fifo.c` (the model in
  `firmware/test/fifo_model.c` if the hardware behaviour is new); a firmware mutant goes in
  `fw_fifo.MUTANTS`.
