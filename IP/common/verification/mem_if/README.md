# Verification of the memory-bus adapters (`claude_<proto>_mem_if`)

The adapters (`IP/common/design/rtl/{verilog,vhdl}/claude_<proto>_mem_if.*`)
connect an APB4, AHB-Lite, AXI4-Lite or Wishbone B4 slave port to the Claude
memory bus. The bus itself is specified in
[`.agents/IP_SPEC_mem_bus.md`](../../../../.agents/IP_SPEC_mem_bus.md). Because the
adapters are shared, they are verified here, once, independently of any IP
that uses them.

```
mem_if/
├── tb/                          simulation (SV testbenches; VHDL DUT via mixed-language)
│   ├── tb_claude_<proto>_mem_if.sv   one testbench per protocol
│   ├── mem_if_tests.sv          protocol-neutral tests (`include'd by every testbench)
│   ├── claude_mem_tb_target.sv  memory model: random stalls, error region, protocol checks
│   └── claude_mem_if_elab.sv    all adapters at DATA_W 8/16/64 + AHB lane self-check
├── uvm/                         UVM: mem_if_uvm_pkg.sv (env, scoreboard, tests), tb_mem_if_uvm_<proto>.sv
├── lint/                        Verilator flags + waiver file, waivers.md
├── formal/                      VC Formal harnesses, bound into each adapter
│   ├── claude_<proto>_mem_if_fv.sv       bus checker + memory-bus checker + end-to-end checker
│   ├── claude_<proto>_mem_if_fv_bind.sv  bind-only module (works for SV and VHDL tops)
│   └── claude_mem_if_fv_waivers.txt      waivers (none)
├── results.log                  last run of verify_mem_if.py
└── work/                        tool output (git-ignored)
```

## Running

```bash
source IP/system/timer/setup.sh        # any IP's setup.sh sets IP_COMMON_PATH
cd $IP_COMMON_PATH/verification/tools
python3 verify_mem_if.py --sim local --lint --fpga --uvm   # standard host: everything there
python3 verify_mem_if.py --sim all --formal --lint   # csun.edu (VCS, Xcelium, VC Formal, SpyGlass)
python3 verify_mem_if.py --sim vcs --uvm             # csun.edu: UVM on VCS
python3 verify_mem_if.py --sim vcs --proto ahb --lang vhdl
python3 verify_mem_if.py --formal --proto axi4l --max-time 2H --traces
python3 verify_mem_if.py --clean
```

All shared components at once, with the flows this host requires and a stale-result guard:
`python3 IP/common/verification/tools/regression_common.py` (report in
`IP/common/verification/regression/`; `--collect` only reads the results).

Simulators: Icarus and Verilator (SV adapter), xsim and ModelSim (SV and VHDL adapter,
mixed language), VCS and Xcelium on csun.edu — one SV testbench per protocol. Lint:
Verilator `-Wall`, GHDL analysis + synthesis and Yosys (SV with its own reader, VHDL
through the GHDL plugin) on the standard hosts, SpyGlass on csun.edu (`lint/waivers.md`).
Formal: VC Formal (csun.edu), using the shared `claude_vcf.py` driver. A tool that is not
in PATH is reported SKIPPED.

## csun.edu (2026-12-05)

`verify_mem_if.py --sim all --formal --lint`: **32/32 PASS** (16 standard-host tools SKIPPED).
Re-verification of the 2026-11-27 / 2026-11-30 Icarus / Yosys edits to
`claude_ahb_mem_if.sv` and `claude_axi4l_mem_if.sv`, with the 2026-11-30 bench changes.

| Flow | Result |
|---|---|
| SpyGlass lint / lint_rtl, each SV adapter | 4/4 (0 findings) |
| VCS: 4 benches + `claude_mem_if_elab`, SV and VHDL adapter | 10/10 |
| Xcelium: the same | 10/10 |
| VC Formal Y-2026.03-SP1, SV and VHDL adapter (asserts proven / covers hit) | 8/8: APB 13/13, 14/14; AHB 14/14, 19/19; AXI4-Lite 29/29, 18/18; WB 14/14, 14/14 |

The sram regression, whose AHB and AXI4-Lite tops instantiate both edited adapters, passed the
same day: **2749/2749** (sim 960, UVM 1440, mutants 9, formal 26, lint, firmware 150, coverage
163; `IP/system/sram/verification/regression/report.md`). sram Design Compiler on every bus
(`run_vendor_synth.py --dc`): SAED32 / SAED14 / SKY130 PASS, SAED90 the accepted 100 MHz miss
(`synthesis/known_issues.md`), as before the edits.

## Standard host (2026-11-30)

`verify_mem_if.py --sim local --lint --fpga --uvm`: **187/187 PASS** (SpyGlass SKIPPED).

| Flow | Result |
|---|---|
| Icarus, Verilator: 4 benches + `claude_mem_if_elab`, SV adapter | 5/5, 5/5 |
| xsim, ModelSim: the same, SV and VHDL adapter | 10/10, 10/10 |
| Verilator `-Wall` (one waiver), GHDL analysis + synthesis | 4/4, 4/4 |
| Yosys SV (own reader), Yosys + GHDL (VHDL) | 4/4, 4/4 |
| Vivado (xc7z010), Quartus (5CSEMA4U23C6), SV and VHDL | 8/8, 8/8 |
| UVM (xsim), 5 tests x 12 configurations x SV / VHDL adapter | 120/120 |
| UVM mutants (each killed) | 5/5 |

Bench changes for these simulators, none visible to VCS / Xcelium: the shared
`tasks_ahb.sv` / `tasks_axi4l.sv` drive 1 ns after the edge on Verilator only
(`` `CLAUDE_BFM_DRV ``; Verilator makes a nonblocking drive from a resumed task visible
to the same edge); `claude_mem_tb_target.sv` seeds `$urandom` through a variable on Icarus
and not at all on xsim (neither accepts a parameter seed).

## UVM (`--uvm`)

`mem_if/uvm/` with the shared **bus master agent** `tasks/uvm/claude_uvm_bus_pkg.sv` (ported
from the sram IP's agent: APB4; AHB-Lite with INCR / WRAP bursts, BUSY and HSIZE lanes;
AXI4-Lite with up to four transfers in flight per direction and random BREADY / RREADY;
Wishbone classic with stray STB / ADR / WE outside a cycle). Bench
`tb_mem_if_uvm_<proto>.sv`: agent -> adapter (SV or VHDL) -> `claude_mem_model` (1024
words, out-of-range = error, error window, delays and backdoor from the tests).

- Scoreboard: byte-lane reference memory; every beat's response predicted (out of range,
  error window), errored writes dropped, reads compared on the beat's lanes; at the end the
  whole model compared through the backdoor, and the model's count of `mem_*` rule
  violations by the adapter must be 0.
- Coverage gate in the random test: direction x size x response (sub-word reads on AHB
  only), AHB burst beats.
- Tests: `memif_rw_test`, `memif_random_test`, `memif_error_test`, `memif_stall_test`,
  `memif_b2b_test`; configurations APB / WB 32-16-8, AHB 32-16-8-64, AXI4-Lite 32-64.
- Mutants: APB PSLVERR dropped, AHB HWSTRB ignored, AHB address bit 6 flipped, AXI4-Lite
  WSTRB ignored, Wishbone ERR_O dropped — each killed.

VCS Y-2026.03-SP1 (csun.edu, 2026-12-05, `uvm_common.py --sim vcs`): **120/120**, mutants
**5/5** killed (no bench change; the runner now compiles the UVM library first).

## What the simulation checks

Each testbench runs the shared tests twice: once against a memory that grants
at once and answers in the next cycle, and once with random grant delays
(0–3) and response delays (0–4 extra cycles).

| Test | Checks |
|---|---|
| `test_basic_rw` | words at both ends and the middle of the storage |
| `test_strobe` | partial writes merge (strobes 0001, 0100, 1010, 0000) |
| `test_sweep` | 64 consecutive words |
| `test_raw` | read directly after a write to the same word |
| `test_error` | error region gives the bus error response on writes and reads; the write is dropped; the next transfer is OKAY |
| `test_ahb_sized` (AHB) | byte and halfword transfers: byte enables from HSIZE/HADDR, ANDed with HWSTRB |
| `test_ahb_burst` (AHB) | pipelined INCR4 bursts with SEQ beats, with and without a BUSY cycle; a burst into the error region |
| `test_axi_concurrent` (AXI4-Lite) | a write and a read issued in the same cycle both complete correctly |
| `check_accounting` | memory requests == bus transfers; no memory-bus protocol violation seen by the model; the slow half really stalled |

The memory model drives `mem_rdata`/`mem_err` to X outside the response
cycle, so an adapter that samples them at the wrong time shows up as X.

## What formal proves

For each adapter, in SV and in VHDL, with the solver acting as any legal bus
master and any legal memory (grant and response each within 2 cycles):

- the adapter obeys its bus protocol as a slave (`claude_<proto>_fv`;
  AHB with bursts, BUSY and every legal HSIZE allowed);
- it obeys the memory-bus initiator rules (`claude_mem_fv`): request held
  until granted, one request at a time;
- every bus transfer becomes exactly one memory request carrying the same
  kind, address, byte enables and write data, and the bus response carries
  the memory's read data and error flag (`claude_mem_xfer_fv`; AXI checks
  writes and reads separately because B and R can complete together).

All assertions must be proven and non-vacuous and all covers covered.
