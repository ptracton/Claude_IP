# Verification of `claude_std_regs` (standard register block)

Status (2026-12-07): standard-host flows pass (results below). The csun.edu flows (formal,
coverage, VCS / Xcelium, SpyGlass, DC / PrimeTime / gate level, UVM on VCS) have not run yet:
`.agents/handoff.md`, "csun.edu: DO THESE FIRST".

Spec: `.agents/IP_SPEC_sideband.md` (v1.1, the standard block at 0xFC0) and the bit layouts
agreed in `.agents/IP_SPEC_fifo.md` (v1.2 notes). The register layout comes from
`IP/common/design/systemrdl/claude_std_regs.rdl` through `generate_std_regs.py`, which writes
the SV / VHDL packages and the C header. Every new register IP instantiates this block in its
regfile (the first one is `fifo_regfile`), so the block is verified once, here, and not again
in each IP.

## Layout

| Path | Content |
|---|---|
| `IP/common/design/rtl/{verilog,vhdl}/claude_std_regs.*` | the component |
| `IP/common/design/rtl/{verilog,vhdl}/claude_std_regs_pkg.*` | generated layout constants |
| `IP/common/verification/tools/verify_std_regs.py` | the runner (group description; flows in `verify_comp.py`) |
| `std_regs/synth/claude_std_regs_syn.{sv,vhd}` | verification wrapper: integer parameters (`IRQ_STICKY` = `STICKY_HI:STICKY_LO`, `EVT_MISS_MASK` = `MISS_HI:MISS_LO`, because a VHDL `natural` cannot hold bit 31), fixed `STD_ID` / `VERSION` / `PARAMS` patterns. Every flow uses it |
| `std_regs/tb/tb_claude_std_regs.{sv,vhd}` | SV bench (RTL and gate level) and pure-VHDL bench |
| `std_regs/formal/claude_std_regs_fv{,_bind}.sv` | VC Formal harness (SV and VHDL DUT) |
| `std_regs/uvm/` | UVM bench (`tb_std_regs_uvm.sv`, `std_regs_uvm_if.sv`, `std_regs_uvm_pkg.sv`) |
| `std_regs/lint/verilator.flags` | Verilator lint flags |
| `IP/common/synthesis/comp/` | shared DC / PT scripts |

## Running

Source any IP's `setup.sh`, then run one invocation at a time. The runner caps itself at
10 GB of RAM in a cgroup and defaults to `--jobs 1` on the standard host.

```
python3 IP/common/verification/tools/verify_std_regs.py --sim local --lint --fpga --uvm --mutants   # standard host
python3 IP/common/verification/tools/verify_std_regs.py --sim all --coverage --lint --formal \
        --mutants --dc --sta --gls --uvm --jobs 3                                               # csun.edu
python3 IP/common/verification/tools/verify_std_regs.py --sim ghdl --set full                   # one run
```

Results: `std_regs/results.log`; work files in `std_regs/work/` (`--clean`).

## What is checked

Parameter sets (`verify_std_regs.py` `SETS`):
- `default`: the FIFO's configuration (7 causes, `[6:3]` sticky, DMA).
- `full`: every feature on, 32 causes (bit 31 sticky), 32 event bits, every miss bit.
- `nodma`.
- IRQ_N 1 level and sticky.
- IRQ_N 32: all sticky, all level, mixed.
- Freeze action.
- Halt + frame error.
- EVT_N 5 with some miss bits, and EVT_N 32 with high miss bits.

What each flow checks:
- **Benches (SV and VHDL, identical coverage counts):**
  - A reference model of the whole block is checked at every clock, at the falling edge: `rd_val` for the current `rd_addr`, `wr_bad` / `rd_bad`, and every control output.
  - Directed tests:
    - reset values;
    - the decode of all 16 offsets, including reserved ones (read 0, no error) and addresses outside the block (ignored);
    - byte strobes;
    - interrupts: set wins over W1C, `IRQ_SET`, `IRQ_OVF`, level causes, registered `irq_o`;
    - soft reset: configuration kept, status cleared, no pulse in test mode;
    - halt / abort;
    - events and the miss register;
    - DMA control and status;
    - reset mid-run.
  - Random traffic: 3 seeds x 2000 cycles at 30 % and 80 % write rates.
  - The coverage counters of every feature the parameters enable must be non-zero.
- **Formal (VC Formal, SV and VHDL):**
  - A miter against the same reference model, on every output, every cycle, with free inputs.
  - Properties stated directly from the spec: set wins and level causes per bit, soft reset clears status, no soft-reset / abort pulse in test mode, outside addresses change nothing, read-only registers stay read-only.
  - Configurations: default, full, IRQ_N 1 level, no DMA with 5 events.
- **Mutants (spec):**
  - `clear_wins`: W1C wins over a new event.
  - `ovf_not_pending`: OVF set without a pending cause.
  - `soft_in_test_mode`: soft reset not gated by `test_mode_i`.
  - `params_writable_ok`: a write to `STD_PARAMS` is not an error.
  - `strobes_ignored`.
  - `evt_mask_ignored`.
  - `miss_clear_wins`.
  - `irq_unregistered_en`: `irq_o` ignores `IRQ_ENABLE`.
  - Each mutant must be killed by simulation, by a UVM test and by formal (csun.edu).
- **UVM (`std_regs/uvm/`):**
  - Driver at the falling edge, monitor at the rising edge, scoreboard with the benches' model.
  - Coverage: every block offset x read / write.
  - Tests: `std_random_test` (100 % of the coverage bins), `std_irq_test`, `std_soft_test`, `std_decode_test`, `std_reset_test`.
  - Sets default, full, irq1_level, nodma; DUT SV and VHDL.
- **Lint:**
  - Verilator `-Wall`, GHDL analysis + synthesis, and Yosys (SV, and VHDL through the GHDL plugin), per set.
  - SpyGlass on csun.edu.
  - Out-of-range parameters (IRQ_N 0 / 33, EVT_N 33, `HAS_*` = 2) must stop elaboration.
- **Synthesis:**
  - DC with the FIFO configuration and with every feature on, SV and VHDL, with the usual gates. The input-to-output gate allows only the documented combinational paths (`IN2OUT_OK`).
  - PrimeTime; gate-level simulation with SDF.
  - Vivado / Quartus, the same two configurations.

The SV RTL refers to the package constants through local parameters, not through
`import claude_std_regs_pkg::*`, because Yosys rejects an import in the module body.

## Results

### Standard host (2026-12-07)

One run, `verify_std_regs.py --sim local --lint --fpga --uvm --mutants` (sequential, 10 GB
cgroup cap, process peak 1.6 GB in Vivado, 18 min): **203/203 PASS**, 0 skipped.

| Flow | Result |
|---|---|
| Icarus, Verilator (`sv-sv`), 12 sets each | 12/12, 12/12 |
| GHDL (pure-VHDL bench), 12 sets | 12/12 |
| xsim, ModelSim (`sv-sv` + `sv-vhdl`), 12 sets each | 24/24, 24/24 |
| Verilator `-Wall`, GHDL analysis + synthesis, per set | 12/12, 12/12 |
| Parameter checks (out-of-range sets) | 7/7 |
| Yosys (SV), Yosys + GHDL plugin (VHDL), per set | 12/12, 12/12 |
| Vivado / Quartus, FIFO configuration + every feature on, SV and VHDL | 4/4, 4/4 |
| UVM (xsim), 4 sets x SV / VHDL DUT x 5 tests | 40/40 |
| UVM mutants (8) | 8/8 killed |
| Simulation mutants (Icarus; formal kill on csun.edu) | 8/8 killed |

Fixed on the way (benches and RTL style only, no change in behaviour):
- `soft` is a reserved word in SV-2017. It was renamed in the RTL (`soft_g`), the bench model and the UVM package.
- A UVM scoreboard method named `status` clashed with `uvm_object::status`. It was renamed `std_stat`.
- Icarus 12 crashes on an unpacked array in an automatic task, so the decode test's snapshot array moved to module level.
- Yosys rejects the package import. The RTL now uses local parameters, and the `params_writable_ok` mutant targets the new name.
