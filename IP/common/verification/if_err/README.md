# Verification of `claude_<proto>_if_err` (error-capable bus bridges)

Status (2026-12-04): benches, runner, formal harnesses, mutants and UVM written; the
standard-host flows (simulation, lint, FPGA synthesis, mutants, UVM) pass. **csun.edu flows
not run yet** (VCS / Xcelium / VCS-MX simulation, coverage, SpyGlass, VC Formal, Design
Compiler, PrimeTime, gate level, UVM on VCS): queued in
`.agents/handoff.md`, "csun.edu: DO THESE FIRST".

Spec: `.agents/IP_SPEC_if_err.md` (implementation notes 1.0.1: own bench masters, synthesis
wrappers, intended combinational paths).

## Layout

| Path | Content |
|---|---|
| `IP/common/design/rtl/{verilog,vhdl}/claude_{apb,ahb,axi4l,wb}_if_err.*` | the bridges (SV, VHDL-2008) |
| `if_err/tb/claude_regfile_model.{sv,vhd}` | regfile model: address map (RW / RO / WO / unmapped), `err_en`, sticky `reg_err`, X outside valid cycles, counters, checks on the access bus; reusable |
| `if_err/tb/tb_claude_<proto>_if_err.sv` | SV benches (RTL; gate level with `CLAUDE_POSTSYN`) |
| `if_err/tb/if_err_common.svh` | shared SV scoreboard and tests (included by the SV benches) |
| `if_err/tb/tb_claude_<proto>_if_err.vhd` | pure-VHDL benches |
| `if_err/tb/if_err_tb_pkg.vhd`, `if_err_seq.vhd` | shared VHDL scoreboard (protected type) and test sequencer |
| `if_err/synth/claude_<proto>_if_err_syn.{sv,vhd}` | pass-through wrappers for DC / PrimeTime / gate level (ports `clk` / `rst_n`) |
| `if_err/formal/claude_<proto>_if_err_fv{,_bind}.sv` | VC Formal harnesses, bound into the wrappers (SV and VHDL) |
| `if_err/formal/if_err_fv_common.svh` | shared regfile-side properties and old / new miter |
| `if_err/uvm/if_err_uvm_pkg.sv`, `if_err_uvm_ctl_if.sv`, `tb_if_err_uvm_<proto>.sv` | UVM: environment and tests on the shared bus agent (`tasks/uvm/claude_uvm_bus_pkg`), one top per protocol |
| `if_err/lint/verilator.flags` | Verilator lint flags |
| `IP/common/verification/tools/verify_if_err.py` | the runner (group description; flows in `verify_comp.py`) |

## Running

Source any IP's `setup.sh` (sets `IP_COMMON_PATH`), then:

```
python3 IP/common/verification/tools/verify_if_err.py --sim local --lint --fpga \
        --mutants --uvm                                                              # standard host
python3 IP/common/verification/tools/verify_if_err.py --sim all --coverage --lint \
        --formal --mutants --dc --sta --gls --uvm --jobs 3                           # csun.edu
python3 IP/common/verification/tools/verify_if_err.py --sim ghdl --comp ahb --set d8_a1  # one run
```

Results: `if_err/results.log`; work files in `if_err/work/` (`--clean`).

## What is checked

Components `apb`, `ahb`, `axi4l`, `wb`; sets `default` (DATA_W 32 / ADDR_W 4), `a10`, `a1`, `d8`,
`d16`, `d64`, `d8_a1`, `d64_a10`; pairs `sv-sv`, `sv-vhdl`, `vhdl-vhdl`.

- **Bench:** the bench's master drives the bus into the DUT and, on the same bus, the old
  `claude_<proto>_if`; the regfile model sits behind the DUT (the old bridge reads the same
  `rd_data`). A monitor reports each completed transfer to the scoreboard: response (OKAY /
  error) and read data against the map and `err_en` (error reads return 0, error writes change
  nothing); `wr_en` / `rd_en` counts (at most one in flight, equal when idle); the old bridge's
  outputs equal the DUT's every cycle until the first error response since reset; outputs
  never X out of reset; per protocol:
  - APB: PREADY always 1, PSLVERR only in the completing ACCESS cycle.
  - AHB: pipelined master; data-phase length OKAY write 1 / read 2, error write 2 / read 3;
    ERROR exactly HRESP = 1 with HREADY = 0, then HRESP = 1 with HREADY = 1; OKAY and
    HREADY = 1 outside a data phase; error-read data 0 in the first ERROR cycle.
  - AXI4-Lite: AW / W in either order with random skew, BREADY / RREADY back-pressure;
    BRESP / RRESP only OKAY / SLVERR, VALID held and payload stable until the handshake, no
    response without a request.
  - Wishbone: ACK_O / ERR_O never together and only inside CYC_I & STB_I.
- **Tests:** `okay_rw` (every word, every strobe pattern on the first and last word),
  `err_unmapped` / `err_ro` / `err_wo`, `err_en_off`, `b2b` (every ordered pair of OKAY /
  error write / read without idle cycles, then with back-pressure), `random` (4 seeds, random
  map, idle and back-pressure; new map every 100 transfers), `reset_mid` (reset while an error
  response is pending).
- **UVM (xsim; VCS on csun.edu), sets `default`, `a1`, `d8`, `d64_a10`, SV and VHDL DUT:**
  the shared bus master agent drives the DUT, the regfile model sits behind it, and the test
  sets the map and `err_en` through `if_err_uvm_ctl_if` (only while the bus is idle). Every
  transfer is a single full-width access with random strobes. APB, AHB and Wishbone also put
  random bits above the decoded address field (aliases of the same word). The AXI bridge holds
  AWREADY / WREADY / ARREADY high and keeps one transfer per channel (as `claude_axi4l_if`), so
  a shim in the AXI top (`p_one_xfer`) withholds AWREADY / WREADY until the B handshake and
  ARREADY until the R handshake. The agent queues up to 4 requests per direction and sees this
  as legal back-pressure, while the bridge gets one transfer per direction. Reads and writes
  still overlap. The shared agent is unchanged.
  - Scoreboard: the response follows the map and `err_en`; read data is checked against a
    shadow of the regfile (an error read returns 0; AHB error reads are not compared); bad
    writes are dropped.
  - Bus checks in each top (`p_bus_chk`, reported as UVM errors): APB PREADY = 1 with PSEL
    and PSLVERR only in ACCESS; AHB HREADY / HRESP never X and ERROR always two cycles
    (HREADY 0 then 1); AXI BRESP / RRESP only OKAY / SLVERR; Wishbone ACK_O and ERR_O never
    together and only inside CYC_I & STB_I.
  - At each check point: the model's write / read / bad counters, the sticky `reg_err`, and
    zero access-bus rule violations.
  - End of every test: the map is set all RW and every word is read back.
  - Coverage: direction × word class × `err_en`, and the previous response × this response.
    The random test must hit every bin.
  - Tests: `iferr_random_test`, `iferr_error_test`, `iferr_b2b_test`, `iferr_reset_test`
    (reset with the bus idle after errors; the reset values, counters and `reg_err` restart).
  - The spec's 11 mutants are run again as UVM mutants.
- **Formal (VC Formal, DATA_W 8 / ADDR_W 2 and 32 / 4, SV and VHDL DUT):** harness bound
  into `claude_<proto>_if_err_syn`; the solver is a legal master (the shared checker
  `formal/claude_<proto>_fv.sv`, master rules assumed, slave rules asserted) and the regfile
  (`rd_data`, `wr_err`, `rd_err` free). Properties (`if_err_fv_common.svh`): no second
  `wr_en` / `rd_en` before completion, every completed transfer had its enable (and its
  `rd_data` cycle), enables only inside a transfer, error response <=> the error input of
  that access (both directions), address / data / strobe paths, bus read data = `rd_data` of
  its valid cycle (not for AHB error reads), and the miter: every output equal to the old
  bridge's until the first error input used in a valid cycle (D-E3; also proves error inputs
  outside their valid cycles are ignored). Per protocol: APB `a_pready`, `a_pslverr`; AHB
  `a_err_w_first` / `a_err_r_first` (first ERROR cycle with no added latency, D-E2),
  `a_rd_en_timing`; AXI `a_bresp_code` / `a_rresp_code`. Covers: OKAY / error write and read,
  an error followed by an OKAY transfer.
- **Mutants (spec):** per bridge "write error ignored" and "read error ignored", plus AHB
  "ERROR in one cycle" (no HREADY = 0 cycle), AXI "RRESP from `wr_err`", Wishbone "ACK_O
  together with ERR_O": 11, each must fail VC Formal (first formal configuration) and the
  simulation (VCS; Icarus where VCS is absent).
- **Lint:** Verilator `-Wall`, GHDL analysis + synthesis, Yosys (SV and GHDL plugin) per bridge
  and set; SpyGlass on csun.edu; `DATA_W` 24 / 128 and `ADDR_W` 11 must stop elaboration.
- **Synthesis:** Vivado / Quartus out of context (DATA_W 32 / ADDR_W 10); DC on SAED90 / 32 /
  14 and SKY130 through the wrappers, with the spec's list of intended combinational paths;
  PrimeTime; gate-level simulation of the SV bench with SDF.

## Results

### csun.edu (2026-12-20 / 21, lane AT: gate-level benches start the clock at 30 ns)

`regression_common.py --comp if_err`: **777/778**. Every simulation, coverage, UVM, mutant,
lint, DC, PrimeTime and gate-level entry passes. The FAIL is VC Formal
`claude_apb_if_err_syn_default_vhdl`, "vcf did not complete (rc=-15)": the job hung in analyze
from 2026-12-20 13:48 (`vhdlan` defunct) until it was stopped on 2026-12-21. It passed on
2026-12-12 (lane X); the if_err RTL is unchanged since, so it was not re-run (user 2026-12-21:
formal re-runs only on design RTL changes). `claude_vcf.py` now has a wall-clock limit.

### csun.edu (2026-12-05 / 06, first run)

Full run `verify_if_err.py --sim all --coverage --lint --formal --mutants --dc --sta --gls
--uvm --jobs 2` (run 3, after the fixes below): **550/558 PASS**. The 8 failures were the APB
pure-VHDL bench on VCS (`reset_mid`, a race, see below). After the fix, the APB flows that use
the benches were run again (`--comp apb --sim all --coverage --mutants --gls`): **68/68 PASS**.
Skipped: standard-host tools (not installed on csun.edu), SpyGlass on the VHDL DUTs (no
VHDL-2008 mode), Vivado / Quartus.

| Flow | Result |
|---|---|
| VCS (`sv-sv` + `sv-vhdl`), VCS-MX (`vhdl-vhdl`), Xcelium (`sv-sv` + `sv-vhdl`), 4 bridges x 8 sets | 160/160 (APB 40 after the fix) |
| Code coverage (VCS / urg), per run, 4 bridges x 2 DUT languages x 8 sets | 64/64; merged per bridge and language 8/8 (95.7 to 100 %, target 90) |
| SpyGlass (SV), parameter checks | 32/32, 16/16 |
| VC Formal: 4 bridges x DATA_W 8 / ADDR_W 2 and default x SV / VHDL | 16/16 (APB 15/15 asserts proven, 9/9 covers) |
| Mutants (11): VC Formal and VCS | 11/11 killed by both |
| Design Compiler, 4 PDKs x 4 bridges x SV / VHDL | 32/32 (input-to-output paths: every one on the allow-list, 0 unexpected) |
| PrimeTime (SAED90 / 32 / 14, SKY130 ss / tt / ff) | 48/48 |
| Gate level with SDF (SV bench), 4 PDKs | 32/32 |
| UVM on VCS: 4 bridges x 4 sets x SV / VHDL DUT x 4 tests; UVM mutants | 128/128; 11/11 killed |

Coverage waivers: `coverage_waivers.txt` (8, reviewed): VHDL generic range checks, APB rows
with PENABLE but no PSEL (illegal APB), PREADY tied high. `claude_apb_if_err` has no flops:
`dft_drc` reports only D8 ("clock cannot capture data"), and the judge accepts that for a
design without sequential cells.

Fixed on the way (behaviour unchanged unless noted):
- `claude_axi4l_if_err.vhd`: the VHDL read its `out` ports `AWREADY` / `WREADY` / `ARREADY`,
  which DC's VHDL-2008 subset rejects. They are now internal signals that drive the ports.
- `if_err_common.svh` `rnd_data`: the random fill wrote a part-select that was partly out of
  range, and Xcelium left X there. It now fills a padded vector.
- APB formal: VC Formal computes the reset state with free inputs, so `$past` in cycle 0 was
  unconstrained, and the solver completed an ACCESS the bridge never saw. The fix is a
  harness-reset register `post_rst_q` with the assumption `post_rst_q |-> !PENABLE` (local
  to `claude_apb_if_err_fv.sv`; the shared `claude_apb_fv` is unchanged).
- The benches (SV and VHDL) now drive and sample at the rising edge + 3 ns (the synthesis
  IO_DELAY) instead of + 1 ns. With + 1 ns, AHB gate level failed on SAED90 and SKY130.
- APB benches drive junk PADDR / PWRITE while idle (as the AHB / AXI4-Lite benches already
  did), which covers the address and direction conditions.
- APB `reset_mid`: with + 3 ns, the reset landed exactly on the falling edge where the
  monitor samples, and VCS-MX resolved the race the other way. The ACCESS of that one
  test is now driven at + 1 ns, so the reset comes at + 3 ns. That is after PSLVERR settles
  (about 2 ns through SAED90 gates) and before the falling edge.

### Standard host (2026-12-04; re-run 2026-12-07)

2026-12-18, after the 2026-12-11 csun.edu changes (shared DC `synth.tcl`) and the 2026-12-18 `verify_comp.py` `fpga_flow` change (new optional keys, unused here): same command through `regression_common.py --comp if_err`, **530/530 PASS**, 0 skipped, 43 min. Table below unchanged.

2026-12-07, after the csun.edu edits (`claude_axi4l_if_err.vhd` internal READY signals, bench
drive at + 3 ns, APB idle junk and `reset_mid` timing, `rnd_data` padding): same command,
**530/530 PASS**, 0 skipped, 41 min, system memory peak +1.5 GB over baseline. Table below
unchanged.

2026-12-04: one run, `verify_if_err.py --sim local --lint --fpga --mutants --uvm` (sequential, 10 GB
cgroup cap, about 47 min, at least 5 GB of memory free throughout): **530/530 PASS**, 0 skipped.

| Flow | Result |
|---|---|
| Icarus, Verilator (`sv-sv`), 4 bridges x 8 sets | 32/32, 32/32 |
| GHDL, pure-VHDL bench (`vhdl-vhdl`) | 32/32 |
| xsim, ModelSim (`sv-sv` + `sv-vhdl`) | 64/64, 64/64 |
| Verilator `-Wall`, GHDL analysis + synthesis, per bridge and set | 64/64 |
| Parameter checks (`DATA_W` 24 / 128, `ADDR_W` 11) | 12/12 |
| Yosys (SV, GHDL plugin) per bridge and set; Vivado, Quartus (SV, VHDL) at DATA_W 32 / ADDR_W 10 | 80/80 |
| UVM on xsim: 4 bridges x 4 sets x SV / VHDL DUT x 4 tests | 128/128 |
| UVM mutants (the 11 spec mutants) | 11/11 killed |
| Mutants (Icarus; VC Formal on csun.edu) | 11/11 killed |

UVM coverage: the random test reaches every direction x class x `err_en` and neighbour bin
(100 %) in every configuration. While UVM was being written, two mistakes in the bench were
found and fixed before this run. The AXI bridge was overrun by the agent's queued requests;
the AXI top now has the one-transfer shim. The Wishbone "ACK_O with ERR_O" mutant survived
UVM until the slave-side bus checks were added to the tops.

Before the runner, every bench was checked by hand against three mutants of its bridge
(write error ignored, read error ignored, and per protocol: AHB one-cycle ERROR / double
write in the second ERROR cycle, AXI RRESP from `wr_err`, Wishbone ACK_O with ERR_O): all
caught.

Mutants: with the formal harness bound into the benches on xsim (see below) every mutant also
trips a harness assertion: `a_wr_resp` / `a_rd_resp` (error ignored, RRESP from `wr_err`),
`a_err_w_first` / `a_err_r_first` (AHB), `a_wr_enabled` / `a_wr_path` (AHB one-cycle ERROR,
whose write data phase ends a cycle early), `s_ack_err_excl` (Wishbone ACK with ERR).

Formal harnesses (not run: VC Formal is a csun.edu tool): parsed and elaborated with their
bind modules and protocol checkers by xsim (all four, DATA_W 8 / ADDR_W 2); and, as a
dynamic check, bound into the four SV benches on xsim (copies with `default disable iff`
spelled out per property, which xsim does not support, bench X driving off): every bench
passes with no assertion or assumption failing (DATA_W 32 / ADDR_W 4 and 8 / 1), and the
APB "write error ignored" mutant trips `a_wr_resp`.
