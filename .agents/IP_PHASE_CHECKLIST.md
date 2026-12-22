# Claude_IP — Phase Checklist

The working checklist for [IP_PLAN.md](IP_PLAN.md). The plan says **what** each block
is and why. This file tracks **what is done**. Update it in the same change as the work.

Started 2026-11-26. Nothing below has RTL yet unless it is checked.

## How to use this file

- **Phase-level tasks** use `- [ ]` / `- [x]` check boxes.
- **IP blocks** use one table row per block, with one cell per step of the 12-step flow
  (`Claude_IP.md`, Sub-Agents). Cell values:

  | Mark | Meaning |
  |---|---|
  | `☐` | to do |
  | `◐` | in progress |
  | `☑` | done: the step's quality gate passed (standard host) |
  | `☑c` | done on csun.edu as well (or csun.edu only, for steps that run only there) |
  | `—` | not applicable (for example no registers → no Step 2) |

- **Step columns** (current order, 2026-11-26): `Spec` = block spec written in the IP's
  `doc/` (features, parameters, ports, register map, latency) and reviewed by the user ·
  `1` setup · `2` rdl · `3` rtl · `4` directed tests · `5` lint (with DFT checks) · `6` uvm ·
  `7` formal · `8` regression · `9` firmware · `10` synthesis (with `dft_drc`) · `11` power
  · `12` cleanup.
- **Reqs** lists the plan requirements a block must meet on top of the normal flow:

  | Code | Requirement | Plan |
  |---|---|---|
  | DFT | `test_mode_i` / `scan_en_i` and the seven DFT rules (**every new IP**, so not repeated per row) | §3.9 |
  | DFT-r*n* | the block is affected by DFT rule *n* (clock, reset, oscillator, memory, secrets) and needs a directed DFT test | §3.9 |
  | CTL | second register port (control stream), `CTL_PORT=1` default | §3.8 |
  | noCTL | must **never** have the control-stream port | §3.8, D11 |
  | BD | DMA back door: control + TX/RX data streams + done/error events | §6.1 |
  | STR | claude stream data ports; processing blocks also have bus operation mode (`BUS_PORT`: `DIN`/`DOUT` FIFOs, `SRC_SEL`/`DST_SEL`) and a register bus for all configuration | §3.3, `IP_SPEC_stream.md` |
  | EVT | event inputs/outputs | §3.4 |
  | GM | quantized bit-exact Python golden model on `claude_fx.py`, float reference; regression covers every supported named format (uint8 … q16.16, `IP_SPEC_fx.md`) plus custom formats | §3.10 |
  | SF | SoftFloat / TestFloat golden model | §8.2 |
  | ML | TFLite **and** PyTorch three-way checking | §8.1 |
  | RTOS | needed by FreeRTOS / Zephyr; stock-driver register compatibility | §12.1 |
  | MST | bus master through `mem_*` initiator + `claude_<proto>_mst_if` | §3.2 |

- A phase is **done** when every row is `☑` (or `—`) through Step 8, every phase task is
  checked, and its exit criteria hold. Steps 9–12 may finish while the next phase starts
  (roadmap rule, plan §14).
- Every block also follows the timer (or the sram for memory IP), except where the DFT rule
  says otherwise.

---

## Already in place (before this plan)

- [x] timer: complete, both flows
- [x] sram: Steps 1–12 (left: user commit + `v1.0.0` tag; csun.edu clean regression)
- [x] bus_matrix: complete on csun.edu (standard-host scripts not re-run)
- [x] `claude_<proto>_if` register bridges, `claude_<proto>_mem_if` memory adapters, `claude_sync`, `claude_pulse_sync` — memory adapters brought to the common-component depth 2026-11-30 (`verify_mem_if.py --sim local --lint --fpga --uvm`: Icarus / Verilator / xsim / ModelSim, Verilator + GHDL + Yosys lint, UVM + mutants; `mem_if/README.md`)
- [x] Plan written: `.agents/IP_PLAN.md` (2026-11-26)
- [x] Decisions D1–D9, D11–D13 made (D10 deferred), plan §15
- [x] DFT rule applied to the agent files (`Claude_IP.md`, `rtl.md` §4c, `lint.md` item 7, `synthesis.md`, `directed_tests.md`, `uvm.md`), 2026-11-26

---

## Phase 0 — Foundations (`IP/common`)

Shared parts are verified once, in `IP/common/verification/`, the way the memory adapters
were (`mem_if/`, `verify_mem_if.py`), not through the full 12-step flow. Their columns are
therefore different:

`Spec` = interface spec (`.agents/IP_SPEC_<name>.md`, moved to `IP/common/design/rtl/` with the RTL) · `SV` · `VHDL` · `Sim` (Icarus /
Verilator / GHDL / xsim / ModelSim; VCS + Xcelium on csun.edu) · `UVM` (`uvm.md` "IP/common
components": shared agents, scoreboard, coverage gate, mutants; xsim, VCS on csun.edu) ·
`Lint` · `Formal` · `Py` (Python model / driver / BFM where needed) · `Doc` (`Claude_IP.md`
Common Components list + IP_PLAN cross-reference). `Claude_IP.md`, Common Components Rule,
lists what every new common component must pass (user 2026-11-30).

### 0.1 Interface specifications (write and review before any RTL)

All interface specs live in `.agents/` as `IP_SPEC_<name>.md`, permanently (user
2026-11-27), including the shipped memory-bus spec, `IP_SPEC_mem_bus.md` (moved from
`IP/common/design/rtl/mem_bus.md`, where a stub stays for the signed-off files that name
that path). RTL headers of new components point to their spec in `.agents/`. **Requirements and
documentation of one IP block stay with the block** (`IP/<category>/<ip>/README.md` and
`doc/spec.md`, as for the timer, sram and bus_matrix); "the IP spec" in the interface specs
means that `doc/spec.md` (`Claude_IP.md`, "Documentation Location Rule").


- [x] `IP_SPEC_mem_bus_initiator.md`: memory bus **initiator** direction (master adapters) — §3.2 (approved 2026-11-26)
- [x] `IP_SPEC_stream.md`: claude stream (AXI4-Stream names, `HAS_READY`, `REG_IN`/`REG_OUT`, `tuser`/`tid`, Q-format rules, one in / one out, bus configuration, bus operation mode) — §3.3 (approved 2026-11-27)
- [x] `IP_SPEC_event.md`: event pulse interface (producer/consumer rules, busy policy, `EVT_MISS`, `claude_evt_sync`, router level inputs and `irq_o`) — §3.4 (approved 2026-11-27)
- [x] `IP_SPEC_sideband.md`: standard peripheral side-band (`irq_o`, `dbg_freeze_i`, `idle_o`, DMA req/ack, `evt_*`, standard register block at 0xFC0, multi-domain and branch clock gating, Q-channel power gating) — §3.5 (approved 2026-11-27)
- [x] `IP_SPEC_tap_tdr.md`: TAP and TDR port (IEEE 1149.1-2013 conformance, BSCANE2-shaped `tdr_*` / `tap_*` signals, `claude_tdr`, extension by `jtag_ops` opcodes or YAML instructions, instruction map, TEST_CTRL, debug lock, `TAP_IMPL` FPGA adapters) — §3.6 (approved 2026-11-27)
- [x] `IP_SPEC_cmd2bus.md`: byte command protocol (framing, FLAGS, commands incl. STREAM / CRC / POLL / CTL, response with `SOR` and trailing STATUS, HUNG handling, extension opcodes sharing the `jtag_ops` handler port, `claude_cmd2bus.py` host library, C99 `claude_cmd2bus.h` / `.c` with byte-offset wire format and transport-agnostic API) — §3.7 (approved 2026-11-27)
- [x] `IP_SPEC_ctl_stream.md`: control stream packet format (request / RSP headers, WAIT / WAIT_EVT, SYNC, broadcast), `claude_regbus_arb` (bus wins, `rd_peek`), ownership in the standard block, ring forwarding and BAD_DEST, `claude_ctl.h` — §3.8 (approved 2026-11-27)
- [x] `IP_SPEC_fx.md`: fixed-point formats, `convert` (align → round → saturate), 5 rounding modes (adds `FX_ZERO`, `FX_HALF_AWAY` for TFLite), 3 saturation modes (adds `FX_SAT_SYM`), named formats uint4 / sint4 / uint8 / sint8 / uint16 / sint16 / uint32 / sint32 / q1.15 / q1.31 / q16.16 plus custom (W 2–64) and mixed-format operations, TFLite `srdhm` / `rdbpot`, chain precision (`fmt: auto`, precision report, lossless links), TFLite 16x8 mode, G.711 companding as storage, robustness rules R1–R14 (feedback saturation, limit cycles, coefficient tool, dither, asymmetry, div / sqrt, transcendentals, offset binary, BFP on streams, CMSIS-DSP, ETSI deferred, RDL field formats, RTL rules, metrics), RTL / Python / C99 `claude_fx.h` agree — §3.10 (approved 2026-11-27)
- [x] `IP_SPEC_float_formats.md`: fp64 / fp32 / fp16 / bf16 / fp8_e4m3 / fp8_e5m2 / fp6 / fp4_e2m1 / e8m0, OCP MX (mxfp8/6/4, mxint8) and NVFP4, rounding incl. stochastic, SATFINITE / NaN / subnormal rules, stream `FLT`, `claude_flt_*` RTL, `claude_flt.py`, C99 `claude_flt.h` — §3.10, §8.1, §8.2 (approved 2026-11-27)
- [x] User review of all of the above (approved 2026-11-27; bus-mode block fixed at `0xF80`)
- [x] Review round 2 (user 2026-11-27, all accepted): v1.1 of stream, event, sideband, cmd2bus, ctl_stream, float_formats (powered-off traffic, control-stream security, soft reset / halt / abort, error-capable bridges, tick inputs, IP boundary timing, parameter checking, misaligned cmd2bus commands); spec version numbers and change logs on every spec — approved 2026-11-27
- [x] `IP_SPEC_reset.md`: reset kinds, `claude_reset_sync`, request / hold interface, sequencing, `RST_CAUSE`, reset-domain crossing, DFT2 — new (approved 2026-11-27)
- [x] `IP_SPEC_ip_meta.md`: per-IP `<ip>.ip.yaml` schema, generated vs. written parts, `ip_meta.py --check`, IP-XACT later — new (approved 2026-11-27)
- [x] `IP_SPEC_soc_yaml.md`: SoC YAML schema, validation rules, generated outputs (tops, SDC, UPF, `soc.h`, **`soc.dts` devicetree**, linker script, BSDL, OpenOCD, chain model, docs) — new (approved 2026-11-27)

### 0.2 Common RTL components

| Component | Spec | SV | VHDL | Sim | UVM | Lint | Formal | Py | Doc |
|---|---|---|---|---|---|---|---|---|---|
| `claude_apb_mst_if` | ☑ | ☑ | ☑ | ☑c¹ | ☑c | ☑c¹ | ☑c | — | ☑ |
| `claude_ahb_mst_if` | ☑ | ☑ | ☑ | ☑c¹ | ☑c | ☑c¹ | ☑c | — | ☑ |
| `claude_axi4l_mst_if` | ☑ | ☑ | ☑ | ☑c¹ | ☑c | ☑c¹ | ☑c | — | ☑ |
| `claude_wb_mst_if` | ☑ | ☑ | ☑ | ☑c¹ | ☑c | ☑c¹ | ☑c | — | ☑ |
| `claude_skid_buffer` (`.agents/IP_SPEC_skid_buffer.md`, approved 2026-11-29) | ☑ | ☑ | ☑ | ☑c² | ☑c | ☑c² | ☑c | ☑ | ☑ |
| `claude_stream_fmt` (fixed-point format converter) | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `claude_ecc_enc` / `claude_ecc_dec` (SECDED, `.agents/IP_SPEC_ecc.md`, approved 2026-12-01; sram codeword; the sram uses it since 2026-12-01) | ☑ | ☑ | ☑ | ☑c⁵ | ☑c | ☑c⁵ | ☑c | ☑ | ☑ |
| `claude_fifo_sync` (`.agents/IP_SPEC_fifo.md` v1.1, approved 2026-12-01; native core, flops / RAM / sram macro, ECC) | ☑ | ☑ | ☑ | ☑c⁴ | ☑c | ☑c⁴ | ☑c | — | ☑ |
| `claude_std_regs` (standard register block at `0xFC0`, `IP_SPEC_sideband.md` v1.1 + `IP_SPEC_fifo.md` v1.2 notes; shared RTL from 2026-12-07, first user `fifo_sync_<proto>`; `OWNER` not yet implemented) | ☑ | ☑ | ☑ | ☑c⁷ | ☑c | ☑c⁷ | ☑c | — | ☑ |
| `fifo_sync_<proto>` (bus versions, `IP/system/fifo`, spec v1.3; Steps 1–9 done 2026-12-08: rdl + RTL, directed benches, lint, UVM, formal, firmware 173/173, regression 1311/1311 (`verification/regression/`); Step 10 on csun.edu 2026-12-09: DC 128/128, PrimeTime 192/192, gate level 128/128 (2026-12-10; 24 SAED90 accepted known), `synthesis/known_issues.md`; FPGA on a standard host 2026-12-18: 64/64 (after the sram `clock1` fix and the `verify_comp.fpga_flow` per-tool TECH + SV-2005 keys); standard-host regression 1311/1311 2026-12-18 (re-run of the steps stale after the `verify_comp.py` change); Yosys on a standard host open; version 1.0.0 (`STD_VERSION` 0x0001_0000) 2026-12-18, committed 17cebbf and tagged `fifo-v1.0.0` 2026-12-21 (pushed), standard-host full regression 1311/1311 PASS 2026-12-19, csun.edu full re-run 2026-12-19 / 21 (lanes AS / AX / AW / BA): regression 1658/1662, FAIL only on 4 VC Formal ECC jobs below the depth floor (loaded host; not re-run, no RTL change since their 2026-12-11 pass), DC 127/128 (SAED32 `apb_opts_vhdl` dft_drc did not run: tmax64 failed to start, recorded as a tool failure), PT 191/192 (SKY130 ss `axi4l_sram` -0.000 ns, open, user), gate level 128/128, power 131/131; Steps 4–8 on csun.edu done 2026-12-11, regression 1395/1395; Step 11 power on csun.edu 2026-12-11: 130/130, `synthesis/run_primepower.py --cg`, clock-gating saving 45-96 %; behavioural model `design/behavioral/fifo_model.sv` (shared bench checker) 2026-12-11, csun.edu re-run sims 674/674, mutants 44/44, UVM 270/270 + 40/40, gate level 128/128; lint / formal stale-by-tool-edit accepted; UVM scoreboard on `fifo_model` 2026-12-12, csun.edu UVM 270/270 + 40/40, sims 674/674, gate level 128/128; `uvm_fifo.py` xsim include fix 2026-12-12, csun.edu UVM 270/270 + 40/40) | ☑ | ☑ | ☑ | ☑c⁸ | ☑c¹⁰ | ☑c⁹ | ☑c¹¹ | — | ☐ |
| `claude_fifo_async` | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ |
| `claude_fifo_stream` (incl. packet mode) | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ |
| `claude_reset_sync` | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ |
| `claude_handshake_sync` | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ |
| `claude_apb_if_err` (error-capable regbus bridge, `.agents/IP_SPEC_if_err.md`, approved 2026-12-02) | ☑ | ☑ | ☑ | ☑c⁶ | ☑c | ☑c⁶ | ☑c | — | ☑ |
| `claude_ahb_if_err` (error-capable regbus bridge, `.agents/IP_SPEC_if_err.md`, approved 2026-12-02) | ☑ | ☑ | ☑ | ☑c⁶ | ☑c | ☑c⁶ | ☑c | — | ☑ |
| `claude_axi4l_if_err` (error-capable regbus bridge, `.agents/IP_SPEC_if_err.md`, approved 2026-12-02) | ☑ | ☑ | ☑ | ☑c⁶ | ☑c | ☑c⁶ | ☑c | — | ☑ |
| `claude_wb_if_err` (error-capable regbus bridge, `.agents/IP_SPEC_if_err.md`, approved 2026-12-02) | ☑ | ☑ | ☑ | ☑c⁶ | ☑c | ☑c⁶ | ☑c | — | ☑ |
| `claude_evt_sync` (lossless event crossing, merge report) | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ |
| `claude_gray_sync` | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ |
| `claude_edge_detect` / `claude_glitch_filter` / `claude_debounce` | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ |
| `claude_clk_en_div` (any integer N; `.agents/IP_SPEC_clk.md` v1.0, approved 2026-12-21) | ☑ | ☑ | ☑ | ☑c¹² | — | ☑c¹² | ☑c¹² | — | ☑ |
| `claude_clk_en_frac` (fractional num / den; `.agents/IP_SPEC_clk.md` v1.0) | ☑ | ☑ | ☑ | ☑c¹² | — | ☑c¹² | ☑c¹² | ☐ | ☑ |
| `claude_clk_en_tick` (`.agents/IP_SPEC_clk.md` v1.0) | ☑ | ☑ | ☑ | ☑c¹² | — | ☑c¹² | ☑c¹² | — | ☑ |
| `claude_fx_*` (pkg, round, sat, conv, mul, lzc, srdhm) | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `claude_flt_*` (pkg, cvt, fx_cvt) + `claude_mx_quant` / `_dequant` | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `claude_arb` (round-robin, fixed priority) | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ |
| `claude_lfsr` | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `claude_crc` (primitive) | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `claude_cmd2bus` | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `claude_ctl2reg` | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `claude_regbus_arb` (bus always wins) | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ |
| `claude_ctl_ring` (DEST-ID forwarder) | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ |
| `claude_tdr` (1149.1 test data register: capture / shift / falling-edge update, `SYS_XFER`) | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ |

¹ Master adapters (`IP/common/verification/mst_if/README.md`): everything passes on csun.edu
(2026-11-28, one run of all four, `verify_mst_if.py --lint --sim all --formal --dc --sta
--gls`, 306/306: VCS + Xcelium 152, VC Formal 20, SpyGlass 4 + parameter checks 18, Design
Compiler 32, PrimeTime 48, gate-level 32; system test through bus_matrix 32/32). Standard
host 2026-11-30, `verify_mst_if.py --sim local --lint --fpga --sys --uvm`: 420/420 (Icarus 19,
Verilator 19, GHDL 19, xsim 76, ModelSim 76, system test 40, UVM 120 + mutants 5, Verilator
lint 4, GHDL lint 4, parameter checks 14, Yosys 8, Vivado 8, Quartus 8). One Verilator waiver for `claude_wb_mst_if` (`mst_if/lint/verilator_waivers.vlt`,
config file only, RTL unchanged, no csun.edu re-run). The system test needed named fork
branches in `sys_tests.sv` for xsim (csun.edu `--sys` re-run 32/32, 2026-12-05). UVM
on VCS 120/120 + mutants 5/5 (2026-12-05).
² `claude_skid_buffer` (`IP/common/verification/stream/README.md`): csun.edu 2026-11-29, one clean
run of `verify_stream.py --sim all --coverage --lint --formal --mutants --dc --sta --gls`,
118/118 (VCS + Xcelium + VCS-MX 25, coverage 12, SpyGlass 5 + parameter checks 7, VC Formal 10,
mutants 3, DC 16, PT 24, gate-level 16). Standard host 2026-11-29, `--sim local --lint
--fpga --uvm` (2026-11-30): 118/118 (Icarus 5, Verilator 5, GHDL 5, xsim 10, ModelSim 10, UVM
50 + mutants 3, Verilator lint 5, GHDL lint 5, parameter checks 6, Yosys 10, Vivado 2,
Quartus 2), after Icarus and Verilator fixes in the shared bench include `tasks_stream.sv`. csun.edu re-run of the bench with the edited include, 2026-12-05:
56/56 (sim 25, coverage 12, mutants 3, gate-level 16); Sim `☑c`. Py = `claude_stream_vec.py`. Shared pieces built with it (0.3):
`tasks_stream.sv`, `claude_stream_bfm_pkg.vhd`, `claude_stream_fv.sv`.

⁵ Standard host 2026-12-01 (`verify_ecc.py --sim local --lint --fpga --uvm --mutants`, 297/297). csun.edu 2026-12-06 (`verify_ecc.py --sim all --coverage --lint --formal --mutants --dc --sta --gls --uvm`, 306/306: VCS / Xcelium / VCS-MX, coverage ≥ 99.3 % merged, SpyGlass, VC Formal 6/6, DC / PT / gate level on 4 PDKs, UVM on VCS 40/40). `IP/common/verification/ecc/README.md`. UVM bench edits from the csun.edu run: standard-host xsim re-run queued (`.agents/handoff.md`).
⁴ Standard host 2026-12-01 (`verify_fifo.py --sim local --lint --fpga --uvm --mutants`, 386/386). csun.edu 2026-12-06 (`verify_fifo.py --sim all --coverage --lint --formal --mutants --dc --sta --gls --uvm`, run 4 449/451, then formal 12/12 after FWFT + RAM + ECC moved to DEPTH 4): VCS / Xcelium / VCS-MX, coverage ≥ 94.8 % per run, SpyGlass, VC Formal (bounded-proof waiver on `a_order` for RAM / ECC, user decision 2026-12-06), mutants, DC / PT / gate level on 4 PDKs (SAED90 ECC timing accepted, `IP/common/synthesis/comp/known_issues.md`), UVM on VCS 70/70. `IP/common/verification/fifo/README.md`. RTL pointer refactor and bench edits: standard-host re-run queued (`.agents/handoff.md`). 2026-12-08: parameter rule D-F11 (`DEPTH` >= 2 + `RL` with FWFT prefetch), standard host 388/388; csun.edu re-run 2026-12-11 (`--sim all --coverage --lint --formal --mutants --uvm --jobs 2`): 313/313 PASS (the 2026-12-09 run's 311/315 failed on a stale coverage database of the removed set, fixed in `verify_comp.coverage_flow`, and three ECC `a_order` jobs below the depth floor under load, now 1 h).

⁶ RTL written 2026-12-02 (SV + VHDL). Standard host 2026-12-04 (`verify_if_err.py --sim local --lint --fpga --mutants --uvm`, 530/530: sim 224, lint 64, parameter checks 12, Yosys / Vivado / Quartus 80, UVM 128 + UVM mutants 11, mutants 11; `IP/common/verification/if_err/README.md`). csun.edu 2026-12-05 / 06 (first run, `--sim all --coverage --lint --formal --mutants --dc --sta --gls --uvm`): 550/558, the 8 APB VCS-MX `reset_mid` failures (bench race) fixed and the APB bench flows re-run 68/68: VCS / VCS-MX / Xcelium 160, coverage 64 + merged 8, SpyGlass 32 + parameter checks 16, VC Formal 16 (incl. the old / new miter), mutants 11/11 killed by formal and VCS, DC 32, PT 48, gate level 32, UVM on VCS 128 + mutants 11. RTL fix: `claude_axi4l_if_err.vhd` internal readies (DC); bench fixes listed in the README. Standard-host re-run of the bench edits queued (`.agents/handoff.md`).

⁷ Standard host 2026-12-07 (`verify_std_regs.py --sim local --lint --fpga --uvm --mutants`, 203/203: sim 84 (Icarus / Verilator / GHDL / xsim / ModelSim, 12 sets), lint 55, Vivado / Quartus 8, UVM 40 + UVM mutants 8, mutants 8; `IP/common/verification/std_regs/README.md`). csun.edu 2026-12-08 (first run + coverage re-judge, formal re-run, SAED90 re-synthesis): 226/226 (VCS / Xcelium / VCS-MX 60, coverage 26 (per-run lowest 93.80 %, new `coverage_waivers.txt`), SpyGlass 12, parameter checks 8, VC Formal 8, mutants 8 (formal + VCS), DC 16 (`dft_drc` 0), PrimeTime 24, gate level 16, UVM on VCS 40 + mutants 8). Fixes: formal harness covers (sticky only), SAED90 `full` VHDL timing via the opt-in `dc_timing_passes` of the comp `synth.tcl` (user: fix, not accept).
⁸ Standard host 2026-12-07 (`IP/system/fifo/verification/tools/sim_fifo.py`): Icarus 65, Verilator 65, xsim 130, ModelSim 130 (17 sets × 4 protocols; xsim / ModelSim with SV and VHDL tops under the SV bench), mutants 44/44; `IP/system/fifo/README.md`. csun.edu 2026-12-10: VCS 130 + Xcelium 130, coverage 414/414 (≥ 93.17 % per run, ≥ 94.90 % merged), mutants 44/44 on VCS; benches now sample at `smp_ev` (6 ns), standard-host re-run open.
⁹ Standard host 2026-12-08 (`IP/system/fifo/verification/tools/lint_fifo.py`): 325/325 PASS (Verilator, GHDL, Yosys SV + GHDL plugin on 65 top / set combinations; 41 out-of-range cases; 337/337 with 53 after D-F11; DFT, SIDEBAND, PARAMS; `ip_meta.py --check` SKIPPED until it exists); `--inject` quality gate PASS. csun.edu 2026-12-11: 146/146 incl. SpyGlass `lint_rtl` 65/65, 0 findings (W415a in `fifo_regfile.sv` fixed 2026-12-08).
¹⁰ Standard host 2026-12-08 (`IP/system/fifo/verification/tools/uvm_fifo.py`, Vivado xsim 2023.2): 270/270 PASS (5 tests x 27 top / set combinations x SV / VHDL tops), every reachable `cg_xfer` bin in the random test, UVM mutants 40/40 (`clr_in_test_mode` left out: DFT pins tied 0). csun.edu 2026-12-11: VCS 270/270, UVM mutants 40/40.

¹¹ Standard host 2026-12-08 (`IP/system/fifo/verification/tools/formal_fifo.py`, SymbiYosys, Yosys 0.60, `smtbmc boolector`, depth 20): 46/46 PASS (BMC + cover, 4 protocols x 6 configurations, no 64-bit on APB), formal mutants 11/11 killed. csun.edu 2026-12-10: VC Formal 54/54 (waiver floors: ECC configurations ≥ 20, others ≥ 32, user decisions 2026-12-09; `vcf/README.md`). Finding `full` + `empty` together for `DEPTH` < 2 + `RL` with prefetch fixed by D-F11 (parameter rule, 2026-12-08); re-run 46/46 (74 min).

¹² Clock enable generators, group 1 (`IP/common/verification/clk/README.md`; glue logic, no bus, no UVM). csun.edu 2026-12-21: lane CB (first run, `--formal`) VC Formal 20/20, every assertion proven and every cover reached; lane CC (after a gate-level bench clock fix, `wide` toggle tests and coverage waivers; RTL unchanged) 426/426: sim 128 (Icarus, Verilator, GHDL, VCS, VCS-MX, Xcelium), coverage 38/38 (≥ 90 % per run, merged 97.67-100 %), lint 48 + parameter checks 6 + Yosys 32, mutants 6/6, DC 48, PrimeTime 72, gate level 48. SAED90 `claude_clk_en_frac` timing accepted (user 2026-12-21, `IP/common/synthesis/comp/known_issues.md`). Open: Vivado / Quartus, xsim / ModelSim on the standard host; `claude_clk_en_frac` Python model.

¹³ Clock gate, group 2 (`claude_tech_pkg`, primitives `claude_clk_{icg,mux_cell,or_cell}` with per-technology leaves, `claude_clk_gate`; `IP/common/verification/clk/README.md`). User 2026-12-21: FPGA leaves = vendor clock buffers, ICG pre-control (`clk & latch(en | te)`), spec v1.1. csun.edu 2026-12-21 lane CD (whole clock group, no `--formal`) 492/492; `clk_gate` share: sim 16 (Icarus, Verilator, GHDL, VCS, VCS-MX, Xcelium), coverage 6/6 (100 %), lint 6 + parameter checks 2 + Yosys 4, mutants 4/4 (simulation), DC 8, PrimeTime 12, gate level 8 (library clock-gating cells on SAED90 / 32 / 14, SKY130). No formal (spec). Group 1 reproduced unchanged in the same lane. Open: Vivado / Quartus (`BUFGCE`, `altclkctrl`), xsim / ModelSim on the standard host.

¹⁴ Integer clock divider, group 3 (`IP/common/verification/clk/README.md`). csun.edu 2026-12-22 lane CE (whole clock group; formal only `claude_clk_div`) 716/716; `clk_div` share 224: sim 64 (Icarus, Verilator, GHDL, VCS, VCS-MX, Xcelium), coverage 18/18 (100 %, 3 constant VHDL items waived), lint 24 + parameter checks 3 + Yosys 16, VC Formal 10/10 (N 2, 3, 4, 5, 7; both clock edges, test mode free), mutants 5/5 (formal and simulation), DC 24, PrimeTime 36, gate level 24. Spec v1.2 corrected the odd-N count. User 2026-12-22: `dft_drc` D14 on odd N's falling-edge copy `b_q` accepted (`clk/lint/waivers.md`). Open: Vivado / Quartus, xsim / ModelSim on the standard host.
¹⁵ Glitch-free clock mux, group 4 (`IP/common/verification/clk/README.md`). csun.edu 2026-12-22 lane CF (whole clock group; formal only `claude_clk_mux2`) 869/869; `clk_mux2` share 163: sim 48 (Icarus, Verilator, GHDL, VCS, VCS-MX at 1 PS resolution, Xcelium), coverage 14/14 (100 %, constant-generic VHDL items waived), lint 18 + parameter checks 4 + Yosys 12, VC Formal 6/6 (handshake invariants on the bound side state, `clk1_i` a random clock), mutants 5/5 (four formal and simulation, one simulation only), DC 16 (`dft_drc` 0 violations, gates' `te_i` = `test_mode_i`), PrimeTime 24, gate level 16. User decisions 2026-12-22: rising-edge enable chains, `RST_SEL` clock in reset (spec v1.3). Open: Vivado / Quartus, xsim / ModelSim on the standard host.
¹⁶ PLL wrapper, group 5 (`IP/common/verification/clk/README.md`). csun.edu 2026-12-22 lane CG (whole clock group, no formal) 1036/1036; `clk_pll` share 173: sim 48 (behavioral model measuring `clk_i`; Icarus, Verilator, GHDL, VCS, VCS-MX, Xcelium), coverage 28/28, lint 18 + parameter checks 21 (per-`TECH` ranges) + Yosys 12, mutants 6/6 (simulation), DC 16 and PrimeTime 24 on the pin-only Liberty model of the ASIC macro (no timing paths; SDC errors fail), no gate level. User decisions 2026-12-22: per-`TECH` ranges, DC + PT on the black box, the model measures `clk_i` (spec v1.4). Open: Vivado / Quartus builds of the vendor leaves, xsim / ModelSim on the standard host.

### 0.3 Verification infrastructure

- [ ] Formal checkers: ~~master-role use of `claude_<proto>_fv`~~ (done 2026-11-28 for all four protocols: `MASTER_IS_ENV=0` + `claude_mst_xfer_fv`, `mst_if/formal/`; `claude_ahb_fv` gained `IDLE_STALL`, `claude_wb_fv` is given `ACK | RTY`); ~~`claude_stream_fv`~~ (done 2026-11-29 with `claude_skid_buffer`, `SRC_IS_ENV` role switch); `claude_ctl_fv`; `claude_evt_fv`; `claude_sideband_fv`; `claude_qch_fv` (Q-channel); `claude_tdr_fv` (TDR front ends); FIFO and Gray-code properties
- [ ] SV BFM tasks (no `interface`, Icarus-safe): ~~stream source/sink~~ (done 2026-11-29, `tasks/tasks_stream.sv`), control-stream driver/monitor, event driver/monitor, `mem_*` initiator responder
- [x] `claude_mem_model`: behavioral SRAM as a `mem_*` target (delays, error ranges, backdoor), `IP/common/verification/models/` — written 2026-11-27 with the APB master adapter (own xorshift32 PRNG: Icarus and xsim cannot share `$urandom` seeding); used by `mst_if` loopback
- [x] Master-adapter system test: 2 master adapters → `bus_matrix_<proto>` (default config) → slave adapters → `claude_mem_model`, all 4 protocols, SV / VHDL / mixed (`IP_SPEC_mem_bus.md`, verification plan) — **done 2026-11-28 on csun.edu**: `verify_mst_if.py --sys`, 32/32 on VCS + Xcelium (`mst_if/sys/`); standard host 36/36 2026-11-29 (xsim, ModelSim, Icarus SV-only)
- [ ] UVM agents (xsim; `tasks/uvm/`): ~~stream source / sink~~ and ~~`mem_*` initiator~~ (done 2026-11-30, `claude_uvm_stream_pkg`, `claude_uvm_mem_pkg`, `claude_uvm_ctl_if`; runner `tools/uvm_common.py`), control stream, event, JTAG host
- [ ] VHDL equivalents of the BFM tasks used by the VHDL benches: ~~stream~~ (done 2026-11-29, `tasks/claude_stream_bfm_pkg.vhd`, bit-identical to the SV BFM)
- [ ] `IP/common/verification/tools/claude_fx.py`, checked bit-exact against `claude_fx_*` RTL (exhaustive at small widths, formal vs. definitions), against TFLite / PyTorch rounding, and against C99 `claude_fx.h`
- [ ] `IP/common/verification/tools/claude_flt.py` (exact, incl. stochastic rounding), cross-checked against SoftFloat, `ml_dtypes`, PyTorch dtypes and the OCP MX reference library; C99 `claude_flt.h`
- [ ] `IP/common/tools/ip_meta.py` (`<ip>.ip.yaml` generation and `--check`, `IP_SPEC_ip_meta.md`); `ip.yaml` for timer / sram / bus_matrix written during their retrofit — tool + `fifo.ip.yaml` done 2026-12-15 (csun.edu PARAMS PASS 235/235, 16 WARN: rule-6 checks that do not fire first, RTL follow-up in handoff); timer and bus_matrix done (2026-12-16 / 17, ip_meta v1.2); sram done 2026-12-17 (ip_meta v1.3: variants, R_ prefix, memory_slave; csun.edu PARAMS PASS 356/356, 107 WARN); open: resources / status readers, regression hook
- [ ] `claude_fx.coef` (FIR / SOS quantization, stability, ordering, scaling, asymmetry check, `// claude coef v1` file + `.h`), `claude_fx.metrics` (SQNR, SINAD, ENOB, THD(+N), SFDR), `claude_fx.cmsis` (checked against host + target CMSIS-DSP); `claude_fx.etsi` reserved (deferred, R11)
- [ ] `claude_fx.chain`: `out_fmt` interface for every math model, `fmt: auto` propagation with `max_w` caps, per-link precision report (`chain_report.md` / `.csv`, sweeps), `lossless: true` static check + `inexact_o` / SAT run-time monitor (`IP_SPEC_fx.md`)
- [ ] Python stream / control-stream drivers for benches (file-based vectors): ~~stream~~ (done 2026-11-29, `tools/claude_stream_vec.py`, `# claude stream vectors v1`)
- [ ] `claude_cmd2bus.py` host library + Tcl encoder + C99 `IP/common/firmware/{include,src}/claude_cmd2bus.{h,c}`; C ↔ Python byte-for-byte encode/decode and CRC cross-checks
- [ ] Shared side-band test template (IRQ, freeze, idle, multi-domain gating, `CLK_GATE_EN` 0/1, Q-channel power gating with UPF-aware sim, DMA req/ack, standard block, tie-off build) and `claude_std_regs.rdl` / `claude_std_regs.h` — `IP_SPEC_sideband.md`
- [ ] Shared dual-port register test template (both ports, collision, ownership) — §16
- [ ] DFT0 waiver template (Verilator `.vlt` entry, `waivers.md` class text, SpyGlass pragma) — §3.9
- [ ] Shared lint port-check helper for `test_mode_i` / `scan_en_i` (`lint.md` item 7)
- [x] Runner covering 0.2 — **done 2026-11-30** as one `verify_<group>.py` per component group (`verify_stream.py`, `verify_mst_if.py`, `verify_mem_if.py`; UVM through `uvm_common.py`) plus `IP/common/verification/tools/regression_common.py` (runs them all for the host, report in `IP/common/verification/regression/`); each new 0.2 component joins its group runner and `regression_common.py` `COMPONENTS`

### 0.4 Phase 0b — bursts and AXI4 (D1)

The `mem_*` adapters are signed off on csun.edu: `BURST_EN=0` must leave them
bit-identical, and the `mem_if` suite is re-run on both hosts.

| Component | Spec | SV | VHDL | Sim | UVM | Lint | Formal | Py | Doc |
|---|---|---|---|---|---|---|---|---|---|
| `mem_*` `BURST_EN` (`mem_len`, `mem_burst`) | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ |
| `claude_axi4_if` (register bridge) | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ |
| `claude_axi4_mem_if` | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ |
| `claude_axi4_mst_if` | ☐ | ☐ | ☐ | ☐ | ☑ | ☐ | ☐ | — | ☐ |
| `claude_axi4_fv` checker + AXI4 BFM | ☐ | ☐ | — | ☐ | ☐ | ☐ | ☐ | — | ☐ |

- [ ] `mem_if` regression re-run, unchanged results with `BURST_EN=0` (standard host and csun.edu)
- [ ] Agent files updated: AXI4 as a fifth protocol (`rtl.md` top-levels, BFM lists, synthesis variant lists)

**Phase 0 exit:** every spec reviewed; every 0.2 / 0.4 component passes sim, lint and
formal in SV and VHDL; `claude_fx.py` matches the RTL; the agent files reference the new
common parts.

---

## Phase 1 — Simple peripherals

| Block | Reqs | Spec | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| gpio | EVT | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| uart16550 | CTL, BD, RTOS (ns16550-compatible) | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| spi_master | CTL, BD | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| i2c_master | CTL, BD | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| pwm | CTL, EVT | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| watchdog | noCTL, DFT-r2 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| syscon (+ pinmux) | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| crc (register wrapper) | CTL | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |

Clock technology cells (common, per-technology leaves like the sram macros; plan §10.3):

| Cell | Spec | SV | VHDL | Sim | Lint | Formal | Leaves (generic / SAED / SKY130 / Xilinx / Altera) | SDC | Doc |
|---|---|---|---|---|---|---|---|---|---|
| `claude_clk_gate` (ICG, test enable, `CLK_GATE_EN` pass-through, FPGA `BUFGCE` / `ALTCLKCTRL` mapping; `.agents/IP_SPEC_clk.md` v1.1) | ☑ | ☑ | ☑ | ☑c¹³ | ☑c¹³ | — | ☑c¹³ generic / SAED / SKY130, ☐ Xilinx / Altera (standard host) | ☑c¹³ | ☑ |
| `claude_clk_mux2` (glitch-free, test select; `.agents/IP_SPEC_clk.md` v1.3) | ☑ | ☑ | ☑ | ☑c¹⁵ | ☑c¹⁵ | ☑c¹⁵ | ☑c¹⁵ generic / SAED / SKY130, ☐ Xilinx / Altera (standard host) | ☑c¹⁵ | ☑ |
| `claude_clk_div` (integer N, odd 50 %, test bypass; `.agents/IP_SPEC_clk.md` v1.2) | ☑ | ☑ | ☑ | ☑c¹⁴ | ☑c¹⁴ | ☑c¹⁴ | ☑c¹⁴ generic / SAED / SKY130, ☐ Xilinx / Altera (standard host) | ☑c¹⁴ | ☑ |
| `claude_clk_pll` (generic model, Xilinx MMCM / Altera PLL / ASIC black box; `.agents/IP_SPEC_clk.md` v1.4) | ☑ | ☑ | ☑ | ☑c¹⁶ | ☑c¹⁶ | — | ☑c¹⁶ generic model / ASIC pin model, ☐ Xilinx / Altera (standard host) | ☑c¹⁶ | ☑ |

- [ ] Each comms IP: back-door directed test (DMA-style descriptor sequence driven by the control-stream BFM)
- [ ] Each `CTL` IP: dual-port register template test passes
- [ ] Each `STR` processing IP: bus-mode test (same vectors through `DIN`/`DOUT`, bit-exact with stream mode and the golden model) plus `DIN_OVF`/`DOUT_UNF` flag tests
- [ ] watchdog: test proves no control-stream path exists; DFT test (internal reset blocked in test mode)

**Phase 1 exit:** all rows through Step 8; clock cells verified on every leaf.

---

## Phase 2 — Bus masters, debug access, bring-up

| Block | Reqs | Spec | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| jtag_tap (IEEE 1149.1-2013 conforming; TEST_CTRL, debug lock, YAML opcode table; `TAP_IMPL` adapters) | DFT-r1 | ☐ | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ | ☐ | ☐ |
| jtag2bus (+ burst mode = jtag_dma, D5) | MST | ☐ | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ | ☐ | ☐ |
| jtag_ops (special-operations dispatcher, handler port, discovery opcodes) | — | ☐ | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ | ☐ | ☐ |
| uart2bus | MST | ☐ | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ | ☐ | ☐ |
| spi_slave (to bus master; mailbox mode) | MST, CTL, BD | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| i2c_slave | MST, CTL, BD | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| bus bridges (generated: slave adapter → `mem_*` → master adapter) | — | ☐ | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ | ☐ | ☐ |
| bus CDC bridge | — | ☐ | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ | ☐ | ☐ |
| bus RDC / isolation fence | DFT-r2 | ☐ | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ | ☐ | ☐ |
| bus clock-enable bridge | — | ☐ | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ | ☐ | ☐ |
| bus mux (N:1) | — | ☐ | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ | ☐ | ☐ |
| bus demux / decoder + default slave | — | ☐ | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ | ☐ | ☐ |
| register slice | — | ☐ | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ | ☐ | ☐ |
| bus timeout watchdog | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| bus_monitor / perf counters | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| error injector (verification IP) | — | ☐ | ☐ | — | ☐ | ☐ | ☐ | — | — | ☐ | — | — | — | ☐ |

SoC tooling and first SoC:

- [ ] Boundary-scan generator: BSR cells from a pad-list YAML, BSDL writer, verified against the TAP (§3.9, §9)
- [ ] SoC generator v1 (`SoC/tools/gen_soc.py`): YAML → SV + VHDL top, `soc.h`, linker script, SystemRDL address map, DFT port routing, pad list
- [ ] JTAG host BFM + OpenOCD configuration / Tcl for jtag2bus
- [ ] 1149.1 conformance suite (simulation) + generated BSDL checked; DFT Compiler BSD `check_bsd` on csun.edu (license permitting)
- [ ] Host Python library for uart2bus / jtag2bus / spi_slave (shared `cmd2bus` client)
- [ ] **D10 decision:** first reference SoC (deferred by the user; SoC-0 is the candidate)
- [ ] First SoC assembled from the generator; directed SoC tests driven over uart2bus / jtag2bus
- [ ] First SoC on FPGA: Zybo-Z7-10 and DE0-Nano-SoC constraints, hardware smoke test
- [ ] csun.edu: first SoC through DC with **scan insertion**, TestMAX ATPG (stuck-at + transition coverage reported), boundary-scan and ATPG pattern gate-level simulation

**Phase 2 exit:** a host PC reads and writes every Phase 1 peripheral through each of the
three debug paths, in simulation and on both boards; the SoC netlist has scan chains and
a working JTAG / boundary-scan chain.

---

## Phase 3 — Small CPU, interrupts, DMA, FreeRTOS

| Block | Reqs | Spec | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| rv_tiny (RV32I/E + M, C, Zicsr, Zicntr; opt. Zfinx, U+PMP) | MST, RTOS | ☐ | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| riscv_dm + dtm (debug spec 0.13.2) | MST | ☐ | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ | ☐ | ☐ |
| irq_ctrl (PLIC-compatible, D4) | RTOS | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| clint (SiFive layout) | RTOS | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| reset_ctrl | DFT-r2 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| boot ROM | DFT-r5 | ☐ | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| rtc | DFT-r1 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| dma (MM2S/S2MM, 2-D, linked list, back-door ports, `CTL`/`WAIT` descriptors) | MST, STR, EVT | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |

CPU-specific verification (in addition to the 12 steps):

- [ ] RVFI trace port on rv_tiny
- [ ] `riscv-arch-test` (I, M, C, Zicsr) pass, SV and VHDL
- [ ] Lock-step comparison against Spike or Sail
- [ ] `riscv-formal` through RVFI (SymbiYosys)
- [ ] riscv-dv random instruction tests (xsim, if practical)
- [ ] Interrupt-latency figure measured and documented (§12.1)
- [ ] GDB + OpenOCD debug session works through `riscv_dm` (halt, step, breakpoints, memory)

RTOS (§12.1):

- [ ] Check FreeRTOS RV32E support (decides whether RV32E is an RTOS configuration)
- [ ] FreeRTOS port: `FreeRTOSConfig.h`, chip-specific extensions header, CLINT tick
- [ ] FreeRTOS demos: blinky, full demo task set, DMA + UART + IRQ demo
- [ ] FreeRTOS demos in the regression (Verilator; xsim for the VHDL core) and on both boards
- [ ] Tickless idle: `wfi` + core clock gating with `mtime` on the always-on clock

SoC:

- [ ] SoC-1 "Tiny MCU" generated, C firmware tests for every peripheral, FPGA and csun.edu flows

**Phase 3 exit:** SoC-1 boots from ROM, runs FreeRTOS on both boards and in simulation,
and is debuggable with GDB.

---

## Phase 4 — DSP chain, FPU, motor control

Infrastructure:

| Block | Reqs | Spec | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| claude_dsp_shell (bypass, double-buffered coefs, stats) | CTL, STR, EVT | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| stream_switch (safe re-route, fan-out) | CTL, STR | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| event_router (level inputs from IRQ / DMA-req lines, `irq_o` on selected outputs) | CTL, EVT | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |

Math blocks (each also needs its golden model checked off in the Reqs list below the table):

| Block | Reqs | Spec | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| nco / dds | CTL, STR, GM | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| cic (decimator / interpolator) | CTL, STR, GM | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| halfband (↓2 / ↑2) | CTL, STR, GM | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| fir (incl. polyphase, CIC compensation preset) | CTL, STR, GM | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| iir_biquad | CTL, STR, GM | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| cordic | CTL, STR, GM | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| mixer / ddc | CTL, STR, GM | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| fft (streaming + memory-based) | CTL, STR, GM, DFT-r5 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| mag_log | CTL, STR, GM | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| g711 (μ-law / A-law ↔ sint16 / q1.15) | CTL, STR, GM | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| moving_avg / stats | CTL, STR, GM | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| div / sqrt | CTL, STR, GM | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| fpu_core — SP (D13 default) | SF | ☐ | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ | ☐ | ☐ |
| fpu_core — DP / SP_DP | SF | ☐ | — | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ | ☐ | ☐ |
| fpu_core — `HAS_FP16` (Zfh / Zfhmin), `HAS_BF16` (Zfbfmin) | SF | ☐ | — | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ | ☐ | ☐ |
| fpu_stream (incl. int / Q ↔ float) | CTL, STR, SF | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| fpu_reg | CTL, SF | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |

Data sources and sinks for the chain:

| Block | Reqs | Spec | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| pdm_rx | CTL, BD, STR | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| i2s (TX + RX, TDM) | CTL, BD, STR | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |

Motor control:

| Block | Reqs | Spec | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| pid | CTL, STR, EVT, GM | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| qei | CTL, EVT | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| adc_seq | CTL, BD, STR, EVT | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |

Golden models and chain tooling:

- [ ] Golden model, float reference and SQNR report for every GM block: nco, cic, halfband, fir, iir_biquad, cordic, mixer, fft, mag_log, moving_avg, div/sqrt, pid
- [ ] Every GM block's regression covers Q1.15, one wider Q format and integer mode
- [ ] SoftFloat binding (Python or DPI) + TestFloat vector runner for the FPU
- [ ] Chain YAML format; generator emits both a static chain and a switch-based cluster (D6)
- [ ] Chain golden model built from the per-block models; end-to-end chain tests
- [ ] Filter design helpers (CIC compensation, halfband, biquad coefficients) in Python
- [ ] Each DSP block: control from the bus **and** from the control stream (ring), incl. `SYNC` writes at frame boundaries

SoCs:

- [ ] Audio / sensor DSP SoC (without NPU): PDM → CIC → halfband → FIR → IIR → FFT → mag_log, with a DMA capture tap
- [ ] Motor-control SoC: PWM → event router → adc_seq → PID → PWM loop with no CPU in the loop

**Phase 4 exit:** both SoCs run their chains bit-exact against the chain model in
simulation and on hardware; the FPU passes TestFloat in SP (and DP where built).

---

## Phase 5 — Security

| Block | Reqs | Spec | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| sha256 (+ HMAC) | CTL, STR, DFT-r7 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| aes (ECB/CBC/CTR/CFB/OFB) | CTL, STR, DFT-r7 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| aes GCM (GHASH) | CTL, STR | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| trng (ring oscillators + SP 800-90B health tests) | DFT-r4 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| drbg (CTR_DRBG) | DFT-r7 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| key_store / otp_ctrl | noCTL, DFT-r7 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| bus firewall / TrustZone-lite (`mem_prot`) | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| lifecycle / secure debug | DFT-r7 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |

- [ ] NIST vectors (AES, SHA-256, HMAC, CTR_DRBG) + Python reference (`hashlib` / `cryptography`) in every regression
- [ ] Key-clearing-on-test-mode directed tests (DFT rule 7) for every DFT-r7 block
- [ ] Proof that keys cannot be read by software or reached by any control stream / DMA (tests, plus formal where practical)
- [ ] Ring-oscillator technology leaves (FPGA and ASIC) for the TRNG; stopped in test mode
- [ ] DMA-driven bulk encryption demo (MM2S → aes → S2MM)

**Phase 5 exit:** every crypto block passes its NIST vectors on both languages; no key
leaves the key store through software, DMA, debug or scan.

---

## Phase 6 — Large blocks

| Block | Reqs | Spec | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| NPU-0 vector MAC | CTL, STR, GM, ML | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| NPU-1 GEMM (systolic array, scratchpad, descriptors) | CTL, STR, MST, GM, ML, DFT-r5 | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| NPU-2 CNN (conv2d, depthwise, pooling, activation LUT) | CTL, STR, MST, GM, ML | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| rv_core (RV32IMAC + Zicsr + Zifencei, 5-stage, U + PMP) | MST, RTOS | ☐ | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| rv_core caches + TCM (AXI4 bursts) | MST, DFT-r5 | ☐ | — | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | — | ☐ | ☐ | ☐ |
| fpu_rv (F/D, `mstatus.FS`) + coprocessor port | SF, RTOS | ☐ | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| qspi_xip | MST, CTL, BD | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| vga / video | MST, CTL, EVT, DFT-r5 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| mbist_ctrl (shared; sram March C- engine behind it) | DFT-r5 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| ila / logic analyzer | CTL, DFT-r5 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| mailbox / hw_semaphore | RTOS (SMP) | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |

NPU software and checking (§8.1):

- [ ] Compiler internal graph + descriptor / weight-blob writer + C runtime
- [ ] TFLite front end (int8 `.tflite`)
- [ ] PyTorch front end (PT2E / `torch.export` and eager `torch.ao.quantization`)
- [ ] `REQUANT_MODE` `TFLITE` and `TORCH` both bit-exact against the golden model
- [ ] Three-way checks per layer and per model: RTL ↔ model (bit-exact), model ↔ TFLite reference kernels (bit-exact), model ↔ PyTorch reference (bit-exact, or documented ≤ 1 LSB exceptions)
- [ ] Reference models exported from **both** frameworks: keyword spotting (DS-CNN), small image model, MLP; accuracy equal to the frameworks' quantized models

rv_core verification and RTOS:

- [ ] `riscv-arch-test` I, M, A, C, F, D, Zicsr, Zifencei; lock-step vs Spike / Sail; `riscv-formal`
- [ ] FreeRTOS on rv_core, including FPU context (lazy save through `mstatus.FS`)
- [ ] Zephyr SoC + board definition, devicetree generated from the SoC YAML
- [ ] Zephyr drivers: stock (CLINT, PLIC, ns16550) + thin wrappers over the Claude C99 drivers
- [ ] Zephyr kernel-test subset (threads, semaphores, timers, interrupts, FPU sharing) in regression and on hardware
- [ ] Firmware builds `rv32imafdc_zicsr` / `ilp32d` and `rv32imafc` / `ilp32f`; ARM hard-float examples

SoCs:

- [ ] Audio / sensor SoC with the NPU: keyword spotting end to end
- [ ] Secure application SoC: rv_core + rv_tiny security controller + crypto + firewall + lifecycle + qspi_xip + VGA
- [ ] Secure boot ROM flow: hash (SHA-256) and verify (HMAC first; PKA in Phase 7), then jump

**Phase 6 exit:** keyword spotting matches TFLite and PyTorch on hardware; rv_core runs
FreeRTOS and the Zephyr kernel tests; the secure SoC boots only signed images.

---

## Phase 7 — Advanced (later)

| Block | Reqs | Spec | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| pka (RSA modexp, ECC P-256 / Curve25519) | CTL, DFT-r7 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| lbist (PRPG + MISR) | DFT-r1 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| can (2.0B, FD later) | CTL, BD | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| clic-lite (for rv_tiny) | RTOS | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| NPU-3 (TFLite 16x8, int4 weights + group scales, sparsity, coprocessor instructions) | CTL, STR, GM, ML | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| NPU-4 (bf16, fp8_e4m3 / fp8_e5m2, OCP MX mxfp8/6/4 + mxint8, then nvfp4) | CTL, STR, GM, ML, SF | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| tamper / glitch monitor | DFT-r4, DFT-r7 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |

- [ ] Secure boot with PKA signature verification

---

## Retrofit track (existing IP; runs alongside the phases, needs csun.edu re-runs)

These change signed-off RTL, so each is a planned revision with its full csun.edu re-run
(Signed-Off Code Rule), never a side effect of other work.

- [x] **timer:** DFT ports + rule checklist; control-stream port (`CTL_PORT`, D11, default 0 keeps today's behavior); README, regression, csun.edu re-runs; new tag. **In progress 2026-12-16 (user: "there are no existing users yet"):** full side-band retrofit done in the RTL, benches, formal, UVM, model, firmware and docs (`irq_o` standard IRQ only, `evt_underflow_o` + `EVT_EN`, `dbg_freeze_i`, `idle_o`, `test_mode_i` / `scan_en_i`, standard block, `claude_<proto>_if_err`, 4 KiB window; no `CTL_PORT`, tick input or gating: user decision 2026-12-16); csun.edu re-verification lane AG PASS 2026-12-16; OSS set re-run on csun.edu 2026-12-17 (lanes AN / AO); ModelSim + xsim directed 16/16 and xsim UVM PASS, Vivado (226 LUT / 198 FF, WNS +5.734 ns) and Quartus (198 regs) PASS on the standard host 2026-12-17; firmware cross build ARM + RISC-V PASS 2026-12-18; version 1.0.0 (`STD_VERSION` 0x0001_0000) 2026-12-18 for tag `timer-v1.0.0`: standard-host full regression 118/118 PASS 2026-12-18; csun.edu half of item 13 done 2026-12-19 (lane AS, same results as lanes AG / AU / AV); committed 17cebbf, tagged `timer-v1.0.0` 2026-12-21 (pushed)
- [ ] **sram:** DFT ports + rules 2 and 5 (memory bypass / observation in test mode, BIST reachable from `mbist_ctrl`); factor SECDED out to `claude_ecc` (common); csun.edu re-runs; new tag **Started 2026-12-16 (user):** full side-band retrofit: register port (`claude_<proto>_if_err`, standard block), old control pins replaced by registers / `irq_o` / `evt_*_o` (BIST and power pins kept), `claude_ecc`, test-mode bypass register; design in `IP/system/sram/doc/spec.md`. **Code and csun.edu re-verification done 2026-12-17 (lanes AI + AJ):** regression 2844/2844 (sim, UVM, mutants, formal 26/26, SpyGlass, firmware, coverage 163/163 with `tgl` waivers), DC / PT PASS except the accepted SAED90 timing, gate level 24/24 + 8 SAED90 known, power 48/48 + 4 SAED90 skipped; `sram/README.md`. Open-source set on csun.edu PASS 2026-12-17 (lanes AP / AR; Verilator skips `test_sideband`); `sram.ip.yaml` PARAMS PASS 356/356 (ip_meta v1.3). xsim directed 20/20 + 4 SKIP on the standard host 2026-12-17 (no ModelSim flow; UVM is VCS / Xcelium only). Vivado 24/24 and Quartus 24/24 on the standard host 2026-12-17; firmware 167/167 with the ARM + RISC-V cross builds 2026-12-18. **2026-12-18 `sram_macro_dp_altera` `clock1` fix** (SV + VHDL, found by the fifo `--fpga` run): standard host re-verified (xsim ALTERA 8/8, Quartus 24/24, lint, Verilator 4/4, regression `--collect` 552/552); csun.edu half done 2026-12-19 / 21 (SpyGlass 24/24 incl. the `*_altera` projects, VC Formal, `--collect`; handoff csun item 12). Version 2.0.0 (`STD_VERSION` 0x0002_0000) 2026-12-18 for tag `sram-v2.0.0`: standard-host full regression 552/552 PASS 2026-12-18; csun.edu full re-run 2026-12-19 / 21 (lanes AS / AY / AW): regression 2836/2844, FAIL only on 3 formal jobs (inconclusive on a loaded host; not re-run, no RTL change since their 2026-12-17 pass) and UVM coverage `sram_axi4l` VHDL 89.56 < 90 (open, user); DC / PT / GLS / power as before; `sram/README.md`. Committed 17cebbf, tagged `sram-v2.0.0` 2026-12-21 (pushed). UVM coverage 89.56 waived (bit 16 constant, user 2026-12-21); csun lane CA 2026-12-21: sim 1040/1040, UVM 1440/1440, mutants 9/9, coverage 163/163, `--collect` 2841/2844 (FAIL only the 3 formal jobs not re-run)
- [ ] **bus_matrix:** DFT ports + rule checklist; AXI4 (full) variant after Phase 0b; csun.edu re-runs; new tag **Started 2026-12-17 (user):** minimal side-band retrofit: `idle_o`, `test_mode_i` / `scan_en_i`, parameter checks; no registers / `irq_o` / `dbg_freeze_i` / events (documented exceptions, `bus_matrix/doc/spec.md` "Side-band"); code, benches, UVM, formal, docs done; csun.edu lane AL PASS 2026-12-17 (regression 123/123, formal, DC + dft_drc, STA, GLS, power); `bus_matrix.ip.yaml` v1.1.0 PARAMS PASS (ip_meta v1.2, 8 WARN); open-source set on csun.edu PASS (lane AM, SymbiYosys P7 / P8); standard host 2026-12-18: Icarus / GHDL / ModelSim / xsim directed 24/24 (113 checks) and xsim UVM 5/5 PASS; Vivado 8/8 and Quartus 8/8 (AHB included) PASS 2026-12-18; open: tag
- [x] **`claude_ahb_mem_if.sv` / `claude_axi4l_mem_if.sv` — edited 2026-11-27 and 2026-11-30 (user-approved); csun.edu re-verification done 2026-12-05 (`verify_mem_if.py` 32/32, sram regression 2749/2749, sram DC as before; `mem_if/README.md`):** one `?:` of enum values per file rewritten as `if` / `else` so Icarus 12 compiles them (needed for the master-adapter loopbacks on Icarus); `claude_ahb_mem_if.sv` `lane_mask`: `return` replaced by the assignment form (rtl.md 4g, Yosys `read_verilog`). Behaviour is unchanged. **Next time on csun.edu:** `verify_mem_if.py --sim all --formal --lint` (both protocols, both languages) and the sram regression (its AHB and AXI4-Lite tops use these adapters); update the signed-off records. Also queued in `.agents/handoff.md`, "csun.edu: DO THESE FIRST".
- [x] **`tasks_stream.sv` (shared stream bench include) — edited 2026-11-29 for Icarus; csun.edu re-run done 2026-12-05 (56/56 PASS, `stream/README.md` "Re-run"):** string-valued `?:` task arguments (Icarus 13.0-devel `ivl` crash), `continue`, task `return` and `$fgets` into a `string` rewritten; behaviour unchanged, corrupt vectors still reported. Standard host 60/60 after the fix. **Next time on csun.edu:** `verify_stream.py --sim all --coverage --mutants --gls --jobs 3` (formal, DC, PrimeTime and SpyGlass do not compile it); update `stream/README.md` and mark `claude_skid_buffer` Sim `☑c` (0.2, footnote ²). Also queued in `.agents/handoff.md`, "csun.edu: DO THESE FIRST".
- [x] **`mst_if/sys/sys_tests.sv` (master-adapter system test) — edited 2026-11-29 for xsim; csun.edu `--sys` re-run done 2026-12-05 (32/32 PASS, VCS 16 + Xcelium 16):** every `fork` branch named (`begin : g_fork_<n>`; Vivado xsim 2023.2 crashed its kernel on unnamed branches); behaviour unchanged. **Next time on csun.edu:** `verify_mst_if.py --sys` (VCS + Xcelium, 32 runs); update `mst_if/README.md`. Also queued in `.agents/handoff.md`, "csun.edu: DO THESE FIRST".
- [x] **UVM on VCS (skid buffer, master and memory adapters) — written 2026-11-30 on xsim; VCS done 2026-12-05 (290/290, mutants 13/13; runner: UVM library compiled first; skid bench `cg_last` per_instance, user-approved):** `uvm_common.py --sim vcs` (290 tests) and `--sim vcs --mutants` (13); then mark the UVM cells `☑c`. Also queued in `.agents/handoff.md`, "csun.edu: DO THESE FIRST".
- [x] **csun.edu, first runs for the master adapters (`mst_if`):** VCS + Xcelium, SpyGlass lint, Design Compiler and PrimeTime (SAED90/32/14, SKY130 ss/tt/ff), VC Formal harnesses, gate-level simulation — **done 2026-11-28** for all four (306/306, see 0.2 footnote ¹)
- [x] **master adapters, csun.edu:** code coverage (`verify_mst_if.py --sim vcs --coverage`: every run >= 90 after reviewed waivers, `mst_if/coverage_waivers.txt`; every adapter merged >= 90) and Design Compiler `dft_drc` (`--dc`, 0 violations, every flop scan-ready, 32 netlists); pure-VHDL benches in line with the SV ones and run on VCS (`--sim vcs_vhdl`) — **done 2026-11-28**
- [ ] **common bridges / adapters:** no DFT ports needed (no state or only bus state), confirm in their docs; `mem_*` `BURST_EN` covered in Phase 0b

---

## Open items

- [ ] D10: first reference SoC (deferred until Phases 0–2 are further along)
- [ ] csun.edu: confirm licenses for SpyGlass DFT, DFT Compiler and TestMAX (if one is missing, the other check has to pass; `lint.md` item 7, `synthesis.md`)
- [ ] FreeRTOS RV32E support (Phase 3)
- [x] **sram / bus_matrix SAED32 design-rule fix (user-approved 2026-11-28):** `set_ideal_network -no_propagate` + DC-only SAED32 `set_max_capacitance 5.0`; STA now fails on design-rule violators (`IP/common/synthesis/designcompiler/drv_check.py`; sram excludes its vendor macro pins). DC, STA, gate-level and power re-run on all PDKs: bus_matrix SAED32 174 -> 0, sram SAED32 logic ~500 -> 0. bus_matrix gate-level now uses the corrected SAED90 cell models and its DC runner fails when a netlist is not written. bus_matrix SAED90 setup -0.56 -> -0.81 ns accepted (user 2026-11-28); sram SKY130 ss marginal BIST max_capacitance (SKY130 pin-capacitance ranges) fixed with a DC-only 5 % derate of the library max_capacitance
- [ ] Later (user 2026-11-27, deferred): parity / ECC on stream and control-stream payloads (functional safety); RISC-V trace interface (E-Trace) for rv_core
- [ ] Lint: check that every range-limited parameter has an elaboration check (`IP_SPEC_sideband.md` rule 6); synthesis SDC: 40 % input / output delay budgets on every IP port (IP boundary timing)
- [x] When `IP_SPEC_fx.md` is approved: `rtl.md` gets the math-IP coding rules (R13: narrowing only through `claude_fx_conv`, signedness, VHDL `resize`), `lint.md` makes width warnings errors for math IP, `rdl.md` adds the `fx_fmt` / `flt_fmt` field properties and generated conversion helpers (R12) — **done 2026-11-27** (rtl.md §4e, lint.md item 8, rdl.md item 3b)
- [x] When `IP_SPEC_ctl_stream.md` is approved: `rdl.md` / regfile template gains the `rd_peek` input (side-effect-free read, used by non-owner port B reads and by the side-band debug freeze) and pulls in `claude_std_regs.rdl` at `0xFC0` — **done 2026-11-27** (rdl.md items 3 / 3a)
- [x] When `IP_SPEC_sideband.md` is approved, apply its clock-gating rules to the agent flow: `rtl.md` (explicit register enables, `claude_clk_gate` branches, `CLK_GATE_EN`, `idle_<dom>_o` / `wake_<dom>_o`), `synthesis.md` (DC `set_clock_gating_style` / `-gate_clock`, gated-flop report, generated clocks for branches), `power.md` (report the saving; `<ip>_power.upf` with Q-channel, isolation clamps, `RET_REGS`, VC LP), `directed_tests.md` / `uvm.md` (run with `CLK_GATE_EN` = 0 and 1, power-manager BFM) — **done 2026-11-27** (rtl.md §4d, synthesis.md, power.md, directed_tests.md, uvm.md, lint.md item 9)
