# IP metadata (`<ip>.ip.yaml`) — approved 2026-11-27, v1.1 2026-12-15, v1.2 / v1.3 2026-12-17

Spec version: **1.3**. Location: `.agents/IP_SPEC_ip_meta.md` (all interface specs live in `.agents/`; the RTL
headers of components built from it point here).

Status: Phase 0.1 of `.agents/IP_PLAN.md` (§4 SoC assembly). Implemented 2026-12-15 by
`IP/common/tools/ip_meta.py` (ports, register map, `--check`, `--selftest`); first user
`IP/system/fifo/fifo.ip.yaml`; also `timer.ip.yaml`, `bus_matrix.ip.yaml` (v1.2) and
`sram.ip.yaml` (v1.3, two tops per protocol). `resources`, `status` and `--ipxact` are not implemented yet.

The SoC generator (`IP_SPEC_soc_yaml.md`) must know, for every IP, its parameters, ports,
clock / reset / power domains, planes, registers, interrupts, events, streams, golden model
and verification status, without reading its RTL by hand. Each IP therefore ships one
machine-readable file, **`IP/<category>/<ip>/<ip>.ip.yaml`**, partly generated and partly
written, and checked against the RTL on every regression.

---

## Rules

1. **One file per IP**, at the IP's root, schema version in the file (`meta_version: 1`).
2. **Generated parts are never edited by hand:** ports (parsed from the SV and VHDL tops by
   `IP/common/tools/ip_meta.py`), registers (from the `.rdl`), resources (from the synthesis
   reports), status (from the step results). The written parts are the descriptions that only
   the designer knows (planes, domains, parameter ranges, model hooks).
3. **Consistency check** (`ip_meta.py --check`, run by the regression): the SV and VHDL tops
   have identical ports and parameters; every port belongs to exactly one declared plane or
   group; every parameter range matches the RTL's elaboration checks; every `spec_versions`
   entry names an existing spec version (a version in that spec's change log).
   Ranges are checked by elaboration: each top is elaborated at every boundary value inside
   the range (must elaborate) and just outside it (must be rejected). A rejection counts only
   when the log carries the RTL's rule-6 message naming the parameter
   (`IP_SPEC_sideband.md` rule 6); a value rejected by something else (an array bound, an
   unnamed assertion) is reported as a warning: still refused, but the check did not fire
   first. Each IP supplies its compile file lists in `verification/tools/ip_meta_hooks.py`
   (`files(proto, lang, params)`; v1.3: the first argument is the `tops` key, and an optional
   `width_names(env)` gives the names port widths use beyond the parameters: an SV
   localparam, a VHDL package function).
4. **IP-XACT** (IEEE 1685-2022) export is a later script (`ip_meta.py --ipxact`); the YAML is the
   source.

## Schema (version 1)

```yaml
meta_version: 1
name: fir                      # IP name (directory name)
category: DSP                  # IP/<category>/
version: 1.0.0                 # IP version, same as STD_VERSION
description: "Fixed-point FIR filter, 1-1024 taps, polyphase decimate / interpolate"
spec_versions:                 # interface specs this version implements
  stream: "1.1"
  sideband: "1.1"
  ctl_stream: "1.1"
  fx: "1.0"
languages: [sv, vhdl]
tops:                          # one per bus protocol
  apb:   {sv: fir_apb,   vhdl: fir_apb}
  # v1.3: more than one top per protocol: key <proto>_<variant>, e.g. (sram)
  # apb_dp: {proto: apb, variant: dp, sv: sram_apb_dp, vhdl: sram_apb_dp}
  ahb:   {sv: fir_ahb,   vhdl: fir_ahb}
  axi4l: {sv: fir_axi4l, vhdl: fir_axi4l}
  wb:    {sv: fir_wb,    vhdl: fir_wb}

parameters:                    # written: ranges and meaning; checked against the RTL
  - {name: TAPS,     type: int, default: 63, range: [1, 1024], doc: "number of taps"}
  - {name: S_W,      type: int, default: 16, range: [2, 32]}
  - {name: DATA_W,   type: int, default: 32, values: [32, 64],  # v1.1: allowed values (not a range)
     tops: {apb: {values: [32]}}}                              # v1.1: per-protocol override
  - {name: S_FRAC_W, type: int, default: 15}
  - {name: ROUND,    type: enum, default: FX_CONVERGENT, values: fx_round}
  - {name: CTL_PORT, type: int, default: 1, range: [0, 1]}
  - {name: S_BASE,   type: vector, default: fir_pkg}   # v1.2: vector parameter (SV packed range,
                                                      # VHDL fixed-width vector): default not compared,
                                                      # no range check
  # v1.3 (sram): variants: [dp] = only in tops of that variant; default naming another
  # parameter (default: WIDTH) compared as text; vhdl_default: the VHDL generic's literal
  # default when VHDL cannot default one generic to another (a value the RTL resolves; not a
  # VHDL reject case); type: bit (SV bit, no range check) / string (default as text)
  # - {name: WIDTH_B, type: int, default: WIDTH, vhdl_default: 0, range: [8, 128], variants: [dp]}

clocks:
  - {name: clk, domain: bus, gateable: true, branches: [mac, coef]}   # claude_clk_gate branches
resets:
  - {name: rst_n, domain: bus}
ticks: []                      # tick_<name>_i inputs (IP_SPEC_sideband.md)
power:
  pwr_gate: false              # PWR_GATE support
  domains: []                  # internal power domains, if any
  clamps: {}                   # output -> isolation value (generated from the spec table when pwr_gate)

planes:
  control: {protocols: [apb, ahb, axi4l, wb], window: 4096, std_block: 0xFC0, err_bridges: true}
                               # v1.3: control.prefix: "R_" when the register bus ports carry a prefix
  memory_slave: null           # v1.3: {prefixes: ["", A_, B_]}: bus ports that carry memory
                               # data, not registers (prefix + the protocol's bus port names)
  memory_master: null          # or {adapter: mst_if, addr_w: 32}
  streams:
    - {port: s_data, role: sink,   format: {from_params: S_}}
    - {port: m_data, role: source, format: {from_params: M_}, out_fmt: "fir_model:out_fmt"}
  bus_mode: {block: 0xF80}
  ctl_port: {param: CTL_PORT, sec_req_default: 0, sync_boundary: "start of frame"}
  events:
    outputs: [{name: evt_frame_o, index: 0, doc: "frame done", max_rate: 1}]
    inputs:  [{name: evt_swap_i,  index: 0, action: "COEF_SWAP", policy: PEND}]
  irq: {width: 1, causes: from_rdl}
  dma: null
  dft: {ports: [test_mode_i, scan_en_i], waivers: [DFT0]}

groups:                        # v1.1: IP-specific ports (pins, native ports) by group name;
  native: [fir_pin_i]          # every port not in a plane must be in exactly one group

registers: {rdl: design/systemrdl/fir.rdl}            # generated register list below
math:
  model: verification/model/fir_model.py             # golden model module
  out_fmt: "fir_model:out_fmt"                        # lossless format hook (IP_SPEC_fx.md)
  recursive_points: []                                # IP_SPEC_fx.md R1
  cmsis_compatible: {ROUND: FX_TRUNC, SAT: FX_SAT}    # R10, if any
firmware:
  headers: [firmware/include/fir.h, firmware/include/fir_regs.h]

# ---- generated sections (ip_meta.py) ----
ports:        {}   # per protocol top: [name, dir, width expression, plane / group]
register_map: []   # name, offset, access, fields (with fx_fmt / flt_fmt)
resources:    {}   # per PDK / FPGA: area, cells, LUT / FF / DSP / BRAM, fmax
status:            # per step: result, date, host; signed_off: {host: csun.edu, date: ...}
  steps: {}
```

## Uses

- **SoC generator:** instantiation (tops, parameters, ports by plane), address-map windows,
  clock / reset / power-domain wiring, IRQ and event numbering, stream format checks and
  `fmt: auto` (through `out_fmt`), control-stream DEST assignment and security, UPF assembly.
- **Docs:** the IP catalog page and the SoC documentation tables are generated from it.
- **Checks:** a SoC that uses a parameter value outside its range, an unsupported spec version,
  or an IP whose status is not signed off for the target host is reported before generation.

## Verification

- `ip_meta.py --check` passes for every IP in the regression; deliberate mismatches (a port added
  only in VHDL, a parameter range wider than the RTL check, an unknown spec version) are caught.
- The generated sections are reproducible (running twice gives identical files).

## Change log

| Version | Date | Change |
|---|---|---|
| 1.0 | 2026-11-27 | approved |
| 1.1 | 2026-12-15 | from the first implementation (`ip_meta.py`, `fifo.ip.yaml`), user-approved: optional `parameters[].values` (allowed values that are not a range) and `parameters[].tops` (per-protocol override of `range` / `values`); `groups` for IP-specific ports; `ports` keyed by protocol top; spec versions taken from each spec's change log; range check by elaborating the boundary values, rule-6 message required, otherwise a warning; per-IP `ip_meta_hooks.py` file lists |
| 1.2 | 2026-12-17 | from `bus_matrix.ip.yaml`, user-approved ("extend ip_meta"): `type: vector` parameters (packed-range SV parameters such as `logic [N*4-1:0] M_PRIORITY`; default not compared, no range check); a default that names a constant of the IP's own package (`pkg::NAME` in SV, `NAME` from `use work.<pkg>.all` in VHDL) is resolved from `*_pkg.sv` / `*_pkg.vhd` and compared; `planes.control: null` with groups for an IP without registers (interconnect ports) |
| 1.3 | 2026-12-17 | from `sram.ip.yaml`, user-approved ("variants + prefixes"): `tops` keys `<proto>_<variant>` with `proto` / `variant` (two tops per protocol); `parameters[].variants`; `parameters[].vhdl_default`; `type: bit` / `type: string`; a default naming another parameter; `planes.control.prefix`; `planes.memory_slave.prefixes`; hooks `width_names(env)`; SV localparams in the parameter list are skipped |
