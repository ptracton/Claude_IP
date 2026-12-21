# Timer IP Synthesis — Known Issues

## I/O budget 30 % (looser than the synthesis.md new-IP rule of 40 %)

Since 2026-12-19 `designcompiler/synth.tcl` sets `set_input_delay` / `set_output_delay` of
30 % of the 10 ns period (`IO_DELAY` 3 ns) on every port but the clock, plus
`set_max_fanout 16` (before that it set no I/O constraints at all: see the SAED90 entry
below). `.agents/synthesis.md` asks a new IP for 40 % and a reason for anything looser.
**Reason (user decision 2026-12-19):** the timer keeps the 30 % budget of the IPs it is
used beside, bus_matrix, sram and the IP/common components (`claude_<proto>_if_err`,
`claude_std_regs`), so a SoC sees one budget on these blocks; fifo is the only IP at 40 %.

## Yosys Synthesis (all variants)

Log files:
- `yosys/work/yosys_raw_apb.log`
- `yosys/work/yosys_raw_ahb.log`
- `yosys/work/yosys_raw_axi4l.log`
- `yosys/work/yosys_raw_wb.log`
- `yosys/work/synthesis_report.log`

**No known issues.** All Yosys runs completed with 0 warnings and 0 errors.
The `check` pass reported 0 problems for all variants.

## Vivado Synthesis (Zynq-7010 xc7z010clg400-1)

Run date: 2026-03-18. Tool: Vivado 2023.2.

**No RTL warnings.** Synthesis completed cleanly. WNS = +6.162 ns at 100 MHz (timing met).

### Tcl pitfalls resolved during development (not RTL issues)

| Issue | Root cause | Resolution |
|-------|-----------|------------|
| `Invalid option value SystemVerilog` | `target_language` only accepts `Verilog` or `VHDL` | Changed to `Verilog`; SV files still read with `read_verilog -sv` |
| `Invalid option value '' for 'objects'` | `get_runs synth_1` returns empty in in-memory project | Removed `set_property` block; `-mode out_of_context` passed directly to `synth_design` |
| `Too many positional options` for `read_xdc` | Stdin (`-`) not supported in batch mode | XDC written to a temp file, then read with `read_xdc <file>` |

## Quartus Synthesis (Cyclone V SE 5CSEMA4U23C6)

Run date: 2026-03-18. Tool: Quartus Prime Lite 23.1.

**No RTL warnings.** Analysis & Synthesis completed cleanly. 191 registers inferred.

Note: ALMs are reported as `N/A` in the map report — this is expected because ALM
packing is performed by the Fitter, which was not run. Running `execute_module -tool fit`
after map would populate the ALM count. For area estimation, 191 registers is the
authoritative pre-fit figure.

### Tcl pitfalls resolved during development (not RTL issues)

| Issue | Root cause | Resolution |
|-------|-----------|------------|
| `execute_flow -analysis_and_synthesis` not valid | Not a valid `execute_flow` option in Quartus Prime Lite | Changed to `execute_module -tool map` |
| `execute_module` not found | Belongs to `::quartus::flow`, not `::quartus::misc` | Changed `package require` to `::quartus::flow` |
| `report_utilization` / `report_timing_summary` not found | These are Vivado Tcl commands; Quartus Tcl has no equivalents | Removed; Python runner parses auto-generated `*.map.rpt` instead |

## Design Compiler / PrimeTime STA (csun.edu)

### Bug found and fixed: SystemVerilog variants synthesized with no clock constraint

`designcompiler/synth.tcl`'s SV loop passed the literal string `clk` as every
variant's clock port to `create_clock`, but no SV top-level module actually
has a port named `clk` — each protocol names it differently (`PCLK`, `HCLK`,
`ACLK`, `CLK_I`, exactly like the `vhdl_clocks` array already used for the
VHDL loop below it). `create_clock -period 10 clk` silently failed
(`Warning: Can't find object 'clk' in design '<variant>' (UID-95)`), so
every SV variant, under every PDK (SAED90/32/14 and SKY130), compiled and
reported timing with **no clock defined at all** — `report_timing` showed
`Path Group: (none)` / `(Path is unconstrained)` for every path, and
`compile` had no timing objective to optimize against.

This was only caught when adding `write_sdc` (for PrimeTime STA, see below)
and noticing the emitted `.sdc` had no `create_clock` line. Fixed by adding
an `sv_clocks` array mirroring `vhdl_clocks` and using it in place of the
hardcoded `clk`. Re-running `--dcsky130` after the fix changed the SV cell
count (840 → 879 cells) and produced real `Path Group: PCLK/HCLK/ACLK/CLK_I`
timing paths with actual slack values — confirming the fix took effect and
that all prior SV `report_area`/`report_timing` output (any PDK, from
before this fix) reflected an unconstrained compile, not a real timing
result. VHDL variants were unaffected — `vhdl_clocks` was always correct.

### Resolved: SKY130 worst-case (ss_100C_1v60) timing, via a synthesis retune

Originally, synthesizing SKY130 to its typical (`tt_025C_1v80`) corner left
the worst-case `ss_100C_1v60` corner violating 100 MHz (WNS -2.850 ns,
TNS -121.360 ns across the 8 variants) when rechecked via PrimeTime STA —
expected for a netlist optimized only for the typical corner, not a tool
bug. **Fixed by retuning the synthesis settings** (`synth.tcl`):
`SKY130_SYNTH_CORNER` changed from `tt_025C_1v80` to `ss_100C_1v60` (now
synthesizing directly to the worst case), and `compile` upgraded to
`compile_ultra -no_autoungroup` with `synthetic_library dw_foundation.sldb`
(DesignWare-aware timing-driven mapping). Current SKY130 STA result:
`ss_100C_1v60` +1.39 ns MET, `tt_025C_1v80` +5.64 ns MET, `ff_n40C_1v95`
+7.23 ns MET — all three corners now close. A 0.5 ns synthesis-only
clock-uncertainty margin was also tried as part of this retune; it made
SAED90 worse (-0.99 ns) for no SKY130 benefit and was reverted.

The same `compile_ultra` retune applies to every PDK (shared `synth.tcl`),
which is what exposed the SAED90 issues below.

### SAED90 gate-level simulation: FIXED 2026-12-19 (root cause was not the timing violation)

SAED90 gate level was a known failure from 2026-10-03, put down to the timing violation in the
next section. That was wrong. At version 1.0.0 (lane AS, 2026-12-19) SAED90 met reg-to-reg
timing and its gate level still failed, and `sim_timer.py --postsyn --no-sdf` (new option:
no SDF, `+delay_mode_zero`) passed 4/4: the netlists and the cell models are functionally
correct. Two causes, both found and fixed that day:

1. **No I/O constraints in `designcompiler/synth.tcl`.** Input-driven nets were left
   unconstrained and unbuffered, and SAED90's wire-load model gave them SDF INTERCONNECT
   delays beyond the 10 ns period (AXI4-Lite 230 ns, NOR2X2 with `WVALID`, fan-out 37; APB
   40 ns, INVX0 in the regfile address decode, fan-out 19; WB 10 ns on port `ADR_I[2]`).
   PrimeTime does not time an input path without an input delay. Fix (lane AU): `IO_DELAY` 30 %
   (section at the top), `set_max_fanout 16`, `set_ideal_network -no_propagate`, as
   bus_matrix / sram / IP/common. Afterwards every bus failed one way: `COUNT` read X.
2. **First clock edge before the netlist settled.** The SV benches clocked at 5 ns; with SDF
   delays some `u_core` nets were still X from time 0, so `count_q_reg` bits captured X. Reset
   did not clear them: DC folds the synchronous reset into the data path, each count bit's
   next value passes a MUX21X1 selected by its own Q, and SAED90's MUX21X1 model outputs X on
   an X select even with both data inputs 0 (silicon would give 0). Fix (lane AV): the four
   SV benches start the clock at 30 ns (first edge 35 ns).

Lane AV: gate level 16/16 PASS (SAED90 4/4), zero-delay 16/16, power 16/16 (SAED90 measured
for the first time). `sim_timer.py` `POSTSYN_KNOWN_FAILURES` is now empty. Diagnosis tools:
`--no-sdf`; a VCD of the SDF run traced from `count_q_reg` D back through the cone.

### Accepted: SAED90 fails timing at 100 MHz (WNS -2.18 ns since 2026-12-19; -0.40 ns originally)

**Update 2026-12-19 (lane AU, I/O constraints added):** with input and output paths timed,
SAED90's worst slack is -2.18 ns, TNS -213.78 ns: `timer_apb_vhdl` `PRESETn` to
`u_regfile/capture_q_reg` (the synchronous reset carries real load after `-no_propagate`, as
bus_matrix on 2026-11-28), `timer_apb` -0.34 ns (`PADDR` to `load_q_reg`), `timer_wb` /
`_vhdl` -0.07 ns (`RST_I`); AHB and AXI4-Lite meet. Still accepted under the 2026-10-03
decision below (flat wire-load synthesis, no P&R). SAED14 (+0.010 ns) and SKY130 `ss_100C_1v60`
(0.000 ns) meet with no margin. The gate-level text in the updates below is superseded by the
section above.

**Update 2026-12-16 (side-band retrofit, lane AG):** after the retrofit SAED90 still
violates, now by WNS -0.080 ns, TNS -1.290 ns (worst path `u_core/prescale_cnt_q` to
`u_core/count_q` in `timer_ahb`). Its gate-level simulation still fails on all four
protocols, so PrimePower still skips it. SKY130 `ss_100C_1v60` now meets by only +0.020 ns.
The text below describes the pre-retrofit run.

**Update 2026-12-19 (version 1.0.0, lane AS):** SAED90 now meets 100 MHz with zero margin
(WNS 0.000 ns, TNS 0.000 ns; lane AL 2026-12-17 had -0.110 ns), after the version-constant
change in the regfile re-mapped a few cells (971 cells). Its gate-level simulation still fails
on all four protocols (COUNT / CAPTURE reset values read X, STD_ID / STD_PARAMS read wrong),
so PrimePower still skips it. With timing met, the timing violation alone no longer explains
the failure. **Root cause found the same day:** `sim_timer.py --postsyn --no-sdf --pdk saed90` (new option,
zero-delay gates, no SDF) passes 4/4, so the netlists and the cell models are functionally
correct (the vendor SSR-flop bug is not involved). The SAED90 SDFs hold wire-load INTERCONNECT
delays beyond the 10 ns period on nets driven from bus inputs: AXI4-Lite 230 ns (NOR2X2 with
`WVALID`, fan-out 37), APB 40 ns (INVX0 in the regfile address decode, fan-out 19), WB 10 ns
(port `ADR_I[2]`). `synth.tcl` sets no `set_input_delay` / `set_output_delay` /
`set_max_fanout` (bus_matrix, sram and the IP/common components set `IO_DELAY` = 30 % of the
period and `MAX_FANOUT` 16), so DC does not buffer these nets and PrimeTime does not time input
paths. The text below that attributes the GLS failure to the reg-to-reg violation is superseded.
Fixed the same day (section above).

After the retune above, SAED90 — previously right at the edge even under
the old settings (WNS -0.01 ns) — now violates 100 MHz by **-0.40 ns**
(TNS -25.54 ns, worst path through `timer_ahb`/`timer_wb`; `timer_apb`/
`timer_axi4l` are right at +0.01 ns, essentially zero margin). SAED32
(+7.81 ns) and SAED14 (+4.92 ns) both meet timing comfortably.

**Decision (2026-10-03): accepted, not fixed, in the hope that a real
place-and-route flow would close it.** This project's DC flow is flat,
pre-layout synthesis with a generic wire-load model — no floorplan, no
clock-tree synthesis, no real placement-aware optimization — so a -0.40 ns
violation here does not necessarily mean a real, placed-and-routed SAED90
chip would also violate; a proper P&R flow (which this repo does not run)
would very plausibly close a margin this small. Options considered before
accepting: RTL pipelining of the long paths (through `timer_core`'s
`count_q` reset/next-value mux and `u_ahb_if/rd_wait_q` → `rd_en`'s
high-fanout read mux), or per-PDK compile settings favoring SAED90's
timing over its area. Not pursued for now — revisit if SAED90 needs to be
trusted for something beyond relative PDK comparison.

**Direct, confirmed consequence: SAED90 post-synthesis gate-level
simulation (`sim_timer.py --postsyn --pdk saed90`) does not produce
correct results, on any of the four protocols.** This was root-caused in
two layers, not guessed:

1. **A real bug, fixed:** the clock port (`PCLK`/`HCLK`/`ACLK`/`CLK_I`) was
   never marked `set_ideal_network` in `synth.tcl` — only the reset port
   was (see the sky130-era fix below). SAED90's wire-load model assigned
   it an absurd **6595.71 ns** interconnect delay in the SDF (vs `0.000 ns`
   for SAED32, `0.004 ns` for SAED14, `0.001 ns` for SKY130 — a
   SAED90-library-specific blowup, not a general issue). With
   `+notimingcheck` suppressing the violation, every flop's clock edge
   silently never arrived within any realistic simulation window.
   **Fixed:** `synth_variant` now also calls
   `set_ideal_network [get_ports $clk_port]`. Re-verified: SAED90's clock
   delay is now `0.000 ns`, and SAED32/SAED14/SKY130 (already ~0 before
   the fix) are unaffected — re-ran post-syn sim for all three and they
   still pass 4/4.
2. **Not a bug — the accepted timing violation above, surfacing as
   functional incorrectness instead of a reported violation.** With the
   clock fixed, `COUNT` reads back `X` on every protocol (confirmed by
   re-running the AHB post-syn compile with `+notimingcheck` *removed* —
   the normal flow always passes it, which is what hides this): VCS
   reports real `$setuphold` violations by name on
   `u_core/count_q_reg[3]/[7]/[11]` at reset release. `count_q`'s D-input
   logic (reset override combined with a 4-way load/restart/underflow/
   decrement priority mux feeding a subtractor) is evidently one of the
   longer combinational cones in the design. Under the normal
   `+notimingcheck` flow this doesn't get reported — VCS just captures
   whatever is on `D`, which is why it reads as `X` instead of a timing
   error. (An initial theory blamed `compile_ultra` register duplication
   instead; disproved by checking `all_registers` directly in `dc_shell`
   before compile, which showed `u_regfile/count_q` and `u_core/count_q`
   are two distinct, correctly-written RTL registers, not a synthesis
   artifact — `set_register_replication -replicate false` was tried and
   reverted since it didn't address the real cause.)

`sim_timer.py` tags this explicitly rather than reporting a bare `FAIL`:
`POSTSYN_KNOWN_FAILURES = {"saed90"}` prints a one-line pointer back to
this section and shows `FAIL (known)` in yellow in the results summary —
still a real failure (the exit code is unaffected), just not a mystery to
re-debug.

### Resolved: the sky130 PDK source install under `/tmp` was wiped, then reinstalled (2026-10-03)

While re-verifying all four PDKs after the clock fix above, `--dc` (and
`run_primetime_sta.py`) failed on SKY130 with the ASCII `.lib` files not
found under `/tmp/pet43490/PDK/volare/sky130/.../sky130A/`. The entire tree
was gone except one unrelated file — almost certainly routine `/tmp`
cleanup on this host, not anything this project did. Not a correctness
issue while it lasted: SKY130's compiled `.db` cache
(`IP/common/synthesis/designcompiler/sky130_lib/`) was untouched, and its
existing 2026-09-26 netlists/SDC/reports remained accurate (confirmed
their clock delay was already a negligible `0.001 ns`, unaffected by the
clock-port fix above).

**Fixed:** re-fetched via `volare fetch --pdk-root /tmp/pet43490/PDK --pdk
sky130 -l all <same pinned hash>`, then pointed `build_sky130_libs.SKY130_PDK`
at a new stable symlink, `/tmp/pet43490/PDK/sky130A` (so a future re-fetch
only means repointing the symlink, not a code change). One gotcha along
the way: volare only checks whether a library's directory already exists
at the target version, so the libraries left as empty-but-present
directories by the wipe — `sky130_fd_sc_hd` included, the one this project
needs — were silently skipped as "already found" on the first `fetch`
call; removing those specific empty directories and re-fetching picked
them up correctly. Full details, including the broken project venv this
also surfaced, in `.agents/reference_sky130_pdk.md`.

Re-verified end to end: `ensure_sky130_dbs(force=True)` recompiled all
three corners, and `--dcsky130` / `run_primetime_sta.py --sky130`
reproduced the identical cell count (737) and STA numbers (ss +1.39 ns, tt
+5.64 ns, ff +7.23 ns, all MET) as the pre-wipe 2026-09-26 run — the
re-fetched content is identical, as expected for a pinned version hash.

The same STA script also checks SAED90/32/14 against the single corner
each was synthesized to — all three meet 100 MHz (WNS = +0.000 ns saed90,
+7.260 ns saed32, +3.820 ns saed14). SAED90's +0.000 ns is genuinely tight
(exact 0.00 ns critical-path slack on `timer_axi4l` and `timer_wb`), not a
display rounding artifact.
