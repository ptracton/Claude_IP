# fifo_sync_<proto> synthesis — known issues and decisions (Step 10)

Flow: `run_vendor_synth.py` (Design Compiler, gate level, FPGA) and `run_primetime_sta.py`
(PrimeTime), on the shared back ends of `IP/common/verification/tools/verify_comp.py`, with
this IP's own `designcompiler/synth.tcl` and `primetime/sta.tcl`. Netlist matrix: spec
decision D-F12 (`base`, `opts`, `push`, `sram` x 4 buses x SV / VHDL).

## Clock gating: test-enable hookup (2026-12-08)

The FIFO is the first IP built with the clock-gating rule of `.agents/synthesis.md` (level 1:
`set_clock_gating_style -sequential_cell latch -minimum_bitwidth 4 -control_point before
-control_signal scan_enable`, `compile_ultra -gate_clock`).

- **Symptom.** Without scan insertion, `compile_ultra -gate_clock` leaves the test-enable port
  (`TE`) of every gate (`SNPS_CLOCK_GATE_*` wrapper inside the submodules) tied to a constant.
  `dft_drc` reports TEST-130 "test pin of clock gating cell is unconnected" (23 on
  `fifo_sync_apb`). The `ScanEnable` signal defined before compile is connected only by
  `insert_dft`, and IP-level netlists stay non-scan.
- **Fix.** After compile, `synth.tcl` (`hookup_clock_gate_te`) places one two-input OR at
  the top (`u_cg_te_or`, inputs `scan_en_i` and `test_mode_i`). It frees each `TE` pin from
  its constant and connects all of them with `connect_pin`, which creates the ports down the
  hierarchy. So `TE = scan_en_i | test_mode_i`, as the DFT rule (`Claude_IP.md`) and
  `IP_SPEC_sideband.md` require. OR cell per library: `OR2X1` (SAED90), `OR2X1_RVT` (SAED32),
  `SAEDRVT14_OR2_1` (SAED14), `sky130_fd_sc_hd__or2_1` (SKY130). `scan_en_i` has no net after
  compile (no RTL reads it); the script creates one.
- **STA.** The `.sdc` holds both test ports at 0 (`set_case_analysis`), so `TE` = 0 and the
  gates are timed in functional mode (PrimeTime clock-gating setup / hold checks).

## dft_drc: clock-gate latches constant in test mode (TEST-505, accepted)

With `test_mode_i` defined `Constant 1`, `TE` is 1 and each gate's latch is constant 1:
`dft_drc` reports one TEST-505 "cell is constant 1" per gate and counts the latch as a
sequential cell with a violation. This is the purpose of the rule: gates held open in test mode,
so every flop clocks during shift and capture. The gate in `synthesis.md` ("no latches outside
clock gates") allows it. The shared judge (`verify_mst_if.judge_dft_drc`) does not count
TEST-505 when every cell listed for it is a clock-gate latch (`clk_gate_<register>/latch`)
and reports them apart, e.g. `dft_drc 0 violations, 623/623 scan-ready (23 clock-gate
latches held open in test mode, TEST-505)`. Any other violation still fails.

## dft_drc: unconnected submodule inputs (TEST-332, fixed)

Submodule input ports that nothing inside reads (unused regfile address bits, the core's DFT
inputs, `claude_fifo_sync`'s `ecc_inj` with ECC off) are left unconnected by compile.
`dft_drc` reports them as TEST-332 topology violations (assumed X). `synth.tcl` removes them
with `remove_unconnected_ports -blast_buses` on the hierarchical cells after compile. The
top-level ports are unchanged, so the gate-level bench connects as before.

## Input-to-output paths (allow-list)

The DC gate fails on any combinational path from a data input to an output that is not on
the allow-list (`IN2OUT_OK` in `run_vendor_synth.py`, report `<name>_in2out.rpt`). Only the
APB tops have such paths: `PSEL`, `PENABLE`, `PWRITE` and `PADDR` reach `PSLVERR` (13 pairs).
Each is a chain of documented paths: the `claude_apb_if_err` request decode (zero-wait APB,
`verify_if_err.py`), the register file's address check (`rd_bad` / `wr_bad`,
`claude_std_regs`), and the bridge's error response. `PRDATA` and all side-band and native
outputs come from flops (README "Boundary timing"). AHB, AXI4-Lite and Wishbone have none.
These paths meet timing within the 20 % of the period the 40 % I/O budgets leave.

## SAED90 misses 100 MHz (accepted, user decision 2026-12-09)

First full DC run (2026-12-09): 28 of the 32 SAED90 netlists violate setup at 100 MHz. SAED32,
SAED14 and SKY130 meet timing on every netlist. Numbers below: the re-run with feedthrough
buffering (same day), DC WNS over the four buses and SV / VHDL; PrimeTime agrees in sign.

| Configuration | DC WNS (ns) | Worst path |
|---------------|-------------|------------|
| `base` | -0.05 to -1.07 (APB, WB; AHB and AXI4-Lite meet) | APB `PADDR` -> `PSLVERR` (allowed input-to-output path); WB `ADR_I` -> `almost_empty_q` |
| `opts` | -35.8 to -52.9 | bus write data -> flop storage `mem_q` (ECC encode) |
| `push` | -31.1 to -49.3 | read pointer -> output register `ram_q` (ECC decode, 64 entries); WB: `ADR_I` -> regfile `uncorr_q` |
| `sram` | -3.3 to -3.8 | SRAM macro read data -> ECC decode register `dec_q` |

- **`base`.** The 40 % I/O budgets leave 2 ns (minus 0.2 ns clock latency) for the APB
  input-to-output path, and an address decode plus `PSLVERR` takes about 2.8 ns in SAED90 (first run).
  Two extra timing-driven incremental compiles (the `claude_std_regs` fix,
  `dc_timing_passes`) still gave -0.71 ns, so they are not used.
- **ECC configurations.** Same cause as `claude_fifo_sync`
  (`IP/common/synthesis/comp/known_issues.md`): the wire-load model chosen from the
  area, and the encode and decode trees.
- **Decision.** Accepted, as the timer (2026-10-03), the sram (2026-11-25) and
  `claude_fifo_sync` (2026-12-06).
  - `run_vendor_synth.py` lists it in `known_failures`: SAED90, flows dc / sta / gls,
    every netlist.
  - The result lines read `KNOWN:`.
  - Only a setup failure (and a gate-level SDF failure caused by it) is accepted. DRV,
    latches, hold, dft_drc or any other reason still fails.
- **Gate level (analysed and fixed 2026-12-10).** With SDF, all 32 SAED90 netlists failed
  from reset, including the 4 `base` netlists that meet timing (zero delay passed). Two
  causes, neither in the RTL:
  1. SAED90's wire-load model gives the gated clock nets (clock-gate AND output -> flop
     `CLK`) up to 166 ns of INTERCONNECT delay and the post-compile test-enable net
     (`u_cg_te_or` -> each gate's `TE`, unbuffered) 137 ns. VCS swallowed the 5 ns clock
     pulses, so gated flops (e.g. the AHB bridge's `dphase_addr_q`) never clocked and kept
     their random power-up value; `TE` was X through reset. STA treats the first as ideal
     clock and the second as a constant (case analysis), so it never sees them. SAED32 /
     SAED14 / SKY130: 0.00-0.01 ns. Fix (user, extends "GLS clock = STA clock"):
     `verify_comp.sdf_ideal_clock_gates` also zeroes those INTERCONNECT entries.
  2. The benches sampled outputs at the falling edge (5 ns); the SDC lets them settle until
     6 ns (`set_output_delay` 4 ns). `fifo_sync_ahb` SAED90: `HRESP` from the registered
     address through the decode settled at 5.4 ns, so the monitor saw half an ERROR
     response. Fix: sample event `smp_ev` 6 ns after the rising edge
     (`verification/testbench/fifo_tb_common.svh`), in all four bus benches and
     `test_sideband.sv`.
  With both, `fifo_sync_ahb` (SV and VHDL netlists) on SAED90 passes with SDF.

**Checked 2026-12-19 (timer first-edge X lock, `IP/system/timer/synthesis/known_issues.md`):**
the benches' first clock edge at 5 ns can capture X before an SDF netlist settles, and SAED90's
X-pessimistic MUX21X1 model can then hold it through reset. That made the timer's SAED90 gate
level fail while STA met. Here every SAED90 gate-level KNOWN netlist also misses STA (setup
-3.56 to -49.31 ns), so the acceptance stands. A diagnostic run (scratch copy of
`tb_fifo_sync_apb.sv` with the first edge at 35 ns, not a record) of `fifo_sync_apb_push` /
`_opts` / `_sram` on SAED90: all three still fail, now all the same way (`STATUS` reads 0, not 5,
during the reset checks). `_push`'s recorded "an output is X ... at 41000" is the first-edge
artefact; the timing failure behind it is real.

## SKY130 input-port fanout through the bus bridge (fixed, 2026-12-09)

First run: `fifo_sync_apb` on SKY130 failed with 9 `max_fanout` violators on `PWDATA[3..13]`
(fanout 17 to 22, limit 16), after both design-rule passes.

- **Cause.** The bridge passes the write data straight through
  (`assign wr_data = PWDATA`). The net's loads are in the regfile and the core, and DC
  does not split a net that runs through a feedthrough.
- **Fix.** `set_fix_multiple_port_nets -feedthroughs [get_designs *]` before compile:
  DC buffers the feedthroughs, and the design-rule fix then splits the nets.
  - Trial: `fifo_sync_apb` SKY130 PASS, 0 violators.
  - Applies to every PDK, so the whole matrix was synthesized again.

## Gate level: test mode is not functional in the netlist (2026-12-09)

First gate-level run (SAED32, `fifo_sync_apb`): the bench's `clear_soft` test failed at "CLEAR /
SOFT_RST in test mode: fifo_empty: got 1, expected 0". The RTL passes the same check.

- **Cause.** The clock-gating rule ties every gate's test enable to `scan_en_i | test_mode_i`
  (`.agents/synthesis.md`). In test mode the gated flops are clocked every cycle. DC replaced
  their hold (enable) multiplexer with the gate, so each flop loads its next-state input, which
  was optimized on the assumption that the enable is active. The `!test_mode_i` mask of CLEAR /
  SOFT_RST sits in the enable, so a blocked CLEAR still flushes.
- **Not a design bug.** In the netlist, test mode is a scan / ATPG mode: scan insertion and
  ATPG run on the SoC, which see the gates open by design.
- **Bench change.** The two test-mode blocks (`test_clear_soft` and `idle_o` in test mode,
  `tests/test_fifo_ops.sv`, `tests/test_sideband.sv`) are under `` `ifndef CLAUDE_POSTSYN ``.
  The RTL benches still check DFT rule 2. Re-run: `fifo_sync_apb` SAED32 gate level PASS.
- **Other IPs.** This applies to every IP that uses DC clock gating with this test-enable
  rule and runs a test-mode check at gate level.

## Gate level with SDF: three timing causes (2026-12-09)

First full gate-level run with SDF: 53/128 (SAED90 counted as `KNOWN:`). Zero-delay runs of
the same netlists passed, so the logic was right. Wrong bits appeared on specific registers
(missing read error responses, lost data bits), consistently.

1. **SAED32 cell model bug (fixed, `IP/common/verification/tools/pdk_cell_models.py`).**
   - Every CLK -> Q / QN path of `DFFSSRX1_RVT` / `DFFSSRX2_RVT` is conditional, and no
     condition covers `RSTB` = 0 with `SETB` = 0.
   - DC uses exactly that case (`D` = 0, `SETB` = 0, `RSTB` = next value) for synchronous
     clears and loads. A falling Q then has zero delay, and the SDF CLK -> Q delay never
     applies to it.
   - Waveform: `rd_wait_q_reg` (`rd_en`) fell at the clock edge itself; the regfile's
     `rd_err` flop, behind a clock gate, captured the new value.
   - The corrected copy adds the missing paths with the model's own delays. `fifo_sync_ahb`
     SAED32 then passed.
2. **Clock-gate skew that STA does not model (user decision: GLS clock = STA clock).**
   - The gate's AND cell (`clk_gate_*/main_gate`) delays each gated branch by 0.1 to 0.3 ns.
     STA signs off with an ideal clock (pre-CTS), but SDF simulation sees the skew, and
     short paths from ungated flops race the gated flops.
   - Diagnostic PrimeTime with propagated clocks on `fifo_sync_ahb_opts` SAED32: 24 hold
     violators, -0.07 ns. Clock-tree synthesis balances these branches at the SoC.
   - `verify_comp.run_gls` simulates the clock STA assumed: a copy of the SDF with the gate
     AND cells' delays set to 0 (`sdf_ideal_clock_gates`). Every other cell keeps its delay.
   - `fifo_sync_ahb_opts` passes on SAED32, SAED14 and SKY130.
3. **SKY130 SRAM read delay not from the SDF (fixed, `IP/common/verification/tools/pdk_sram_models.py`).**
   - Second full run (after 1 and 2): 126/128. Failures: `fifo_sync_ahb_sram_vhdl` and
     `fifo_sync_axi4l_sram_vhdl` on SKY130 (`STATUS` / `IRQ_STATUS` / `ECC_CNT` read X).
   - Waveform: the macro (`sky130_sram_1kbyte_1rw1r_8x1024_8`, 5 lanes) returned the
     written data, but `unc_q` (decoder flag, `v1_q & dec_double`) sampled X. Its D input
     settled about 0.1 ns after the clock edge, and the X then reached the sticky ECC flags.
   - The OpenRAM model drives `dout1` a fixed `DELAY` after the falling clock edge. The
     gate-level copy used 0.6 ns, but the model has no `specify` block, so the SDF's
     per-instance `IOPATH (negedge clk1) dout1[i]` (0.38-0.44 ns, the liberty's
     `falling_edge` arc) never applied.
   - DC's path macro -> ECC decode -> `dec_q` has 0.01 ns slack at ss_100C_1v60 (PT: no
     violator). 0.6 ns instead of the SDF value was enough to fail; the SV netlists of the
     same configuration have a little more slack and passed.
   - The gate-level copy now sets `DELAY` to 0 and adds `specify` paths
     `(negedge clkN *> (doutN : 1'b0))` with 0.6 ns as the default, so the SDF value
     applies: the delay STA uses. SKY130 `sram` 8/8 then passed.

## Run time: one dc_shell per PDK

All 32 netlists of a PDK run in one `dc_shell` (about 2.7 min per netlist on SAED32, about
90 min in all). The shared 1-hour limit (`verify_mst_if.DC_TIMEOUT_S`) killed the first run.
`run_vendor_synth.py` raises it to 6 hours for this IP.

## `push`: MEM_STYLE 1 is flops in DC

`MEM_STYLE` 1 (inferred RAM) maps to RAM blocks on FPGA. Design Compiler has no RAM compiler,
so the 64-entry x 39-bit store becomes flops (about 2,900 flops on SAED32, gated by the
clock gates). This is expected: an ASIC uses `MEM_STYLE` 2 (the `sram` configuration, vendor
macros) for anything but small FIFOs.

## SRAM configuration

`sram` (`MEM_STYLE` 2, `DEPTH` 256, `ECC_EN` 1) instantiates the PDK's SRAM macros through the
sram IP's `sram_macro_dp` dispatcher (`TECH` set per PDK by `verify_comp.dc_flow`). As in the
sram IP (`IP/system/sram/synthesis/known_issues.md`), the macros have no test model: each is
one `dft_drc` TEST-451 black box, which the judge does not count when every such cell is a
macro instance. Design-rule rows on macro pins are vendor limits, left to physical design.

## SAED32 `fifo_sync_apb_opts_vhdl`: dft_drc did not run (tool failure, 2026-12-19)

The version 1.0.0 Design Compiler run (csun.edu, lane AS, 2026-12-19 16:50) reports
`FAIL: dc saed32 fifo_sync_apb_opts_vhdl ... (dft_drc report unreadable)`. The report holds
`Error: Could not run .../tmax64` and `Could not perform design rule checking. (TEST-1311)`:
DC could not start TetraMAX for `dft_drc` while the host was loaded. The netlist meets timing
(WNS +0.000 ns) and its RTL and constraints are unchanged since it passed `dft_drc` in Step 10.
The same failure hit sram `sram_axi4l` on SAED14 the next day; its re-run on a quiet host
passed. User decision 2026-12-21: record as a tool failure, no re-run (the runner rewrites
`designcompiler/results.log` on every invocation, so one netlist cannot be re-run alone).
A full `run_vendor_synth.py --dc` on a quiet host clears it.

## SKY130 ss_100C_1v60 `fifo_sync_axi4l_sram`: setup -0.000 ns (accepted, 2026-12-21)

Version 1.0.0 PrimeTime run (csun.edu, lane AS, 2026-12-19): `fifo_sync_axi4l_sram` at the
SKY130 slow corner has one setup violator with a slack that prints as -0.000 ns (below the
report's 1 ps resolution; hold +0.510 ns; 99 further violators are on SRAM macro pins, which
are not counted). TT and FF pass. User decision 2026-12-21: accepted. `run_vendor_synth.py`
lists it in `known_failures` (flow `sta`, SKY130, this netlist only), so the next PrimeTime run
reports it as KNOWN. The shared judge (`IP/common/verification/tools/verify_mst_if.py`
`judge_sta`) now treats a slack printed as -0.000 as negative; before, `float("-0.000")` was
-0.0, which compares as met, so the line read "(1 violators)" instead of "(setup, 1
violators)" and could not match the setup-only acceptance rule. No other recorded STA result
has a -0.000 slack, so the judge change keeps the file's 2026-12-08 mtime (no re-runs; user
decision 2026-12-21). `primetime/results.log` keeps the FAIL line until the next DC + STA
run (the netlists were deleted with `synthesis/work` on 2026-12-21).
