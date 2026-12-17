# bus_matrix — Lint Waivers

## RTL Waivers (design/rtl/)

| File | Line | Tool / Code | Justification |
|------|------|-------------|----------------|
| `design/rtl/verilog/bus_matrix_ahb_tgt.sv` | 28–30 | Verilator `UNUSEDSIGNAL` | `HTRANS[0]` is unused: an address phase is `HSEL & HTRANS[1]`, and NONSEQ and SEQ are handled the same. |
| `design/rtl/verilog/bus_matrix_axi4l_ini.sv` | 40–42 | Verilator `UNUSEDSIGNAL` | `BRESP[0]` is unused: bit 1 alone separates errors (SLVERR, DECERR) from OKAY / EXOKAY. |
| `design/rtl/verilog/bus_matrix_axi4l_ini.sv` | 50–52 | Verilator `UNUSEDSIGNAL` | `RRESP[0]` is unused, for the same reason as `BRESP[0]`. |
| `design/rtl/verilog/bus_matrix_{apb,ahb,axi4l,wb}.sv` | 235 / 239 / 269 / 233 (`unused_dft`) | SpyGlass W528 (DFT0) | `scan_en_i` is used by the scan-insertion flow, not by the RTL (side-band retrofit 2026-12-17, `Claude_IP.md` DFT ports); `disable_block W528` pragma around the `unused_dft` idiom, as in the timer. The `unused_` prefix keeps Verilator quiet. VHDL: the port is simply not read. |

SpyGlass (csun.edu): only the DFT0 row above. GHDL: no waivers.

## Testbench Waivers (verification/)

None at this time.
