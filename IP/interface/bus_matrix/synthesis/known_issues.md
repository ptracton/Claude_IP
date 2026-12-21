# bus_matrix Synthesis — Known Issues

## Design Compiler / PrimeTime STA (csun.edu)

Configuration synthesized: the `bus_matrix_pkg` defaults (2 masters, 4
slaves, round robin), 100 MHz, 30 % of the period budgeted outside the
matrix on each side of every port (`IO_DELAY` in `designcompiler/synth.tcl`).

### I/O budget 30 % (looser than the synthesis.md new-IP rule of 40 %)

`.agents/synthesis.md` asks a new IP for `set_input_delay` / `set_output_delay` of 40 % of the
period and a reason here for anything looser. **Reasons (user decision 2026-12-19 to keep 30 %):**
- Much of the matrix is combinational from one port to another (a slave's HREADY / ACK /
  PREADY back to its master, a Wishbone / APB master's address forward to the slave). Those
  paths pay the budget twice: 30 % on each side leaves 40 % (4 ns) inside the matrix; 40 % on
  each side would leave 20 % (2 ns), and SAED90 already misses 100 MHz at 30 % (below).
- The 30 % budget predates the 40 % rule (2026-10-11; rule 2026-11-27), and sram, the timer
  and the IP/common components use the same 30 %, so a SoC sees one budget on these blocks
  (fifo is the only IP at 40 %).

### Accepted: SAED90 fails timing at 100 MHz (worst WNS -0.81 ns since 2026-11-28; was -0.56 ns)

**2026-11-28, accepted (user decision 2026-11-28):** after `set_ideal_network -no_propagate`
(SAED32 design-rule fix above) the SAED90 worst setup slack is -0.81 ns (`bus_matrix_ahb`;
TNS -218 -> -314 ns): the reset-derived nets carry real load now. The failing paths still
end at output ports and gate-level simulation passes. The table is the 2026-11-15 record.

| Variant | SAED90 setup WNS (ns) |
|---------|-----------------------|
| `bus_matrix_apb`        | -0.56 |
| `bus_matrix_ahb`        | -0.20 |
| `bus_matrix_axi4l`      | -0.44 |
| `bus_matrix_wb`         | +0.00 |
| `bus_matrix_apb_vhdl`   | -0.54 |
| `bus_matrix_ahb_vhdl`   | -0.40 |
| `bus_matrix_axi4l_vhdl` | +0.01 |
| `bus_matrix_wb_vhdl`    | -0.46 |

PrimeTime agrees with DC. SAED32, SAED14 and all three SKY130 corners meet
timing with at least +1.83 ns of setup slack; hold slack is positive on
every target.

**Cause.** The failing paths start at an arbiter's registered grant and go
through the slave routing mux (the owner's 69-bit `{we, be, wdata, addr}`)
or the read-data return mux to an output port. Under SAED90's wire-load
models a net's wire delay grows much faster than its fan-out (measured in
PrimeTime on the original netlist: ~0.3 ns at fan-out 2, 2.4–2.9 ns at
fan-out 5–7), so every buffer level in the grant's fan-out tree costs
2.5–3 ns. No other PDK's wire-load model behaves like this.

**What was done (2026-10-10):**
1. `synth.tcl`: `set_cost_priority -delay` (DC's default lets design-rule
   fixing outrank delay, which left the timing-critical sinks at the
   leaves of the grant's buffer tree), `set_max_fanout 16`, and a second
   `compile_ultra -incremental` pass. `-timing_high_effort_script` was
   tried and is ignored by this DC version (OPT-1342).
2. RTL: `slv_req` is driven from the registered grant alone instead of
   `grant & request`. The owner holds its request until done and the grant
   clears on the done edge, so this is equivalent (formally checked by
   `a_route` in `bus_matrix_core_fv`), and it removes the address decoder
   and `mst_req` from the slave-request paths.

Together these took SAED90 from -1.25 ns (5/8 variants failing) to
-0.56 ns, and raised SKY130's worst-corner slack from +0.84 to +2.54 ns.

**Decision (2026-10-10): accepted.** Closing the rest needs registering the
slave-side request fields (+276 flops, about 2x area) and probably the
read-data return path (+1 cycle per read). This is not worth it for a
pre-layout wire-load artefact on the oldest PDK. Options considered and not
taken: those two RTL changes; duplicating the grant flops (shorter nets
still cost ~0.3 ns per level and DC tends to merge them); and changing the
wire-load mode (that would change the estimate rather than the design).

**Gate-level simulation is not affected:** SAED90 post-synthesis simulation
passes all 4 protocols (82/82 checks each). The violating paths end at
output ports against an assumed 3 ns external budget. The testbench's
slaves capture those ports directly into flops with no logic in between,
so they get almost the whole 10 ns period rather than 7 ns, and the
violation never turns into wrong data in simulation. The timer's SAED90
violation was reg-to-reg and did.

### Fixed 2026-11-28: SAED32 max_capacitance violations (was accepted 2026-11-15)

Fixed at the user's request (2026-11-28), as on the master adapters
(`IP/common/synthesis/mst_if`). Cause: SAED32 RVT input pins have a capacitance range
(e.g. AO22X1 A1 0.349 / 0.522 fF); DC sizes with the nominal value, PrimeTime checks
max_capacitance against the top of the range (about 1.5x). Fix in
`designcompiler/synth.tcl`: a DC-only `set_max_capacitance 5.0` for SAED32 (8 fF smallest
pin limit / 1.5), set after `write_sdc` so PrimeTime keeps the library limits, and
`set_ideal_network -no_propagate` on clock and reset on every PDK (the propagated ideal
attribute kept reset-derived nets out of design-rule fixing). Result: 0 violators on every
target; SAED32 cells +6–8 %, power +3–16 %. `run_primetime_sta.py` now fails a target with
any design-rule violator. The 2026-11-15 record follows.

PrimeTime's `report_constraint -all_violators` lists about 20
`max_capacitance` violators per SAED32 variant (168 in total). They are
inside `u_core` and the arbiters, on the same high-fan-out grant/select
nets, with 19.7 fF actual against a 16 fF limit. Setup and hold are met
with large margin (+3.58 ns / +0.22 ns worst) and gate-level simulation
passes. The count was the same (178) before the `set_cost_priority -delay`
change, so that change did not cause them. **Accepted (user decision
2026-11-15):** not fixed, because timing and gate-level simulation are
unaffected. SAED90 and all SKY130 corners have no design-rule violations.

### Accepted: SAED14 min_capacitance violations (`bus_matrix_ahb_vhdl`)

PrimeTime lists 280 `min_capacitance` violators on SAED14, all in
`bus_matrix_ahb_vhdl` (new 2026-11-07). They are core cells that drive the
slave-side output ports (`S_HADDR`, `S_HWDATA`, `S_HWSTRB`, `S_HWRITE`)
directly. The STA puts no load on output ports, so a weak cell that drives
only its own wire falls just under the library's minimum capacitance (slack
shows as 0.00 at two decimal places). This is a pre-layout constraint
artifact. **Accepted (user decision 2026-11-15)**: not fixed.

### Fixed: SAED32 gate-level simulation timed out at 10 ns

The SV testbench files had no `` `timescale `` directive. In the gate-level
build they come after the SAED32 cell models, so they inherited a cell
model's `` `timescale 1ps/1ps ``. That made the testbench clock 1000x too
fast, and the BFM's 1000-cycle timeout fired after 10 ns. Fixed by adding
`` `timescale 1ns / 1ps `` to every SV testbench file
(`tb_bus_matrix_*.sv`, `bus_matrix_*_bfm.sv`, `bus_matrix_tb_mem.sv`),
the same directive the timer's testbenches carry.

### Fixed: PrimeTime summary reported hold slack as WNS

`run_primetime_sta.py` took the minimum `Critical Path Slack` over every
`report_qor` section, which includes the `min_delay/hold` groups. On every
target except SAED90 the "WNS" column was therefore the hold slack. The
summary now reports setup WNS, hold WNS and the `report_constraint`
violator count separately.

## Yosys / Vivado / Quartus (standard hosts)

All 8 variants (4 protocols x SV/VHDL) pass in all three tools as of
2026-11-13; see the README Synthesis Results for the numbers. No open issues.

### Fixed 2026-11-13: AHB failed or blew up after the HSIZE changes

- **Yosys 0.60 rejected `return <expr>;`** in the SV functions `lane_mask`
  (`bus_matrix_ahb_tgt.sv`) and `be_size` (`bus_matrix_ahb_ini.sv`), so the
  SV `bus_matrix_ahb` synthesis failed. Both now assign the function name.
  Keep `return` out of SV functions in synthesizable RTL.
- **VHDL `lane_mask` built a 32-bit divider.** `b / (2 ** sz)` with `sz`
  taken from `HSIZE` is a division by a signal-dependent value, which the
  GHDL plugin built as a full integer divider (22,980 Yosys cells for the VHDL
  AHB top against 1,839 for SV). It now shifts an `OFF_W`-bit `unsigned`,
  like the SV, and `be_size` does the same. The new functions were compared
  exhaustively with the old ones for `DATA_W` 8/16/32/64 and are identical.
- **Quartus 23.1std has no VHDL-2008 `maximum()`.**
  `bus_matrix_ahb_ini.vhd` uses a local `at_least_1()` instead.

### Accepted: Yosys counts 2 more flops on the VHDL AHB top (98 vs 96)

Yosys' FSM pass extracts the 3-state enum in each of the 2 VHDL
`bus_matrix_ahb_tgt` instances and re-encodes it one-hot (3 flops instead
of 2). The SV twin uses an enum with explicit encodings, which Yosys leaves
alone. Vivado and Quartus report 96 for both languages, so the logic is the
same; only Yosys' encoding choice differs.
