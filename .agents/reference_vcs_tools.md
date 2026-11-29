---
name: VCS tools reference
description: DVE waveform GUI, VCS/urg code coverage commands and merge gotchas, backdoor deposit limits, mixed-language (SV bench + VHDL DUT) issues on csun.edu
type: reference
---

Launch DVE (VCS waveform GUI) with: `dve -full64`

Open a VPD file directly: `dve -full64 -vpd vcdplus.vpd`


## Code coverage (VCS + urg)

- Compile: `vcs ... -cm line+cond+fsm+tgl+branch -cm_dir run/cov.vdb -cm_hier cov_hier.cfg`.
- Simulate: `./simv ... -cm line+cond+fsm+tgl+branch -cm_dir run/cov.vdb`.
- `cov_hier.cfg` lines: `+moduletree <top>` to include a subtree, `-moduletree <glob>` to
  exclude one (wildcards work, e.g. `-moduletree SRAM*`).
- Merge runs of **different designs** (different tops / generate choices):
  `urg -full64 -lca -flex_merge modules -format both -report <dir> -dbname <db> -dir a.vdb -dir b.vdb ...`
  - Without `-flex_merge modules`, urg keeps only the first `-dir`'s design and drops the rest
    (`Warning-[CMR-VCINF] ... is not found in base design`) while exiting 0.
  - `-flex_merge union` and `-map <module>` do not fix it.
  - `-flex_merge modules` is an LCA feature: without `-lca` urg fails with
    `Error-[URG-LCA-FEATURE]`.
- Report files: `dashboard.txt` (totals), `modlist.txt` (per module definition; the first line
  per module is the merged one), `hierarchy.txt`, `dashboard.html`.
- In use: `IP/system/sram/verification/tools/sim_sram.py --coverage`.

## Backdoor deposit

- `$deposit(<var>, value)` on a variable written in `always_ff` is a compile error in VCS
  (`Error-[ICPD] Illegal combination of drivers`), with or without `-debug_access+all`. VCS
  does not accept a string path in `$deposit` either.
- Use the DPI/VPI helper `IP/common/verification/dpi/claude_backdoor.c` (compile with
  `-debug_access+r+w`). It works on VCS and Xcelium (`-access +rw`).
- VHDL objects: VPI cannot read them; use the helper's VHPI entry points `claude_bd_vget/vput`
  (`-CFLAGS "-DCLAUDE_BD_VHPI -DCLAUDE_BD_VHPI_ROOTS"` on VCS). A VHPI deposit is visible from
  the next delta.

## Mixed language (SV bench, VHDL DUT)

- Force from SV: native `force` of a VHDL bit-select, or of a VHDL signal the SV code also
  reads, fails (`VHDLSEMEARR-NYS`). Use `$hdl_xmr_force("<path>[3]", "0", "0 ns", "freeze",
  "", 0)` and `$hdl_xmr_release("<path>[3]", 0)`.
- A VHDL generic whose default refers to an earlier generic takes that generic's *default*
  when SV instantiates the VHDL unit (pure VHDL is correct): pass such generics explicitly.
- Query elaborated generics: `./simv -ucli -do q.tcl` with `show -value tb.u_x.GENERIC`.
- **Xcelium: `-defparam` does not reach VHDL generics** (`*W,CUPPNV`, then `*W,CEXPWM` port
  width mismatches): a top-level SV parameter set with `xrun -defparam top.P=v` leaves the
  VHDL instance at its default, silently. Use `-gpg "top.P => v"` (path-qualified: a bare
  `-gpg P=>v` sets every parameter of that name) with `-gverbose` to log each assignment
  (`verify_mst_if.py run_xcelium`, 2026-11-28).
- **Pure-VHDL benches without GHDL:** VCS runs them (`vhdlan -vhdl08` the files in order, `vcs
  <tb>`, `-gv` for the bench's generics when no other entity shares the name), which is how
  the GHDL benches can be checked on csun.edu before the standard host.
- **Running a program under `-ucli -do`:** `-do` takes a script *file*; a command string such
  as `"run 1; quit"` fails with `couldn't open run`. A design with no stimulus ends at time 0
  under a plain `./simv` (enough for time-0 VHDL `assert ... severity failure` checks).
- Coverage: `-lca -cm_hier_enable_moduletree_vhdl`, upper-case VHDL names in `cov_hier.cfg`;
  constant filtering does not cover VHDL toggle; urg exclusion file lines
  `INSTANCE: <path>` / `Toggle NAME [hi:lo]` / `Toggle 0to1 NAME(i)` with `-excl_bypass_checks`
  (no CHECKSUM); urg's module list ignores INSTANCE exclusions. See `Claude_IP.md`.
