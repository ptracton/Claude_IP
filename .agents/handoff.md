# Handoff — updated 2026-12-22 (csun.edu: clock cells group 5 `claude_clk_pll` PASS, lane CG 1036/1036, uncommitted; groups 3 + 4 committed + pushed f1d130d after lanes CE 716/716 and CF 869/869). Earlier 2026-12-21 night (csun.edu: clock cells group 2 PASS, lane CD 492/492; committed by the user). Earlier 2026-12-21 evening (csun.edu: clock cells group 1 PASS, lanes CB + CC; sram coverage waiver re-run lane CA PASS; committed 67a5757). Earlier 2026-12-21 (csun.edu: queue items 12 + 13 done, committed 17cebbf, tags timer-v1.0.0 / sram-v2.0.0 / fifo-v1.0.0 pushed; see the first section). Earlier: 2026-12-19 (standard host: full timer / sram / fifo regressions at the release versions 118/118, 552/552, 1311/1311; timer `run_regression.py` summary fix; csun item 13 standard-host half done). Earlier: 2026-12-18 evening (standard host: sram `clock1` RTL fix + csun queue item 12; `verify_comp.fpga_flow` keys + `quartus_sv.py` moved to IP/common; fifo `--fpga` 64/64, fifo regression 1311/1311, sram regression 552/552, IP/common 2143/2143; tool scratch cleaned; all uncommitted since cc44b48). Earlier: 2026-12-17 evening (open-source sets re-run on csun.edu for timer / sram / bus_matrix; ip_meta v1.3 + sram.ip.yaml; all uncommitted since c29e60a). Earlier: 2026-12-17 (bus_matrix side-band retrofit + ip_meta v1.2 + shared DC DFT steps, csun lane AL PASS, uncommitted; sram side-band retrofit: code done, csun.edu re-verification PASS lanes AI + AJ, regression 2844/2844, uncommitted; timer side-band retrofit, csun lane AG PASS; timer retrofit: rule-6 checks + SystemRDL, timer.ip.yaml PARAMS PASS, lane AF stopped;  ip_meta.py + fifo.ip.yaml, PARAMS PASS with 16 warnings; OSS CAD Suite allowed on csun.edu, timer open-source set PASS lane AE; bus_matrix csun.edu re-verification PASS, lane Z 2026-12-13; timer csun.edu re-verification PASS, lane Y; IP/common csun.edu regression 2419/2419 PASS, lane X 2026-12-12; standard-host rules review of the fifo model: uvm_fifo.py xsim include fix, csun lane W UVM PASS; fifo UVM scoreboard moved onto fifo_model, csun lane V PASS; behavioural model done on csun: lane U PASS, lint + formal stale flags accepted; uncommitted); fifo Step 11 power done; csun queue empty: items 9, 10 done); 2026-12-10 (fifo Step 10 done on csun); 2026-12-08 (fifo_sync_<proto> Steps 1-9); 2026-12-07 (standard-host re-run queue cleared); 2026-11-29 (standard host: mst_if + skid buffer; csun.edu queue); master adapters 2026-11-28; SRAM sections below from 2026-11-25

## csun.edu session 2026-12-19 / 21 (done 2026-12-21; committed 17cebbf; tagged timer-v1.0.0, sram-v2.0.0, fifo-v1.0.0) — read first
**Result (2026-12-21):** csun queue items 12 + 13 done (removed from the queue below). Final
reports: timer PASS (lanes AS / AU / AV); sram `--collect` 2836/2844; fifo 1658/1662;
IP/common 3178/3179; bus_matrix 124/124 + GLS 16/16 + power 16/16. Every FAIL left is one of:
- formal not re-run (user rule 2026-12-21; earlier passes noted in the READMEs): fifo 4 ECC
  jobs (54/54 2026-12-11), sram `dp_sync` sv/vhdl + `dp_async` vhdl (26/26 2026-12-17, lane AI),
  if_err `claude_apb_if_err_syn_default_vhdl` (2026-12-12, lane X);
- ~~open for the user~~ (decided 2026-12-21): fifo PT SKY130 ss_100C `fifo_sync_axi4l_sram`
  -0.000 ns **accepted** (`known_failures`; `judge_sta` now reads a -0.000 slack as negative,
  `verify_mst_if.py` mtime kept with the user's OK; KNOWN at the next fifo DC + STA run); sram UVM
  coverage `sram_axi4l` VHDL 89.56 **waived** (read-data bit 16 constant at 2.0.0,
  `coverage_waivers.txt`); **lane CA** (14:46-16:04) PASS: sim 1040/1040, UVM 1440/1440,
  mutants 9/9, coverage 163/163, `--collect` 2841/2844 (FAIL only the 3 sram formal jobs above;
  recorded in the sram README, `report.md`, the checklist).
- **Clock cells (user 2026-12-21):** spec `.agents/IP_SPEC_clk.md` v1.0 approved (D-C1 … D-C7;
  glue logic, no bus / std_regs / firmware). Group 1 (enable generators) committed 67a5757:
  RTL `claude_clk_en_{div,frac,tick}.{sv,vhd}`, benches + formal harnesses in
  `IP/common/verification/clk/`, runner `verify_clk.py` (verify_comp group `clk`, joined
  `regression_common.py` as `clk`), `clk/README.md`, `clk/coverage_waivers.txt`. **csun.edu
  PASS 2026-12-21:** lane CB (first full run, `--jobs 1`): formal 20/20 proven, 49 other FAIL;
  fixed: gate-level bench clock (high 2 / low 8 ns under `CLAUDE_POSTSYN`: inputs at the falling
  edge had only 5 ns vs the 7 ns DC constraint), SV `wide` toggle tests, coverage waivers
  (constant items only); SAED90 `en_frac` timing (-1.04 … -1.62 ns, input -> `acc_q`) accepted
  by the user (`known_failures`, `IP/common/synthesis/comp/known_issues.md`). Lane CC (no
  `--formal`, RTL unchanged): 426/426 (`clk/README.md` Results; checklist footnote 12). Open:
  Vivado / Quartus + xsim / ModelSim on the standard host (`verify_clk.py --sim local --lint
  --fpga --mutants`).
- **Clock cells group 2 (2026-12-21, uncommitted):** `claude_tech_pkg`, primitives
  `claude_clk_{icg,mux_cell,or_cell}` (wrapper + leaf per TECH; SKY130 leaves SV only),
  `claude_clk_gate`, `synthesis/clk/claude_clk_gate.sdc`, bench + shared clock checker
  `clk/tb/claude_clk_checker.*`, `clk/lint/blackbox/claude_clk_leaf_stubs.vhd`,
  `clk/lint/waivers.md`. User decisions: FPGA leaves = vendor clock buffers (`BUFGCE` /
  `BUFGMUX_CTRL`, `altclkctrl`), ICG pre-control (`clk & latch(en | te)`; SAED90/32
  `CGLPPRX2` / `CGLPPRX2_RVT`) -> spec v1.1. Shared runner edits (opt-in keys, other
  components unaffected): `verify_comp.py` (`dc_tech`, `dc_sdc`, `dc_link_libs`,
  `ghdl_synth_flags`), DC `synth.tcl` (`COMP_SDC`, `COMP_LINK_EXTRA`, `SCAN_CLK`, `ICG_OK`),
  PT `sta.tcl` (`PT_LINK_EXTRA`), `verify_mst_if.judge_dft_drc` (clock-gating-cell-only D8 =
  n/a). Pre-runs `--comp clk_gate`: 38/38 (sims, coverage 100 %, lint, mutants 4/4) and
  DC / STA / GLS 28/28. **Record run: lane CD PASS 492/492** (`~/claude_ip_logs/laneCD.sh`, whole
  group, no `--formal`; results copy `cd_clk_results.log`; group 1 unchanged); recorded in
  `clk/README.md` Results and checklist footnote 13. Open: Vivado / Quartus, xsim / ModelSim
  (standard host). Group 2 committed and pushed by the user 2026-12-22.
- **Clock cells group 3 (2026-12-22, uncommitted):** `claude_clk_div.{sv,vhd}` (counter +
  `a_q`, odd N: falling-edge copy `b_q` + `claude_clk_or_cell`; test bypass via
  `claude_clk_mux_cell`), `synthesis/clk/claude_clk_div.sdc` (`-edges {1 N+1 2N+1}`), benches
  `tb_claude_clk_div.{sv,vhd}`, formal `clk/formal/claude_clk_div_fv{,_bind}.sv` (both clock
  edges, test mode free), spec v1.2 (odd-N count correction, SDC, reset/N = 1 details).
  User decision 2026-12-22: `dft_drc` D14 on odd N's `b_q` accepted (`dc_dft_ok`,
  `clk/lint/waivers.md`). Runner edits: `verify_comp.py` `formal_clock`, `dc_dft_ok`;
  `verify_mst_if.judge_dft_drc` accepts "1 sequential cell has" (one-flop designs) + dft_ok.
  Pre-runs `--comp clk_div`: Icarus / GHDL / Verilator 8/8 each, formal 10/10, mutants 5/5,
  coverage 34/34, STA / GLS all PASS, DC PASS after the D14 decision. **Lane CE PASS 716/716**
  2026-12-22 09:07 (`~/claude_ip_logs/laneCE.sh`, whole group, formal only `claude_clk_div*`;
  results copy `ce_clk_results.log`); recorded in `clk/README.md` Results and checklist
  footnote 14.
- **Clock cells group 5 (2026-12-22, lane CG PASS, uncommitted):** `claude_clk_pll.{sv,vhd}` (wrapper, per-TECH
  range checks in integer kHz), `claude_clk_pll_generic.*` (behavioral model, simulation
  only), `claude_clk_pll_{xilinx,altera}.*` (MMCME2_ADV, altera_pll; untested until the
  standard host), lint stubs `clk/lint/blackbox/claude_clk_pll_{asic,xilinx,altera}.sv` (+
  VHDL entities in `claude_clk_leaf_stubs.vhd`), Liberty pin model
  `IP/common/synthesis/clk/claude_clk_pll_asic.lib`, SDC `claude_clk_pll.sdc`, benches
  `tb_claude_clk_pll.{sv,vhd}`, spec v1.4. User decisions 2026-12-22: per-TECH ranges
  (Xilinx 7-series MMCM -1, Cyclone V, generic / ASIC sanity); DC + PT on the black box (pin
  model, no GLS); the model measures clk_i (lock after SIM_LOCK_CYCLES good periods, unlock
  on rst / pwrdn / stopped / 1 %-off clock). Runner: `verify_comp.py` keys `lint_params`,
  `dc_no_paths`, `gls` (False); `judge_dc` / `judge_sta` `no_paths`; `verify_clk.py`
  `pll_rtl`, `pll_db` (lc_shell), 6 sim mutants. Pre-runs (runner, not record): every simulator
  6/6, coverage 40/40 (VHDL wrapper range checks / constant functions waived; the VHDL
  model's lock_gen guards replaced by one epoch signal and its divout() case by a constant
  array, so no waivers there), lint 51/51, mutants 6/6, DC + STA 40/40. Found on the way:
  DC refuses -multiply_by with -divide_by (UID-251) and create_clock on an output port
  (UID-391); the SDC now puts one clock per output on the leaf pin (generated clock for an
  integer ratio, else own period), and judge_dc with no_paths fails on SDC command errors.
  Record lane CG (whole group, no formal) 12:27-13:30 2026-12-22: 1036/1036 PASS, 2 skipped
  (xsim, ModelSim); clk_pll share 173 (sim 48, coverage 28, lint 18 + params 21 + Yosys 12,
  mutants 6, DC 16, STA 24); copy ~/claude_ip_logs/cg_clk_results.log. Recorded in the clk
  README, checklist (row + footnote 16). Open: Vivado / Quartus (vendor leaves untested),
  xsim / ModelSim on the standard host; user commit.
- **Clock cells group 4 (2026-12-22, lane CF PASS, committed + pushed f1d130d by the user):** `claude_clk_mux2.{sv,vhd}`, SDC, benches
  `tb_claude_clk_mux2.{sv,vhd}`, formal `claude_clk_mux2_fv{,_bind}.sv` (binds to the side
  state `en0`, `en1`, `busy0_q`, `busy1_q` by name), runner entry + 5 mutants (one sim-only),
  spec v1.3. User decisions 2026-12-22: all rising-edge enable chains (ICG latch, no D14);
  RST_SEL clock runs in reset. Design: one `busy` flop per side crosses (no multi-bit
  compare), trailing cycle, reset through the handshake (resets in any order). Runner:
  `verify_comp.py` `formal_extra_clocks` / `formal_extra_resets`, mutant `"formal": None`
  (sim only), `formal_reset`, `vcs_vhdl_time_res` (VCS-MX `TIME_RESOLUTION` 1 PS: the VHDL
  bench's ps delays hung at the default 1 NS); `judge_dft_drc` accepts 0 violations with
  only library clock-gating cells flagged; `synth.tcl` comment (SCAN_CLK may be a list).
  Pre-runs before lane CF: sims all simulators 6/6 each, formal 6/6, mutants 5/5, coverage
  14/14 (VHDL constant-generic waivers), lint 34/34, DC / STA / GLS PASS after two fixes:
  gates' `te_i` = `test_mode_i` (was tied 0: `dft_drc` TEST-332; RTL change, formal re-runs
  in CF) and an input delay on `sel_i` (PT no_input_delay). Lane CF PASS 869/869
  2026-12-22 10:07-11:04 (`~/claude_ip_logs/laneCF.sh`, whole group, formal only
  `claude_clk_mux2*`; copy `cf_clk_results.log`); recorded in the clk README and checklist
  footnote 15. Open: standard host Vivado / Quartus / xsim / ModelSim. Next: group 5
  (`clk_pll`).
  User 2026-12-21: keep the shared-script mtimes; re-run later the IP/common components they
  make stale in `regression_common.py`: `mst_if` (`verify_mst_if.py`), `ecc`, `fifo_sync`,
  `if_err`, `std_regs` (`verify_comp.py`, `synthesis/comp/*`). Runner-only change: no
  `--formal` re-run needed (earlier formal passes stand; `if_err` re-runs formal: its hung
  lane-AT job is a FAIL). User 2026-12-22: run it tonight (one lane, `regression_common.py
  --comp` per component, then `--collect`; estimate 5-8 h, `fifo_sync` the longest).
- fifo DC SAED32 `fifo_sync_apb_opts_vhdl` "dft_drc report unreadable": DC could not start
  `tmax64` on the loaded host (TEST-1311). User 2026-12-21: record as a tool failure, no re-run
  (`fifo/synthesis/known_issues.md`); a full quiet-host `run_vendor_synth.py --dc` clears it.
Lane AY (09:21-09:24): sram SAED14 DC 24/24 (meets timing + dft_drc) + PT PASS. Lane AW
(09:24-10:35): fifo sims 718/718 + GLS 128/128, sram GLS 24/24 + 8 SAED90 known + power 36/36 +
4 SAED90 skipped, bus_matrix regression 124/124 + GLS 16/16 + power 16/16; its fifo power run
used `--cg --no-dc` after the ungated netlists (`work/power/nocg`) had been cleaned -> 32
power-nocg FAIL "netlist / SDF not found"; **lane BA** (11:32-12:32) re-ran the signed-off
`run_primepower.py --cg --jobs 3`: 131/131 PASS. Lane AZ (10:35): vcf wall-clock limit and the
IP/common formal-keep patch applied, IP/common `--collect` 3178/3179. Standard host owes
ModelSim / xsim / Icarus runs of the benches changed to the 30 ns clock start (timer, fifo,
sram postsyn body, bus_matrix, IP/common gate-level benches).

**Work-folder cleanup (user, 2026-12-21 afternoon; disk 6 GB -> 35 GB free).** Deleted whole,
nothing tracked in them: fifo `verification/work` + `synthesis/work`; sram `verification/work`,
`synthesis/designcompiler/work`, `synthesis/primetime/work`; bus_matrix `verification/work`,
`verification/formal/work`, `synthesis/yosys/work`; timer `verification/work`,
`synthesis/yosys/work`; IP/common `verification/{stream,ecc,fifo,if_err,std_regs,mem_if,mst_if}/work`.
This was a whole-folder delete, not the scratch-only cleanup of `cleanup.md` (which keeps the
`results.log` files inside `work/`), so the per-run logs that some `--collect`s read are gone:
- **IP/common: unaffected.** `--collect` still gives 3178/3179 (component `results.log` files sit
  outside `work/`).
- **fifo:** `--collect` now 630/654: sim, sim mutants, UVM, UVM mutants "results missing"; lint,
  formal, formal mutants, firmware still read. DC / PT / GLS / power `results.log` files are
  outside `work/` and kept, but the netlists are gone (`synthesis/work/dc`).
- **sram:** `--collect` now 189/1239: sim, UVM, mutants and coverage logs were in
  `verification/work`; formal, lint, firmware kept. DC netlists gone (GLS / power need DC first).
- **bus_matrix, timer:** their regression runners read per-run logs from `verification/work`
  (not tried); DC / PT outputs are not in `work/` folders and are kept.
The tracked `report.md` files (checked by test collects, then restored byte-for-byte) and the
READMEs hold the 2026-12-21 results. **Do not run `--collect` for fifo / sram / bus_matrix /
timer to refresh a report before those steps are re-run**: it would overwrite the record with
"results missing". The next full regression of each IP restores normal `--collect` use.

Lanes (`~/claude_ip_logs/lane{AS,AT,AU,AV}.sh`, progress in `csun_queue.log`, disk watchdog
`diskwatch.sh` deletes only regenerable build trees under 5 GB free):
- **AS** (queue items 13 + 12): timer PASS (VCS / Xcelium 24/24, `run_regression.py` 137/137,
  VC Formal 8/8, lint, DC / PT / GLS / power as lane AG, ip_meta 46/46); then fifo
  (regression, DC, PT, GLS, power `--cg`, ip_meta), then sram (regression split per step,
  DC, PT, GLS, power, ip_meta, `--collect`). Running. fifo regression 1662/1663: the one FAIL
  is `formal/stale`, because VC Formal moved to lane AX (below); firmware 167/167, formal
  mutants 11/11.
- **AX** (user: "split it out ... sped up"): fifo VC Formal, 54 jobs. It had run serially in
  `regression_fifo.py` (8 PASS in 4 h, about 19 h more). The runner is now faster:
  `formal_fifo.py --tool vcf` honours `--jobs` and has `--resume` (keeps a passing earlier run
  newer than its RTL / checker files). `regression_fifo.py` gives the formal step its own
  `FORMAL_TIMEOUT` of 20 h; it was the 6 h `STEP_TIMEOUT`. Pass 1 `--jobs 2 --resume`, pass 2
  `--jobs 1 --resume` (re-runs jobs that missed the ECC depth floor of 20 on the loaded
  host), then `regression_fifo.py --collect`. Pass 1 40/53 (13 ECC jobs at depth 18-19); pass 2
  ran alongside lane AT's fifo_sync VC Formal (load 14), so some still fail.
- **AY** (user 2026-12-20; after AT + AX, before AW, which now waits for it): sram SAED14 DC
  `sram_axi4l` (DC could not start `tmax64` for dft_drc in lane AS) + PT SAED14; sram VC Formal
  `dp_sync` sv/vhdl + `dp_async` vhdl (one inconclusive, unwaived assertion each at depth 78-84,
  loaded host; queue item 12); fifo VC Formal pass 3 `--resume --jobs 1`; sram + fifo `--collect`.
  2026-12-21: AY also re-runs IP/common if_err first (lane AT's VC Formal job
  `claude_apb_if_err_syn_default_vhdl` hung 19 h in analyze, `vhdlan` defunct; stopped).
- **AZ** (user 2026-12-21; after AW): `claude_vcf.run_job` wall-clock limit, 2 x `FV_MAX_TIME`
  + 30 min, with vcf in its own session and the whole process group killed. Result: FAIL
  "vcf did not complete (wall-clock limit ...)". Applied by `~/claude_ip_logs/apply_vcf_timeout.py`,
  tested on a copy with a fake hanging vcf. **User decision: it does NOT invalidate earlier
  results**, so the file keeps its 2026-12-06 07:06 mtime (`regression_fifo.py` lists
  `claude_vcf.py` as a formal stale source). Rule for later edits: a change that cannot alter a
  completed run may keep the mtime only with the user's say-so.
- **Formal rule (user 2026-12-21): formal re-runs only on design RTL changes** (`regression.md`).
  Lane AY now only does sram SAED14 DC/PT + sram/fifo `--collect`; dropped: sram `dp_sync` sv/vhdl
  + `dp_async` vhdl formal, fifo VC Formal pass 3, IP/common if_err re-run. Their RTL is unchanged
  since the earlier passes (fifo 54/54 2026-12-11; sram 26/26 2026-12-17 lane AI; if_err formal
  2026-12-12 lane X): 12-19/20 RTL edits were version constants (fifo/sram, checked and proven in
  every fifo job) and the sram Altera macro (not elaborated by formal, TECH_GENERIC). The reports
  keep those 8 FAIL entries (fifo 4, sram 3, if_err 1); **when recording, note the earlier passes
  in the fifo / sram / IP/common READMEs.** `regression_fifo.py` formal stale sources: RTL +
  checkers / binds / waivers only (no runner scripts). IP/common (user 2026-12-21, lane AZ after
  AW, `~/claude_ip_logs/apply_common_formal_keep.py`, tested on a mirror): `regression_common.py`
  judges formal entries against `formal_sources()` (design RTL, component formal/ + synth/,
  shared checkers) and their own time; a run whose formal entries all PASS and are not stale
  drops `--formal` and appends them under `# formal-run: <time> (kept ...)`; `--rerun-formal`.
  if_err keeps its hung-job FAIL, so its next run re-runs formal.
  Open for later (user): fifo `fifo_sync_axi4l_sram` SKY130 ss_100C setup -0.000 ns (1 violator);
  sram UVM coverage `sram_axi4l` VHDL 89.56 < 90 (was 90.05).
- **AT** (user: other stale IP blocks): IP/common mst_if, ecc, fifo_sync, if_err, std_regs,
  skid_buffer via `regression_common.py --comp`, then `--collect`; starts after AS.
- **Bench clock start 30 ns (user 2026-12-19, now a standard for every IP: `directed_tests.md`
  "Write SV testbenches", `synthesis.md` gate-level bench rules).** The 12 IP/common gate-level
  benches were patched before lane AT (so AT covers them); fifo (4), sram
  `sram_tb_postsyn_body.svh`, bus_matrix (4) are patched by **lane AW** after AS + AT
  (`~/claude_ip_logs/apply_clock_start.py system`), which re-runs fifo sims / mutants / GLS /
  power `--cg --no-dc` / collect, sram postsyn / power / collect, bus_matrix sims + lint +
  collect / GLS / power. Cross-IP check: every other SAED90 GLS KNOWN netlist also misses STA
  (fifo note in `fifo/synthesis/known_issues.md`), so no other "known" result changes cause.
  Standard host owes ModelSim / xsim / Icarus runs of the changed benches.
- **Timer SAED90 GLS fixed (user decisions 2026-12-19, lanes AU + AV, PASS):** `synth.tcl`
  `IO_DELAY` 30 % (reason in timer `synthesis/known_issues.md`; bus_matrix / sram got the same
  reason section), `set_max_fanout 16`, `set_ideal_network -no_propagate`; SV benches start the
  clock at 30 ns; `sim_timer.py --no-sdf` (new), `POSTSYN_KNOWN_FAILURES` empty;
  `run_regression.py` formal timeout 5 h + lint re-run. GLS 16/16 (SAED90 included), power
  16/16, PT SAED90 -2.18 ns (accepted, I/O paths now timed), SAED14 +0.010, SKY130 ss 0.000.
  Timer README + known_issues updated. **Standard host owes:** ModelSim / xsim SV directed (bench
  clock change), Yosys / Vivado / Quartus unaffected (DC-only SDC change).

## Current state (2026-12-18 evening) — read first
Committed up to `cc44b48`. Uncommitted on top (the user commits), 2026-12-18 on the standard
host (salvage):
- **RTL (signed-off, csun re-verify queued):** `sram_macro_dp_altera.sv` / `.vhd`: `clock1`
  tied to its default with `COMMON_CLK = 1` (Quartus 272006). csun queue item 12.
- **Flow:** `verify_comp.fpga_flow` optional keys `fpga_tool_params` / `fpga_quartus_sv2005`;
  `quartus_sv.py` moved `IP/system/sram/synthesis/quartus/` -> `IP/common/verification/tools/`
  (sram `run_vendor_synth.py` imports it there); fifo `run_vendor_synth.py` uses both keys
  (Quartus `TECH = 2` for `MEM_STYLE 2`). Rules: `synthesis.md` (Quartus item 3, altsyncram
  item 4 `clock1`, IP/common FPGA keys), `Claude_IP.md`, `VerilogCodingStyle.md`.
- **Results:** fifo `--fpga` 64/64 (was 60/64); fifo regression 1311/1311 (stale steps re-run);
  sram xsim ALTERA 8/8, Quartus 24/24, lint 1/1 (GHDL 49), Verilator 4/4 -> `--collect`
  552/552; IP/common ecc / fifo_sync / if_err / std_regs / mst_if re-run -> 2143/2143.
  Standard-host queue items 6 and 7 in this file; csun item 12.
- **Records:** sram README (banner, bugs table, xsim / Verilator / Quartus / regression),
  `doc/spec.md`, `synthesis/known_issues.md`; fifo README; IP/common READMEs (5 components +
  top); top-level README (sram row, IP/common report, csun queue); checklist (sram, fifo).
- **Cleanup 2026-12-18 (user: scratch only):** 25.9 GB of build trees / simulator databases /
  synthesis work dirs / `.Xil` / timer Vivado-Quartus scratch removed; every `results.log`,
  `mutants.log`, `regression_results.log`, lint / firmware / formal result and report kept;
  sram / fifo / IP/common `--collect` still PASS afterwards. Each IP's `cleanup.sh` was NOT
  run: it also deletes the result logs `--collect` reads, and timer's deletes the timer
  `synthesis/{vivado,quartus}/report.txt` (new, to be committed).
- Commit split suggested: (1) RTL + flow, (2) results + records. Timer: commit only the two
  new `report.txt`.

Earlier uncommitted work, now in `cc44b48` (2026-12-17 evening):
- `IP/common/oss_cad_suite_csun.sh`: `CLAUDE_OSS_CSUN` default 1 (perl-FindBin + libatomic
  installed on dcd159; hold lifted by the user 2026-12-17). `.agents/lint.md` updated.
- Open-source sets on csun.edu, all PASS: bus_matrix lane AM (Icarus, GHDL, lint, SymbiYosys
  with new P7 / P8 `idle_o` properties, Yosys); timer lanes AN / AO (after the VHDL
  `params_ok(dw)` rename for GHDL -Whide); sram lanes AP / AR (lint with waivers W1 / W2,
  Yosys 24/24, Verilator 4/4 with `test_sideband` SKIPPED: Verilator 5.043 vlProcess bug,
  user decision; `sim_sram.py` AXI4-Lite build limit 6 h and process-group kill on timeout).
- sram `run_vendor_synth.py` DFT macro regex for VHDL generate labels (lane AL fix).
- `IP_SPEC_ip_meta.md` v1.3 + `ip_meta.py` (variants, `R_` prefix, memory_slave, vhdl_default,
  bit / string types, hooks `width_names`); `IP/system/sram/sram.ip.yaml` +
  `verification/tools/ip_meta_hooks.py`: PARAMS PASS 356/356 (107 WARN), selftest 6/6.
- Records: IP READMEs, top-level README (catalog / status), checklist, `directed_tests.md`
  (Verilator lessons), `rtl.md` (ip_meta hooks).
Also uncommitted (standard host, 2026-12-17 night to 2026-12-18 morning):
- Standard host (salvage) 2026-12-17 night: timer ModelSim 8/8 + xsim 8/8 directed
  (`sim_timer.py --proto all --lang all`; `vhdl_sv` is VCS / Xcelium only) and xsim UVM
  `timer_base_test` PASS (scoreboard 6/0); timer Vivado PASS (226 LUT / 198 FF, WNS
  +5.734 ns, critical path unchanged) and Quartus PASS (198 regs, ~162 ALMs). Records: timer
  README, top README, checklist.
- sram xsim (standard host, `--jobs 2`, 15 min, +1.1 GB peak): 20/20 PASS + 4 SKIP
  (XILINX + VHDL top), 13 tests each incl. `test_sideband`. sram has no ModelSim flow
  (`sim_sram.py` reports it "not implemented") and its UVM is VCS / Xcelium only.
- sram Vivado 24/24 (no critical warnings, every netlist meets 100 MHz) and Quartus 24/24
  (`--jobs 2`, +4 GB peak). Quartus critical warning 15003 on the dp netlists (mixed-port
  OLD_DATA with two clocks; pre-existing, harmless, documented in the sram README; optional
  leaf fix "DONT_CARE" when COMMON_CLK = 0 not requested). sram README FPGA table's Yosys
  column refreshed from the lane AP report (it still showed pre-retrofit counts).
- bus_matrix standard host 2026-12-18: Icarus SV, GHDL VHDL, ModelSim and xsim (SV + VHDL)
  directed 24/24 PASS, 113 checks each; xsim UVM 5/5 (one test per call: `--test all` is
  VCS-only), counts and coverage as the README table, 0 mismatches. README standard-host
  table now 113; the csun VCS / Xcelium table still shows 82 (logs not on this host).
- bus_matrix Vivado 8/8 and Quartus 8/8 PASS 2026-12-18 (AHB included: open item 2 done).
  +1 FF everywhere (`idle_q`); Quartus AHB 96 -> 99 because it now extracts the AHB target
  FSM one-hot (README note). No critical warnings.
- Full standard-host regressions at the release versions 2026-12-18/19 (csun item 13): timer
  118/118 (after the `run_regression.py` summary fix; was shown as 130), sram 552/552, fifo
  1311/1311, all PASS; READMEs, checklist and top README updated.
- Firmware cross builds 2026-12-18 (arm-none-eabi-gcc 13.2.1, riscv-none-elf-gcc 15.2.0):
  timer `build.sh` ARM + RISC-V PASS, `-Werror`, 356 / 380 B text (example also compiles
  with both, `-c`); sram `fw_sram.py` 167/167 (host 131, compile 3, mutants 31, cross 2),
  1992 / 2158 B text.
Open: user commit; csun item 13 (version bump for tags `timer-v1.0.0` / `sram-v2.0.0` /
`fifo-v1.0.0`: csun.edu regressions + DC + sram GLS for all three; standard-host full runs done 2026-12-19);
csun item 12 (sram SpyGlass / VC Formal / `--collect`); on csun.edu after
the pull, IP/common ecc / fifo_sync / if_err / std_regs / mst_if stale (re-run); tags (timer,
sram, bus_matrix); bus_matrix VCS / Xcelium table still 82 (csun.edu); ip_meta `resources` / `status` readers and regression hook; rule-6
message wording in sram_core (107 ip_meta WARN) is an optional RTL follow-up, not requested.

## bus_matrix side-band retrofit (2026-12-17; committed c29e60a; csun lane AL PASS)
User decisions 2026-12-17: omit irq_o / dbg_freeze_i, real `idle_o`, no events, no registers,
write `bus_matrix.ip.yaml`. Done: `idle_o` (core register; `active` output on each target
adapter), `test_mode_i` / `scan_en_i`, rule-6 parameter checks (`DATA_W` 8-1024, multiple of 8:
the sram bench uses 8-64), `test_sideband`, UVM `p_idle_chk`, formal `a_idle_*`, SpyGlass W528
pragma (DFT0), spec "Side-band" + change log, README note. The sram (`tb_sram_*`) and mst_if
(`tb_sys_*`) benches tie the new ports off. Lane AK (`~/claude_ip_logs/laneAK.sh`): bus_matrix
regression, DC / STA / GLS / power, formal, collect; sram directed sims + collect; mst_if `--sys`.
Then (user: "extend ip_meta and add the test-mode synthesis steps"): `ip_meta.py` v1.2
(`type: vector`, packed-range SV parameters, package-constant defaults; `IP_SPEC_ip_meta.md` v1.2;
`bus_matrix.ip.yaml` static check PASS, `ip_meta_hooks.py`); shared DC DFT steps
`IP/common/synthesis/designcompiler/claude_dft.tcl` + `dft_drc_check.py` in timer, sram and
bus_matrix (`set_case_analysis 0` on the test ports in the SDC, pre-scan `dft_drc` gated in each
`run_vendor_synth.py`; synthesis.md). Lane AK stopped in its DC step; lane AL
(`~/claude_ip_logs/laneAL.sh`, 08:25) re-runs bus_matrix (formal in the background, regression,
DC / STA / GLS / power, ip_meta ranges), timer and sram DC / STA / GLS / power, sram sims + collect,
mst_if `--sys`. **Lane AL result (11:05):** bus_matrix regression 123/123, formal 10/10 jobs
(+3 idle asserts proven, +1 cover per bus top), DC / dft_drc 32/32, STA, GLS, power PASS;
`ip_meta --check` 163 pass, 8 WARN (SV NUM_MASTERS / NUM_SLAVES = 0 hit a VCS port-width error
before the range check; inherent to `[N-1:0]` ports); timer DC / dft_drc 32/32, STA PASS, GLS /
power exit 1 = SAED90 known only (as lanes Y, AG); sram DC failed dft_drc on every VHDL variant:
VHDL generate labels name the macro `u_macro_<i>[_<j>]`, so `DFT_MACRO_CELL_RE` became
`\bu_macro(_\d+)*/` and `run_vendor_synth.py --dc --report` re-judged: 96/96 DFT PASS, SAED90
2/24 timing (accepted, as HEAD); sram STA exit 1 = SAED90 known; GLS, power, sims PASS,
regression 2844/2844; mst_if `--sys` 203/203. READMEs (bus_matrix results tables, timer / sram
DFT notes, vcf README) updated. Open: standard-host OSS / FPGA / xsim UVM re-run
(the bus_matrix per-simulator tables still show the 82-check counts); tag. (`sram.ip.yaml` done, see Current state.)

## sram side-band retrofit (2026-12-16 / 17; committed 508511a)
Design and user decisions: `IP/system/sram/doc/spec.md` "Side-band retrofit"; results:
`IP/system/sram/README.md` (top note, Code coverage). csun.edu lanes (`~/claude_ip_logs/laneA{H,I,J}.sh`):
AH failed (`idle_o` with COMMON_CLK = 0, formal test-mode assumption, SpyGlass DFT pins, DC
netlist rename regex, fold wires); AI after those fixes: everything PASS except coverage
(3/163) and power (SDC); AJ (regression without formal / lint, then power) PASS: **2844/2844**
with AI's formal 26/26 and SpyGlass (`regression_sram.py --collect` 2026-12-17 07:37). DC / PT /
gate level from AI (no RTL change since): accepted SAED90 only. New tooling: `tgl` coverage
waivers with parameter conditions (`sim_sram.py` `_apply_tgl_waivers`, `uvm_sram.py` CFG_PARAMS),
power SDC cleanup, `uvm_event` "sram_sb_ready" between the UVM side-band sweep and the bus
drivers. Thin margins: UVM `sram_axi4l` (VHDL) 90.05, `sram_clr` 90.19. `generate_sram.py
--check` needs `/usr/bin/python3` (systemrdl only installed for 3.9). Open:
`sram.ip.yaml` done 2026-12-17 (see below); standard-host FPGA / xsim re-run (open-source set done on csun.edu, lanes AP / AR);
firmware cross build; tag. (bus_matrix retrofit done, lane AL.)

## csun.edu: DO THESE FIRST on the next csun.edu session (queued 2026-11-29)
Open re-verifications of signed-off code. Run them before any other csun.edu work, update the
records named in each item, then delete the item from this list (and tick it in
`IP_PHASE_CHECKLIST.md`, "Retrofit track", where it has a line there).
(Items 1-7 done 2026-12-05 / 06; records in the IP READMEs and
`IP_PHASE_CHECKLIST.md`. Accepted on 2026-12-06 (user): SAED90 ECC timing of `claude_fifo_sync`,
`IP/common/synthesis/comp/known_issues.md`; bounded-proof waiver of the FIFO `a_order`,
`IP/common/verification/fifo/formal/formal_waivers.txt`.)
(Item 8 `claude_std_regs` done 2026-12-08: 226/226 merged record, `std_regs/README.md` csun.edu
section; fixes: formal harness covers, new `std_regs/coverage_waivers.txt`, SAED90 timing via the
opt-in `dc_timing_passes` of the comp `synth.tcl` (user: fix, not accept).)

(Items 9 and 10 done 2026-12-11: `fifo_sync_<proto>` Steps 4-9 on csun.edu, regression
1395/1395 (`IP/system/fifo/README.md`, checklist footnotes 8-11); `claude_fifo_sync` D-F11
re-run 313/313 (`IP/common/verification/fifo/README.md`, footnote 4). Tool changes from them:
`verify_comp.py` (gated-clock / TE SDF zeroing 2026-12-10; `coverage_flow` ignores sets no
longer defined 2026-12-11), `verify_fifo.py` (`formal_max_time` 1H for `*_ecc_en1`). Other
IPs' regression `--collect` that list `verify_comp.py` will call their steps stale until re-run.)

(Item 11 done 2026-12-11: sram gate level 24/24 + 8 SAED90 known with the new SKY130 SRAM
model, `IP/system/sram/synthesis/known_issues.md`. The fifo gated-clock / TE SDF zeroing does
not apply: the sram netlists have no clock gating; every SAED90 failure is in the `opts` / `dp`
netlists, which miss 100 MHz by 1.3-41 ns (accepted timing failure).)

(Items 12 and 13 done 2026-12-19 / 21, lanes AS / AX / AY / AW / BA (session section at the
top): sram `clock1` fix (SpyGlass 24/24 incl. the `*_altera` projects, VC Formal, `--collect`) and
the release versions timer 1.0.0 / sram 2.0.0 / fifo 1.0.0, every csun.edu flow re-run. Timer PASS;
sram 2836/2844 and fifo 1658/1662, FAIL only on formal jobs not re-run (no RTL change since their
earlier passes, user rule 2026-12-21) plus the open items listed at the top. Records: timer / sram /
fifo READMEs, `IP_PHASE_CHECKLIST.md` retrofit + fifo rows. Standard-host details of both items
are in the sram / timer / fifo READMEs. Committed 17cebbf (user); annotated tags `timer-v1.0.0`,
`sram-v2.0.0`, `fifo-v1.0.0` on 17cebbf pushed to origin 2026-12-21. No `v1.0.0` tag exists on
origin, despite earlier notes.)

(Timer csun.edu re-verification 2026-12-13, lane Y, `~/claude_ip_logs/laneY.sh`, logs
`timer_y_*.log`; RTL unchanged since 2026-10-03: VCS 8/8, Xcelium 8/8, SpyGlass 4/4 (VHDL
skipped), DC 4 PDKs + PrimeTime 6 targets identical to October (SAED90 -0.40 ns accepted),
gate level 12/12 + SAED90 4 known, PrimePower 12/12 (AXI4-Lite up to +6 %: shared
`tasks_axi4l.sv` changed 2026-11-30), VC Formal 8/8 same counts. Timer README dates/table and
`.gitignore` (DC / PT scratch) updated. Standard-host half still owed: Icarus / GHDL /
Verilator lint / xsim UVM / SymbiYosys / Yosys / Vivado / Quartus.)

(bus_matrix csun.edu re-verification 2026-12-13, lane Z, `~/claude_ip_logs/laneZ.sh`, logs
`bm_z_*.log`; after the 2026-11-28 DRV fixes and the `claude_ahb_fv.sv` IDLE_STALL change:
regression 108/108 (VCS + Xcelium 16 runs, UVM VCS 5 tests, SpyGlass SV 4/4, VC Formal 10/10
same counts, 127 min), DC 4 PDKs + PrimeTime 6 targets identical to 2026-11-28 (SAED90
-0.81 ns accepted), gate level 16/16, PrimePower 16/16 totals unchanged. README dates and
`verification/regression/report.md` header updated; uncommitted. Standard-host half still
owed: AHB Yosys / Vivado / Quartus re-run.)

(2026-12-14, lane AA: timer and bus_matrix `synth.tcl` area/timing reports now use
`redirect -file` instead of `redirect -append`; a DC run without `--clean` used to stack a second
report into each `.rpt`, and bus_matrix `run_vendor_synth.py` parses those files. DC re-run
without `--clean` on both, 4 PDKs PASS each: every `*_area.rpt` / `*_timing.rpt` (32 + 32 per
IP) holds one report, `report_*.txt` unchanged apart from the run date; uncommitted.)

(2026-12-14, lane AB: `sim_sram.py --postsyn` now passes each SDF through
`verify_comp.sdf_ideal_clock_gates` like every verify_comp IP (no-op today: no clock gating,
0 zeroed in all 32 compiles). Gate level re-run: 24/24 PASS + 8 SAED90 known, same as
2026-12-11; `synthesis/known_issues.md` updated; uncommitted.)

(2026-12-14, lanes AC + AD: sram full csun regression 2749/2749 PASS, `report.md` rewritten.
Lane AC got 2747/2749: `/` (holds /tmp) filled to 100 %, SpyGlass `axi4l_dp_generic` aborted
and VC Formal `dp_sync_vhdl` `b_err_rule` ran out of its 30-minute budget. After deleting the
compiled simulator snapshots (`xcelium.d`, `*.daidir`, `csrc` in sram / fifo / bus_matrix /
timer `verification/work`, 16 GB, user OK) lane AD re-ran that formal job (51/51 proven), lint
24/24 and `--collect`. sram README + formal README note; uncommitted. Check `df -h /` before
long lanes.)

(2026-12-14, user decision: OSS CAD Suite allowed on csun.edu. `IP/common/oss_cad_suite_csun.sh`
(sourced by the four IP `setup.sh` on csun) appends `~/tools/oss-cad-suite/bin` to PATH, sets
`OSS_CAD_SUITE_PATH`, and applies the Verilator workarounds (FindBin shim
`IP/common/verification/tools/csun_perl5/`, `MAKEFLAGS=CFG_LDLIBS_THREADS=-pthread`) only while
perl-FindBin / libatomic are missing (IT request `~/oss-cad-suite_IT_request.md`). Runners read
`OSS_CAD_SUITE_PATH` instead of `/opt/oss-cad-suite`; sim_timer / sim_bus_matrix / sim_sram /
sim_fifo refuse a non-Synopsys simulator on csun only when it is not installed; lint_timer /
lint_bus_matrix / lint_sram run GHDL for VHDL on csun when installed and take `--sv-tool
{auto,spyglass,verilator}`; sram `run_vendor_synth.py --yosys` works on csun. csun defaults stay
VCS / Xcelium / SpyGlass / VC Formal / DC. verify_comp-based runners (IP/common, fifo) already
pick tools by PATH, so their csun lint now also runs Verilator / GHDL / Yosys (entry counts grow).
Rules updated: lint.md, formal.md, synthesis.md, setup.md. Timer open-source set on csun (lane
AE): Icarus 4/4, GHDL 4/4, Verilator + GHDL lint PASS, SymbiYosys 4/4, Yosys 4/4 (AHB +5 cells /
+1 FF vs March) — first runs after the 2026-09-26 RTL fixes; README updated. Uncommitted. Timer
standard-host half still owed: xsim UVM, Vivado, Quartus.)

(2026-12-15, user decision: no open-source tool lanes on csun.edu until perl-FindBin and
libatomic are installed on the host — `rpm -q perl-FindBin libatomic`, `perl -MFindBin -e 1`,
`ls /usr/lib64/libatomic.so.1`. dcd159 had neither on 2026-12-15. bus_matrix open-source lane
not started. Timer lane AE results marked provisional in the README (user): re-run timer's
open-source set once the packages are installed, then drop the four "Provisional" notes.
`IP/common/oss_cad_suite_csun.sh` now has a switch, `CLAUDE_OSS_CSUN` (default 0 = suite not
added, csun.edu as before 2026-12-14, so IP/common / fifo regressions run no open-source tool);
set the default to 1 once the packages are in. **2026-12-17:** packages confirmed on dcd159, hold
lifted by the user, default now 1; bus_matrix open-source lane AM PASS: Icarus 4/4, GHDL 4/4,
Verilator + GHDL lint, SymbiYosys (harness now connects mst_active / idle_o / test_mode_i, P7 / P8
added), Yosys 8/8; README updated. Timer OSS lane AN 2026-12-17: Icarus 4/4, GHDL 4/4,
SymbiYosys 8/8, Yosys 4/4 PASS; GHDL lint `-Whide`: `params_ok (data_w ...)` hides generic `DATA_W`
in the 4 timer VHDL tops -> renamed `dw` (uncommitted RTL change); lane AO re-check: GHDL lint 14/14,
GHDL / VCS / Xcelium VHDL sims 12/12, ip_meta 46/46 PASS. Timer README "Provisional" notes replaced.
sram OSS lane AP 2026-12-17: Yosys 24/24 PASS; Verilator lint
found `b_idle_a` (UNUSEDSIGNAL) and port B's open `ecc_armed_o` (PINCONNECTEMPTY) in sram_core ->
waived in verilator_waivers.vlt (W2 / W1, waivers.md), re-run SV 20/20 + VHDL 49/49 PASS. Pitfall:
a .vlt comment line starting `// Verilator ...` is parsed as a metacomment (syntax error). Verilator
sims: AP stopped (mine) at --tech all (20 builds, ~8 h); lane AP2 (12:42) runs --tech generic
(4 builds, ~100 min, as the standard-host record). **AP2 result:** AHB / APB / WB builds fail in
g++ (3x `'vlProcess' was not declared`: Verilator 5.043 bug; reset_all's timing controls
(sram_tb_helpers.sv 66 / 70 / 565) inlined at the start of test_sideband land in the last split
piece of the initial block, `eval_initial__TOP__Vtiming__0__13`, which has no vlProcess); AXI4-Lite
hit the runner's 3600 s systemd-run limit (build-jobs 1). Lane AQ tried `/*verilator no_inline_task*/`
on reset_all: %Error-IMPURE (a non-inlined task may not write module variables) -> reverted.
User decision 2026-12-17: skip test_sideband on Verilator
(`ifndef VERILATOR` in sram_tb_body.svh, SKIPPED row; known tool limitation). sim_sram.py: AXI4-Lite
Verilator build limit 6 h (VERILATOR_BUILD_TIMEOUT_PROTO; AP2's AXI4-Lite front end was still running
after 2.4 h), and `_run` now kills the whole process group on a timeout (the old timeout left
verilator_bin orphaned; killed). Lane AR (16:24-20:40) PASS 4/4 generic (AHB 121280, APB 121109,
AXI4-Lite 121977, WB 121109 comparisons; test_sideband SKIPPED row; AXI4-Lite build ~3.5 h).
README Verilator section has the results and the known limitation.)

**sram.ip.yaml + ip_meta v1.3 (2026-12-17, uncommitted; user: "Variants + prefixes").**
`IP_SPEC_ip_meta.md` v1.3 / `ip_meta.py`: tops keys `<proto>_<variant>` (proto / variant fields),
`parameters[].variants`, `vhdl_default` (VHDL placeholder default, not a VHDL reject case),
`type: bit` / `string`, defaults naming a parameter, `planes.control.prefix`,
`planes.memory_slave.prefixes`, hooks `width_names(env)`, SV localparams skipped, package
`parameter` constants resolved, selftest "variant parameter on every top". New
`IP/system/sram/sram.ip.yaml` + `verification/tools/ip_meta_hooks.py`. csun.edu: sram `--check`
PARAMS PASS 356/356 (316 range cases, 107 WARN: sram_core `$fatal` / assert wording is not rule 6,
SV 0 of int unsigned hits VCS UCTLAB first), `--selftest` 6/6; fifo / timer / bus_matrix static
re-check PASS, generated sections unchanged. sram README section "Metadata and parameter checks".

(2026-12-15: `IP/common/tools/ip_meta.py` (IP_SPEC_ip_meta.md v1.0) and `IP/system/fifo/fifo.ip.yaml`
+ `verification/tools/ip_meta_hooks.py` (compile file lists), uncommitted. csun.edu `--check`
(about 3 min, VCS): PARAMS PASS 235/235, 16 with warnings; `--selftest` 4/4 (port only in VHDL,
unknown spec version, range wider than the RTL, reproducible). Ranges are checked by elaborating
the boundary values; a rejection counts only with a rule-6 message naming the parameter, else WARN
(user 2026-12-15). `systemrdl-compiler` 1.33.0 installed with `pip --user` on csun (user); it
reproduces fifo's committed register outputs. IP_SPEC_ip_meta.md is now v1.1 (user-approved 2026-12-15):
`parameters[].values`, `parameters[].tops` (per-protocol override), `groups`, `ports` keyed by
protocol, the range-check rule and `ip_meta_hooks.py`. Next: ip.yaml for timer / sram /
bus_matrix; resources / status readers; run `--check` from regression_fifo.py (lint item 10).

**RTL follow-up (logged 2026-12-15, user): rule-6 checks that do not fire first.** ip_meta
`--check` WARNs on every fifo top (signed-off RTL; fixing needs fifo + IP/common re-verification):
1. SV `DEPTH = 0`: VCS stops on `CW - 1` as an array bound (`fifo_core.sv` 166,
   `claude_fifo_sync.sv` 195) before the depth `$error`; guard the derived width.
2. VHDL `DATA_W = 31`: `fifo_regfile.vhd` 331 `wr_strb(3 downto 0)` is out of bounds before the
   top's `assert DATA_W = 32`.
3. VHDL `DEPTH = 65536`: `fifo_core.vhd` 176 index 16 of (15 downto 0) before the depth assert.
4. VHDL `HAS_DMA = 2`: `IP/common/design/rtl/vhdl/claude_std_regs.vhd` 139 says "HAS_* generics
   must be 0 or 1"; rule 6 wants "<PARAM> = <v> out of range" (the SV version does).
Logs: `IP/system/fifo/verification/work/ip_meta/ranges/warn_*.log`.)

**timer.ip.yaml + timer retrofit (2026-12-15/16, uncommitted).** 2026-12-15 first `--check`:
18 FAIL (no `claude_ip_version`; `timer.rdl` not SystemRDL - `reserved 17;` / `reserved 29;`;
no parameter checks, SV tops elaborated DATA_W 31/33, ADDR_W 3/5). User 2026-12-16: "fix the
timer RTL and RDL". Done:
- 8 tops: rule-6 checks `DATA_W = 32`, `ADDR_W = 4` (SV generate `$error` + Quartus module +
  Icarus `$fatal`; VHDL `params_ok` function asserts, evaluated in constant `PARAMS_CHECKED` so it
  fires before the fixed-width `timer_regfile` port-size mismatch in VCS).
- `timer.rdl` rewritten as standard SystemRDL, same map (checked against timer_reg_pkg.sv);
  `claude_ip_type "timer"` (code 0x0001), `claude_ip_version "0.1.0"`; INTR/OVF now
  `sw=rw; hwset; woclr` (was `sw=w`), SNAPSHOT/RESTART `singlepulse`.
- `generate_timer.py` is stale (its built-in text differs from the committed reg_pkg / regfile /
  timer_regs.h; it never read the .rdl): left untouched, README says do not run it.
- ip_meta.py: non-compiling .rdl -> `register_map: null` + `FAIL: registers`; `--no-elab` writes
  `static.log` (no longer overwrites the `results.log` record).
- `--check`: PARAMS PASS 67/67, 0 WARN; selftest PASS. Lane AF (csun re-verification, lane Y
  steps + ip_meta) started 2026-12-16 05:21.
- Lane AF stopped 2026-12-16 during lint (the side-band retrofit below changes the RTL again).

**timer side-band retrofit (2026-12-16, uncommitted).** User: "fix the side band port changes,
there are no existing users yet". Decisions (AskUserQuestion, memory
`project_timer_sideband_retrofit`): standard IRQ only (no `IRQ_MODE`, `INTR_EN`, `STATUS.INTR`,
`STATUS.OVF`: `IRQ_STATUS[0]` UNDERFLOW sticky + `IRQ_OVF[0]`); `trigger_out` -> `evt_underflow_o`
+ `EVT_EN[0]` (no `TRIG_EN`); no `CTL_PORT`, tick input, clock gating or Q-channel. Also
`dbg_freeze_i`, `idle_o`, `test_mode_i` / `scan_en_i`, standard block at 0xFC0
(`claude_std_regs`), `claude_<proto>_if_err` bridges, 4 KiB window; `ADDR_W` removed. Done:
- RTL (8 tops, `timer_regfile`, `timer_core`, SV + VHDL), `timer.rdl` (+ std block),
  `generate_timer.py` (rewritten on `claude_rdl_gen`, `--check` PASS), reg_pkg / header / HTML.
- Benches: SV tests rewritten + new `test_sideband.sv`; VHDL benches; `sim_timer.py` new
  `--lang vhdl_sv` (VHDL RTL + SV bench, VCS/Xcelium; `--lang all` includes it). 2026-12-16
  VCS + Xcelium sv / vhdl / vhdl_sv 24/24 PASS. SpyGlass SV 4/4 PASS.
- Formal: shared immediate-assertion block checkers `verification/formal/timer_regfile_fv.sv`
  (shadow model) + `timer_core_fv.sv`; VC Formal `vcf/` (regmap with std block, per-protocol
  wrappers from the fifo's, no waivers); APB SV + VHDL 89/89 proven, 73/73 covers. SymbiYosys:
  `formal_timer.py --tool sby` now generates the flat wrappers + bmc / cover .sby into
  `verification/work/sby/` (old static wrappers, props, .sby, `run_formal.py`,
  `synthesis/yosys/timer_regfile_synth.sv` deleted; `run_formal.sh` delegates) - NOT RUN (OSS
  hold).
- DC / Yosys / Vivado / Quartus / ModelSim / Vivado-sim / run_sims.sh file lists; wave scripts.
- UVM (xsim): IRQ_STATUS / IRQ_ENABLE sequences + scoreboard; scratch VCS compile + run PASS
  (not a record; xsim run open on a standard host).
- `design/behavioral/timer_model.sv` rewritten; scratch lockstep vs RTL 400k random cycles, 0
  mismatches (not a record).
- Firmware API rewritten (std IRQ / EVT / STD_CTRL functions, `timer_check_id`); host gcc
  -fsyntax-only clean; cross compilers gone from /tmp/pet43490/CrossCompilers (cross build open).
- Docs: `doc/spec.md` rewritten, README (OSS / FPGA results marked as pre-retrofit history), vcf README,
  IP_SPEC_sideband / IP_SPEC_event editorial notes, checklist retrofit line.
- **Lane AG PASS** (`~/claude_ip_logs/laneAG.sh`, logs `timer_ag_*.log`), 2026-12-16 06:06-06:56:
  regs up to date; VCS + Xcelium sv / vhdl / vhdl_sv all PASS; SpyGlass 4/4 PASS (2 waivers);
  DC 4 PDKs PASS (SAED90/32/14/SKY130 970/784/871/828 cells, 198 FF); PT SAED90 -0.080 ns
  (accepted, known), SKY130 ss only +0.020 ns; GLS and power exit 1 only on the known SAED90
  FAIL (same as lane Y), all other PDKs PASS; VC Formal 8/8 PASS, 0 waived (apb 89/73, ahb
  91/74, axi4l 97/75, wb 91/73); ip_meta PARAMS PASS 46/46. README, vcf README, waivers.md and
  known_issues.md updated from these logs.
- Open after AG: standard host (Icarus / GHDL / Verilator / Yosys / SBY / Vivado / Quartus / xsim
  UVM / firmware cross build) or csun OSS once IT installs perl-FindBin + libatomic; tag.

## Standard host: re-run queue (queued 2026-12-05 on csun.edu)
(Items 1-5 done 2026-12-07, one sequential run each, system memory peak at most
+2.6 GB over baseline. skid_buffer UVM 50/50 + mutants 3/3 (`stream/README.md`); sram
`sim_sram.py --sim verilator --proto apb --tech generic` PASS; ECC 297/297 (`ecc/README.md`);
FIFO 386/386 on the refactored RTL (`fifo/README.md`); if_err 530/530 (`if_err/README.md`).)

6. **`fifo_sync_<proto>` benches changed on csun.edu (queued 2026-12-10).** Outputs are now
   sampled at `smp_ev` (6 ns after the rising edge) instead of the falling edge
   (`fifo_tb_common.svh`, `tb_fifo_sync_*.sv`, `tests/test_sideband.sv`); the GLS-only test
   guards `ifndef CLAUDE_POSTSYN` were added. 2026-12-11: the reference model moved to
   `design/behavioral/fifo_model.sv` (`u_model.*` hierarchical calls; see the behavioural
   model section). Review against the Icarus-safe rules, then
   `cd IP/system/fifo && python3 verification/tools/regression_fifo.py --jobs 2` (all
   standard-host steps; also `--fpga` / SymbiYosys of Step 10). Records: README Simulation
   table, Regression standard-host row.
   2026-12-12: Icarus (all sets) and Verilator (3 sets) already pass in a csun.edu review
   check; `uvm_fifo.py` xsim include options fixed (`-i` / `--include`), not yet run on xsim.
   **2026-12-18: regression done, PASS 1311/1311** (160 min, `--jobs 2`, peak +4.2 GB: watch
   this, the 12-08 run peaked at 1.1 GB). Bench review against the Icarus / xsim rules: no
   interface, no fork, no "verilator" comments; one string `?:` passed to `$sformatf` in
   `fifo_model.sv:577` (system function, not a task; Icarus compiles it). UVM 270/270 on xsim
   with the include fix. Records: fifo README (sim note, regression row).
   `--fpga` first run 2026-12-18: 60/64. Vivado 32/32; Quartus 28/32, the 4 SV `sram`
   netlists FAIL: (1) Quartus Lite parse of the sram SV macros (fix: sram `quartus_sv.py`
   copies), (2) TECH 0 generic dp model rejected (10028 multiple drivers), (3) TECH ALTERA:
   `sram_macro_dp_altera` with COMMON_CLK 1 fails (272006 clock1 unused) - looks like an
   sram RTL bug on a path never elaborated before (sram FPGA matrix is COMMON_CLK 0 only).
   Details in the fifo README. **Fix (user, 2026-12-18):** sram leaf `clock1` fix (csun queue
   item 12) and the `verify_comp.fpga_flow` change: new optional component keys
   `fpga_tool_params` ({tool: fn(params) -> dict}) and `fpga_quartus_sv2005`; `quartus_sv.py`
   moved from `IP/system/sram/synthesis/quartus/` to `IP/common/verification/tools/` (sram
   `run_vendor_synth.py` imports it from there; sram Quartus 24/24 re-run, report identical
   apart from the footnote path). fifo `run_vendor_synth.py` sets Quartus `TECH = 2` for
   `MEM_STYLE 2` and the SV-2005 copies; Vivado unchanged (TECH 0). APB `sram` alone 4/4 PASS
   (SV Quartus 9,984 block bits, 0 critical). **Full `--fpga` re-run 2026-12-18 13:20-13:47
   (`--jobs 1`, 4 GB cap): 64/64 PASS**, 0 critical warnings, every `sram` netlist 9,984 block
   bits; fifo README updated. Item 6 done apart from the stale steps of item 7.

7. **Stale after the `verify_comp.py` edit (2026-12-18 13:13; queued 2026-12-18).** Every
   regression whose stale guard lists `IP/common/verification/tools/verify_comp.py` FAILs those
   steps as "stale" in `--collect` until they re-run (the change itself only touches
   `fpga_flow`, and only for components that set the new keys: fifo; the others build the same
   Vivado / Quartus projects as before):
   - fifo `regression_fifo.py`: **sim, sim-mutants, uvm, uvm-mutants, lint** (newest source
     `verify_comp.py`). Not stale: formal, formal-mutants (newest source `sim_fifo.py`
     2026-12-15), firmware. The sram `clock1` fix is not a fifo source (fifo's RTL list has
     only the sram generic dp leaf and the package). **Done 2026-12-18 15:36-16:57
     (`--skip-formal --skip-formal-mutants --skip-firmware --jobs 2`, 81 min): sim 390, sim
     mutants 44, lint 337, UVM 270, UVM mutants 40 all PASS; full `--collect` 1311/1311, no
     stale step; fifo README regression table + `report_standard_host.md`.**
   - IP/common `regression_common.py`: **ecc, fifo_sync, if_err, std_regs** (each lists
     `verify_comp.py`). Re-run each `verify_<comp>.py` on its host's flows, then `--collect`.
     These are both hosts' records: on csun.edu too, after the next pull.
     Checked 2026-12-18: on this host all four were already stale before this edit (results
     2026-12-07 / 08; newer since: `synthesis/comp/designcompiler/synth.tcl` 2026-12-11 for all,
     plus `verify_fifo.py`, `verify_std_regs.py`, `claude_std_regs_fv.sv`, csun.edu changes of
     2026-12-11). Last standard-host runs, estimated from work-file times: ecc ~23 min, fifo_sync
     ~17 min (12-08, `--jobs 2`; maybe a partial run), if_err ~40 min, std_regs ~18 min; each
     `verify_<comp>.py --sim local --lint --fpga --uvm --mutants`.
     **Done on this host 2026-12-18 17:58-20:12** (`regression_common.py --comp <c>`, one at a
     time): ecc 297/297 (21 min), fifo_sync 388/388 (27 min), if_err 530/530 (43 min), std_regs
     203/203 (18 min); also mst_if 420/420 (24 min, `--jobs 6`, lowest available 5.9 GB), stale
     since the bus_matrix retrofit changed `mst_if/sys/tb_sys_*.sv` (2026-12-17). `--collect`:
     **2143/2143 PASS**, no stale entry (was 2141 on 12-07: fifo_sync param-check +2). READMEs of
     the five components + IP/common README updated. csun.edu half still open (after the pull:
     the same five are stale there too).
   - Not affected: sram `regression_sram.py` (no stale guard; collects by file), timer,
     bus_matrix (do not use `verify_comp.py`). `quartus_sv.py` is not in any stale guard.

## `fifo_sync_<proto>` behavioural model (2026-12-11, csun.edu; committed)
- User decision 2026-12-11: the model is a shared checker. The directed benches' reference model
  moved from `fifo_tb_common.svh` into `IP/system/fifo/design/behavioral/fifo_model.sv` (module
  `fifo_model`, instance `u_model` in each `tb_fifo_sync_<proto>.sv`, included by the bench
  file) + `fifo_model_defs.svh` (register map / constants, also included by the bench). API:
  `sb_wr(acc, a, d, s, err)`, `sb_rd(acc, a, d, err)`, `sb_cycle()`, `sb_rd_snap()`,
  `m_reset()`, `clr_act()`, `mark_act()`; bench totals `n_fails()` = bench + model. Checks
  unchanged: APB default counters identical per simulator before / after (VCS 530/334,
  Xcelium 491/355; the two simulators differed before too). `sim_fifo.py` incdirs + `BEH`,
  `regression_fifo.py` sim sources + `design/behavioral/*`.
- csun.edu re-run lane U (`~/claude_ip_logs/laneU.sh`, started 18:51): GLS, sims + coverage,
  sim mutants, UVM + UVM mutants (`sim_fifo.py` changed), `regression_fifo.py --collect`. Formal
  lists `sim_fifo.py` as a source, so the collect will call formal (VC Formal, SymbiYosys)
  stale although nothing formal changed. User decision 2026-12-11: do NOT re-run formal for
  this (edits: include path + docstring only); record formal as stale-by-tool-edit.
- Lane U DONE 2026-12-11 19:18: gate level 128/128, sims + coverage 674/674 (VCS + Xcelium),
  sim mutants 44/44, UVM VCS 270/270, UVM mutants 40/40. `--collect` 1395/1397 REGRESSION
  FAILED only on two stale flags: formal (as above) and lint (results 07:26 older than the
  07:36 lane R `verify_comp.py` edit). User decision 2026-12-12: accept the lint results too
  (the edits do not affect lint). Recorded in the README Regression section; no re-run.
- 2026-12-12 (user: move the UVM scoreboard onto fifo_model, re-run on csun): done, uncommitted.
  `fifo_model.sv`: `sb_cycle()` = `sb_pins()` + `sb_native(ncyc, pins...)` + `sb_end()`
  (directed order unchanged); `sb_rd_beat(s, ...)` (head age / stability at the beat start,
  `head_ready_at` / `head_stable_at`, `last_npush` / `last_npop`); knobs `amb_ok`, `settled`,
  `chk_idle` (directed: 0 / 0 / 1); `dynamic_val`, `last_kind`, `last_msg`, `c_irq`,
  `c_amb_pop` / `c_amb_unf`; CTRL with CLEAR + ECC_INJ in one write drops the arm (as the UVM
  model and the RTL had it; the directed tests never do this). UVM: abstract
  `fifo_model_api` in `fifo_uvm_pkg.sv`, concrete `fifo_model_api_c` + `u_model` in
  `tasks/uvm/fifo_uvm_model_api.svh` (included by each top, set in uvm_config_db
  "fifo_model"); scoreboard keeps beat cycles, idle_o windows, settled pins, covergroup.
  `uvm_fifo.py`: `fifo_model.sv` in the list, include paths as leading list entries
  (`+incdir+` VCS, `-i` xsim; the shared `verify_comp.uvm_build` untouched).
  `regression_fifo.py`: UVM sources + `design/behavioral/*`. Check before the run: old vs new
  UVM bench, same seed, 7 configurations (apb default, axi4l pop_ecc_d17 / push dma, wb
  push_fwft_ecc / w64_pop_ecc fill_drain, ahb sram_ecc / d1): every counter identical.
  csun re-run lane V (`~/claude_ip_logs/laneV.sh`, 2026-12-12 07:20): GLS, sims + coverage,
  sim mutants, UVM + mutants, collect; no formal / lint (their sources did not change).
  LANE V DONE 2026-12-12 07:45: GLS 128/128, sims + coverage 674/674, sim mutants 44/44,
  UVM 270/270, UVM mutants 40/40; collect 1395/1397, only the accepted lint + formal stale
  flags. Recorded in README + checklist. (Pickup notes kept below for reference.)
  WHEN LANE V ENDS (next session): progress lines `LANE V ...` in
  `~/claude_ip_logs/csun_queue.log` (last: `LANE V DONE collect ...`); logs
  `~/claude_ip_logs/fifo_uvmmodel_{gls,sim,simmut,uvm,uvmmut,collect}.log`. Expected collect:
  only lint + formal stale (accepted, user decisions 2026-12-11 / 12; not re-run). Then add
  the lane V results to the README (Regression table row + UVM section), checklist fifo row
  and this section. Power (Step 11) is not re-run: checker-only change, stimulus identical
  (user told 2026-12-12). Do not commit unless the user asks.
- Standard host: item 6 now also covers the model refactor (hierarchical calls `u_model.*`
  from the bench and tests, `include` of a module file before the bench module: check Icarus /
  Verilator / xsim / ModelSim) and the UVM move on xsim (a class in the top module calling
  `u_model`, `-i` include paths from `uvm_fifo.py`).
- 2026-12-12 standard-host rules review (on csun.edu, oss-cad-suite in `~/tools/oss-cad-suite`,
  scratch work dir, not a record): Icarus 13 all 65 directed configurations PASS (APB default
  counters 491/355 = Xcelium), Verilator 5.043 apb default / axi4l pop_ecc_d17 / wb
  push_fwft_ecc PASS, no warnings. Found: `uvm_fifo.py` xsim include options `-i A -i B` lost the
  second `-i` in the shared `uvm_build` de-duplication -> now `-i BEH --include UVM` (VCS line
  unchanged). Lane W (`~/claude_ip_logs/laneW.sh`, logs `fifo_uvmfix_*.log`): UVM VCS 270/270,
  UVM mutants 40/40, collect 1395/1397 (only the accepted lint / formal stale flags). Recorded
  in README + checklist. Still open on the standard host: xsim / ModelSim runs (first real xvlog
  of the fix), Verilator other sets, FPGA / SymbiYosys. Watch on xsim: the older
  `8'($urandom_range(...))` / `16'($urandom_range(...))` casts in `fifo_uvm_pkg.sv` (uvm.md
  sized-cast pitfall).

## `fifo_sync_<proto>` Step 11 power (2026-12-11, csun.edu; committed)
- New runner `IP/system/fifo/synthesis/run_primepower.py` (`--cg --jobs 3`, 1 h): 130/130 PASS,
  record `synthesis/power/results.log` (`.gitignore` exception added), README "Power Analysis".
  Per Step 10 netlist: active (Step 4 bench + a bound SAIF recorder, bench files unchanged),
  idle (generated all-inputs-0 bench, 2000 cycles, `idle_o` checked), PrimePower at typical;
  `--cg`: ungated DC of base / opts SV (synth.tcl copy without `-gate_clock`, work/power/nocg)
  for the clock-gating saving (SAED32 45-50 %, SAED14 57-95 %, SKY130 86-96 %).
- SKIPPED: SAED90 24 + 6 ungated (accepted timing failures). SAED32 `ahb_sram` active total
  n/a (negative SRAM liberty power, the sram finding). SRAM macros dominate (SKY130 19 mW).
- Next for the fifo: standard host (queue item 6 + FPGA / Yosys), `fifo.ip.yaml`,
  behavioural model, Step 12 cleanup, tag.

## `fifo_sync_<proto>` (`IP/system/fifo`), Steps 1-9 (2026-12-08; committed)
Spec `.agents/IP_SPEC_fifo.md` **v1.3** (D-F11 2026-12-08: DEPTH >= 2 + RL with FWFT prefetch): user decisions 2026-12-07 **D-F9** (`DATA_W` 32 / 64;
other registers keep `[31:0]`) and **D-F10** (`STD_ID` = `[31:16]` type code from
`IP/common/design/systemrdl/claude_ip_types.yaml`, `[15:0]` options; fifo_sync `0x0010`), plus
"Implementation notes v1.2". The user asked to stop after Steps 1-3 for review.
- **New shared files:** `IP/common/design/systemrdl/claude_std_regs.rdl` (standard block,
  first implementation; fixes the bit layouts the sideband spec left open: `STD_VERSION`,
  `STD_PARAMS`, `DMA_CTRL`, `DMA_STAT`), `claude_ip_types.yaml`, `tools/claude_rdl_gen.py`
  (SV / VHDL packages, C header, HTML from any IP's .rdl), `tools/generate_std_regs.py` ->
  `IP/common/firmware/include/claude_std_regs.h`. `rdl.md` 2a documents the flow.
- **IP files:** `setup.sh`, `cleanup.sh`, `README.md`, `doc/spec.md`, `design/systemrdl/fifo.rdl`
  + `tools/generate_fifo.py` (`--check` = idempotency), generated `fifo_reg_pkg.{sv,vhd}`,
  `firmware/include/fifo_regs.h`, `doc/fifo_regs.html`; RTL `fifo_regfile`, `fifo_core`,
  `fifo_sync_{apb,ahb,axi4l,wb}` in SV and VHDL; runner skeletons in `verification/tools/`.
- **Checked (standard host):** Verilator `-Wall` clean on all four SV tops (BUS_SIDE 0/1/2,
  HAS_DMA, ECC, MEM_STYLE 1, DATA_W 64, DEPTH 1 / 17 / 65535); parameter checks fire
  (DATA_W 16, BUS_SIDE 3, HAS_DMA 2) in SV and VHDL; Icarus compiles every top; GHDL
  `--synth` clean on all four VHDL tops (only "found RAM" notes and the known unbound
  `sram_macro_dp` component of `claude_fifo_sync`); SV and VHDL tops port- and
  generic-identical. **Scratch smoke bench only** (APB, raw master, in the session
  scratchpad, not checked in): reset values, STD_ID / VERSION / CONFIG, access errors with
  ERR_EN 1 / 0, REG_ERR W1C, push / pop / overflow / underflow, PEEK, debug-freeze peek,
  IRQ sticky + enable, SOFT_RST, DMA RX request / drop / ACK_ERR, idle, BUS_SIDE 1 / 2 native
  paths: PASS on Icarus (SV, 8 configs) and xsim (VHDL DUT, 5 configs). Not yet tried:
  MEM_STYLE 2 (sram macro), Yosys / Vivado / Quartus, DC.
- **User review 2026-12-07:** std bit layouts, SOFT_RST (keep configuration, clear status)
  and PEEK = 0 with BUS_SIDE 1 + FWFT 0 approved. **Standard block made a shared module
  now** ("so we do not need to re-verify this block"): `IP/common/design/rtl/{verilog,vhdl}/
  claude_std_regs.{sv,vhd}` + generated `claude_std_regs_pkg.{sv,vhd}` (`generate_std_regs.py`
  now writes them too). Generic over `IRQ_N` / `IRQ_STICKY` (sticky vs level causes),
  `HAS_DMA`, `HAS_FREEZE_ACT`, `HAS_HALT` (HALT_REQ / ABORT pulse / HALTED input),
  `HAS_FRAME_ERR`, `EVT_N` (EVT_EN) / `EVT_MISS_MASK`; the IP keeps its own access map and
  feeds `reg_err_i`; `wr_bad` / `rd_bad` cover STD_ID/VERSION/PARAMS writes and IRQ_SET reads;
  soft reset and abort pulses gated by `test_mode_i` (new `test_mode_i` port on
  `fifo_regfile`). `OWNER` reads 0 (ctl_stream ownership not implemented: adding it later
  re-opens this block's verification). Re-checked after the move: Verilator `-Wall` clean
  (block alone in 4 configs, all four FIFO tops), GHDL `--synth` clean, SV / VHDL names
  identical, smoke PASS Icarus 8 configs + xsim VHDL DUT 5 configs.
- **`idle_o` redefined (user 2026-12-07):** BUS_SIDE 0 = idle after 8 quiet cycles at any
  fill level (8, not 4: the DMA request can rise 6 cycles after a push); BUS_SIDE 1 / 2 =
  constant 0 (native port, no wake path). Spec notes, README, doc/spec.md updated; lint,
  GHDL synth, smoke (Icarus 8 + xsim 5, new idle checks) pass. Step 4 formal must prove
  "idle_o = 1 and no input active -> no state change".
- **`claude_std_regs` verification:** standard host done 2026-12-07, 203/203 in one run
  (18 min, peak 1.6 GB): 12 sets x 5 simulators, lint 55, FPGA 8, UVM 40 + UVM mutants 8,
  mutants 8 (`IP/common/verification/std_regs/README.md`; runner `verify_std_regs.py`,
  registered in `regression_common.py` as `std_regs`). csun.edu first run queued (item 8).
  The SV RTL uses local parameters for the package constants, because Yosys rejects the
  import. `fifo_regfile.sv` now does the same (qualified local parameters; Yosys and
  Verilator lint clean, behaviour unchanged).
- **Step 4 done on the standard host (2026-12-07):** one SV bench per protocol
  (`verification/testbench/tb_fifo_sync_<proto>.sv`, own `DATA_W`-wide master + monitor;
  model / scoreboard / native side / per-cycle checks in `fifo_tb_common.svh`; 16 tests in
  `verification/tests/`), runner `verification/tools/sim_fifo.py` (17 sets, `--mutants`).
  Icarus 65/65, Verilator 65/65, xsim 130/130 and ModelSim 130/130 (SV + VHDL tops), mutants
  44/44; GUI scripts in `verification/modelsim/` and `verification/vivado/` checked on APB.
  Decisions recorded in the spec ("Implementation notes v1.2, Step 4"): VHDL tops under the SV
  bench (directed_tests.md alternative, as the sram; no GHDL / VCS-MX sim runs), own bus
  masters instead of the 32-bit shared BFMs, model timing rules. One bench-model bug found on
  the way (IRQ_OVF judged after a same-cycle IRQ_SET); no RTL bug. csun.edu item 9 queued.
- **Step 5 done on the standard host (2026-12-08):** `verification/tools/lint_fifo.py` on the
  shared `verify_comp.lint_flow` + DFT / SIDEBAND / PARAMS checks; 325/325 PASS (5.5 min,
  75 MB), `--inject` gate PASS; waivers W1-W3 as RTL pragmas (`verification/lint/waivers.md`).
  Found and fixed two missing range checks (APB `DATA_W` 64; `FWFT` 2 with `BUS_SIDE` 0 / 2);
  Icarus 65/65 and ModelSim 130/130 re-run after them (Verilator / xsim not re-run: the
  change is elaboration checks only). SpyGlass added to csun.edu item 9. Verible is not in
  `lint.md` and was not run.
- **Timer Vivado GUI scripts fixed (2026-12-08):** `create_project_*.tcl` used
  `add_files -sim_only` (unknown in Vivado 2023.2), lacked the IP/common tests include dir
  (`ip_test_pkg.sv`), and the `custom_tcl` wave script replaced Vivado's run step without a
  `run -all`; projects now go to `verification/work/vivado_gui/<proto>` (git-ignored).
  All four checked in Vivado 2023.2 batch: PASS, no warnings. Timer RTL / bench unchanged.
- **Step 6 done on the standard host (2026-12-08):** UVM in
  `IP/system/fifo/verification/tasks/uvm/` on the shared bus agent, runner
  `verification/tools/uvm_fifo.py`; xsim 270/270 (15 min 34 s, 0.69 GB peak, `--jobs 2`),
  every reachable coverage bin, UVM mutants 40/40 (11 min 4 s). No RTL change. Found:
  AXI4-Lite / Wishbone write the regfile one cycle before their response, so the scoreboard
  processes the native side one cycle late, and AXI with `BUS_SIDE` 1 runs with BREADY high;
  `CTRL` with `CLEAR` + `ECC_INJ` drops the arm (RTL behaviour, not yet in the `CTRL`
  description: open item in `IP_SPEC_fifo.md` Step 6 notes). Base test sets a UVM quit count
  of 20 (a mutant used to flood 354 MB of errors and kill the runner). `status_strobes_ignored`
  now has a directed kill in `fifo_fill_drain_test` (random traffic alone missed it on AXI).
- **Step 7 done on the standard host (2026-12-08):** block checkers
  `verification/formal/fifo_core_fv.sv` / `fifo_regfile_fv.sv` (ports only, immediate
  assertions, assume-guarantee via `a_g_*`); runner `verification/tools/formal_fifo.py`
  (SymbiYosys: generated flat wrappers + .sby, since Yosys ignores `bind`; VC Formal flow in
  `formal_fifo_vcf.py` + `verification/formal/vcf/`). SymbiYosys 46/46 (51 min, 0.3 GB,
  `--jobs 2`), formal mutants 11/11. No RTL change. Found: `full` + `empty` together with
  prefetch and `DEPTH` < 2 + `RL`, **fixed 2026-12-08 (user decision D-F11)**:
  `claude_fifo_sync` rejects those configurations (csun.edu item 10), sets moved to DEPTH 4; `c_set_wins` unreachable on one-access buses with `BUS_SIDE` 0 (cover scoped).
  VCF files only elaborated in xsim with stubbed common checkers (xsim lacks
  `default disable iff`); first real run is csun.edu item 9.
- **Step 8 done on the standard host (2026-12-08):** `verification/tools/regression_fifo.py`
  (+ `verification/regression/run_regression.sh`, `README.md`): runs all step runners, checks
  entry counts against the runners' lists, verdict lines and log age against each step's
  sources. 1126/1126 PASS (137 min, 1.1 GB peak, `--jobs 2`); after D-F11 1138/1138 (156 min), report
  `verification/regression/report_standard_host.md`. The age check caught the UVM mutant log
  predating a `fifo_uvm_pkg.sv` edit; re-run 40/40. `cleanup.sh` calls its `--clean`.
- **Step 9 done on the standard host (2026-12-08):** driver `firmware/src/fifo.c` +
  `include/fifo.h` (one driver for the 4 buses, handle from `fifo_init(&dev, base)`, refuses
  wrong-side / empty / full / wrong-width / missing-feature calls; 64-bit `DATA` through
  `MMIO_READ64` / `MMIO_WRITE64` when the platform has them, else `FIFO_ERR_UNSUPPORTED`),
  `include/platform.h` is a symlink to the common stub, host test against
  `firmware/test/fifo_model.c`, runner `verification/tools/fw_fifo.py` 173/173 (116 checks,
  47/47 mutants, ARM 1456 B / RISC-V 1524 B). Regression step `firmware` added;
  `--collect` 1311/1311.
- **Step 10 done on csun.edu (2026-12-09, uncommitted):** `synthesis/run_vendor_synth.py`
  (`--dc`, `--gls`, `--fpga`) + `run_primetime_sta.py`, matrix D-F12 (32 netlists per PDK).
  DC 128/128, PrimeTime 192/192, gate level (SDF) 128/128; SAED90 accepted known (user,
  dc / sta / gls). Clock gating 95-99 % of flops. Fixes: SKY130 feedthrough fanout; shared
  gate-level fixes that every IP now gets: SAED32 SSR flop model (`pdk_cell_models.py`),
  SKY130 SRAM read delay from the SDF (`pdk_sram_models.py`, the sram IP's SKY130 gate level
  not re-run with it), clock-gate AND delays zeroed in the SDF (`verify_comp.run_gls` only).
  `synthesis/known_issues.md`, README "Synthesis Results", spec notes Step 10.
  **Standard host:** `run_vendor_synth.py --fpga` (Vivado / Quartus / Yosys) and the SymbiYosys
  re-run with the changed checkers, and `sim_fifo.py` (all local simulators) + mutants
  because the benches changed (2026-12-10: outputs sampled at `smp_ev`, 6 ns, not the
  falling edge). SAED90 gate level fixed 2026-12-10 (gated-clock / TE wire delays zeroed,
  sample point): 128/128 with 104 PASS, 24 known (`opts` / `push` / `sram` timing). The sram
  IP's 8 SAED90 gate-level "known" results likely share the wire-delay cause (unchecked).
- **Next:** Step 11 (power), the behavioural model `design/behavioral/fifo_model.sv` (from
  the bench model), and `fifo.ip.yaml` once `ip_meta.py` exists.

## `claude_ecc` + `claude_fifo_sync` (2026-12-01; committed)
Specs: `.agents/IP_SPEC_ecc.md` v1.0, `.agents/IP_SPEC_fifo.md` v1.1 (D-F1 … D-F8; v1.1 fixed
the Timing table). Requirement: every FIFO tested on all four buses **and** a plain native
interface (also `fifo_async`). User 2026-12-01: ECC and FIFO meet the full design, simulation
and synthesis requirements; **then replace the sram's ECC with `claude_ecc_*`** (next task;
the sram is signed off, so it needs a csun.edu re-run afterwards — user-requested).
- RTL (SV + VHDL): `claude_ecc_{pkg,enc,dec}`, `claude_fifo_sync`, `claude_fifo_pkg.vhd`.
  RTL rules found: Yosys rejects `import pkg::*;` in a module header (call package functions
  qualified), Quartus Lite rejects `for (genvar i ...)` and a VHDL generic whose default uses
  an earlier generic (the FIFO has no `CW` generic; ports use the expression).
- Verification: shared runner core `IP/common/verification/tools/verify_comp.py` (group
  description per block: `verify_ecc.py`, `verify_fifo.py`), generic DC / PT scripts
  `IP/common/synthesis/comp/`, both added to `regression_common.py`. Benches drive at the
  rising edge (+1 ns under Verilator, `CLAUDE_TB_DRV`) and check at the falling edge.
  ModelSim needs path-qualified `-G/<top>/<name>` (plain `-G` hit the sram macro's `W`).
- **Memory (user 2026-12-01: two crashes, one took the PC down):** the runner re-executes
  itself in a `systemd-run --user --scope -p MemoryMax=10G -p MemorySwapMax=0` cgroup
  (`CLAUDE_MEM_MAX`), `--jobs 1` and Verilator `-j 1` on the standard host; ECC K = 1024 /
  4096 are never built by Verilator / xsim / ModelSim / Yosys (`heavy_sets`). Run one flow
  at a time.
- **Standard host done (2026-12-01):** ECC 297/297, FIFO 386/386 (one sequential run each,
  peak 1.6 GB); `regression_common.py --collect` 1408/1408 (all five IP/common components).
- **sram switched to `claude_ecc_*` (done; csun.edu re-runs done 2026-12-05 / 06: regression 2749/2749, DC, PT, gate level):** standard-host sram regression
  513/513 (sim Verilator 4 + xsim 20, lint, firmware 152, Vivado / Quartus / Yosys 72). The
  sram's Quartus helper `synthesis/quartus/quartus_sv.py` now leaves modules that already have
  explicit `generate` regions unchanged (it nested them; flow fix, no RTL change).
- **Next:** `.agents/IP_SPEC_if_err.md` v1.0 approved 2026-12-02 (D-E1 … D-E5 as
  recommended). RTL of the four bridges written 2026-12-02 (`IP/common/design/rtl/{verilog,
  vhdl}/claude_<proto>_if_err.*`, lint / GHDL clean) -> their verification group
  `IP/common/verification/if_err/` (spec "Verification plan": regfile model, old bridge
  side by side, UVM, formal equivalence). Step 1 done 2026-12-04: regfile model
  `if_err/tb/claude_regfile_model.{sv,vhd}` (map port 2 bits / word RW/RO/WO/unmapped,
  `err_en`, sticky `reg_err`, X outside valid cycles, counters, bridge checks); Verilator
  `-Wall` clean, directed scratch checks pass on Icarus and GHDL. Step 2 done 2026-12-04:
  benches `if_err/tb/tb_claude_<proto>_if_err.{sv,vhd}` (own DATA_W-wide masters, spec
  note 1.0.1; shared `if_err_common.svh` / `if_err_tb_pkg.vhd` + `if_err_seq.vhd`); all 8
  pass by hand on Icarus / GHDL at 32/4, 8/1, 64/10, APB on Verilator, AHB sv-vhdl on xsim;
  12 hand mutants (3 per protocol) all caught. Step 3 done 2026-12-04: `verify_if_err.py`
  (+ `verify_comp.py` keys `incdirs`, `dc_in2out_ok`; synth wrappers `if_err/synth/`):
  standard host 380/380 (README). Step 4 done 2026-12-04: formal harnesses
  `if_err/formal/` (VC Formal: csun item 7); bound into the benches on xsim they pass.
  Step 5 done 2026-12-04: the spec's 11 mutants in the runner, all killed by Icarus; with
  the harness bound on xsim each also trips a harness assertion. Step 6 done 2026-12-04:
  UVM `if_err/uvm/` (shared bus agent unchanged; scoreboard with regfile shadow, map,
  err_en, model counters, reg_err; tests random / error / b2b / reset; AXI top shim holds
  the READYs until the response because the bridge keeps one transfer per channel while
  the agent queues 4; slave-side bus checks in each top, needed to kill the Wishbone
  ack_with_err mutant). Standard host, one run `--sim local --lint --fpga --mutants --uvm`:
  **530/530** (README); `regression_common.py` entry now includes `--uvm`. Note: the
  regression collect still marks `ecc` and `fifo_sync` stale against
  `synthesis/comp/designcompiler/synth.tcl` (IN2OUT allow-list, step 3; DC is csun-only,
  default behaviour unchanged): re-run their standard flows, or let csun item 5 cover it.
  Next: `IP/system/fifo` (bus versions), then `claude_fifo_async`.

## `claude_skid_buffer` + shared stream verification (2026-11-29; committed)
Spec `.agents/IP_SPEC_skid_buffer.md` v1.0 (approved, D-S1..D-S4 as recommended). Everything:
`IP/common/verification/stream/README.md`; runner `verify_stream.py` (component list, so
`claude_fifo_stream` / `claude_stream_fmt` join it).
- csun.edu, one clean full run: **118/118 PASS** (sim VCS/Xcelium/VCS-MX 25, coverage 12,
  SpyGlass 5 + param checks 7, formal 10, mutants 3/3, DC 16, PT 24, GLS 16).
- New shared files: `tasks/tasks_stream.sv`, `tasks/claude_stream_bfm_pkg.vhd`,
  `formal/claude_stream_fv.sv`, `tools/claude_stream_vec.py`, `tools/verify_stream.py`,
  `synthesis/stream/`. Small edits to shared tools: `claude_vcf.py` (BUS_PROTOCOLS "stream"),
  `verify_mst_if.py` (urg_dut_row / cov_items take an optional `dut`; mst_if unchanged).
- SKY130: DC-only `max_transition 1.42` (one VHDL net was 1.53 of 1.5 ns).
- Bench lesson: drive every input incl. reset at the rising edge and start the clock at 0 with
  the first edge a full period in (SAED90 GLS with SDF failed on a falling-edge reset).
- **Standard host 2026-11-30:** `verify_stream.py --sim local --lint --fpga --uvm`
  **118/118 PASS** (incl. Verilator 5, UVM 50 + mutants 3) after bench fixes in
  `tasks_stream.sv` for Icarus and Verilator. csun.edu re-runs queued (top of this file).
- **Next:** the next 0.2 component (`claude_stream_fmt` or the FIFOs).

## Master adapters `claude_<proto>_mst_if` (2026-11-28) — read first
Phase 0.2 (`IP_PHASE_CHECKLIST.md`). Spec: `IP_SPEC_mem_bus.md` "Initiator side" (merged
2026-11-28; `IP_SPEC_mem_bus_initiator.md` is a stub). Everything: `IP/common/verification/mst_if/README.md`.
- **APB / AHB / AXI4-Lite** committed and pushed as `334f700` (csun.edu: sim, formal, SpyGlass,
  DC, PT, gate-level; FSMs refactored to two-process after SpyGlass STARC05-2.11.3.1).
- **Wishbone `claude_wb_mst_if`** built the same day, **uncommitted**: SV + VHDL, `MAX_RETRY`
  retries after RTY (one idle clock between attempts, `mem_err` when exhausted), SV and
  pure-VHDL loopback benches with a retry injector, formal harness, SpyGlass project.
- **One csun.edu run of all four** (`verify_mst_if.py --lint --sim all --formal --dc --sta
  --gls --sys`, after the standard-host rule fixes): **338/338 PASS**; formal mutants 14/14.
- **System test through bus_matrix** (`verify_mst_if.py --sys`, `mst_if/sys/`, uncommitted):
  32/32 on VCS + Xcelium (4 protocols x adapters SV/VHDL x bus_matrix SV/VHDL); two broken
  adapters caught. Time-0 trap: `claude_mem_model` clears itself in its own `initial`, so a
  backdoor preload must wait for the first clock (VCS ran it after the bench's).
- **Standard-host tools have never seen this code** (none are on csun.edu). Checked against
  the written rules only (`rtl.md` §4g, Icarus-safe benches); fixed 2026-11-28: a `CntW'(...)`
  parameter-width cast and `+ 1'b1` in `claude_wb_mst_if.sv`, unpacked-array localparams,
  `'{...}` initializers and `inside` in `sys/sys_tests.sv`, `localparam realtime` ->
  `real`. Watch on the first standard-host run: `claude_wb_mst_if` (SV + VHDL) in Verilator,
  GHDL `--synth`, Yosys, Vivado, Quartus; `tb_claude_wb_mst_if.sv` on Icarus / xsim /
  ModelSim, `tb_claude_wb_mst_if.vhd` on GHDL; the two-process RTL of all four; the bench
  changes (`drv` event, `rst_prev_q`, `MST_POSTSYN`).
- **Standard host 2026-11-29:** `verify_mst_if.py --sim local --lint --fpga` **236/236 PASS**
  (all four, incl. GHDL on `tb_claude_wb_mst_if.vhd` and the new SV bench tests on Icarus /
  xsim / ModelSim). One Verilator `-Wall` WIDTHTRUNC on `CntMax` in `claude_wb_mst_if.sv`
  waived in `mst_if/lint/verilator_waivers.vlt` (config file, RTL unchanged, no csun.edu
  re-run). `verify_mem_if.py` gained `--fpga` (Vivado + Quartus, 16/16). Rule added to
  `directed_tests.md`: SV benches and designs must pass on the OSS CAD Suite Icarus.
- **Standard host 2026-11-30:** `verify_mst_if.py --sim local --lint --fpga --sys --uvm`
  **420/420 PASS**: system test 40 (xsim 16, ModelSim 16, Icarus 4, Verilator 4; fork
  branches named in `sys_tests.sv` for xsim), Verilator loopback 19, UVM 120 + mutants 5.
- **IP/common regression (2026-11-30):** `IP/common/verification/tools/regression_common.py`
  runs the skid buffer, master and memory adapter runners with this host's flows (or
  `--collect`s their results.log) into `IP/common/verification/regression/report*.md`;
  required flows per host and a stale-result guard. On csun.edu: run it after the queue
  above to produce `report.md`.
  **Done 2026-12-12 (lane X, `~/claude_ip_logs/laneX.sh`, log `common_regression.log`): csun.edu
  full run PASS 2419/2419, all seven components, 456 min** (replaces the FAIL 1163/1198
  collect of 2026-12-08).
- **UVM and Verilator for IP/common (user 2026-11-30):** shared agents
  `IP/common/verification/tasks/uvm/`, environments `stream/uvm/`, `mst_if/uvm/`, runner
  `tools/uvm_common.py` (`--uvm` in both component runners). Rules for future common
  components: `Claude_IP.md` (Common Components Rule), `uvm.md` ("IP/common components"),
  `directed_tests.md` (Verilator). UVM on VCS queued (top of file).
- Coverage (`--coverage`) and `dft_drc` (`--dc`) were added 2026-11-28 (README "Code coverage").
- **sram / bus_matrix SAED32 design-rule fix done 2026-11-28** (user-approved; checklist).
  bus_matrix SAED90 setup -0.81 ns accepted (user); sram SKY130 marginal max_capacitance
  fixed with a DC-only 5 % library max_capacitance derate (SKY130 pin-capacitance ranges). Coverage now gated per run (waiver file); pure-VHDL
  benches have the new tests (shared `claude_mem_model.vhd` gained `err_lo_bit`).
- Shared files changed for this work: `claude_ahb_fv.sv` (`IDLE_STALL`, default 0; mem_if AHB
  formal re-run 2/2 PASS; bus_matrix / sram formal not re-run), new `claude_mst_xfer_fv.sv`.


## Step 11 cleanup (2026-11-25 late, uncommitted) — read first
Plan §21. cleanup.sh (+ `verification/firmware/`), `.gitignore` (xsim / Vivado scratch),
spec finalized, clean regression 513/513 on the standard host after one flow fix: the
AXI4-Lite Verilator build compiles with `--build-jobs 1` (it was OOM-killed at the 8 GB cap;
peak now 4.8 GB, build ~50 min). Tree cleaned again. **User commits and tags `v1.0.0`.**
csun.edu clean regression for `report.md`: done 2026-12-12, 2419/2419 (lane X).

## Standard-host free/open-source flows (2026-11-25 evening, uncommitted) — read first
Full log: `project_sram_plan.md` §20. Regression (standard host) **513/513 PASS**:
Verilator 4/4, xsim 20/20 (+4 SKIP), Verilator + GHDL lint, firmware 152/152 + cross builds,
Vivado / Quartus / Yosys 24/24 each. RTL edits only in the XILINX / ALTERA leaves (§20.2);
bench edits for xsim (§20.3). Optional csun re-runs: VCS + Xcelium directed sims (bench
edits), SpyGlass apb_xilinx / apb_altera (leaf edits). Not ported: SymbiYosys formal, UVM in xsim.
**What is left for the SRAM:** the single list in `project_sram_plan.md` "Open items (pruned
2026-11-25)"; older "Open:" lines below are struck through where resolved.

## Step 12 power (2026-11-25, uncommitted) — read first
- `sim_sram.py --power` (run_power / run_power_one / power_libs) + SAIF capture in
  `sram_tb_postsyn_body.svh` (`+saif`, VCS toggle tasks per netlist). Typical-corner libs incl.
  macros; DC's WLM applied by name (the .sdc's SS-library line dropped).
- 36/36 PASS (4 buses x SAED32/14/SKY130 x base/opts/dp, SV netlists), 100 % SAIF; SAED90 SKIP.
  SAED14 9.0 / 11.3 / 19.9 mW, SKY130 11.2-11.8 / 38.6-39.2 / 53.0-53.9 mW (base / opts / dp);
  macros > 95 %, from free-running macro clocks. SAED32 macro power invalid (vendor liberty
  negative input-pin internal_power) — logic only reported. README "Power Analysis",
  known_issues.md "Power analysis". Open follow-up: per-bank macro clock gating (not requested).

## Step 10 synthesis (2026-11-24/25, uncommitted) — read first
Full log and every user decision: `project_sram_plan.md` §18 (18.1-18.6).
- **DC** `synthesis/run_vendor_synth.py --dc` + `designcompiler/synth.tcl`: base / opts / dp x 4 buses
  x SV/VHDL = 24 netlists per PDK (96). SAED WLM picked from logic area; 0.2 ns setup margin
  (`set_clock_uncertainty` after `write_sdc`). SAED32 links a patched SRAMLP liberty
  (`IP/common/synthesis/designcompiler/build_saed32_sram_libs.py`, cache not committed).
  SAED32/14/SKY130 24/24 MET; SAED90 2/24 — accepted (user 2026-11-25), `synthesis/known_issues.md`.
- **RTL changes for DC (user approved):** SV untyped `INIT_FILE`; VHDL rewritten to the DC
  VHDL-2008 subset (see `VHDL2008CodingStyle.md` "Design Compiler subset"); ECC RMW registered (s2),
  RL2 register before the decoder (`sram_port` SV/VHDL, `sram_model` latency per entry).
- **Re-verified on that RTL:** Step 4 80/80, UVM 1440/1440, mutants 9/9, formal 26/26 (new lemmas
  `sram_leaf_fv a_word_ok`, `sram_port_fv`; core_ecc a_err_rule proven again), SpyGlass 24/24.
  `regression_sram.py --collect` was NOT regenerated.
- **STA** `synthesis/run_primetime_sta.py` + `primetime/sta.tcl`: 6 targets x 24, setup + hold, DC's
  per-netlist WLM. All PASS except SAED90 (accepted).
- **Gate level** `sim_sram.py --postsyn [--no-sdf]` + `testbench/sram_tb_postsyn_body.svh`: 24/24
  PASS, SAED90 8 KNOWN (pass with --no-sdf). Vendor model bugs fixed in generated copies:
  SAED90 SSR flops (`IP/common/verification/tools/pdk_cell_models.py`), SKY130 OpenRAM read delay
  (`pdk_sram_models.py gate_level=True`).
- **UPF** `design/upf/` + `verification/tools/lp_sram.py` (VC LP): 12/12 PASS.
- **Power cycle counts** checked vs SAED32-LP databook: valid to 180 MHz; kept (user).
- ~~Open: Vivado / Quartus / Yosys flows~~ (done 2026-11-25, plan §20). Still open: timer and bus_matrix
  postsyn still compile the vendor SAED90 `saed90nm.v` (SSR-flop bug not checked there); Step 11
  cleanup / tag open (Step 12 power done since, see the top of this file). /tmp aging deleted 14 bus_matrix files again
  (restored from HEAD 2026-11-25).

## Step 9 firmware (2026-11-23 late, uncommitted) — read first
- `IP/system/sram/firmware/`: sram.h, src/sram_memtest.c, src/sram_sideband.c, src/sram_access.h,
  CMakeLists.txt, build.sh, examples/sram_example.c, test/ (fault model + test_sram.c). Plan §17.
- Runner `verification/tools/fw_sram.py` -> `verification/firmware/fw_results.log`: host 124/124,
  mutants 22/22 killed, compile 3/3, cross SKIP x2 (no compilers). Regression step `firmware`
  added; `--collect` 2749/2749. README "Firmware" written.
- ~~Open: cross build + code size~~ (done 2026-11-25 on the standard host: ARM 2000 B / RV32 2228 B text). Was: csun `/tmp/pet43490/CrossCompilers` is gone (/tmp aging); either
  reinstall outside /tmp (setup.sh points at /tmp) or run `fw_sram.py` on a standard host.
  Next plan step: **Step 10 synthesis**.

## Step 8 lint (2026-11-23, uncommitted) — read first
- `lint_sram.py` SpyGlass: 20 lint + 4 CDC configs, **24/24 PASS**; waivers `verification/lint/waivers.md`
  (65 RTL pragma blocks); README "Lint Results"; plan §16. RTL touched: pragmas (comments) in 26 SV
  files + removal of dead `stored_overall` (sram_ecc_dec.sv). Sims re-run: 8/8 SV GENERIC VCS+Xcelium PASS.
- Regression `--collect` 2599/2599. Coverage tables are from before the edit (sram_ecc_dec may move
  slightly on the next `--coverage` run).
- CDC filter tightened 20:4x: only the reviewed info rules in `_CDC_INFO_RULES` (lint_sram.py) are
  dropped (was every CDC info row); waivers.md "CDC report filter". Full re-run 20:45: 24/24 PASS,
  0 findings, same filtered counts; structural CDC checks (Ac_unsync/conv/glitch, Ar_*) all 0.
- ~~Open: standard-host lint (Verilator/GHDL) written but not run.~~ Done 2026-11-25: Verilator 20/20, GHDL 40/40 (plan §20). Next plan step: **Step 9 firmware**.


## Step 7 (2026-11-23, uncommitted)
- `verification/tools/regression_sram.py` (+ `verification/regression/run_regression.sh`),
  README "Regression", plan §15. `--collect` on csun: 2598/2599, the only FAIL is lint (Step 8
  skeleton, by design). Full non-collect run not done (~4-5 h).
- Next plan step: **Step 8 lint** (SpyGlass on csun incl. CDC on the separate-clock dual port;
  Verilator/VHDL lint on a standard host). `verification/lint/spyglass/` already exists.
- Scratch in `verification/work/`: run_full_recheck.sh, run_uvm_matrix.sh, full_recheck.done,
  step4_regression.log, uvm_matrix_20261121/ (ignored, removable).


## 2026-11-23 session (read first)
- **Full UVM matrix of 2026-11-21: 1352/1440 PASS** (copy: `verification/work/uvm_matrix_20261121/`).
  Two bench bugs, no RTL bug:
  1. AXI `err_irq` count (all AXI power/stress, saed14 dp): `err_irq_q` pulses one cycle after
     the core response, but the scoreboard merged pulses by bus completion (t_end); with
     BREADY/RREADY stalls R and B complete on one edge after two core responses (or the
     reverse). Fix: monitor fills new item field `t_rsp` (AXI: edge BVALID/RVALID rose, a fixed
     delay after the core response; other buses = t_end), `irq_at(it.t_rsp)`.
  2. Xcelium SAED14 dp power (ahb/apb/wb, 6 runs): `sram_model` mismatches. With one clock,
     `p_model` (side band: wake fill) and `p_model_b` (B grant prediction) run on the same
     edge in simulator order; Xcelium ran B first, so the wake zero-fill erased a B write.
     Fix: `sram_model` parameter `COMMON_CLK`; side band moved into `side_band()` (once per
     edge), called by port B first when COMMON_CLK. Set in the UVM tb (`CC`) and the Step 4
     bench (dp0 `DP0_CC`, dp1/dp2/dp3 1).
  Spot re-runs: vcs axi4l sv generic base 5/5, vcs axi4l sv saed14 dp 6/6, xcelium apb sv
  saed14 dp 6/6 PASS.
- **`claude_wb_mem_if` 89.9 % closed:** the UVM WB driver now drives stray STB/WE/ADR with CYC
  low on ~1/4 of the idle cycles before an item (B4: must be ignored). WB SV generic base:
  module no longer weakest (sram_clr 90.19). Other uncovered conditions are unreachable here
  (gnt without req, err/rvalid without pending).
- **Running detached:** `verification/work/run_full_recheck.sh` = full UVM matrix
  (`uvm_full_matrix.log`, `work/uvm/results.log`) then the Step 4 regression
  (`work/step4_regression.log`); writes `work/full_recheck.done` at the end.
  **UVM matrix done 17:1x: 1440/1440 PASS**; functional 100 % merged per cfg (base/full/dp);
  weakest module of any build 90.19 (sram_clr), all >= 90.
  **Step 4 regression 17:26: 80/80 PASS**, per-run coverage identical to the README tables.
  README UVM section rewritten for the full matrix (+ the three fixes); Step 4 coverage note
  dated. **Step 6 open:** none from the matrix. Remaining: plan §14 wrap-up / user review, commit
  (user commits). `verification/work/uvm_matrix_20261121/` holds the failing first matrix (scratch;
  `cleanup.sh` removes work/).

## 2026-11-21 session (read first)
- **/tmp aging:** the repo is in /tmp; systemd-tmpfiles deletes files idle > 10 days. 186 tracked
  files were gone at session start and were restored from HEAD. Check `git status` for ` D` first.
- **Step 4 re-run on csun (after the Step 5 RTL edits): 80/80 PASS** after three fixes (plan §13.7
  last entries): VHDL `COVER` -> `COVER_C` and an `unsigned` reduction in `sram_clr.vhd` (Xcelium
  parse; no functional change), `test_clear` busy bound, `test_reset_busy` R3 waits for the
  wake-up clear. **Open:** `sram_ecc_dec` SV scores 75.7 in the PDK runs (target 90): the
  Verilator-salvage ECC rewrite has one condition per data bit; only GENERIC (backdoor) makes
  single errors beyond bits 0/1. Options: (a) Step 4 bench gets the UVM read-path stuck-bit knob
  (sweep every data bit on s32e/s64), (b) exclude those conditions (justified by the exhaustive
  SECDED sweep). **User chose (a), 2026-11-21:** done — `RD_FAULT(U, I, MW)` in
  `sram_tb_body.svh` (any stored bit, either value; s32e/s64/s24/dp1/dp0), `test_ecc` sweeps
  every stored bit (single errors) and, after an injected bit-0 error, every data bit (double
  errors; model told via `sram_model.set_stuck`). Spot checks PASS (VCS SV SAED32, VCS VHDL
  SKY130, Xcelium VHDL SAED14). Full regression re-run pending. Verilator not re-run (standard
  host; uses the native per-bit force).
- **Final Step 4 regression 2026-11-21: 80/80 PASS**, weakest module SV 92.95 / VHDL 92.99,
  `sram_ecc_dec` SV >= 94.32 in every run; README tables regenerated.
- ~~**UVM open:**~~ (closed: WB driver drives stray STB/WE/ADR, see 2026-11-23 section; matrix 1440/1440) `claude_wb_mem_if` code coverage 89.89 / 89.93 in the WB SV dp / base UVM builds
  (target 90). Full 240-build UVM matrix running (`--jobs 1`), README UVM section has GENERIC
  results only; update when it finishes.
- **Committed by the user: 5f39b32 "SRAM UVM work"** (includes the scoreboard irq-edge fix:
  err_irq_o is the OR of both ports, same-edge errors are one pulse; found on SAED14 dp).
- **Full UVM matrix running detached** (setsid, survives the session): started 2026-11-21 ~14:45,
  `verification/work/run_uvm_matrix.sh`, log `verification/work/uvm_full_matrix.log`, results
  `verification/work/uvm/results.log` + `work/uvm/coverage/{per_build,functional}.txt`
  (240 builds, 1440 runs, ~1.5-2 h). Next: read those, update the README UVM section (now
  GENERIC only), close the `claude_wb_mem_if` 89.9 % gap (WB SV base/dp).
- **Commits:** the user commits (said 2026-11-21 "I will commit today when ready").
- **Step 6 (UVM):** bench `verification/tasks/uvm/` (plan §14), runner `uvm_sram.py`, mutation
  runner `uvm_mutants.py` (9/9 killed). `sram_model` changed (B_MODE_GUARD, set_stuck; both
  inert by default) -> Step 4 regression must be re-run once more before committing.


The plan and full log are in `.agents/project_sram_plan.md` §13 (request, bench architecture,
tests, §13.7 logs). The IP README "Simulation Results" holds the current results and coverage.
This file records where things stand.

## Status
Step 4 is **done** for both languages:
- One SystemVerilog system bench (`verification/testbench/tb_sram_<proto>.sv` + shared
  `sram_tb_body.svh`, BFMs, 12 tests in `verification/tests/`, one `sram_model` per SRAM).
- `--lang vhdl` runs the same bench around the VHDL tops and the VHDL bus_matrix (mixed
  language, `+define+VHDL_DUT`).
- `sim_sram.py --sim all --proto all --lang all --tech all --coverage --jobs 10`: **80/80 PASS**
  (4 buses x 2 languages x 5 technologies x VCS/Xcelium), identical comparison counts SV vs VHDL.
- Coverage (VCS): every module of every run >= 90 (SV min 92.95, VHDL min 92.98 as of 2026-11-07). Merged SV
  95.84 (`coverage/summary.txt`), VHDL 98.04 (`coverage/vhdl/summary.txt`, toggle = best run).

## Git state
HEAD `f2c925a` ("SRAM Step 12: PrimePower power analysis", 2026-11-25). Uncommitted on top of
it: the standard-host free/open-source work (plan §20) — FPGA-leaf RTL (8 files), xsim bench
edits (`sram_tb_body.svh`, 4 tests), `sim_sram.py` / `lint_sram.py` / `regression_sram.py` /
`run_vendor_synth.py`, `quartus/synth.tcl`, new `quartus/quartus_sv.py`,
`lint/verilator_waivers.vlt`, the three `synthesis/*/report.txt`,
`regression/report_standard_host.md`, and the docs (README, spec, known_issues, waivers,
`.agents/*`). Only the user commits. (The older sections below are historical.)

## Step 5 — formal (VC Formal), DONE 2026-11-15 (uncommitted on top of 289e342)
Runner: `formal_sram.py [--job <j>|all] [--lang sv|vhdl|all] [--jobs N<=3] [--trace] [--max-time T]`
(13 jobs x SV/VHDL; needs `source IP/system/sram/setup.sh`). Final full run 23:41: **26/26 PASS**,
`verification/formal/vcf/results.log` (waived inconclusives now listed with depth). Everything is
documented in `verification/formal/vcf/README.md` (jobs, properties, waivers, findings 1-10) and
the top-level README "Formal Verification Results". Traces: `fsdbreport` in
`/opt/synopsys/vc_formal/Y-2026.03-SP1/verdi/bin`. Never `pkill -f` a pattern that also appears in
your own shell command (kills the shell, exit 144).

Changes in this step (all uncommitted):
- **RTL (SV + VHDL):** `sram_clr` init_q (user approved); `sram_core` a_yield (port A yields a
  same-word conflict for one turn after B was held off); VHDL `sram_ecc_enc/dec` position tables.
- **Checkers:** `sram_core_fv` (a_eng_exclusive uses bist_active, self-holding sym bytes),
  new `sram_leaf_fv` (ECC lane lemma, bound only for single port via `SRAM_FV_LEAF_BIND`).
- **Runner / shared:** `-gfile` VHDL generics; jobs core_ecc and dp_sync_wide_b A16/B32;
  `claude_vcf.py` job-scoped waivers, `assume_proven` (`FV_ASSUME_PROVEN` ->
  `fml_enable_assume_proof`), report row regex fix (`inconclusive(depth=N)`), puts-line skip.
- **Waivers:** bounded inconclusive data/err (user decision "accept bounded"), dp_sync RMW
  covers uncoverable, c_rvalid_wait.
~~Open: csun re-runs after the RTL edits~~ (done with the Step 10 re-verification, 2026-11-24/25) (VCS/Xcelium regression + coverage, SpyGlass, DC);
timer/bus_matrix formal could be re-run once to confirm the shared-driver regex change (done: timer 2026-12-13 lane Y, bus_matrix 2026-12-13 lane Z, same counts) (it only
affects inconclusive rows). Commit when the user asks.

## Step 4 follow-ups (2026-11-07, uncommitted)
- **bus_matrix AHB HSIZE formal (old open item 1):** `bus_matrix_ahb_fv.sv` + bind take
  `M_HSIZE`/`S_HSIZE`: master-side assumptions (<= bus size, aligned, held), slave-side
  asserts (`a_hsize_max/aligned/hold/strb`), `a_e2e_write` uses the master's HWSTRB limited
  to its HSIZE lanes, new `a_e2e_rd_lanes`, covers byte / half / sparse. New waiver:
  `a_hsize_hold` vacuous (initiator address phase never stalled).
  **RTL bug fixed** (found writing the harness): `bus_matrix_ahb_ini` (SV + VHDL) sent a
  bus-size HSIZE with an unaligned HADDR for sparse sub-word strobes; HADDR is now aligned
  to HSIZE. VCF AHB SV+VHDL PASS (88/96 proven + 8 waived vacuous, 70/78 covers + 8 waived).
  bus_matrix AHB sims 4/4, DC 4 PDKs PASS (AHB 96 FFs, now MET on SAED90), PT 6 targets PASS
  (new: SAED14 ahb_vhdl 280 min_capacitance on unloaded output-port drivers, documented as
  open), postsyn + PrimePower 4 PDKs PASS (AHB +8-14 %). bus_matrix README + formal README
  updated. Yosys/Vivado/Quartus AHB row is stale (standard host).
- **AXI pipelined master (old open item 2):** `sram_tb_axi4l_master.sv` pipelined mode
  (`set_pipelined`, `m_pipe` helper; in-order issue, R/W overlap, same-word program order).
  `test_pipeline` AXI section: interleaved 16w+16r 66 vs 128 cycles (RL1), 98 vs 160 (RL2);
  same-type streams gain nothing because `claude_axi4l_mem_if` frees its slot on B/R.
  SRAM README throughput table + bugs table updated.
- **Full SRAM regression re-run** (`--sim all --proto all --lang all --tech all --coverage
  --jobs 2`): **80/80 PASS**, SV = VHDL comparison counts (AXI now 118k/117k/91k). Coverage:
  merged SV 95.84, VHDL 98.04; weakest module of any run still 92.95 (SV) / 92.98 (VHDL);
  only `claude_axi4l_mem_if` moved (SV 96.64, VHDL 97.53). Throughput rows identical in all
  20 AXI runs. README results/coverage tables updated.

## SRAM on Verilator (2026-11-13, salvage, uncommitted)
`sim_sram.py --sim verilator --proto all`: 4/4 PASS (GENERIC, SV tops), counts equal to VCS.
SV ECC enc/dec rewritten with elaboration-time position tables (was OOM in Verilator; checked
equal to `ecc_data_pos` + SECDED sweep). Backdoor C handles Verilator (`TOP.` root, `[N]`).
Builds capped at 8 GB (systemd scope). Details: plan §13.7 last entry, README "Results
(Verilator)". **Re-run on csun:** sram VCS/Xcelium + coverage, SpyGlass, DC (ECC RTL edit,
backdoor change). Next standard-host flows not yet done: Icarus/xsim/ModelSim/GHDL for the
sram bench (`TB_NO_BACKDOOR` hook exists), XILINX/ALTERA leaves, Yosys/Vivado/Quartus.

## bus_matrix standard-host refresh (2026-11-13, uncommitted)
All bus_matrix flows pass on salvage (regression 151/151, Yosys/Vivado/Quartus SV+VHDL 8/8 each,
ModelSim/Vivado GUI scripts SV+VHDL). Small AHB RTL edits (SV + VHDL) for Yosys/Quartus; new
VHDL synth/GUI scripts. Details: `.agents/project_bus_matrix_upgrade.md` (last entry). The csun
flows (VCS/Xcelium, VCF, SpyGlass, DC/PT) need a re-run for those RTL edits.

## Changes in b6b2e17 (2026-10-18/19, committed)
- **bus_matrix:** VHDL AHB HSIZE mirror (`bus_matrix_ahb{,_tgt,_ini}.vhd`, VHDL tb master
  drives HSIZE); README documents HSIZE. bus_matrix AHB sims SV+VHDL on VCS+Xcelium PASS.
- **sram RTL (VHDL, comments only):** `--synopsys coverage_off/on` around elaboration-time
  asserts (core, array, macro leaves; also `IP/common` `claude_sync.vhd`) and the generic
  leaves' INIT_FILE preload.
- **sram_model:** `READ_LATENCY` / `READ_LATENCY_B` parameters; every response's latency is
  checked.
- **claude_backdoor.c:** VHPI entry points `claude_bd_vget/vput` (`-DCLAUDE_BD_VHPI`;
  VCS also `-DCLAUDE_BD_VHPI_ROOTS`).
- **Bench:** `TB_TECH_*` constants in `sram_tb_pkg` (no `sram_pkg` import), `BM_PW`/`BM_SW`
  generic widths, `DP_B` macro (port-B options explicit on VCS + VHDL), BIST fault via
  `$hdl_xmr_force` on VCS + VHDL, VHDL backdoor paths, `bd_flip` waits for the deposit,
  dp2.B rl = 2 (the table said 1).
- **sim_sram.py:** VHDL flows (VCS vlogan/vhdlan/vlogan/vcs; Xcelium xrun `-v200x
  -namemap_mixgen`), VHDL coverage (SV twin run, `vhdl_const.el`, module toggle recompute,
  separate SV/VHDL merges, `+tree`/`-module` for the generate-nested direct SRAMs).
- **Docs:** sram README (results, coverage, tool issues, getting started), spec (port-B
  default caveat), `.agents/Claude_IP.md` ("VHDL DUTs", backdoor), `directed_tests.md`
  (shared-bench alternative, coverage target), `reference_vcs_tools.md`, memory.

## Tool findings (full list: `.agents/Claude_IP.md` "VHDL DUTs")
- VCS takes a dependent VHDL generic default (`READ_LATENCY_B := READ_LATENCY`) from the other
  generic's *default* when SV instantiates the VHDL top; pure VHDL and Xcelium are correct.
- Xcelium binds VHDL generic maps to Verilog parameters by position unless `-namemap_mixgen`.
- VCS: no SV `force` of a VHDL bit-select; `$hdl_xmr_force` works. VPI cannot read VHDL
  storage; VHPI can.
- VCS does not constant-filter VHDL toggle coverage; urg ignores INSTANCE exclusions in its
  module list and cannot carry them through a flex merge.

## How to run
`source IP/system/sram/setup.sh`, then
`python3 IP/system/sram/verification/tools/sim_sram.py [--sim vcs|xcelium|all]
[--proto ahb|apb|axi4l|wb|all] [--lang sv|vhdl|all] [--tech generic|saed90|saed32|saed14|sky130|all]
[--test <name>] [--coverage] [--waves] [--jobs N]`.
Logs: `verification/work/<sim>/<proto>_<lang>_<tech>/`; summary `verification/work/results.log`;
coverage `verification/work/coverage/`. `cleanup.sh` removes all of it.

## Open items
1. Xcelium coverage needs IMC (not on csun.edu) — not needed (user, 2026-11-07).
2. ~~XILINX / ALTERA leaves are not simulated here~~ — done 2026-11-25 on the standard host
   (xsim 20/20, Vivado / Quartus / Yosys 24/24 each; four FPGA-leaf fixes; plan §20).
   ~~Still open: re-run Yosys/Vivado/Quartus for bus_matrix AHB there too.~~ Done: Yosys
   2026-12-17 (csun.edu lane AM), Vivado / Quartus 2026-12-18 (standard host).
3. Optional: deeper AW/W/AR slots in `claude_axi4l_mem_if` would let same-type AXI streams
   pipeline (not requested).
4. ~~Next plan step: Step 6 (UVM)~~ — superseded; current state at the top of this file.
5. Current SRAM open items (2026-11-25): see `project_sram_plan.md` "Open items (pruned
   2026-11-25)" — Step 11 + commit, csun `--collect` and optional re-runs, csun housekeeping.
