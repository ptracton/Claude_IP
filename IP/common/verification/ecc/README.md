# Verification of `claude_ecc` (SECDED encoder / decoder)

Status (2026-12-01): RTL and verification written on the standard host; standard-host flows
run (results below). **csun.edu flows not run yet** (VCS / Xcelium / VCS-MX simulation,
coverage, SpyGlass, VC Formal, mutants on formal, Design Compiler, PrimeTime, gate-level, UVM on
VCS): queued in `.agents/handoff.md`, "csun.edu: DO THESE FIRST".

Spec: `.agents/IP_SPEC_ecc.md`. The codeword is bit-identical to the sram's `sram_ecc_enc` /
`sram_ecc_dec`; every simulation run with `K` ≤ 128 compares the two bit for bit.

## Layout

| Path | Content |
|---|---|
| `IP/common/design/rtl/{verilog,vhdl}/claude_ecc_{pkg,enc,dec}.*` | the component (SV, VHDL-2008) |
| `IP/common/verification/tools/claude_ecc.py` | Python golden model and vector writer (`--self-test`) |
| `IP/common/verification/tools/verify_ecc.py` | the runner (group description; flows in `verify_comp.py`) |
| `IP/common/verification/tools/verify_comp.py` | shared runner core for IP/common component groups |
| `ecc/tb/tb_claude_ecc.{sv,vhd}` | SV bench and pure-VHDL bench (encoder -> mask -> decoder) |
| `ecc/synth/claude_ecc_pipe.{sv,vhd}` | registered wrapper for synthesis, STA, gate level and formal |
| `ecc/tb/tb_claude_ecc_pipe.sv` | bench of the wrapper (RTL and gate level), own SECDED model |
| `ecc/formal/claude_ecc_fv{,_bind}.sv` | VC Formal harness, bound into `claude_ecc_pipe` (SV and VHDL) |
| `ecc/uvm/` | UVM bench (`tb_ecc_uvm.sv`, `ecc_uvm_if.sv`, `ecc_uvm_pkg.sv`) |
| `ecc/lint/verilator.flags` | Verilator lint flags |
| `IP/common/synthesis/comp/{designcompiler/synth.tcl, primetime/sta.tcl}` | shared DC / PT scripts of the `verify_comp.py` groups |

## Running

Source any IP's `setup.sh` (sets `IP_COMMON_PATH`), then:

```
python3 IP/common/verification/tools/verify_ecc.py --sim local --lint --fpga --uvm --mutants   # standard host
python3 IP/common/verification/tools/verify_ecc.py --sim all --coverage --lint --formal \
        --mutants --dc --sta --gls --uvm --jobs 3                                          # csun.edu
python3 IP/common/verification/tools/verify_ecc.py --sim ghdl --set k57                    # one run
```

Results: `ecc/results.log`; work files in `ecc/work/` (`--clean`).

## What is checked

Components of the runner: `ecc` (the two cells, sets `default` = K 32, and K 1, 2, 4, 8, 11, 26,
57, 64, 120, 128, 247, 1024, 4096; pairs `sv-sv`, `sv-vhdl`, `vhdl-vhdl`) and `ecc_pipe` (the
registered wrapper; K 1, 8, 32, 64; pairs `sv-sv`, `sv-vhdl`).

- **Benches (`ecc`):** `zero` (all-zero data, all-zero codeword), `clean` (0, all ones, 0101..,
  1010.., every one-hot and one-cold word, 200 random words), `single` (every codeword bit
  flipped for 4 words: corrected, `single_o` only), `double` (every pair of bits for K ≤ 32,
  600 random pairs above: data passed unchanged, `double_o` only), `sram_equiv` (K ≤ 128:
  every check also compares codeword and decode outputs with `sram_ecc_enc` / `sram_ecc_dec`),
  `golden` (600 cases from `claude_ecc.py`: codeword, decoded data and flags).
- **Bench (`ecc_pipe`):** 3000 words, the first N with every codeword bit flipped once, then
  random weight 0 / 1 / 2, checked two cycles later against the bench's own SECDED model
  (written from the spec); outputs 0 in reset. The same bench runs on the gate-level netlists.
- **Formal (`ecc_pipe`, K 8, 32, 64, SV and VHDL):** error masks of weight ≤ 2 assumed;
  `a_code`, `a_clean`, `a_single`, `a_double`, `a_sram` (equivalence with the sram cells) and
  covers for each weight, a corrected data bit, a corrected check bit, a double.
- **Mutants:** one cover-mask bit wrong (encoder), overall parity omitted, correction applied
  on a double. Each must be killed by formal and by simulation (VCS; Icarus where VCS is
  absent), and by a UVM test.
- **UVM (`ecc/uvm/`):** item = data + error mask; scoreboard with its own SECDED model; coverage
  of weight, bit kind (data / check / parity / two bits) and corner data. Tests
  `ecc_random_test` (requires 100 % of the coverage bins), `ecc_single_test`,
  `ecc_double_test`, `ecc_corner_test`; K 1, 8, 32, 64, 128; DUT SV and VHDL.
- **Lint:** Verilator `-Wall`, GHDL analysis + synthesis, Yosys (SV and GHDL plugin) for each
  cell and set; SpyGlass on csun.edu; `K` 0 and 4097 must stop elaboration.
- **Synthesis:** DC variants `claude_ecc_pipe_k32`, `_k64` (SV and VHDL) on SAED90 / 32 / 14
  and SKY130, 100 MHz, the usual gates (timing, design rules, no latch, no input-to-output
  path, `dft_drc`); PrimeTime; gate-level simulation with SDF. Vivado / Quartus out of context
  for the encoder, the decoder and the wrapper.

## Results

### Standard host (2026-12-01)

One run, `verify_ecc.py --sim local --lint --fpga --uvm --mutants` (sequential, 10 GB cgroup
cap, peak 1.6 GB, 21 min), after the sram's cells moved to `ecc/ref/`: **297/297 PASS**,
14 skipped (K = 1024 / 4096 on Verilator, xsim, ModelSim and Yosys: memory, see below).

| Flow | Result |
|---|---|
| Icarus (`ecc` 14 sets + `ecc_pipe` 4) | 18/18 |
| Verilator, `sv-sv` (K <= 247) | 16/16 |
| GHDL, pure-VHDL bench, 14 sets incl. K 1024 / 4096 | 14/14 |
| xsim, ModelSim, `sv-sv` + `sv-vhdl` (K <= 247) | 32/32, 32/32 |
| Verilator `-Wall`, GHDL analysis + synthesis, per cell and set (incl. K 4096) | 64 |
| Parameter checks (K 0, 4097) | 4/4 |
| Yosys (SV, GHDL plugin), Vivado, Quartus | 72 |
| UVM (xsim), K 1 / 8 / 32 / 64 / 128 x SV / VHDL x 4 tests | 40/40 |
| UVM mutants, simulation mutants (Icarus) | 3/3, 6/6 killed |

Memory: a Verilator build of K = 4096 exhausted the 15 GB standard host (2026-12-01); the
runner now caps itself at 10 GB (`CLAUDE_MEM_MAX`) and the compiled simulators and Yosys skip
K = 1024 / 4096 (`heavy_sets`); Icarus, GHDL and lint still cover them.

Found and fixed: Yosys rejects `import pkg::*;` in a module header (calls are qualified now),
Quartus Lite rejects `for (genvar i ...)`; the SV benches / harness no longer import
`claude_ecc_pkg` (ModelSim and VCS put the SV and VHDL packages of one name in one library).
