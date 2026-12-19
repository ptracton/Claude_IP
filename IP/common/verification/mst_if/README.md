# Verification of the memory-bus master adapters (`claude_<proto>_mst_if`)

The master adapters (`IP/common/design/rtl/{verilog,vhdl}/claude_<proto>_mst_if.*`) take
requests on the Claude memory bus and issue them as APB4 / AHB-Lite / AXI4-Lite /
Wishbone B4 master transfers (Wishbone: classic cycles, RTY retried up to `MAX_RETRY`). Specification:
[`.agents/IP_SPEC_mem_bus_initiator.md`](../../../../.agents/IP_SPEC_mem_bus_initiator.md)
(rules 6–9, `mem_prot`, timing) on top of
[`.agents/IP_SPEC_mem_bus.md`](../../../../.agents/IP_SPEC_mem_bus.md) (rules 1–5). They are
shared, so they are verified here once.

Status: **`claude_apb_mst_if`, `claude_ahb_mst_if`, `claude_axi4l_mst_if` and
`claude_wb_mst_if`**, SV and VHDL. On csun.edu, 2026-11-28, one run of all four
(`--lint --sim all --formal --dc --sta --gls --sys`): 338/338 PASS — VCS + Xcelium 152/152,
VC Formal 20/20, SpyGlass 4/4 (two waivers), parameter checks 18/18, Design Compiler 32/32,
PrimeTime 48/48 (SAED90/32/14, SKY130 ss/tt/ff), gate-level 32/32, system test through
bus_matrix 32/32. Later the same day, after the coverage work: `--dc` with `dft_drc` 32/32
(0 DFT violations, every flop scan-ready), `--sta` 48/48, and `--sim all --coverage --gls`
287/287 (VCS 76, pure-VHDL benches on VCS 19, Xcelium 76, coverage 84 = 76 runs + 8
adapters, gate-level 32). On the standard host, 2026-11-30 (`--sim local --lint --fpga
--sys --uvm`, all four adapters, SV and VHDL): **420/420 PASS** — Icarus 19, Verilator 19,
GHDL 19 (pure-VHDL benches), xsim 76, ModelSim 76 (every pair and width), system test 40,
UVM 120 + mutants 5 ("UVM" below), Verilator `-Wall` 4, GHDL analysis + synthesis 4,
parameter checks 14, Yosys 4 + Yosys/GHDL 4, Vivado 8, Quartus 8. One new Verilator waiver
for `claude_wb_mst_if` (`lint/waivers.md`, `lint/verilator_waivers.vlt`; config file only, RTL
unchanged, no csun.edu re-run needed). The pure-VHDL benches also run on VCS (`--sim
vcs_vhdl`, 19/19 2026-11-28); GHDL is not on csun.edu. UVM on VCS: 120/120 + mutants 5/5 (2026-12-05). Standard host re-run 2026-12-18 (system benches `sys/tb_sys_*.sv` changed by the bus_matrix side-band retrofit 2026-12-17, `verify_mst_if.py` 2026-12-11): `regression_common.py --comp mst_if` (`--jobs 6`), **420/420 PASS**, 24 min, lowest available memory 5.9 GB.

```
mst_if/
├── tb/
│   ├── tb_claude_<proto>_mst_if.sv   SV loopback testbench per protocol (bus monitor inside)
│   ├── mst_if_tests.sv               SV protocol-neutral BFM, reference memory, tests
│   ├── tb_claude_<proto>_mst_if.vhd  pure-VHDL twin of each testbench (GHDL)
│   └── mst_if_stim.vhd               VHDL protocol-neutral initiator, reference memory, tests
├── lint/                             verilator.flags, vhdl_lint.toml, waivers.md (as for a regular IP)
├── results.log                       last run of verify_mst_if.py
└── work/                             tool output (git-ignored)
```

The master adapters have the same RTL, lint and synthesis requirements as regular IP (user,
2026-11-27): both languages simulate on Icarus / GHDL (pure-language benches), xsim and
ModelSim (every SV / VHDL pairing), and VCS / Xcelium on csun.edu; lint with Verilator and
GHDL (SpyGlass on csun.edu); synthesis with Yosys, Vivado and Quartus (Design Compiler and
PrimeTime on csun.edu).

The memory behind the slave adapter is `IP/common/verification/models/claude_mem_model.sv`
(behavioral `mem_*` SRAM: size, base, random grant / response delays, error range,
backdoor), written for these tests and the planned bus_matrix system test, and its VHDL twin
`claude_mem_model.vhd` (same timing and the same xorshift32 random generator) for the
pure-VHDL benches.

## Loopback

```
initiator BFM ─ mem_* ─► claude_<proto>_mst_if (DUT) ─ bus ─► claude_<proto>_mem_if ─ mem_* ─► claude_mem_model
```

The slave adapter is the signed-off one. The DUT and the slave adapter can each be SV or
VHDL, so every language pairing runs (`sv-sv`, `sv-vhdl`, `vhdl-sv`, `vhdl-vhdl`, master
first; mixed pairs need a mixed-language simulator).

## Running

```bash
source IP/system/timer/setup.sh        # any IP's setup.sh sets IP_COMMON_PATH
cd $IP_COMMON_PATH/verification/tools
python3 verify_mst_if.py --sim local --lint --fpga --sys --uvm   # every tool on a standard host
python3 verify_mst_if.py --sim verilator --sys  # Verilator only, loopback + system test
python3 uvm_common.py --comp mst_if --proto ahb --lang vhdl   # UVM only
python3 verify_mst_if.py --sim vcs --uvm        # csun.edu: UVM on VCS
python3 verify_mst_if.py --sim xsim --pair vhdl-sv --width 32
python3 verify_mst_if.py --sim vcs              # csun.edu
python3 verify_mst_if.py --sim vcs --coverage   # csun.edu, code coverage (below)
python3 verify_mst_if.py --sim vcs_vhdl         # csun.edu: the pure-VHDL benches on VCS (no GHDL there)
python3 verify_mst_if.py --clean
```

All shared components at once, with the flows this host requires and a stale-result guard:
`python3 IP/common/verification/tools/regression_common.py` (report in
`IP/common/verification/regression/`; `--collect` only reads the results).

Each simulation runs at `DATA_W` 32, 16 and 8 (`--width`); AXI4-Lite at 32 and 64 (the
only widths AXI4-Lite allows); Wishbone at 32, 16, 8 and 64 (its port sizes). AHB-Lite also
runs both parameter sets `HAS_HWSTRB = 1, HAS_HNONSEC = 1` and `HAS_HWSTRB = 0, HAS_HNONSEC =
0`; Wishbone runs `MAX_RETRY` 4 (default) and 0.

`--sim local` runs Icarus (sv-sv), GHDL (vhdl-vhdl, the pure-VHDL benches), xsim and
ModelSim (every pair). Icarus needed one change in the signed-off `claude_ahb_mem_if.sv` and
`claude_axi4l_mem_if.sv` (a `?:` of enum values rewritten as `if` / `else`, user-approved
2026-11-27); those two files are due for re-verification on csun.edu (checklist, retrofit
track).

**Back-pressure.** The signed-off slave adapters are ready whenever a master has only one
transfer outstanding, which would leave the master's "hold until ready" rules untested.
The AHB testbench therefore holds the bus-wide HREADY low at random outside the master's
own data phase (as another slave stretching its data phase would), and the AXI4-Lite
testbench has a channel throttle that delays AWREADY / WREADY / ARREADY at random (legal on
both sides: a VALID passed to the slave stays until its handshake). Both run in the second
(random-delay) pass.

## What is checked

On the DUT's `mem_*` side (it is the target): `mem_gnt` low in reset; one response per
accepted request, never in the handshake cycle, never without a request outstanding.
On the bus side (APB4 monitor in the testbench): every APB4 master rule (PENABLE only with
PSEL, SETUP always followed by ACCESS with the same payload, wait states hold everything,
PENABLE low after a completed ACCESS, PSTRB zero on reads, bus idle in reset), and an
**end-to-end check**: each accepted request appears exactly once on the bus with the same
direction, address, PPROT, strobes and write data.

On the AXI4-Lite side the monitor checks: AW / W / AR VALID and payload held until READY,
AWVALID and WVALID raised together, one transaction outstanding and never a read and a
write at once, BREADY / RREADY only while a response is expected, every VALID / READY low in
reset; end to end: AWADDR / ARADDR, AWPROT / ARPROT, WDATA and WSTRB.

On the Wishbone side the monitor checks: STB only with CYC (and CYC = STB), a cycle held
with the same fields until ACK / ERR / RTY, the bus idle for a clock after every termination,
CYC / STB low in reset; end to end: WE, ADR (the byte address), SEL (= `mem_be` on reads too)
and DAT_O on the enabled lanes, and that every retry repeats the request exactly and no cycle
follows a request whose retries ran out. **Retry injector:** the signed-off
`claude_wb_mem_if` never answers RTY, so for an attempt chosen in advance the bench hides STB
from the slave and answers RTY itself one clock later. The random pass retries 20 % of the
attempts (VHDL bench: about 1 in 4), never more than `MAX_RETRY` in a row, so every request
completes; `test_retry` (SV bench) forces exactly `MAX_RETRY` retries on a write and a read
(they complete) and `MAX_RETRY + 1` (`mem_err`, no write, memory unchanged, no further
cycle).

On the AHB-Lite side the monitor checks: the address phase held unchanged while HREADY is
low, HTRANS only IDLE / NONSEQ and no new transfer
during a data phase, HBURST SINGLE, HMASTLOCK 0, HSIZE no wider than the bus and HADDR
aligned to it, HWDATA / HWSTRB held through data-phase wait states, HTRANS IDLE in reset;
end to end: HADDR / HSIZE (the request's address and size for aligned patterns, the
word-aligned address at full size for sparse writes), HWRITE, HPROT
(`{0, 0, prot[0], ~prot[2]}`), HNONSEC, HWSTRB and HWDATA.

| Test | Checks |
|---|---|
| `test_latency` | zero-wait memory: APB response in cycle 3, one transfer per 4 cycles (spec table); AHB 4 and 5, because the signed-off AHB slave adapter adds one wait state per beat; AXI4-Lite 5 and 6, because the signed-off slave adapter registers its slots and responses; Wishbone 3 and 4 (spec table) |
| `test_basic_rw` | full words at both ends and the middle, back to back |
| `test_sizes_lanes` | every naturally aligned size on every lane (rules 6, 7), read back exactly those lanes |
| `test_sparse_strobes` | every write-strobe pattern (rule 8), read back as a whole word; AHB with `HAS_HWSTRB = 0`: every non-aligned pattern is answered with `mem_err` and **no** bus access, and memory is unchanged |
| `test_prot` | all eight `mem_prot` values reach PPROT |
| `test_error` | error region: PSLVERR reaches `mem_err`, the write is dropped, the next transfer is OKAY |
| `test_addr_bits` | every address bit above the 4 KiB storage set and cleared on `mem_addr` and on the bus (the model's error window is opened above the storage for this test: SV `err_lo`, VHDL `err_lo_bit`; each access is answered with `mem_err`) |
| `test_reset_mid_transfer` | reset 0–3 drive points after the handshake, so it hits every phase of the transfer (and, Wishbone SV bench, the idle clock after a forced RTY): bus idle and `mem_gnt` low during reset, traffic resumes |
| `test_random` | 500 constrained-random transfers (sizes, lanes, sparse strobes, 5 % errors, random PPROT) against the reference memory |

The tests run twice: zero-wait memory with no idle cycles, then random grant (0–3) and
response (0–4) delays in the memory, random idle cycles (0–3) in the initiator, and the
don't-care values (`bus_junk`, see "Code coverage"). The pure-VHDL benches
(`mst_if_stim.vhd`) run the same tests; Wishbone's forced retries (`test_retry`, the reset
after a forced RTY) are in the SV bench and in formal only.

The testbench was checked against deliberately broken adapters, and each run reports FAIL:
APB (PSTRB not zeroed on reads, `mem_gnt` held high during a transfer, a corrupted PADDR
bit) AHB (HSIZE always full width, HTRANS left at NONSEQ, the rule-8 check removed, the address
phase not held while HREADY is low) and AXI4-Lite (WVALID or ARVALID dropped before READY,
a wrong ARPROT, the error taken from RRESP[0]).

## Code coverage (`--coverage`, csun.edu)

VCS line, condition, toggle, FSM and branch coverage of the DUT (`+tree tb.u_dut`; the slave
adapter and the model are not measured), `-cm_noconst -cm_seqnoconst` as `sim_sram.py`.
Reports in `work/coverage/`:

| File | Content |
|---|---|
| `per_run.txt` | every VCS run: urg's score and the score after the run's waivers (gated) |
| `summary.txt` | every adapter, all its runs merged (`urg -lca -flex_merge modules`; the runs are different designs, a plain merge keeps only the first one's instances) |
| `waived.txt` | every waived item of every run, with its reason |
| `gaps.txt` | items still uncovered after waivers |
| `unused_waivers.txt` | waivers that matched nothing (stale, or for runs not selected) |

**Gates (target 90, user 2026-11-28: every run):**
1. **Every run**, after its waivers (`coverage_waivers.txt`), >= 90.
2. **Every adapter** (protocol x DUT language), all runs merged, urg's own score >= 90.

**Waivers** (`coverage_waivers.txt`, reviewed list): items a run cannot reach, matched on
source text and parameter set, never on line numbers. A waived item leaves its metric's
total for that run only; urg's score is the mean of the five metric percentages, which
`cov_items()` reproduces exactly before waivers (checked on every run: the parsed
uncovered weights must add up to urg's totals). Three kinds:
- **Constant for the run's parameters.** VCS filters constants out of SV (`-cm_noconst`)
  but not out of VHDL: the generic range checks and `when others`, AHB HTRANS[0] (only IDLE
  / NONSEQ), HSIZE bits above the bus size, HBURST / HPROT[3:2] / HMASTLOCK tie-offs,
  HNONSEC with `HAS_HNONSEC = 0`, the sparse-write and illegal-pattern paths that
  `HAS_HWSTRB` or 1–2 byte lanes rule out, and Wishbone's retry path with `MAX_RETRY = 0`.
- **Impossible with a compliant slave.** Wishbone ACK / ERR / RTY outside a cycle or two at
  once (B4); AXI RVALID / BVALID while RREADY / BREADY is low or outside the read / write
  state (READY is high from the request to the response handshake, formal `a_rready` /
  `a_bready`).
- **Never observable.** The AHB `be_aligned` row `n == 0 && ...` evaluates `lo % 0` (X).

Reachable items are covered by tests instead: `test_addr_bits` (upper address bits), the
`test_reset_mid_transfer` sweep (reset in every phase; Wishbone also after a forced RTY),
and **don't-care values** (`bus_junk`, the random pass): random `mem_*` fields while
`mem_req` is low; APB PREADY / PRDATA / PSLVERR outside ACCESS; AXI READY before VALID,
random RDATA / xRESP while xVALID is low, and DECERR for some SLVERR. Each is legal for the
other side, and the adapter must ignore it.

Results 2026-11-28 (76 VCS runs; 1278 items waived, 0 open, 0 waivers unused): every run 100
after waivers (urg's own per-run score 77.23–100, lowest `wb/vhdl-sv/w16_max_retry0`).
Merged per adapter (urg, no waivers):

| Adapter | SCORE | LINE | COND | TOGGLE | FSM | BRANCH |
|---|---|---|---|---|---|---|
| APB SV | 100.00 | 100.00 | 100.00 | 100.00 | 100.00 | 100.00 |
| APB VHDL | 90.27 | 98.04 | 58.33 | 100.00 | 100.00 | 95.00 |
| AHB SV | 98.84 | 100.00 | 96.69 | 97.49 | 100.00 | 100.00 |
| AHB VHDL | 92.58 | 96.25 | 78.12 | 93.38 | 100.00 | 95.12 |
| AXI4-Lite SV | 97.42 | 100.00 | 87.10 | 100.00 | 100.00 | 100.00 |
| AXI4-Lite VHDL | 95.87 | 98.68 | 83.87 | 100.00 | 100.00 | 96.77 |
| Wishbone SV | 97.86 | 100.00 | 90.32 | 98.95 | 100.00 | 100.00 |
| Wishbone VHDL | 96.18 | 98.08 | 86.84 | 100.00 | 100.00 | 96.00 |

(VHDL condition scores are low because of the generic range checks; they are waived per run.)

Bench bugs found on the way, fixed: a reset between the bus completion and `mem_rvalid` was
counted both as a bus transfer and as aborted (`n_aborted_bus` now counts only requests whose
bus transfer had not completed); the SV AHB monitor and the VHDL `mst_if_stim` flagged
HTRANS / `mem_gnt` at the first reset edge, where a registered output is legally still active
(the checks one edge later stay).

## System test through bus_matrix (`--sys`)

```bash
python3 verify_mst_if.py --sys                      # 4 protocols x 4 language combinations x VCS / Xcelium
python3 verify_mst_if.py --sys --proto axi4l --lang sv --rtl broken.sv   # negative check
```

The spec's system test (`.agents/IP_SPEC_mem_bus.md`, verification plan), in `sys/`:

```
BFM M0 ─ mem_* ─► claude_<proto>_mst_if ─┐                    ┌─ S0 claude_<proto>_mem_if ─► claude_mem_model  boot ROM region, 64 KiB, preloaded (backdoor)
                                         ├─► bus_matrix_<proto> ┼─ S1 ...                    ─► claude_mem_model  SRAM 0x2000_0000, 128 KiB
BFM M1 ─ mem_* ─► claude_<proto>_mst_if ─┘  default config     ├─ S2 ...                    ─► claude_mem_model  0x4000_0000, upper half an error range
                                                                └─ S3 ...                    ─► claude_mem_model  0x6000_0000, 64 KiB window
```

`tb_sys_<proto>.sv` only wires the units (every one at its default parameters, so the
adapters and the bus_matrix may each be SV or VHDL; signals the bus_matrix does not carry,
PPROT / HPROT / HNONSEC / AxPROT, stay open and Wishbone RTY_I is tied low);
`sys_tests.sv` holds the two BFMs, the reference memory and the tests:
`test_rw_lanes` per master (sizes, lanes, every strobe pattern, SRAM first / last word,
checked through the bus and the model backdoor), `test_both_sram` (both masters on the SRAM at
once; M0 owns even words, M1 odd words, so the reference stays exact), `test_both_split`
(each master on another slave at the same time), `test_errors` (unmapped addresses = bus_matrix
decode errors, and the S2 error range, reach `mem_err` on the right master only; the next
transfer is OKAY), and `test_random` (1500 transfers per master across all four slaves, random
sizes, lanes, sparse strobes, 5 % error addresses, random memory delays and idle cycles), with
a size x lane x master x slave coverage report in which every bin (and sparse writes per
master and slave) must be hit. The bench also counts the cycles both masters wait on one
slave and on two slaves; both must be non-zero.

Results (csun.edu, 2026-11-28): **32/32 PASS** — APB, AHB, AXI4-Lite, Wishbone x (adapters
SV / VHDL x bus_matrix SV / VHDL) x VCS / Xcelium; about 2000 transfers per master, every
coverage bin hit, 3000–6500 cycles of same-slave contention per run. Negative check: the
AXI4-Lite adapter with the error taken from RRESP[0] and the APB adapter with PSLVERR
dropped both FAIL in every run (bus_matrix decode errors lost).

Standard host, 2026-11-30 (`--sim local --sys`): **40/40 PASS** — xsim 16 and ModelSim 16
(every protocol x adapters SV / VHDL x bus_matrix SV / VHDL), Icarus 4 and Verilator 4 (SV
adapters + SV bus_matrix; no VHDL). Verilator builds it with `--output-split-cfuncs 0
--output-split 0` (its fork code does not compile otherwise). `--sys` uses the `--sim` selection; without `--sim` it runs
every system-test simulator in PATH. For xsim every `fork` branch in `sys_tests.sv` is a
named block (xsim 2023.2 crashed its kernel on unnamed branches); that bench edit came after
the csun.edu run above.

Re-run with the named fork blocks (csun.edu, 2026-12-05, `--sys --jobs 2`): **32/32 PASS** —
VCS 16 and Xcelium 16 (every protocol x adapters SV / VHDL x bus_matrix SV / VHDL); Icarus,
Verilator, xsim and ModelSim SKIPPED (not on csun.edu).

## UVM (`--uvm`, 2026-11-30)

`mst_if/uvm/` with the shared `mem_*` initiator agent of `tasks/uvm/` (`claude_uvm_mem_pkg`);
runner `tools/uvm_common.py`, also run by `verify_mst_if.py --uvm`. One bench per protocol,
`tb_mst_if_uvm_<proto>.sv`: agent -> DUT (SV or VHDL) -> signed-off `claude_<proto>_mem_if`
-> `claude_mem_model` (delays, error range and backdoor from the tests through
`claude_uvm_ctl_if`). Environment and tests: `mst_if_uvm_pkg.sv`.

- Agent: requests held from 3 ns after the edge until the grant (rule 1), one outstanding
  (rule 2); its monitor checks the DUT's target rules (response only for an accepted
  request, no X on `mem_err` / enabled read lanes, `mem_gnt` low in reset) and the stimulus
  (rule 9).
- Scoreboard: reference memory indexed like the model; predicts every `mem_err` (error
  range; rule 8 for AHB without `HWSTRB`) and the enabled read lanes. At the end of every
  test the whole model is compared with the reference through the backdoor (catches an
  address bit flipped for reads and writes alike), and the model's rule-violation count
  (the slave adapter as an initiator) must be 0.
- Coverage: direction x size (1 / 2 / 4 / 8 bytes, sparse) x response; the random test
  requires every reachable bin.
- Tests: `mst_rw_test` (every size and lane), `mst_random_test`, `mst_error_test`,
  `mst_stall_test` (grant / response delays up to 12), `mst_b2b_test`.
- Configurations: every protocol and width of the loopback runs (APB / AHB / WB 32, 16, 8;
  AXI4-Lite 32, 64) plus AHB `HAS_HWSTRB = 0`, SV and VHDL DUT.
- Mutants (`uvm_common.py --mutants`): APB PSLVERR dropped, APB PADDR bit 5 flipped, AHB
  rule-8 check removed, AXI4-Lite error from RRESP[0], Wishbone ERR_I dropped; each killed
  (the PADDR mutant only by the backdoor compare).

Results (xsim 2023.2, `--O0`): **120/120** (5 tests x 12 configurations x SV / VHDL DUT),
mutants **5/5** killed. VCS Y-2026.03-SP1 (csun.edu, 2026-12-05, `uvm_common.py --sim vcs`):
**120/120**, mutants **5/5** killed (no bench change; the runner now compiles the UVM library
first).
Bus-protocol rules on the DUT's master side are covered by formal and the loopback monitors,
not by the UVM environment.

## Formal (VC Formal, csun.edu)

```bash
python3 verify_mst_if.py --formal                       # 14 proofs, 3 at a time
python3 verify_mst_if.py --formal --proto ahb --lang vhdl --traces
```

`formal/` holds one harness per adapter (`claude_<proto>_mst_if_fv.sv`), bound into the
SV module or the VHDL entity by `claude_<proto>_mst_if_fv_bind.sv`, and the waivers
(`claude_mst_if_fv_waivers.txt`). Each harness combines:

- `claude_<proto>_fv` with `MASTER_IS_ENV=0`: the adapter's bus outputs are **asserted**
  against the protocol's master rules; the solver is a legal slave with READY / responses
  within 2 cycles (AHB: `IDLE_STALL=1`, so HREADY can also be low outside the adapter's
  data phase and stall its address phase);
- `claude_mem_fv` with `INITIATOR_IS_DUT=0`: the adapter's `mem_*` side is **asserted** as
  a target (response only for an outstanding request, grant and response bounded); the
  solver is a legal initiator (rules 1–2, plus rules 6–9 and `mem_prot` held, assumed in
  `claude_mst_xfer_fv`);
- `claude_mst_xfer_fv` (common): no bus activity without a request, exactly one bus
  transfer and one response per request, response only after the bus transfer, `mem_err`
  = the bus error, read data on the requested lanes; AHB with `HAS_HWSTRB = 0`: an
  unaligned write is answered with `mem_err` and **no** bus access;
- field checks in every cycle of the transfer: address, write, strobes (PSTRB 0 on reads),
  write data on the enabled lanes, PPROT / AxPROT = `mem_prot`; AHB HADDR / HSIZE from the
  byte enables (word-aligned full size for sparse writes), `HPROT = {0, 0, prot[0],
  ~prot[2]}`, HNONSEC, HBURST SINGLE, HMASTLOCK 0, no pipelining, HWDATA / HWSTRB in the
  data phase; AXI AW and W raised together, never a read and a write at once, BREADY /
  RREADY only while that response is expected; Wishbone CYC = STB, WE / ADR / SEL (reads
  too) / DAT_O on every attempt, a clock idle after every termination, no cycle after the
  last one; covers of the spec's zero-wait latency.
- Wishbone retries: `claude_wb_fv` has no RTY, so it is given `ACK_I | RTY_I` as its
  acknowledge (RTY is then a termination for its hold and bounded-response rules; RTY with ACK
  or ERR is assumed away). The wrapper models the retry count: a request's first attempt is
  its bus start, and it is done at ACK / ERR or at the RTY that leaves no retries, answered
  with `mem_err`. `claude_mst_xfer_fv` then proves the adapter neither gives up early nor
  answers a retried attempt, and the `mem_*` response bound ((MAX_RETRY + 1) x (bus wait + 2)
  + 2 cycles) proves it does retry. `claude_mst_xfer_fv` accepts a completion in the start
  cycle itself, since a Wishbone slave may acknowledge the first STB cycle.

Configurations (each in SV and VHDL): APB `DATA_W` 32 and 8; AHB 32 (`HAS_HWSTRB=1`,
`HAS_HNONSEC=0`), 32 with `HAS_HWSTRB=0, HAS_HNONSEC=1`, and 8; AXI4-Lite 32 and 64;
Wishbone 32 (`MAX_RETRY=4`), 32 with `MAX_RETRY=0`, and 8. An SV
bind cannot see VHDL generics, so `verify_mst_if.py` writes the configuration into
`work/formal_cfg/<job>/claude_mst_if_fv_cfg.svh` for the bind, and sets the top's
parameters with `-pvalue+` (SV) or a `-gfile` with the top's path (VHDL; `-gv` would also
override the bound checkers' generics). Reset is applied by reset simulation, so "idle in
reset" is checked in simulation only.

Waived: covers that a one-outstanding master with always-ready BREADY / RREADY cannot
reach (APB SETUP right after ACCESS, AHB pipelined phases, AXI back-pressure and
read/write overlap, Wishbone back-to-back cycles), and AHB sparse writes at `DATA_W = 8` or with `HAS_HWSTRB = 0`. Each
waiver is justified in the file.

The harness was checked against deliberately broken SV adapters (`--rtl <file>` proves a
replacement adapter; 2026-11-28). Each is caught (falsified) in every configuration where
the bug is observable:

| Broken adapter | Caught by |
|---|---|
| APB: PSTRB not zeroed on reads | `m_read_strb_zero`, `a_pstrb` |
| APB: PPROT bits swapped | `a_pprot` |
| APB: PSLVERR dropped | `a_resp_err` |
| AHB: HSIZE always full width | `a_hsize` (not at `DATA_W = 8`, where full width is a byte) |
| AHB: address phase not held while HREADY is low | `m_addr_hold`, `a_resp_after_done`, `a_resp_err`, `a_resp_rdata` |
| AHB: rule-8 check removed | `a_busy_needs_req`, `a_start_once`, `a_resp_err` (with `HAS_HWSTRB = 0`, the only configuration where it matters) |
| AXI4-Lite: WVALID dropped before WREADY | `m_w_hold`, `t_rvalid_bounded` |
| AXI4-Lite: error taken from RRESP[0] | `a_resp_err` |
| Wishbone: gives up one retry early | `a_resp_after_done`, `a_resp_err` (not with `MAX_RETRY = 0`, where there is no retry to cut) |
| Wishbone: retries forever | `t_rvalid_bounded`, `a_done_needs_start`, `a_start_once`, `a_no_cycle_after_done` |
| Wishbone: RTY treated as an error | `a_resp_after_done`, `a_resp_err` (with `MAX_RETRY = 0` that is the correct behaviour) |
| Wishbone: no idle clock before a retry | `a_gap_after_term` (not with `MAX_RETRY = 0`) |
| Wishbone: SEL zeroed on reads | `a_sel` |
| Wishbone: ERR_I dropped | `a_resp_err` |

## Lint and synthesis

- `--lint`: Verilator with `lint/verilator.flags` (`-Wall`, any warning fails) on each SV
  adapter, GHDL analysis and `--synth` on each VHDL adapter (`lint/vhdl_lint.toml`), Yosys
  synthesis of both (VHDL through the GHDL plugin), and a check that out-of-range parameters
  stop elaboration in both languages. No waivers (`lint/waivers.md`).
- `--fpga`: out-of-context synthesis of every adapter, SV and VHDL, in Vivado (xc7z010,
  Zybo-Z7) and Quartus Lite (5CSEMA4U23C6, DE0-Nano-SoC).
- SpyGlass (csun.edu, part of `--lint`): `lint/lint_rtl` on each SV adapter, from the static
  projects in `lint/spyglass/claude_<proto>_mst_if.prj` (copied into `work/` with absolute
  paths, so the tool's database stays out of the source tree). Pass/fail comes from
  `moresimple.rpt` with the usual translator noise filtered (`COM_OPT009/010`, PrjToTcl
  "Skipped option"). One waiver (`lint/waivers.md`). VHDL lint is SKIPPED on csun.edu.
- Parameter checks: where Verilator and GHDL are missing (csun.edu), VCS does them: SV
  through the elaboration `$error`, VHDL through the concurrent `assert ... severity
  failure` at time 0, after a control run with a legal `DATA_W = 32`.

## Design Compiler and PrimeTime (csun.edu)

```bash
python3 verify_mst_if.py --dc --sta                 # 24 netlists, 36 STA runs
python3 verify_mst_if.py --dc --sta --pdk saed32
```

Scripts: `IP/common/synthesis/mst_if/designcompiler/synth.tcl` and
`IP/common/synthesis/mst_if/primetime/sta.tcl`; outputs in `work/dc/<pdk>/` and
`work/sta/<target>/` (netlists, SDF, SDC, reports, logs). Every adapter, SV and VHDL, at its
RTL defaults, on SAED90, SAED32, SAED14 (each EDK's single worst-case corner) and SKY130
(synthesized at ss_100C_1v60, STA at ss, tt and ff; libraries from the shared
`IP/common/synthesis/designcompiler/build_sky130_libs.py` cache). One `dc_shell` / `pt_shell`
per PDK or corner, `--jobs` at a time.

Constraints as bus_matrix and sram: 100 MHz, 3.0 ns (30 %) input and output delay on every
port, clock and synchronous reset ideal (`-no_propagate`), max fan-out 16, `compile_ultra
-no_autoungroup` then an incremental compile. PrimeTime re-applies DC's `.sdc` (written before
the synthesis-only settings below).

- **Design Compiler PASS:** netlist written, timing met, no design-rule violators (max
  transition / capacitance / fan-out; `max_leakage_power` is compile_ultra's unreachable 0
  target and is ignored), no latches, and **no combinational path from a data input to an
  output** (`get_timing_paths -from inputs -to outputs` is empty), which proves the spec's
  "every protocol output comes from a flop".
- **DFT:** after the compile, a pre-scan `dft_drc` (clock as the scan clock; no
  `test_mode_i` / `scan_en_i`, see `IP_SPEC_mem_bus.md` "DFT"; the synchronous reset is data)
  writes `reports/<name>_dft_drc.rpt`. PASS needs 0 violations and every flop a valid scan
  cell. No scan is inserted (SoC level). 2026-11-28: 0 violations, all flops scan-ready, all
  32 netlists.
- **PrimeTime PASS:** setup and hold met, `report_constraint -all_violators` empty, and no
  `check_timing` warning.

Three things had to be right for DC and PT to agree (2026-11-28):

1. `set_ideal_network -no_propagate` on clock and reset. Without it the ideal attribute
   propagates through logic, so the payload registers' load enable (derived from the
   synchronous reset, fan-out ~36) was ideal, DC never buffered it, and PT reported
   `max_capacitance`.
2. SAED wire-load model fixed (top mode, chosen from the cell area after the first compile,
   as the sram) and written to `netlists/<name>.wlm` for PT.
3. SAED32 only: its input pins have a capacitance range (e.g. 0.349 / 0.522 fF); DC sizes
   with the nominal value, PT checks the top of the range (about 1.5x). DC therefore compiles
   with `set_max_capacitance 5.0` (8 fF smallest pin limit / 1.5), set **after**
   `write_sdc`, so PT signs off against the library's own limits. About +5 % area.

Results (2026-11-28): worst setup slack SAED90 +0.000 ns (meets 100 MHz with no margin, as
the sram on SAED90), SAED32 +6.27, SAED14 +1.27, SKY130 ss +2.77 / tt +4.82 / ff +5.60; worst
hold +0.16 ns (SAED14). Cell area (SV, library units: um^2 for SAED32/14 and SKY130):
APB 4382 / 1139 / 168 / 3302, AHB 4596 / 1173 / 171 / 3364, AXI4-Lite 5989 / 1544 / 226 /
4479 (SAED90 / SAED32 / SAED14 / SKY130); 111 flops (APB, AHB), 148 (AXI4-Lite).

## Gate-level simulation (csun.edu)

```bash
python3 verify_mst_if.py --gls                 # 24 runs: 4 PDKs x 3 adapters x netlist from SV / VHDL
python3 verify_mst_if.py --gls --no-sdf        # the same at zero delay (function only)
```

The loopback bench (`tb_claude_<proto>_mst_if.sv`, `+define+MST_POSTSYN`) with Design
Compiler's netlist as the DUT (run `--dc` first), DC's SDF annotated on `u_dut`, and the PDK's
cell models (SAED90 through `pdk_cell_models.py`, which corrects the SSR flip-flops; SKY130's
`primitives.v` with `default_nettype wire`), as the sram's gate-level runs. The slave adapter
and the memory model stay RTL. `+notimingcheck` (timing checks are PrimeTime's job), flops start
at 0 (`+vcs+initreg+0`). The netlists are fixed at the RTL defaults, so `DATA_W = 32` only and
AHB with `HAS_HWSTRB = 1, HAS_HNONSEC = 0`. All tests run (1156 requests per run, both passes).
Outputs in `work/gls[_nosdf]/<pdk>/<proto>_<lang>/`.

Two bench changes made the gate-level runs meaningful (2026-11-28; RTL results unchanged):

- **Drive point.** The BFM, reset and test checkpoints now act at `drv`, `IN_DELAY` (0.3 x
  period = 3 ns) after the rising edge: the input delay the netlists are synthesized and timed
  with. Driving at the falling edge (5 ns) cut 2 ns from every input path, and exactly the
  netlists with less slack than that failed with SDF (all SAED90, SAED14 AHB from VHDL) while
  passing at zero delay. This also shows the SDF runs are timing-sensitive.
- **Reset checks.** "Idle in reset" checks use `rst_prev_q` (reset low at the previous edge,
  initialized to 0): a synchronous reset defines the registered outputs from the second edge
  of a reset on. The old flag had no initial value, so the power-up edge was skipped only by
  accident (X at RTL); a netlist that drives PSEL from a flop's QN shows PSEL = 1 there.
