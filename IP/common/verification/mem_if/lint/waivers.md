# Lint waivers — memory adapters (`claude_<proto>_mem_if`)

Format as in a regular IP (`.agents/lint.md`): file, line, tool + code, justification, and the
matching suppression.

| File | Lines | Tool / code | Justification | Suppression |
|---|---|---|---|---|
| `IP/common/design/rtl/verilog/claude_ahb_mem_if.sv` | 49 | Verilator `UNUSEDSIGNAL` (`HTRANS[0]`) | A slave needs only `HTRANS[1]`: NONSEQ / SEQ start a transfer, IDLE / BUSY do not, and BUSY is treated like IDLE (AHB-Lite allows it). Found 2026-11-30, the first Verilator lint of the adapters; waived in a config file so the csun-signed-off RTL is unchanged. | `lint_off -rule UNUSEDSIGNAL -match "*'HTRANS'*"` in `verification/mem_if/lint/verilator_waivers.vlt` (listed in `verilator.flags`) |

No other waivers. GHDL analysis / synthesis, Yosys (SV and GHDL plugin), Vivado / Quartus
(`--fpga`) and SpyGlass `lint/lint_rtl` (csun.edu) are clean.

RTL fix (not a waiver), 2026-11-30, user-approved: `claude_ahb_mem_if.sv` returned from
`lane_mask` with `return`, which `rtl.md` §4g forbids (Yosys's own `read_verilog -sv`
rejects it); it now assigns the function name. Behaviour unchanged; csun.edu
re-verification of the file is queued (`.agents/handoff.md`, item 1).

The adapters have no elaboration-time parameter checks (they predate `rtl.md` §4f), so the
out-of-range parameter runs of the newer common components do not apply here.
