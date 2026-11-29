# Lint waivers - claude stream components

Format as in a regular IP (`.agents/lint.md`): file, line, tool + code, justification, and the
matching suppression.

| File | Lines | Tool / code | Justification | Suppression |
|---|---|---|---|---|
| `IP/common/design/rtl/verilog/claude_skid_buffer.sv` | `g_no_user`, `g_no_id`, `g_no_keep` blocks | SpyGlass `W528` (set but not read) | `unused_tuser` / `unused_tid` / `unused_tkeep` are the deliberate sinks of an absent optional input (`UW = 0`, `IW = 0`, `HAS_KEEP = 0`): the port stays, 1 bit wide, and is ignored (`.agents/IP_SPEC_skid_buffer.md`, decision D-S1). Verilator accepts them through its default `*unused*` name pattern. | `//spyglass disable_block W528` / `enable_block W528` around each declaration |
| `IP/common/design/rtl/verilog/claude_skid_buffer.sv` | `g_wire` block | SpyGlass `W528` | `unused_clk_rst` sinks `clk` and `rst_n` when `REG = 0` (pass-through wires, no flops); the ports stay so `REG` is a parameter change only. | `//spyglass disable_block W528` / `enable_block W528` |

The VHDL entity needs no suppression: GHDL does not warn about unread inputs.
