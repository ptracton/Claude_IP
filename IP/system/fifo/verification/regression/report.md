FAIL

# fifo_sync_<proto> Regression Report

**Generated:** 2026-12-12 08:44 on csun.edu (collect only: no step was run)

**Overall Result:** FAIL - 1395/1397 entries pass, 206 skipped entries listed

## Steps

| Step | Entries | Pass | Result | Results written |
|---|---|---|---|---|
| sim | 674 | 674 | PASS | 2026-12-12 07:35 |
| sim-mutants | 44 | 44 | PASS | 2026-12-12 07:36 |
| lint | 147 | 146 | FAIL | 2026-12-11 07:26 |
| uvm | 270 | 270 | PASS | 2026-12-12 08:40 |
| uvm-mutants | 40 | 40 | PASS | 2026-12-12 08:44 |
| formal | 55 | 54 | FAIL | 2026-12-10 17:56 |
| firmware | 167 | 167 | PASS | 2026-12-11 06:51 |
| formal-mutants | - | - | SKIP | not run on this host |

## Failures

| Entry | Note |
|---|---|
| lint/stale | ../common/verification/tools/verify_comp.py (2026-12-11 07:36) is newer than the oldest result (2026-12-11 07:26): re-run the step |
| formal/stale | fifo/verification/tools/sim_fifo.py (2026-12-11 18:51) is newer than the oldest result (2026-12-10 17:56): re-run the step |

## All Entries

### sim

| Entry | Result | Note |
|---|---|---|
| sim/vcs/apb/sv-sv/default | PASS |  |
| sim/vcs/apb/sv-sv/dma | PASS |  |
| sim/vcs/apb/sv-sv/d1 | PASS |  |
| sim/vcs/apb/sv-sv/d4_ram_ecc | PASS |  |
| sim/vcs/apb/sv-sv/push | PASS |  |
| sim/vcs/apb/sv-sv/push_fwft | PASS |  |
| sim/vcs/apb/sv-sv/push_fwft_ecc | PASS |  |
| sim/vcs/apb/sv-sv/push_ecc_d5 | PASS |  |
| sim/vcs/apb/sv-sv/pop | PASS |  |
| sim/vcs/apb/sv-sv/pop_d2 | PASS |  |
| sim/vcs/apb/sv-sv/pop_ecc_d17 | PASS |  |
| sim/vcs/apb/sv-sv/sram_ecc | PASS |  |
| sim/vcs/apb/sv-sv/push_sram | PASS |  |
| sim/vcs/apb/sv-sv/ram_d100 | PASS |  |
| sim/vcs/apb/sv-vhdl/default | PASS |  |
| sim/vcs/apb/sv-vhdl/dma | PASS |  |
| sim/vcs/apb/sv-vhdl/d1 | PASS |  |
| sim/vcs/apb/sv-vhdl/d4_ram_ecc | PASS |  |
| sim/vcs/apb/sv-vhdl/push | PASS |  |
| sim/vcs/apb/sv-vhdl/push_fwft | PASS |  |
| sim/vcs/apb/sv-vhdl/push_fwft_ecc | PASS |  |
| sim/vcs/apb/sv-vhdl/push_ecc_d5 | PASS |  |
| sim/vcs/apb/sv-vhdl/pop | PASS |  |
| sim/vcs/apb/sv-vhdl/pop_d2 | PASS |  |
| sim/vcs/apb/sv-vhdl/pop_ecc_d17 | PASS |  |
| sim/vcs/apb/sv-vhdl/sram_ecc | PASS |  |
| sim/vcs/apb/sv-vhdl/push_sram | PASS |  |
| sim/vcs/apb/sv-vhdl/ram_d100 | PASS |  |
| sim/vcs/ahb/sv-sv/default | PASS |  |
| sim/vcs/ahb/sv-sv/dma | PASS |  |
| sim/vcs/ahb/sv-sv/d1 | PASS |  |
| sim/vcs/ahb/sv-sv/d4_ram_ecc | PASS |  |
| sim/vcs/ahb/sv-sv/push | PASS |  |
| sim/vcs/ahb/sv-sv/push_fwft | PASS |  |
| sim/vcs/ahb/sv-sv/push_fwft_ecc | PASS |  |
| sim/vcs/ahb/sv-sv/push_ecc_d5 | PASS |  |
| sim/vcs/ahb/sv-sv/pop | PASS |  |
| sim/vcs/ahb/sv-sv/pop_d2 | PASS |  |
| sim/vcs/ahb/sv-sv/pop_ecc_d17 | PASS |  |
| sim/vcs/ahb/sv-sv/sram_ecc | PASS |  |
| sim/vcs/ahb/sv-sv/push_sram | PASS |  |
| sim/vcs/ahb/sv-sv/ram_d100 | PASS |  |
| sim/vcs/ahb/sv-sv/w64 | PASS |  |
| sim/vcs/ahb/sv-sv/w64_push_ecc | PASS |  |
| sim/vcs/ahb/sv-sv/w64_pop_ecc | PASS |  |
| sim/vcs/ahb/sv-vhdl/default | PASS |  |
| sim/vcs/ahb/sv-vhdl/dma | PASS |  |
| sim/vcs/ahb/sv-vhdl/d1 | PASS |  |
| sim/vcs/ahb/sv-vhdl/d4_ram_ecc | PASS |  |
| sim/vcs/ahb/sv-vhdl/push | PASS |  |
| sim/vcs/ahb/sv-vhdl/push_fwft | PASS |  |
| sim/vcs/ahb/sv-vhdl/push_fwft_ecc | PASS |  |
| sim/vcs/ahb/sv-vhdl/push_ecc_d5 | PASS |  |
| sim/vcs/ahb/sv-vhdl/pop | PASS |  |
| sim/vcs/ahb/sv-vhdl/pop_d2 | PASS |  |
| sim/vcs/ahb/sv-vhdl/pop_ecc_d17 | PASS |  |
| sim/vcs/ahb/sv-vhdl/sram_ecc | PASS |  |
| sim/vcs/ahb/sv-vhdl/push_sram | PASS |  |
| sim/vcs/ahb/sv-vhdl/ram_d100 | PASS |  |
| sim/vcs/ahb/sv-vhdl/w64 | PASS |  |
| sim/vcs/ahb/sv-vhdl/w64_push_ecc | PASS |  |
| sim/vcs/ahb/sv-vhdl/w64_pop_ecc | PASS |  |
| sim/vcs/axi4l/sv-sv/default | PASS |  |
| sim/vcs/axi4l/sv-sv/dma | PASS |  |
| sim/vcs/axi4l/sv-sv/d1 | PASS |  |
| sim/vcs/axi4l/sv-sv/d4_ram_ecc | PASS |  |
| sim/vcs/axi4l/sv-sv/push | PASS |  |
| sim/vcs/axi4l/sv-sv/push_fwft | PASS |  |
| sim/vcs/axi4l/sv-sv/push_fwft_ecc | PASS |  |
| sim/vcs/axi4l/sv-sv/push_ecc_d5 | PASS |  |
| sim/vcs/axi4l/sv-sv/pop | PASS |  |
| sim/vcs/axi4l/sv-sv/pop_d2 | PASS |  |
| sim/vcs/axi4l/sv-sv/pop_ecc_d17 | PASS |  |
| sim/vcs/axi4l/sv-sv/sram_ecc | PASS |  |
| sim/vcs/axi4l/sv-sv/push_sram | PASS |  |
| sim/vcs/axi4l/sv-sv/ram_d100 | PASS |  |
| sim/vcs/axi4l/sv-sv/w64 | PASS |  |
| sim/vcs/axi4l/sv-sv/w64_push_ecc | PASS |  |
| sim/vcs/axi4l/sv-sv/w64_pop_ecc | PASS |  |
| sim/vcs/axi4l/sv-vhdl/default | PASS |  |
| sim/vcs/axi4l/sv-vhdl/dma | PASS |  |
| sim/vcs/axi4l/sv-vhdl/d1 | PASS |  |
| sim/vcs/axi4l/sv-vhdl/d4_ram_ecc | PASS |  |
| sim/vcs/axi4l/sv-vhdl/push | PASS |  |
| sim/vcs/axi4l/sv-vhdl/push_fwft | PASS |  |
| sim/vcs/axi4l/sv-vhdl/push_fwft_ecc | PASS |  |
| sim/vcs/axi4l/sv-vhdl/push_ecc_d5 | PASS |  |
| sim/vcs/axi4l/sv-vhdl/pop | PASS |  |
| sim/vcs/axi4l/sv-vhdl/pop_d2 | PASS |  |
| sim/vcs/axi4l/sv-vhdl/pop_ecc_d17 | PASS |  |
| sim/vcs/axi4l/sv-vhdl/sram_ecc | PASS |  |
| sim/vcs/axi4l/sv-vhdl/push_sram | PASS |  |
| sim/vcs/axi4l/sv-vhdl/ram_d100 | PASS |  |
| sim/vcs/axi4l/sv-vhdl/w64 | PASS |  |
| sim/vcs/axi4l/sv-vhdl/w64_push_ecc | PASS |  |
| sim/vcs/axi4l/sv-vhdl/w64_pop_ecc | PASS |  |
| sim/vcs/wb/sv-sv/default | PASS |  |
| sim/vcs/wb/sv-sv/dma | PASS |  |
| sim/vcs/wb/sv-sv/d1 | PASS |  |
| sim/vcs/wb/sv-sv/d4_ram_ecc | PASS |  |
| sim/vcs/wb/sv-sv/push | PASS |  |
| sim/vcs/wb/sv-sv/push_fwft | PASS |  |
| sim/vcs/wb/sv-sv/push_fwft_ecc | PASS |  |
| sim/vcs/wb/sv-sv/push_ecc_d5 | PASS |  |
| sim/vcs/wb/sv-sv/pop | PASS |  |
| sim/vcs/wb/sv-sv/pop_d2 | PASS |  |
| sim/vcs/wb/sv-sv/pop_ecc_d17 | PASS |  |
| sim/vcs/wb/sv-sv/sram_ecc | PASS |  |
| sim/vcs/wb/sv-sv/push_sram | PASS |  |
| sim/vcs/wb/sv-sv/ram_d100 | PASS |  |
| sim/vcs/wb/sv-sv/w64 | PASS |  |
| sim/vcs/wb/sv-sv/w64_push_ecc | PASS |  |
| sim/vcs/wb/sv-sv/w64_pop_ecc | PASS |  |
| sim/vcs/wb/sv-vhdl/default | PASS |  |
| sim/vcs/wb/sv-vhdl/dma | PASS |  |
| sim/vcs/wb/sv-vhdl/d1 | PASS |  |
| sim/vcs/wb/sv-vhdl/d4_ram_ecc | PASS |  |
| sim/vcs/wb/sv-vhdl/push | PASS |  |
| sim/vcs/wb/sv-vhdl/push_fwft | PASS |  |
| sim/vcs/wb/sv-vhdl/push_fwft_ecc | PASS |  |
| sim/vcs/wb/sv-vhdl/push_ecc_d5 | PASS |  |
| sim/vcs/wb/sv-vhdl/pop | PASS |  |
| sim/vcs/wb/sv-vhdl/pop_d2 | PASS |  |
| sim/vcs/wb/sv-vhdl/pop_ecc_d17 | PASS |  |
| sim/vcs/wb/sv-vhdl/sram_ecc | PASS |  |
| sim/vcs/wb/sv-vhdl/push_sram | PASS |  |
| sim/vcs/wb/sv-vhdl/ram_d100 | PASS |  |
| sim/vcs/wb/sv-vhdl/w64 | PASS |  |
| sim/vcs/wb/sv-vhdl/w64_push_ecc | PASS |  |
| sim/vcs/wb/sv-vhdl/w64_pop_ecc | PASS |  |
| sim/xcelium/apb/sv-sv/default | PASS |  |
| sim/xcelium/apb/sv-sv/dma | PASS |  |
| sim/xcelium/apb/sv-sv/d1 | PASS |  |
| sim/xcelium/apb/sv-sv/d4_ram_ecc | PASS |  |
| sim/xcelium/apb/sv-sv/push | PASS |  |
| sim/xcelium/apb/sv-sv/push_fwft | PASS |  |
| sim/xcelium/apb/sv-sv/push_fwft_ecc | PASS |  |
| sim/xcelium/apb/sv-sv/push_ecc_d5 | PASS |  |
| sim/xcelium/apb/sv-sv/pop | PASS |  |
| sim/xcelium/apb/sv-sv/pop_d2 | PASS |  |
| sim/xcelium/apb/sv-sv/pop_ecc_d17 | PASS |  |
| sim/xcelium/apb/sv-sv/sram_ecc | PASS |  |
| sim/xcelium/apb/sv-sv/push_sram | PASS |  |
| sim/xcelium/apb/sv-sv/ram_d100 | PASS |  |
| sim/xcelium/apb/sv-vhdl/default | PASS |  |
| sim/xcelium/apb/sv-vhdl/dma | PASS |  |
| sim/xcelium/apb/sv-vhdl/d1 | PASS |  |
| sim/xcelium/apb/sv-vhdl/d4_ram_ecc | PASS |  |
| sim/xcelium/apb/sv-vhdl/push | PASS |  |
| sim/xcelium/apb/sv-vhdl/push_fwft | PASS |  |
| sim/xcelium/apb/sv-vhdl/push_fwft_ecc | PASS |  |
| sim/xcelium/apb/sv-vhdl/push_ecc_d5 | PASS |  |
| sim/xcelium/apb/sv-vhdl/pop | PASS |  |
| sim/xcelium/apb/sv-vhdl/pop_d2 | PASS |  |
| sim/xcelium/apb/sv-vhdl/pop_ecc_d17 | PASS |  |
| sim/xcelium/apb/sv-vhdl/sram_ecc | PASS |  |
| sim/xcelium/apb/sv-vhdl/push_sram | PASS |  |
| sim/xcelium/apb/sv-vhdl/ram_d100 | PASS |  |
| sim/xcelium/ahb/sv-sv/default | PASS |  |
| sim/xcelium/ahb/sv-sv/dma | PASS |  |
| sim/xcelium/ahb/sv-sv/d1 | PASS |  |
| sim/xcelium/ahb/sv-sv/d4_ram_ecc | PASS |  |
| sim/xcelium/ahb/sv-sv/push | PASS |  |
| sim/xcelium/ahb/sv-sv/push_fwft | PASS |  |
| sim/xcelium/ahb/sv-sv/push_fwft_ecc | PASS |  |
| sim/xcelium/ahb/sv-sv/push_ecc_d5 | PASS |  |
| sim/xcelium/ahb/sv-sv/pop | PASS |  |
| sim/xcelium/ahb/sv-sv/pop_d2 | PASS |  |
| sim/xcelium/ahb/sv-sv/pop_ecc_d17 | PASS |  |
| sim/xcelium/ahb/sv-sv/sram_ecc | PASS |  |
| sim/xcelium/ahb/sv-sv/push_sram | PASS |  |
| sim/xcelium/ahb/sv-sv/ram_d100 | PASS |  |
| sim/xcelium/ahb/sv-sv/w64 | PASS |  |
| sim/xcelium/ahb/sv-sv/w64_push_ecc | PASS |  |
| sim/xcelium/ahb/sv-sv/w64_pop_ecc | PASS |  |
| sim/xcelium/ahb/sv-vhdl/default | PASS |  |
| sim/xcelium/ahb/sv-vhdl/dma | PASS |  |
| sim/xcelium/ahb/sv-vhdl/d1 | PASS |  |
| sim/xcelium/ahb/sv-vhdl/d4_ram_ecc | PASS |  |
| sim/xcelium/ahb/sv-vhdl/push | PASS |  |
| sim/xcelium/ahb/sv-vhdl/push_fwft | PASS |  |
| sim/xcelium/ahb/sv-vhdl/push_fwft_ecc | PASS |  |
| sim/xcelium/ahb/sv-vhdl/push_ecc_d5 | PASS |  |
| sim/xcelium/ahb/sv-vhdl/pop | PASS |  |
| sim/xcelium/ahb/sv-vhdl/pop_d2 | PASS |  |
| sim/xcelium/ahb/sv-vhdl/pop_ecc_d17 | PASS |  |
| sim/xcelium/ahb/sv-vhdl/sram_ecc | PASS |  |
| sim/xcelium/ahb/sv-vhdl/push_sram | PASS |  |
| sim/xcelium/ahb/sv-vhdl/ram_d100 | PASS |  |
| sim/xcelium/ahb/sv-vhdl/w64 | PASS |  |
| sim/xcelium/ahb/sv-vhdl/w64_push_ecc | PASS |  |
| sim/xcelium/ahb/sv-vhdl/w64_pop_ecc | PASS |  |
| sim/xcelium/axi4l/sv-sv/default | PASS |  |
| sim/xcelium/axi4l/sv-sv/dma | PASS |  |
| sim/xcelium/axi4l/sv-sv/d1 | PASS |  |
| sim/xcelium/axi4l/sv-sv/d4_ram_ecc | PASS |  |
| sim/xcelium/axi4l/sv-sv/push | PASS |  |
| sim/xcelium/axi4l/sv-sv/push_fwft | PASS |  |
| sim/xcelium/axi4l/sv-sv/push_fwft_ecc | PASS |  |
| sim/xcelium/axi4l/sv-sv/push_ecc_d5 | PASS |  |
| sim/xcelium/axi4l/sv-sv/pop | PASS |  |
| sim/xcelium/axi4l/sv-sv/pop_d2 | PASS |  |
| sim/xcelium/axi4l/sv-sv/pop_ecc_d17 | PASS |  |
| sim/xcelium/axi4l/sv-sv/sram_ecc | PASS |  |
| sim/xcelium/axi4l/sv-sv/push_sram | PASS |  |
| sim/xcelium/axi4l/sv-sv/ram_d100 | PASS |  |
| sim/xcelium/axi4l/sv-sv/w64 | PASS |  |
| sim/xcelium/axi4l/sv-sv/w64_push_ecc | PASS |  |
| sim/xcelium/axi4l/sv-sv/w64_pop_ecc | PASS |  |
| sim/xcelium/axi4l/sv-vhdl/default | PASS |  |
| sim/xcelium/axi4l/sv-vhdl/dma | PASS |  |
| sim/xcelium/axi4l/sv-vhdl/d1 | PASS |  |
| sim/xcelium/axi4l/sv-vhdl/d4_ram_ecc | PASS |  |
| sim/xcelium/axi4l/sv-vhdl/push | PASS |  |
| sim/xcelium/axi4l/sv-vhdl/push_fwft | PASS |  |
| sim/xcelium/axi4l/sv-vhdl/push_fwft_ecc | PASS |  |
| sim/xcelium/axi4l/sv-vhdl/push_ecc_d5 | PASS |  |
| sim/xcelium/axi4l/sv-vhdl/pop | PASS |  |
| sim/xcelium/axi4l/sv-vhdl/pop_d2 | PASS |  |
| sim/xcelium/axi4l/sv-vhdl/pop_ecc_d17 | PASS |  |
| sim/xcelium/axi4l/sv-vhdl/sram_ecc | PASS |  |
| sim/xcelium/axi4l/sv-vhdl/push_sram | PASS |  |
| sim/xcelium/axi4l/sv-vhdl/ram_d100 | PASS |  |
| sim/xcelium/axi4l/sv-vhdl/w64 | PASS |  |
| sim/xcelium/axi4l/sv-vhdl/w64_push_ecc | PASS |  |
| sim/xcelium/axi4l/sv-vhdl/w64_pop_ecc | PASS |  |
| sim/xcelium/wb/sv-sv/default | PASS |  |
| sim/xcelium/wb/sv-sv/dma | PASS |  |
| sim/xcelium/wb/sv-sv/d1 | PASS |  |
| sim/xcelium/wb/sv-sv/d4_ram_ecc | PASS |  |
| sim/xcelium/wb/sv-sv/push | PASS |  |
| sim/xcelium/wb/sv-sv/push_fwft | PASS |  |
| sim/xcelium/wb/sv-sv/push_fwft_ecc | PASS |  |
| sim/xcelium/wb/sv-sv/push_ecc_d5 | PASS |  |
| sim/xcelium/wb/sv-sv/pop | PASS |  |
| sim/xcelium/wb/sv-sv/pop_d2 | PASS |  |
| sim/xcelium/wb/sv-sv/pop_ecc_d17 | PASS |  |
| sim/xcelium/wb/sv-sv/sram_ecc | PASS |  |
| sim/xcelium/wb/sv-sv/push_sram | PASS |  |
| sim/xcelium/wb/sv-sv/ram_d100 | PASS |  |
| sim/xcelium/wb/sv-sv/w64 | PASS |  |
| sim/xcelium/wb/sv-sv/w64_push_ecc | PASS |  |
| sim/xcelium/wb/sv-sv/w64_pop_ecc | PASS |  |
| sim/xcelium/wb/sv-vhdl/default | PASS |  |
| sim/xcelium/wb/sv-vhdl/dma | PASS |  |
| sim/xcelium/wb/sv-vhdl/d1 | PASS |  |
| sim/xcelium/wb/sv-vhdl/d4_ram_ecc | PASS |  |
| sim/xcelium/wb/sv-vhdl/push | PASS |  |
| sim/xcelium/wb/sv-vhdl/push_fwft | PASS |  |
| sim/xcelium/wb/sv-vhdl/push_fwft_ecc | PASS |  |
| sim/xcelium/wb/sv-vhdl/push_ecc_d5 | PASS |  |
| sim/xcelium/wb/sv-vhdl/pop | PASS |  |
| sim/xcelium/wb/sv-vhdl/pop_d2 | PASS |  |
| sim/xcelium/wb/sv-vhdl/pop_ecc_d17 | PASS |  |
| sim/xcelium/wb/sv-vhdl/sram_ecc | PASS |  |
| sim/xcelium/wb/sv-vhdl/push_sram | PASS |  |
| sim/xcelium/wb/sv-vhdl/ram_d100 | PASS |  |
| sim/xcelium/wb/sv-vhdl/w64 | PASS |  |
| sim/xcelium/wb/sv-vhdl/w64_push_ecc | PASS |  |
| sim/xcelium/wb/sv-vhdl/w64_pop_ecc | PASS |  |
| coverage/apb/sv-sv/d1/fifo_regfile | PASS |  |
| coverage/apb/sv-sv/d1/fifo_core | PASS |  |
| coverage/apb/sv-sv/d1/fifo_sync_apb | PASS |  |
| coverage/apb/sv-sv/d4_ram_ecc/fifo_regfile | PASS |  |
| coverage/apb/sv-sv/d4_ram_ecc/fifo_core | PASS |  |
| coverage/apb/sv-sv/d4_ram_ecc/fifo_sync_apb | PASS |  |
| coverage/apb/sv-sv/default/fifo_regfile | PASS |  |
| coverage/apb/sv-sv/default/fifo_core | PASS |  |
| coverage/apb/sv-sv/default/fifo_sync_apb | PASS |  |
| coverage/apb/sv-sv/dma/fifo_regfile | PASS |  |
| coverage/apb/sv-sv/dma/fifo_core | PASS |  |
| coverage/apb/sv-sv/dma/fifo_sync_apb | PASS |  |
| coverage/apb/sv-sv/pop/fifo_regfile | PASS |  |
| coverage/apb/sv-sv/pop/fifo_core | PASS |  |
| coverage/apb/sv-sv/pop/fifo_sync_apb | PASS |  |
| coverage/apb/sv-sv/pop_d2/fifo_regfile | PASS |  |
| coverage/apb/sv-sv/pop_d2/fifo_core | PASS |  |
| coverage/apb/sv-sv/pop_d2/fifo_sync_apb | PASS |  |
| coverage/apb/sv-sv/pop_ecc_d17/fifo_regfile | PASS |  |
| coverage/apb/sv-sv/pop_ecc_d17/fifo_core | PASS |  |
| coverage/apb/sv-sv/pop_ecc_d17/fifo_sync_apb | PASS |  |
| coverage/apb/sv-sv/push/fifo_regfile | PASS |  |
| coverage/apb/sv-sv/push/fifo_core | PASS |  |
| coverage/apb/sv-sv/push/fifo_sync_apb | PASS |  |
| coverage/apb/sv-sv/push_ecc_d5/fifo_regfile | PASS |  |
| coverage/apb/sv-sv/push_ecc_d5/fifo_core | PASS |  |
| coverage/apb/sv-sv/push_ecc_d5/fifo_sync_apb | PASS |  |
| coverage/apb/sv-sv/push_fwft/fifo_regfile | PASS |  |
| coverage/apb/sv-sv/push_fwft/fifo_core | PASS |  |
| coverage/apb/sv-sv/push_fwft/fifo_sync_apb | PASS |  |
| coverage/apb/sv-sv/push_fwft_ecc/fifo_regfile | PASS |  |
| coverage/apb/sv-sv/push_fwft_ecc/fifo_core | PASS |  |
| coverage/apb/sv-sv/push_fwft_ecc/fifo_sync_apb | PASS |  |
| coverage/apb/sv-sv/push_sram/fifo_regfile | PASS |  |
| coverage/apb/sv-sv/push_sram/fifo_core | PASS |  |
| coverage/apb/sv-sv/push_sram/fifo_sync_apb | PASS |  |
| coverage/apb/sv-sv/ram_d100/fifo_regfile | PASS |  |
| coverage/apb/sv-sv/ram_d100/fifo_core | PASS |  |
| coverage/apb/sv-sv/ram_d100/fifo_sync_apb | PASS |  |
| coverage/apb/sv-sv/sram_ecc/fifo_regfile | PASS |  |
| coverage/apb/sv-sv/sram_ecc/fifo_core | PASS |  |
| coverage/apb/sv-sv/sram_ecc/fifo_sync_apb | PASS |  |
| coverage/apb/sv-vhdl/d1/fifo_regfile | PASS |  |
| coverage/apb/sv-vhdl/d1/fifo_core | PASS |  |
| coverage/apb/sv-vhdl/d1/fifo_sync_apb | PASS |  |
| coverage/apb/sv-vhdl/d4_ram_ecc/fifo_regfile | PASS |  |
| coverage/apb/sv-vhdl/d4_ram_ecc/fifo_core | PASS |  |
| coverage/apb/sv-vhdl/d4_ram_ecc/fifo_sync_apb | PASS |  |
| coverage/apb/sv-vhdl/default/fifo_regfile | PASS |  |
| coverage/apb/sv-vhdl/default/fifo_core | PASS |  |
| coverage/apb/sv-vhdl/default/fifo_sync_apb | PASS |  |
| coverage/apb/sv-vhdl/dma/fifo_regfile | PASS |  |
| coverage/apb/sv-vhdl/dma/fifo_core | PASS |  |
| coverage/apb/sv-vhdl/dma/fifo_sync_apb | PASS |  |
| coverage/apb/sv-vhdl/pop/fifo_regfile | PASS |  |
| coverage/apb/sv-vhdl/pop/fifo_core | PASS |  |
| coverage/apb/sv-vhdl/pop/fifo_sync_apb | PASS |  |
| coverage/apb/sv-vhdl/pop_d2/fifo_regfile | PASS |  |
| coverage/apb/sv-vhdl/pop_d2/fifo_core | PASS |  |
| coverage/apb/sv-vhdl/pop_d2/fifo_sync_apb | PASS |  |
| coverage/apb/sv-vhdl/pop_ecc_d17/fifo_regfile | PASS |  |
| coverage/apb/sv-vhdl/pop_ecc_d17/fifo_core | PASS |  |
| coverage/apb/sv-vhdl/pop_ecc_d17/fifo_sync_apb | PASS |  |
| coverage/apb/sv-vhdl/push/fifo_regfile | PASS |  |
| coverage/apb/sv-vhdl/push/fifo_core | PASS |  |
| coverage/apb/sv-vhdl/push/fifo_sync_apb | PASS |  |
| coverage/apb/sv-vhdl/push_ecc_d5/fifo_regfile | PASS |  |
| coverage/apb/sv-vhdl/push_ecc_d5/fifo_core | PASS |  |
| coverage/apb/sv-vhdl/push_ecc_d5/fifo_sync_apb | PASS |  |
| coverage/apb/sv-vhdl/push_fwft/fifo_regfile | PASS |  |
| coverage/apb/sv-vhdl/push_fwft/fifo_core | PASS |  |
| coverage/apb/sv-vhdl/push_fwft/fifo_sync_apb | PASS |  |
| coverage/apb/sv-vhdl/push_fwft_ecc/fifo_regfile | PASS |  |
| coverage/apb/sv-vhdl/push_fwft_ecc/fifo_core | PASS |  |
| coverage/apb/sv-vhdl/push_fwft_ecc/fifo_sync_apb | PASS |  |
| coverage/apb/sv-vhdl/push_sram/fifo_regfile | PASS |  |
| coverage/apb/sv-vhdl/push_sram/fifo_core | PASS |  |
| coverage/apb/sv-vhdl/push_sram/fifo_sync_apb | PASS |  |
| coverage/apb/sv-vhdl/ram_d100/fifo_regfile | PASS |  |
| coverage/apb/sv-vhdl/ram_d100/fifo_core | PASS |  |
| coverage/apb/sv-vhdl/ram_d100/fifo_sync_apb | PASS |  |
| coverage/apb/sv-vhdl/sram_ecc/fifo_regfile | PASS |  |
| coverage/apb/sv-vhdl/sram_ecc/fifo_core | PASS |  |
| coverage/apb/sv-vhdl/sram_ecc/fifo_sync_apb | PASS |  |
| coverage/ahb/sv-sv/d1/fifo_regfile | PASS |  |
| coverage/ahb/sv-sv/d1/fifo_core | PASS |  |
| coverage/ahb/sv-sv/d1/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-sv/d4_ram_ecc/fifo_regfile | PASS |  |
| coverage/ahb/sv-sv/d4_ram_ecc/fifo_core | PASS |  |
| coverage/ahb/sv-sv/d4_ram_ecc/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-sv/default/fifo_regfile | PASS |  |
| coverage/ahb/sv-sv/default/fifo_core | PASS |  |
| coverage/ahb/sv-sv/default/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-sv/dma/fifo_regfile | PASS |  |
| coverage/ahb/sv-sv/dma/fifo_core | PASS |  |
| coverage/ahb/sv-sv/dma/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-sv/pop/fifo_regfile | PASS |  |
| coverage/ahb/sv-sv/pop/fifo_core | PASS |  |
| coverage/ahb/sv-sv/pop/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-sv/pop_d2/fifo_regfile | PASS |  |
| coverage/ahb/sv-sv/pop_d2/fifo_core | PASS |  |
| coverage/ahb/sv-sv/pop_d2/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-sv/pop_ecc_d17/fifo_regfile | PASS |  |
| coverage/ahb/sv-sv/pop_ecc_d17/fifo_core | PASS |  |
| coverage/ahb/sv-sv/pop_ecc_d17/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-sv/push/fifo_regfile | PASS |  |
| coverage/ahb/sv-sv/push/fifo_core | PASS |  |
| coverage/ahb/sv-sv/push/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-sv/push_ecc_d5/fifo_regfile | PASS |  |
| coverage/ahb/sv-sv/push_ecc_d5/fifo_core | PASS |  |
| coverage/ahb/sv-sv/push_ecc_d5/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-sv/push_fwft/fifo_regfile | PASS |  |
| coverage/ahb/sv-sv/push_fwft/fifo_core | PASS |  |
| coverage/ahb/sv-sv/push_fwft/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-sv/push_fwft_ecc/fifo_regfile | PASS |  |
| coverage/ahb/sv-sv/push_fwft_ecc/fifo_core | PASS |  |
| coverage/ahb/sv-sv/push_fwft_ecc/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-sv/push_sram/fifo_regfile | PASS |  |
| coverage/ahb/sv-sv/push_sram/fifo_core | PASS |  |
| coverage/ahb/sv-sv/push_sram/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-sv/ram_d100/fifo_regfile | PASS |  |
| coverage/ahb/sv-sv/ram_d100/fifo_core | PASS |  |
| coverage/ahb/sv-sv/ram_d100/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-sv/sram_ecc/fifo_regfile | PASS |  |
| coverage/ahb/sv-sv/sram_ecc/fifo_core | PASS |  |
| coverage/ahb/sv-sv/sram_ecc/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-sv/w64/fifo_regfile | PASS |  |
| coverage/ahb/sv-sv/w64/fifo_core | PASS |  |
| coverage/ahb/sv-sv/w64/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-sv/w64_pop_ecc/fifo_regfile | PASS |  |
| coverage/ahb/sv-sv/w64_pop_ecc/fifo_core | PASS |  |
| coverage/ahb/sv-sv/w64_pop_ecc/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-sv/w64_push_ecc/fifo_regfile | PASS |  |
| coverage/ahb/sv-sv/w64_push_ecc/fifo_core | PASS |  |
| coverage/ahb/sv-sv/w64_push_ecc/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-vhdl/d1/fifo_regfile | PASS |  |
| coverage/ahb/sv-vhdl/d1/fifo_core | PASS |  |
| coverage/ahb/sv-vhdl/d1/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-vhdl/d4_ram_ecc/fifo_regfile | PASS |  |
| coverage/ahb/sv-vhdl/d4_ram_ecc/fifo_core | PASS |  |
| coverage/ahb/sv-vhdl/d4_ram_ecc/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-vhdl/default/fifo_regfile | PASS |  |
| coverage/ahb/sv-vhdl/default/fifo_core | PASS |  |
| coverage/ahb/sv-vhdl/default/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-vhdl/dma/fifo_regfile | PASS |  |
| coverage/ahb/sv-vhdl/dma/fifo_core | PASS |  |
| coverage/ahb/sv-vhdl/dma/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-vhdl/pop/fifo_regfile | PASS |  |
| coverage/ahb/sv-vhdl/pop/fifo_core | PASS |  |
| coverage/ahb/sv-vhdl/pop/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-vhdl/pop_d2/fifo_regfile | PASS |  |
| coverage/ahb/sv-vhdl/pop_d2/fifo_core | PASS |  |
| coverage/ahb/sv-vhdl/pop_d2/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-vhdl/pop_ecc_d17/fifo_regfile | PASS |  |
| coverage/ahb/sv-vhdl/pop_ecc_d17/fifo_core | PASS |  |
| coverage/ahb/sv-vhdl/pop_ecc_d17/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-vhdl/push/fifo_regfile | PASS |  |
| coverage/ahb/sv-vhdl/push/fifo_core | PASS |  |
| coverage/ahb/sv-vhdl/push/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-vhdl/push_ecc_d5/fifo_regfile | PASS |  |
| coverage/ahb/sv-vhdl/push_ecc_d5/fifo_core | PASS |  |
| coverage/ahb/sv-vhdl/push_ecc_d5/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-vhdl/push_fwft/fifo_regfile | PASS |  |
| coverage/ahb/sv-vhdl/push_fwft/fifo_core | PASS |  |
| coverage/ahb/sv-vhdl/push_fwft/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-vhdl/push_fwft_ecc/fifo_regfile | PASS |  |
| coverage/ahb/sv-vhdl/push_fwft_ecc/fifo_core | PASS |  |
| coverage/ahb/sv-vhdl/push_fwft_ecc/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-vhdl/push_sram/fifo_regfile | PASS |  |
| coverage/ahb/sv-vhdl/push_sram/fifo_core | PASS |  |
| coverage/ahb/sv-vhdl/push_sram/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-vhdl/ram_d100/fifo_regfile | PASS |  |
| coverage/ahb/sv-vhdl/ram_d100/fifo_core | PASS |  |
| coverage/ahb/sv-vhdl/ram_d100/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-vhdl/sram_ecc/fifo_regfile | PASS |  |
| coverage/ahb/sv-vhdl/sram_ecc/fifo_core | PASS |  |
| coverage/ahb/sv-vhdl/sram_ecc/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-vhdl/w64/fifo_regfile | PASS |  |
| coverage/ahb/sv-vhdl/w64/fifo_core | PASS |  |
| coverage/ahb/sv-vhdl/w64/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-vhdl/w64_pop_ecc/fifo_regfile | PASS |  |
| coverage/ahb/sv-vhdl/w64_pop_ecc/fifo_core | PASS |  |
| coverage/ahb/sv-vhdl/w64_pop_ecc/fifo_sync_ahb | PASS |  |
| coverage/ahb/sv-vhdl/w64_push_ecc/fifo_regfile | PASS |  |
| coverage/ahb/sv-vhdl/w64_push_ecc/fifo_core | PASS |  |
| coverage/ahb/sv-vhdl/w64_push_ecc/fifo_sync_ahb | PASS |  |
| coverage/axi4l/sv-sv/d1/fifo_regfile | PASS |  |
| coverage/axi4l/sv-sv/d1/fifo_core | PASS |  |
| coverage/axi4l/sv-sv/d1/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-sv/d4_ram_ecc/fifo_regfile | PASS |  |
| coverage/axi4l/sv-sv/d4_ram_ecc/fifo_core | PASS |  |
| coverage/axi4l/sv-sv/d4_ram_ecc/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-sv/default/fifo_regfile | PASS |  |
| coverage/axi4l/sv-sv/default/fifo_core | PASS |  |
| coverage/axi4l/sv-sv/default/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-sv/dma/fifo_regfile | PASS |  |
| coverage/axi4l/sv-sv/dma/fifo_core | PASS |  |
| coverage/axi4l/sv-sv/dma/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-sv/pop/fifo_regfile | PASS |  |
| coverage/axi4l/sv-sv/pop/fifo_core | PASS |  |
| coverage/axi4l/sv-sv/pop/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-sv/pop_d2/fifo_regfile | PASS |  |
| coverage/axi4l/sv-sv/pop_d2/fifo_core | PASS |  |
| coverage/axi4l/sv-sv/pop_d2/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-sv/pop_ecc_d17/fifo_regfile | PASS |  |
| coverage/axi4l/sv-sv/pop_ecc_d17/fifo_core | PASS |  |
| coverage/axi4l/sv-sv/pop_ecc_d17/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-sv/push/fifo_regfile | PASS |  |
| coverage/axi4l/sv-sv/push/fifo_core | PASS |  |
| coverage/axi4l/sv-sv/push/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-sv/push_ecc_d5/fifo_regfile | PASS |  |
| coverage/axi4l/sv-sv/push_ecc_d5/fifo_core | PASS |  |
| coverage/axi4l/sv-sv/push_ecc_d5/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-sv/push_fwft/fifo_regfile | PASS |  |
| coverage/axi4l/sv-sv/push_fwft/fifo_core | PASS |  |
| coverage/axi4l/sv-sv/push_fwft/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-sv/push_fwft_ecc/fifo_regfile | PASS |  |
| coverage/axi4l/sv-sv/push_fwft_ecc/fifo_core | PASS |  |
| coverage/axi4l/sv-sv/push_fwft_ecc/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-sv/push_sram/fifo_regfile | PASS |  |
| coverage/axi4l/sv-sv/push_sram/fifo_core | PASS |  |
| coverage/axi4l/sv-sv/push_sram/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-sv/ram_d100/fifo_regfile | PASS |  |
| coverage/axi4l/sv-sv/ram_d100/fifo_core | PASS |  |
| coverage/axi4l/sv-sv/ram_d100/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-sv/sram_ecc/fifo_regfile | PASS |  |
| coverage/axi4l/sv-sv/sram_ecc/fifo_core | PASS |  |
| coverage/axi4l/sv-sv/sram_ecc/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-sv/w64/fifo_regfile | PASS |  |
| coverage/axi4l/sv-sv/w64/fifo_core | PASS |  |
| coverage/axi4l/sv-sv/w64/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-sv/w64_pop_ecc/fifo_regfile | PASS |  |
| coverage/axi4l/sv-sv/w64_pop_ecc/fifo_core | PASS |  |
| coverage/axi4l/sv-sv/w64_pop_ecc/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-sv/w64_push_ecc/fifo_regfile | PASS |  |
| coverage/axi4l/sv-sv/w64_push_ecc/fifo_core | PASS |  |
| coverage/axi4l/sv-sv/w64_push_ecc/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-vhdl/d1/fifo_regfile | PASS |  |
| coverage/axi4l/sv-vhdl/d1/fifo_core | PASS |  |
| coverage/axi4l/sv-vhdl/d1/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-vhdl/d4_ram_ecc/fifo_regfile | PASS |  |
| coverage/axi4l/sv-vhdl/d4_ram_ecc/fifo_core | PASS |  |
| coverage/axi4l/sv-vhdl/d4_ram_ecc/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-vhdl/default/fifo_regfile | PASS |  |
| coverage/axi4l/sv-vhdl/default/fifo_core | PASS |  |
| coverage/axi4l/sv-vhdl/default/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-vhdl/dma/fifo_regfile | PASS |  |
| coverage/axi4l/sv-vhdl/dma/fifo_core | PASS |  |
| coverage/axi4l/sv-vhdl/dma/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-vhdl/pop/fifo_regfile | PASS |  |
| coverage/axi4l/sv-vhdl/pop/fifo_core | PASS |  |
| coverage/axi4l/sv-vhdl/pop/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-vhdl/pop_d2/fifo_regfile | PASS |  |
| coverage/axi4l/sv-vhdl/pop_d2/fifo_core | PASS |  |
| coverage/axi4l/sv-vhdl/pop_d2/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-vhdl/pop_ecc_d17/fifo_regfile | PASS |  |
| coverage/axi4l/sv-vhdl/pop_ecc_d17/fifo_core | PASS |  |
| coverage/axi4l/sv-vhdl/pop_ecc_d17/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-vhdl/push/fifo_regfile | PASS |  |
| coverage/axi4l/sv-vhdl/push/fifo_core | PASS |  |
| coverage/axi4l/sv-vhdl/push/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-vhdl/push_ecc_d5/fifo_regfile | PASS |  |
| coverage/axi4l/sv-vhdl/push_ecc_d5/fifo_core | PASS |  |
| coverage/axi4l/sv-vhdl/push_ecc_d5/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-vhdl/push_fwft/fifo_regfile | PASS |  |
| coverage/axi4l/sv-vhdl/push_fwft/fifo_core | PASS |  |
| coverage/axi4l/sv-vhdl/push_fwft/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-vhdl/push_fwft_ecc/fifo_regfile | PASS |  |
| coverage/axi4l/sv-vhdl/push_fwft_ecc/fifo_core | PASS |  |
| coverage/axi4l/sv-vhdl/push_fwft_ecc/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-vhdl/push_sram/fifo_regfile | PASS |  |
| coverage/axi4l/sv-vhdl/push_sram/fifo_core | PASS |  |
| coverage/axi4l/sv-vhdl/push_sram/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-vhdl/ram_d100/fifo_regfile | PASS |  |
| coverage/axi4l/sv-vhdl/ram_d100/fifo_core | PASS |  |
| coverage/axi4l/sv-vhdl/ram_d100/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-vhdl/sram_ecc/fifo_regfile | PASS |  |
| coverage/axi4l/sv-vhdl/sram_ecc/fifo_core | PASS |  |
| coverage/axi4l/sv-vhdl/sram_ecc/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-vhdl/w64/fifo_regfile | PASS |  |
| coverage/axi4l/sv-vhdl/w64/fifo_core | PASS |  |
| coverage/axi4l/sv-vhdl/w64/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-vhdl/w64_pop_ecc/fifo_regfile | PASS |  |
| coverage/axi4l/sv-vhdl/w64_pop_ecc/fifo_core | PASS |  |
| coverage/axi4l/sv-vhdl/w64_pop_ecc/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/sv-vhdl/w64_push_ecc/fifo_regfile | PASS |  |
| coverage/axi4l/sv-vhdl/w64_push_ecc/fifo_core | PASS |  |
| coverage/axi4l/sv-vhdl/w64_push_ecc/fifo_sync_axi4l | PASS |  |
| coverage/wb/sv-sv/d1/fifo_regfile | PASS |  |
| coverage/wb/sv-sv/d1/fifo_core | PASS |  |
| coverage/wb/sv-sv/d1/fifo_sync_wb | PASS |  |
| coverage/wb/sv-sv/d4_ram_ecc/fifo_regfile | PASS |  |
| coverage/wb/sv-sv/d4_ram_ecc/fifo_core | PASS |  |
| coverage/wb/sv-sv/d4_ram_ecc/fifo_sync_wb | PASS |  |
| coverage/wb/sv-sv/default/fifo_regfile | PASS |  |
| coverage/wb/sv-sv/default/fifo_core | PASS |  |
| coverage/wb/sv-sv/default/fifo_sync_wb | PASS |  |
| coverage/wb/sv-sv/dma/fifo_regfile | PASS |  |
| coverage/wb/sv-sv/dma/fifo_core | PASS |  |
| coverage/wb/sv-sv/dma/fifo_sync_wb | PASS |  |
| coverage/wb/sv-sv/pop/fifo_regfile | PASS |  |
| coverage/wb/sv-sv/pop/fifo_core | PASS |  |
| coverage/wb/sv-sv/pop/fifo_sync_wb | PASS |  |
| coverage/wb/sv-sv/pop_d2/fifo_regfile | PASS |  |
| coverage/wb/sv-sv/pop_d2/fifo_core | PASS |  |
| coverage/wb/sv-sv/pop_d2/fifo_sync_wb | PASS |  |
| coverage/wb/sv-sv/pop_ecc_d17/fifo_regfile | PASS |  |
| coverage/wb/sv-sv/pop_ecc_d17/fifo_core | PASS |  |
| coverage/wb/sv-sv/pop_ecc_d17/fifo_sync_wb | PASS |  |
| coverage/wb/sv-sv/push/fifo_regfile | PASS |  |
| coverage/wb/sv-sv/push/fifo_core | PASS |  |
| coverage/wb/sv-sv/push/fifo_sync_wb | PASS |  |
| coverage/wb/sv-sv/push_ecc_d5/fifo_regfile | PASS |  |
| coverage/wb/sv-sv/push_ecc_d5/fifo_core | PASS |  |
| coverage/wb/sv-sv/push_ecc_d5/fifo_sync_wb | PASS |  |
| coverage/wb/sv-sv/push_fwft/fifo_regfile | PASS |  |
| coverage/wb/sv-sv/push_fwft/fifo_core | PASS |  |
| coverage/wb/sv-sv/push_fwft/fifo_sync_wb | PASS |  |
| coverage/wb/sv-sv/push_fwft_ecc/fifo_regfile | PASS |  |
| coverage/wb/sv-sv/push_fwft_ecc/fifo_core | PASS |  |
| coverage/wb/sv-sv/push_fwft_ecc/fifo_sync_wb | PASS |  |
| coverage/wb/sv-sv/push_sram/fifo_regfile | PASS |  |
| coverage/wb/sv-sv/push_sram/fifo_core | PASS |  |
| coverage/wb/sv-sv/push_sram/fifo_sync_wb | PASS |  |
| coverage/wb/sv-sv/ram_d100/fifo_regfile | PASS |  |
| coverage/wb/sv-sv/ram_d100/fifo_core | PASS |  |
| coverage/wb/sv-sv/ram_d100/fifo_sync_wb | PASS |  |
| coverage/wb/sv-sv/sram_ecc/fifo_regfile | PASS |  |
| coverage/wb/sv-sv/sram_ecc/fifo_core | PASS |  |
| coverage/wb/sv-sv/sram_ecc/fifo_sync_wb | PASS |  |
| coverage/wb/sv-sv/w64/fifo_regfile | PASS |  |
| coverage/wb/sv-sv/w64/fifo_core | PASS |  |
| coverage/wb/sv-sv/w64/fifo_sync_wb | PASS |  |
| coverage/wb/sv-sv/w64_pop_ecc/fifo_regfile | PASS |  |
| coverage/wb/sv-sv/w64_pop_ecc/fifo_core | PASS |  |
| coverage/wb/sv-sv/w64_pop_ecc/fifo_sync_wb | PASS |  |
| coverage/wb/sv-sv/w64_push_ecc/fifo_regfile | PASS |  |
| coverage/wb/sv-sv/w64_push_ecc/fifo_core | PASS |  |
| coverage/wb/sv-sv/w64_push_ecc/fifo_sync_wb | PASS |  |
| coverage/wb/sv-vhdl/d1/fifo_regfile | PASS |  |
| coverage/wb/sv-vhdl/d1/fifo_core | PASS |  |
| coverage/wb/sv-vhdl/d1/fifo_sync_wb | PASS |  |
| coverage/wb/sv-vhdl/d4_ram_ecc/fifo_regfile | PASS |  |
| coverage/wb/sv-vhdl/d4_ram_ecc/fifo_core | PASS |  |
| coverage/wb/sv-vhdl/d4_ram_ecc/fifo_sync_wb | PASS |  |
| coverage/wb/sv-vhdl/default/fifo_regfile | PASS |  |
| coverage/wb/sv-vhdl/default/fifo_core | PASS |  |
| coverage/wb/sv-vhdl/default/fifo_sync_wb | PASS |  |
| coverage/wb/sv-vhdl/dma/fifo_regfile | PASS |  |
| coverage/wb/sv-vhdl/dma/fifo_core | PASS |  |
| coverage/wb/sv-vhdl/dma/fifo_sync_wb | PASS |  |
| coverage/wb/sv-vhdl/pop/fifo_regfile | PASS |  |
| coverage/wb/sv-vhdl/pop/fifo_core | PASS |  |
| coverage/wb/sv-vhdl/pop/fifo_sync_wb | PASS |  |
| coverage/wb/sv-vhdl/pop_d2/fifo_regfile | PASS |  |
| coverage/wb/sv-vhdl/pop_d2/fifo_core | PASS |  |
| coverage/wb/sv-vhdl/pop_d2/fifo_sync_wb | PASS |  |
| coverage/wb/sv-vhdl/pop_ecc_d17/fifo_regfile | PASS |  |
| coverage/wb/sv-vhdl/pop_ecc_d17/fifo_core | PASS |  |
| coverage/wb/sv-vhdl/pop_ecc_d17/fifo_sync_wb | PASS |  |
| coverage/wb/sv-vhdl/push/fifo_regfile | PASS |  |
| coverage/wb/sv-vhdl/push/fifo_core | PASS |  |
| coverage/wb/sv-vhdl/push/fifo_sync_wb | PASS |  |
| coverage/wb/sv-vhdl/push_ecc_d5/fifo_regfile | PASS |  |
| coverage/wb/sv-vhdl/push_ecc_d5/fifo_core | PASS |  |
| coverage/wb/sv-vhdl/push_ecc_d5/fifo_sync_wb | PASS |  |
| coverage/wb/sv-vhdl/push_fwft/fifo_regfile | PASS |  |
| coverage/wb/sv-vhdl/push_fwft/fifo_core | PASS |  |
| coverage/wb/sv-vhdl/push_fwft/fifo_sync_wb | PASS |  |
| coverage/wb/sv-vhdl/push_fwft_ecc/fifo_regfile | PASS |  |
| coverage/wb/sv-vhdl/push_fwft_ecc/fifo_core | PASS |  |
| coverage/wb/sv-vhdl/push_fwft_ecc/fifo_sync_wb | PASS |  |
| coverage/wb/sv-vhdl/push_sram/fifo_regfile | PASS |  |
| coverage/wb/sv-vhdl/push_sram/fifo_core | PASS |  |
| coverage/wb/sv-vhdl/push_sram/fifo_sync_wb | PASS |  |
| coverage/wb/sv-vhdl/ram_d100/fifo_regfile | PASS |  |
| coverage/wb/sv-vhdl/ram_d100/fifo_core | PASS |  |
| coverage/wb/sv-vhdl/ram_d100/fifo_sync_wb | PASS |  |
| coverage/wb/sv-vhdl/sram_ecc/fifo_regfile | PASS |  |
| coverage/wb/sv-vhdl/sram_ecc/fifo_core | PASS |  |
| coverage/wb/sv-vhdl/sram_ecc/fifo_sync_wb | PASS |  |
| coverage/wb/sv-vhdl/w64/fifo_regfile | PASS |  |
| coverage/wb/sv-vhdl/w64/fifo_core | PASS |  |
| coverage/wb/sv-vhdl/w64/fifo_sync_wb | PASS |  |
| coverage/wb/sv-vhdl/w64_pop_ecc/fifo_regfile | PASS |  |
| coverage/wb/sv-vhdl/w64_pop_ecc/fifo_core | PASS |  |
| coverage/wb/sv-vhdl/w64_pop_ecc/fifo_sync_wb | PASS |  |
| coverage/wb/sv-vhdl/w64_push_ecc/fifo_regfile | PASS |  |
| coverage/wb/sv-vhdl/w64_push_ecc/fifo_core | PASS |  |
| coverage/wb/sv-vhdl/w64_push_ecc/fifo_sync_wb | PASS |  |
| coverage/apb/sv/fifo_regfile | PASS |  |
| coverage/apb/sv/fifo_core | PASS |  |
| coverage/apb/sv/fifo_sync_apb | PASS |  |
| coverage/apb/vhdl/fifo_regfile | PASS |  |
| coverage/apb/vhdl/fifo_core | PASS |  |
| coverage/apb/vhdl/fifo_sync_apb | PASS |  |
| coverage/ahb/sv/fifo_regfile | PASS |  |
| coverage/ahb/sv/fifo_core | PASS |  |
| coverage/ahb/sv/fifo_sync_ahb | PASS |  |
| coverage/ahb/vhdl/fifo_regfile | PASS |  |
| coverage/ahb/vhdl/fifo_core | PASS |  |
| coverage/ahb/vhdl/fifo_sync_ahb | PASS |  |
| coverage/axi4l/sv/fifo_regfile | PASS |  |
| coverage/axi4l/sv/fifo_core | PASS |  |
| coverage/axi4l/sv/fifo_sync_axi4l | PASS |  |
| coverage/axi4l/vhdl/fifo_regfile | PASS |  |
| coverage/axi4l/vhdl/fifo_core | PASS |  |
| coverage/axi4l/vhdl/fifo_sync_axi4l | PASS |  |
| coverage/wb/sv/fifo_regfile | PASS |  |
| coverage/wb/sv/fifo_core | PASS |  |
| coverage/wb/sv/fifo_sync_wb | PASS |  |
| coverage/wb/vhdl/fifo_regfile | PASS |  |
| coverage/wb/vhdl/fifo_core | PASS |  |
| coverage/wb/vhdl/fifo_sync_wb | PASS |  |

### sim-mutants

| Entry | Result | Note |
|---|---|---|
| mutant/apb/freeze_ignored | PASS |  |
| mutant/apb/af_reset | PASS |  |
| mutant/apb/status_strobes_ignored | PASS |  |
| mutant/apb/err_en_ignored | PASS |  |
| mutant/apb/ovf_unf_swapped | PASS |  |
| mutant/apb/ecc_irq_swapped | PASS |  |
| mutant/apb/idle_early | PASS |  |
| mutant/apb/rx_burst_ignored | PASS |  |
| mutant/apb/head_hidden | PASS |  |
| mutant/apb/native_unc_lost | PASS |  |
| mutant/apb/clr_in_test_mode | PASS |  |
| mutant/ahb/freeze_ignored | PASS |  |
| mutant/ahb/af_reset | PASS |  |
| mutant/ahb/status_strobes_ignored | PASS |  |
| mutant/ahb/err_en_ignored | PASS |  |
| mutant/ahb/ovf_unf_swapped | PASS |  |
| mutant/ahb/ecc_irq_swapped | PASS |  |
| mutant/ahb/idle_early | PASS |  |
| mutant/ahb/rx_burst_ignored | PASS |  |
| mutant/ahb/head_hidden | PASS |  |
| mutant/ahb/native_unc_lost | PASS |  |
| mutant/ahb/clr_in_test_mode | PASS |  |
| mutant/axi4l/freeze_ignored | PASS |  |
| mutant/axi4l/af_reset | PASS |  |
| mutant/axi4l/status_strobes_ignored | PASS |  |
| mutant/axi4l/err_en_ignored | PASS |  |
| mutant/axi4l/ovf_unf_swapped | PASS |  |
| mutant/axi4l/ecc_irq_swapped | PASS |  |
| mutant/axi4l/idle_early | PASS |  |
| mutant/axi4l/rx_burst_ignored | PASS |  |
| mutant/axi4l/head_hidden | PASS |  |
| mutant/axi4l/native_unc_lost | PASS |  |
| mutant/axi4l/clr_in_test_mode | PASS |  |
| mutant/wb/freeze_ignored | PASS |  |
| mutant/wb/af_reset | PASS |  |
| mutant/wb/status_strobes_ignored | PASS |  |
| mutant/wb/err_en_ignored | PASS |  |
| mutant/wb/ovf_unf_swapped | PASS |  |
| mutant/wb/ecc_irq_swapped | PASS |  |
| mutant/wb/idle_early | PASS |  |
| mutant/wb/rx_burst_ignored | PASS |  |
| mutant/wb/head_hidden | PASS |  |
| mutant/wb/native_unc_lost | PASS |  |
| mutant/wb/clr_in_test_mode | PASS |  |

### lint

| Entry | Result | Note |
|---|---|---|
| lint/verilator | SKIPPED | fifo_sync_apb/default  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_apb/default  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_apb/default  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_apb/dma  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_apb/dma  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_apb/dma  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_apb/d1  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_apb/d1  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_apb/d1  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_apb/d4_ram_ecc  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_apb/d4_ram_ecc  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_apb/d4_ram_ecc  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_apb/push  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_apb/push  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_apb/push  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_apb/push_fwft  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_apb/push_fwft  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_apb/push_fwft  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_apb/push_fwft_ecc  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_apb/push_fwft_ecc  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_apb/push_fwft_ecc  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_apb/push_ecc_d5  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_apb/push_ecc_d5  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_apb/push_ecc_d5  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_apb/pop  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_apb/pop  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_apb/pop  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_apb/pop_d2  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_apb/pop_d2  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_apb/pop_d2  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_apb/pop_ecc_d17  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_apb/pop_ecc_d17  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_apb/pop_ecc_d17  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_apb/sram_ecc  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_apb/sram_ecc  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_apb/sram_ecc  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_apb/push_sram  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_apb/push_sram  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_apb/push_sram  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_apb/ram_d100  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_apb/ram_d100  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_apb/ram_d100  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/fifo_sync_apb | SKIPPED | (vhdl)  (csun.edu: no GHDL, and SpyGlass has no VHDL-2008 mode) |
| param-check/fifo_sync_apb | PASS |  |
| param-check/fifo_sync_apb | PASS |  |
| param-check/fifo_sync_apb | PASS |  |
| param-check/fifo_sync_apb | PASS |  |
| param-check/fifo_sync_apb | PASS |  |
| param-check/fifo_sync_apb | PASS |  |
| param-check/fifo_sync_apb | PASS |  |
| param-check/fifo_sync_apb | PASS |  |
| param-check/fifo_sync_apb | PASS |  |
| param-check/fifo_sync_apb | PASS |  |
| param-check/fifo_sync_apb | PASS |  |
| param-check/fifo_sync_apb | PASS |  |
| param-check/fifo_sync_apb | PASS |  |
| param-check/fifo_sync_apb | PASS |  |
| param-check/fifo_sync_apb | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_ahb/default  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_ahb/default  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_ahb/default  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_ahb/dma  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_ahb/dma  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_ahb/dma  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_ahb/d1  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_ahb/d1  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_ahb/d1  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_ahb/d4_ram_ecc  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_ahb/d4_ram_ecc  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_ahb/d4_ram_ecc  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_ahb/push  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_ahb/push  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_ahb/push  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_ahb/push_fwft  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_ahb/push_fwft  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_ahb/push_fwft  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_ahb/push_fwft_ecc  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_ahb/push_fwft_ecc  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_ahb/push_fwft_ecc  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_ahb/push_ecc_d5  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_ahb/push_ecc_d5  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_ahb/push_ecc_d5  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_ahb/pop  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_ahb/pop  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_ahb/pop  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_ahb/pop_d2  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_ahb/pop_d2  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_ahb/pop_d2  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_ahb/pop_ecc_d17  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_ahb/pop_ecc_d17  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_ahb/pop_ecc_d17  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_ahb/sram_ecc  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_ahb/sram_ecc  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_ahb/sram_ecc  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_ahb/push_sram  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_ahb/push_sram  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_ahb/push_sram  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_ahb/ram_d100  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_ahb/ram_d100  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_ahb/ram_d100  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_ahb/w64  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_ahb/w64  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_ahb/w64  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_ahb/w64_push_ecc  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_ahb/w64_push_ecc  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_ahb/w64_push_ecc  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_ahb/w64_pop_ecc  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_ahb/w64_pop_ecc  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_ahb/w64_pop_ecc  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/fifo_sync_ahb | SKIPPED | (vhdl)  (csun.edu: no GHDL, and SpyGlass has no VHDL-2008 mode) |
| param-check/fifo_sync_ahb | PASS |  |
| param-check/fifo_sync_ahb | PASS |  |
| param-check/fifo_sync_ahb | PASS |  |
| param-check/fifo_sync_ahb | PASS |  |
| param-check/fifo_sync_ahb | PASS |  |
| param-check/fifo_sync_ahb | PASS |  |
| param-check/fifo_sync_ahb | PASS |  |
| param-check/fifo_sync_ahb | PASS |  |
| param-check/fifo_sync_ahb | PASS |  |
| param-check/fifo_sync_ahb | PASS |  |
| param-check/fifo_sync_ahb | PASS |  |
| param-check/fifo_sync_ahb | PASS |  |
| param-check/fifo_sync_ahb | PASS |  |
| param-check/fifo_sync_ahb | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_axi4l/default  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_axi4l/default  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_axi4l/default  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_axi4l/dma  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_axi4l/dma  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_axi4l/dma  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_axi4l/d1  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_axi4l/d1  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_axi4l/d1  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_axi4l/d4_ram_ecc  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_axi4l/d4_ram_ecc  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_axi4l/d4_ram_ecc  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_axi4l/push  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_axi4l/push  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_axi4l/push  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_axi4l/push_fwft  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_axi4l/push_fwft  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_axi4l/push_fwft  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_axi4l/push_fwft_ecc  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_axi4l/push_fwft_ecc  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_axi4l/push_fwft_ecc  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_axi4l/push_ecc_d5  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_axi4l/push_ecc_d5  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_axi4l/push_ecc_d5  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_axi4l/pop  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_axi4l/pop  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_axi4l/pop  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_axi4l/pop_d2  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_axi4l/pop_d2  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_axi4l/pop_d2  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_axi4l/pop_ecc_d17  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_axi4l/pop_ecc_d17  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_axi4l/pop_ecc_d17  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_axi4l/sram_ecc  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_axi4l/sram_ecc  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_axi4l/sram_ecc  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_axi4l/push_sram  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_axi4l/push_sram  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_axi4l/push_sram  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_axi4l/ram_d100  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_axi4l/ram_d100  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_axi4l/ram_d100  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_axi4l/w64  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_axi4l/w64  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_axi4l/w64  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_axi4l/w64_push_ecc  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_axi4l/w64_push_ecc  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_axi4l/w64_push_ecc  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_axi4l/w64_pop_ecc  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_axi4l/w64_pop_ecc  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_axi4l/w64_pop_ecc  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/fifo_sync_axi4l | SKIPPED | (vhdl)  (csun.edu: no GHDL, and SpyGlass has no VHDL-2008 mode) |
| param-check/fifo_sync_axi4l | PASS |  |
| param-check/fifo_sync_axi4l | PASS |  |
| param-check/fifo_sync_axi4l | PASS |  |
| param-check/fifo_sync_axi4l | PASS |  |
| param-check/fifo_sync_axi4l | PASS |  |
| param-check/fifo_sync_axi4l | PASS |  |
| param-check/fifo_sync_axi4l | PASS |  |
| param-check/fifo_sync_axi4l | PASS |  |
| param-check/fifo_sync_axi4l | PASS |  |
| param-check/fifo_sync_axi4l | PASS |  |
| param-check/fifo_sync_axi4l | PASS |  |
| param-check/fifo_sync_axi4l | PASS |  |
| param-check/fifo_sync_axi4l | PASS |  |
| param-check/fifo_sync_axi4l | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_wb/default  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_wb/default  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_wb/default  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_wb/dma  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_wb/dma  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_wb/dma  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_wb/d1  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_wb/d1  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_wb/d1  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_wb/d4_ram_ecc  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_wb/d4_ram_ecc  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_wb/d4_ram_ecc  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_wb/push  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_wb/push  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_wb/push  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_wb/push_fwft  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_wb/push_fwft  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_wb/push_fwft  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_wb/push_fwft_ecc  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_wb/push_fwft_ecc  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_wb/push_fwft_ecc  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_wb/push_ecc_d5  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_wb/push_ecc_d5  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_wb/push_ecc_d5  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_wb/pop  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_wb/pop  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_wb/pop  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_wb/pop_d2  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_wb/pop_d2  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_wb/pop_d2  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_wb/pop_ecc_d17  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_wb/pop_ecc_d17  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_wb/pop_ecc_d17  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_wb/sram_ecc  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_wb/sram_ecc  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_wb/sram_ecc  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_wb/push_sram  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_wb/push_sram  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_wb/push_sram  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_wb/ram_d100  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_wb/ram_d100  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_wb/ram_d100  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_wb/w64  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_wb/w64  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_wb/w64  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_wb/w64_push_ecc  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_wb/w64_push_ecc  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_wb/w64_push_ecc  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/verilator | SKIPPED | fifo_sync_wb/w64_pop_ecc  (not in PATH) |
| lint/ghdl | SKIPPED | fifo_sync_wb/w64_pop_ecc  (not in PATH) |
| synth/yosys | SKIPPED | fifo_sync_wb/w64_pop_ecc  (not in PATH) |
| lint/spyglass | PASS |  |
| lint/fifo_sync_wb | SKIPPED | (vhdl)  (csun.edu: no GHDL, and SpyGlass has no VHDL-2008 mode) |
| param-check/fifo_sync_wb | PASS |  |
| param-check/fifo_sync_wb | PASS |  |
| param-check/fifo_sync_wb | PASS |  |
| param-check/fifo_sync_wb | PASS |  |
| param-check/fifo_sync_wb | PASS |  |
| param-check/fifo_sync_wb | PASS |  |
| param-check/fifo_sync_wb | PASS |  |
| param-check/fifo_sync_wb | PASS |  |
| param-check/fifo_sync_wb | PASS |  |
| param-check/fifo_sync_wb | PASS |  |
| param-check/fifo_sync_wb | PASS |  |
| param-check/fifo_sync_wb | PASS |  |
| param-check/fifo_sync_wb | PASS |  |
| param-check/fifo_sync_wb | PASS |  |
| dft/ports | PASS |  |
| dft/ports | PASS |  |
| dft/ports | PASS |  |
| dft/ports | PASS |  |
| dft/ports | PASS |  |
| dft/ports | PASS |  |
| dft/ports | PASS |  |
| dft/ports | PASS |  |
| dft/ports | PASS |  |
| dft/ports | PASS |  |
| dft/latches | PASS |  |
| dft/port | PASS |  |
| sideband/order | PASS |  |
| sideband/order | PASS |  |
| sideband/order | PASS |  |
| sideband/order | PASS |  |
| sideband/order | PASS |  |
| sideband/order | PASS |  |
| sideband/order | PASS |  |
| sideband/order | PASS |  |
| sideband/clocks | PASS |  |
| sideband/clk_gate | PASS |  |
| params/every | PASS |  |
| params/out-of-range | PASS |  |
| params/ip_meta.py | SKIPPED | --check  (ip_meta.py not written yet; no fifo.ip.yaml) |
| lint/stale | FAIL | ../common/verification/tools/verify_comp.py (2026-12-11 07:36) is newer than the oldest result (2026-12-11 07:26): re-run the step |

### uvm

| Entry | Result | Note |
|---|---|---|
| uvm/vcs/apb/default/sv/fifo_random_test | PASS |  |
| uvm/vcs/apb/default/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/apb/default/sv/fifo_access_test | PASS |  |
| uvm/vcs/apb/default/sv/fifo_reset_test | PASS |  |
| uvm/vcs/apb/default/sv/fifo_dma_test | PASS |  |
| uvm/vcs/apb/default/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/apb/default/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/apb/default/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/apb/default/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/apb/default/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/apb/d1/sv/fifo_random_test | PASS |  |
| uvm/vcs/apb/d1/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/apb/d1/sv/fifo_access_test | PASS |  |
| uvm/vcs/apb/d1/sv/fifo_reset_test | PASS |  |
| uvm/vcs/apb/d1/sv/fifo_dma_test | PASS |  |
| uvm/vcs/apb/d1/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/apb/d1/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/apb/d1/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/apb/d1/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/apb/d1/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/apb/push/sv/fifo_random_test | PASS |  |
| uvm/vcs/apb/push/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/apb/push/sv/fifo_access_test | PASS |  |
| uvm/vcs/apb/push/sv/fifo_reset_test | PASS |  |
| uvm/vcs/apb/push/sv/fifo_dma_test | PASS |  |
| uvm/vcs/apb/push/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/apb/push/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/apb/push/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/apb/push/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/apb/push/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/apb/push_fwft_ecc/sv/fifo_random_test | PASS |  |
| uvm/vcs/apb/push_fwft_ecc/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/apb/push_fwft_ecc/sv/fifo_access_test | PASS |  |
| uvm/vcs/apb/push_fwft_ecc/sv/fifo_reset_test | PASS |  |
| uvm/vcs/apb/push_fwft_ecc/sv/fifo_dma_test | PASS |  |
| uvm/vcs/apb/push_fwft_ecc/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/apb/push_fwft_ecc/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/apb/push_fwft_ecc/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/apb/push_fwft_ecc/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/apb/push_fwft_ecc/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/apb/pop_ecc_d17/sv/fifo_random_test | PASS |  |
| uvm/vcs/apb/pop_ecc_d17/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/apb/pop_ecc_d17/sv/fifo_access_test | PASS |  |
| uvm/vcs/apb/pop_ecc_d17/sv/fifo_reset_test | PASS |  |
| uvm/vcs/apb/pop_ecc_d17/sv/fifo_dma_test | PASS |  |
| uvm/vcs/apb/pop_ecc_d17/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/apb/pop_ecc_d17/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/apb/pop_ecc_d17/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/apb/pop_ecc_d17/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/apb/pop_ecc_d17/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/apb/sram_ecc/sv/fifo_random_test | PASS |  |
| uvm/vcs/apb/sram_ecc/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/apb/sram_ecc/sv/fifo_access_test | PASS |  |
| uvm/vcs/apb/sram_ecc/sv/fifo_reset_test | PASS |  |
| uvm/vcs/apb/sram_ecc/sv/fifo_dma_test | PASS |  |
| uvm/vcs/apb/sram_ecc/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/apb/sram_ecc/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/apb/sram_ecc/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/apb/sram_ecc/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/apb/sram_ecc/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/ahb/default/sv/fifo_random_test | PASS |  |
| uvm/vcs/ahb/default/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/ahb/default/sv/fifo_access_test | PASS |  |
| uvm/vcs/ahb/default/sv/fifo_reset_test | PASS |  |
| uvm/vcs/ahb/default/sv/fifo_dma_test | PASS |  |
| uvm/vcs/ahb/default/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/ahb/default/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/ahb/default/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/ahb/default/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/ahb/default/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/ahb/d1/sv/fifo_random_test | PASS |  |
| uvm/vcs/ahb/d1/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/ahb/d1/sv/fifo_access_test | PASS |  |
| uvm/vcs/ahb/d1/sv/fifo_reset_test | PASS |  |
| uvm/vcs/ahb/d1/sv/fifo_dma_test | PASS |  |
| uvm/vcs/ahb/d1/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/ahb/d1/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/ahb/d1/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/ahb/d1/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/ahb/d1/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/ahb/push/sv/fifo_random_test | PASS |  |
| uvm/vcs/ahb/push/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/ahb/push/sv/fifo_access_test | PASS |  |
| uvm/vcs/ahb/push/sv/fifo_reset_test | PASS |  |
| uvm/vcs/ahb/push/sv/fifo_dma_test | PASS |  |
| uvm/vcs/ahb/push/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/ahb/push/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/ahb/push/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/ahb/push/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/ahb/push/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/ahb/push_fwft_ecc/sv/fifo_random_test | PASS |  |
| uvm/vcs/ahb/push_fwft_ecc/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/ahb/push_fwft_ecc/sv/fifo_access_test | PASS |  |
| uvm/vcs/ahb/push_fwft_ecc/sv/fifo_reset_test | PASS |  |
| uvm/vcs/ahb/push_fwft_ecc/sv/fifo_dma_test | PASS |  |
| uvm/vcs/ahb/push_fwft_ecc/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/ahb/push_fwft_ecc/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/ahb/push_fwft_ecc/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/ahb/push_fwft_ecc/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/ahb/push_fwft_ecc/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/ahb/pop_ecc_d17/sv/fifo_random_test | PASS |  |
| uvm/vcs/ahb/pop_ecc_d17/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/ahb/pop_ecc_d17/sv/fifo_access_test | PASS |  |
| uvm/vcs/ahb/pop_ecc_d17/sv/fifo_reset_test | PASS |  |
| uvm/vcs/ahb/pop_ecc_d17/sv/fifo_dma_test | PASS |  |
| uvm/vcs/ahb/pop_ecc_d17/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/ahb/pop_ecc_d17/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/ahb/pop_ecc_d17/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/ahb/pop_ecc_d17/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/ahb/pop_ecc_d17/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/ahb/sram_ecc/sv/fifo_random_test | PASS |  |
| uvm/vcs/ahb/sram_ecc/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/ahb/sram_ecc/sv/fifo_access_test | PASS |  |
| uvm/vcs/ahb/sram_ecc/sv/fifo_reset_test | PASS |  |
| uvm/vcs/ahb/sram_ecc/sv/fifo_dma_test | PASS |  |
| uvm/vcs/ahb/sram_ecc/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/ahb/sram_ecc/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/ahb/sram_ecc/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/ahb/sram_ecc/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/ahb/sram_ecc/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/ahb/w64_pop_ecc/sv/fifo_random_test | PASS |  |
| uvm/vcs/ahb/w64_pop_ecc/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/ahb/w64_pop_ecc/sv/fifo_access_test | PASS |  |
| uvm/vcs/ahb/w64_pop_ecc/sv/fifo_reset_test | PASS |  |
| uvm/vcs/ahb/w64_pop_ecc/sv/fifo_dma_test | PASS |  |
| uvm/vcs/ahb/w64_pop_ecc/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/ahb/w64_pop_ecc/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/ahb/w64_pop_ecc/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/ahb/w64_pop_ecc/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/ahb/w64_pop_ecc/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/axi4l/default/sv/fifo_random_test | PASS |  |
| uvm/vcs/axi4l/default/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/axi4l/default/sv/fifo_access_test | PASS |  |
| uvm/vcs/axi4l/default/sv/fifo_reset_test | PASS |  |
| uvm/vcs/axi4l/default/sv/fifo_dma_test | PASS |  |
| uvm/vcs/axi4l/default/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/axi4l/default/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/axi4l/default/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/axi4l/default/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/axi4l/default/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/axi4l/d1/sv/fifo_random_test | PASS |  |
| uvm/vcs/axi4l/d1/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/axi4l/d1/sv/fifo_access_test | PASS |  |
| uvm/vcs/axi4l/d1/sv/fifo_reset_test | PASS |  |
| uvm/vcs/axi4l/d1/sv/fifo_dma_test | PASS |  |
| uvm/vcs/axi4l/d1/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/axi4l/d1/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/axi4l/d1/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/axi4l/d1/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/axi4l/d1/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/axi4l/push/sv/fifo_random_test | PASS |  |
| uvm/vcs/axi4l/push/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/axi4l/push/sv/fifo_access_test | PASS |  |
| uvm/vcs/axi4l/push/sv/fifo_reset_test | PASS |  |
| uvm/vcs/axi4l/push/sv/fifo_dma_test | PASS |  |
| uvm/vcs/axi4l/push/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/axi4l/push/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/axi4l/push/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/axi4l/push/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/axi4l/push/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/axi4l/push_fwft_ecc/sv/fifo_random_test | PASS |  |
| uvm/vcs/axi4l/push_fwft_ecc/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/axi4l/push_fwft_ecc/sv/fifo_access_test | PASS |  |
| uvm/vcs/axi4l/push_fwft_ecc/sv/fifo_reset_test | PASS |  |
| uvm/vcs/axi4l/push_fwft_ecc/sv/fifo_dma_test | PASS |  |
| uvm/vcs/axi4l/push_fwft_ecc/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/axi4l/push_fwft_ecc/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/axi4l/push_fwft_ecc/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/axi4l/push_fwft_ecc/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/axi4l/push_fwft_ecc/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/axi4l/pop_ecc_d17/sv/fifo_random_test | PASS |  |
| uvm/vcs/axi4l/pop_ecc_d17/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/axi4l/pop_ecc_d17/sv/fifo_access_test | PASS |  |
| uvm/vcs/axi4l/pop_ecc_d17/sv/fifo_reset_test | PASS |  |
| uvm/vcs/axi4l/pop_ecc_d17/sv/fifo_dma_test | PASS |  |
| uvm/vcs/axi4l/pop_ecc_d17/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/axi4l/pop_ecc_d17/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/axi4l/pop_ecc_d17/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/axi4l/pop_ecc_d17/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/axi4l/pop_ecc_d17/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/axi4l/sram_ecc/sv/fifo_random_test | PASS |  |
| uvm/vcs/axi4l/sram_ecc/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/axi4l/sram_ecc/sv/fifo_access_test | PASS |  |
| uvm/vcs/axi4l/sram_ecc/sv/fifo_reset_test | PASS |  |
| uvm/vcs/axi4l/sram_ecc/sv/fifo_dma_test | PASS |  |
| uvm/vcs/axi4l/sram_ecc/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/axi4l/sram_ecc/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/axi4l/sram_ecc/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/axi4l/sram_ecc/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/axi4l/sram_ecc/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/axi4l/w64_pop_ecc/sv/fifo_random_test | PASS |  |
| uvm/vcs/axi4l/w64_pop_ecc/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/axi4l/w64_pop_ecc/sv/fifo_access_test | PASS |  |
| uvm/vcs/axi4l/w64_pop_ecc/sv/fifo_reset_test | PASS |  |
| uvm/vcs/axi4l/w64_pop_ecc/sv/fifo_dma_test | PASS |  |
| uvm/vcs/axi4l/w64_pop_ecc/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/axi4l/w64_pop_ecc/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/axi4l/w64_pop_ecc/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/axi4l/w64_pop_ecc/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/axi4l/w64_pop_ecc/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/wb/default/sv/fifo_random_test | PASS |  |
| uvm/vcs/wb/default/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/wb/default/sv/fifo_access_test | PASS |  |
| uvm/vcs/wb/default/sv/fifo_reset_test | PASS |  |
| uvm/vcs/wb/default/sv/fifo_dma_test | PASS |  |
| uvm/vcs/wb/default/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/wb/default/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/wb/default/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/wb/default/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/wb/default/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/wb/d1/sv/fifo_random_test | PASS |  |
| uvm/vcs/wb/d1/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/wb/d1/sv/fifo_access_test | PASS |  |
| uvm/vcs/wb/d1/sv/fifo_reset_test | PASS |  |
| uvm/vcs/wb/d1/sv/fifo_dma_test | PASS |  |
| uvm/vcs/wb/d1/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/wb/d1/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/wb/d1/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/wb/d1/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/wb/d1/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/wb/push/sv/fifo_random_test | PASS |  |
| uvm/vcs/wb/push/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/wb/push/sv/fifo_access_test | PASS |  |
| uvm/vcs/wb/push/sv/fifo_reset_test | PASS |  |
| uvm/vcs/wb/push/sv/fifo_dma_test | PASS |  |
| uvm/vcs/wb/push/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/wb/push/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/wb/push/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/wb/push/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/wb/push/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/wb/push_fwft_ecc/sv/fifo_random_test | PASS |  |
| uvm/vcs/wb/push_fwft_ecc/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/wb/push_fwft_ecc/sv/fifo_access_test | PASS |  |
| uvm/vcs/wb/push_fwft_ecc/sv/fifo_reset_test | PASS |  |
| uvm/vcs/wb/push_fwft_ecc/sv/fifo_dma_test | PASS |  |
| uvm/vcs/wb/push_fwft_ecc/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/wb/push_fwft_ecc/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/wb/push_fwft_ecc/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/wb/push_fwft_ecc/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/wb/push_fwft_ecc/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/wb/pop_ecc_d17/sv/fifo_random_test | PASS |  |
| uvm/vcs/wb/pop_ecc_d17/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/wb/pop_ecc_d17/sv/fifo_access_test | PASS |  |
| uvm/vcs/wb/pop_ecc_d17/sv/fifo_reset_test | PASS |  |
| uvm/vcs/wb/pop_ecc_d17/sv/fifo_dma_test | PASS |  |
| uvm/vcs/wb/pop_ecc_d17/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/wb/pop_ecc_d17/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/wb/pop_ecc_d17/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/wb/pop_ecc_d17/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/wb/pop_ecc_d17/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/wb/sram_ecc/sv/fifo_random_test | PASS |  |
| uvm/vcs/wb/sram_ecc/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/wb/sram_ecc/sv/fifo_access_test | PASS |  |
| uvm/vcs/wb/sram_ecc/sv/fifo_reset_test | PASS |  |
| uvm/vcs/wb/sram_ecc/sv/fifo_dma_test | PASS |  |
| uvm/vcs/wb/sram_ecc/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/wb/sram_ecc/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/wb/sram_ecc/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/wb/sram_ecc/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/wb/sram_ecc/vhdl/fifo_dma_test | PASS |  |
| uvm/vcs/wb/w64_pop_ecc/sv/fifo_random_test | PASS |  |
| uvm/vcs/wb/w64_pop_ecc/sv/fifo_fill_drain_test | PASS |  |
| uvm/vcs/wb/w64_pop_ecc/sv/fifo_access_test | PASS |  |
| uvm/vcs/wb/w64_pop_ecc/sv/fifo_reset_test | PASS |  |
| uvm/vcs/wb/w64_pop_ecc/sv/fifo_dma_test | PASS |  |
| uvm/vcs/wb/w64_pop_ecc/vhdl/fifo_random_test | PASS |  |
| uvm/vcs/wb/w64_pop_ecc/vhdl/fifo_fill_drain_test | PASS |  |
| uvm/vcs/wb/w64_pop_ecc/vhdl/fifo_access_test | PASS |  |
| uvm/vcs/wb/w64_pop_ecc/vhdl/fifo_reset_test | PASS |  |
| uvm/vcs/wb/w64_pop_ecc/vhdl/fifo_dma_test | PASS |  |

### uvm-mutants

| Entry | Result | Note |
|---|---|---|
| uvm-mutant/vcs/apb/freeze_ignored | PASS |  |
| uvm-mutant/vcs/apb/af_reset | PASS |  |
| uvm-mutant/vcs/apb/status_strobes_ignored | PASS |  |
| uvm-mutant/vcs/apb/err_en_ignored | PASS |  |
| uvm-mutant/vcs/apb/ovf_unf_swapped | PASS |  |
| uvm-mutant/vcs/apb/ecc_irq_swapped | PASS |  |
| uvm-mutant/vcs/apb/idle_early | PASS |  |
| uvm-mutant/vcs/apb/rx_burst_ignored | PASS |  |
| uvm-mutant/vcs/apb/head_hidden | PASS |  |
| uvm-mutant/vcs/apb/native_unc_lost | PASS |  |
| uvm-mutant/vcs/ahb/freeze_ignored | PASS |  |
| uvm-mutant/vcs/ahb/af_reset | PASS |  |
| uvm-mutant/vcs/ahb/status_strobes_ignored | PASS |  |
| uvm-mutant/vcs/ahb/err_en_ignored | PASS |  |
| uvm-mutant/vcs/ahb/ovf_unf_swapped | PASS |  |
| uvm-mutant/vcs/ahb/ecc_irq_swapped | PASS |  |
| uvm-mutant/vcs/ahb/idle_early | PASS |  |
| uvm-mutant/vcs/ahb/rx_burst_ignored | PASS |  |
| uvm-mutant/vcs/ahb/head_hidden | PASS |  |
| uvm-mutant/vcs/ahb/native_unc_lost | PASS |  |
| uvm-mutant/vcs/axi4l/freeze_ignored | PASS |  |
| uvm-mutant/vcs/axi4l/af_reset | PASS |  |
| uvm-mutant/vcs/axi4l/status_strobes_ignored | PASS |  |
| uvm-mutant/vcs/axi4l/err_en_ignored | PASS |  |
| uvm-mutant/vcs/axi4l/ovf_unf_swapped | PASS |  |
| uvm-mutant/vcs/axi4l/ecc_irq_swapped | PASS |  |
| uvm-mutant/vcs/axi4l/idle_early | PASS |  |
| uvm-mutant/vcs/axi4l/rx_burst_ignored | PASS |  |
| uvm-mutant/vcs/axi4l/head_hidden | PASS |  |
| uvm-mutant/vcs/axi4l/native_unc_lost | PASS |  |
| uvm-mutant/vcs/wb/freeze_ignored | PASS |  |
| uvm-mutant/vcs/wb/af_reset | PASS |  |
| uvm-mutant/vcs/wb/status_strobes_ignored | PASS |  |
| uvm-mutant/vcs/wb/err_en_ignored | PASS |  |
| uvm-mutant/vcs/wb/ovf_unf_swapped | PASS |  |
| uvm-mutant/vcs/wb/ecc_irq_swapped | PASS |  |
| uvm-mutant/vcs/wb/idle_early | PASS |  |
| uvm-mutant/vcs/wb/rx_burst_ignored | PASS |  |
| uvm-mutant/vcs/wb/head_hidden | PASS |  |
| uvm-mutant/vcs/wb/native_unc_lost | PASS |  |

### formal

| Entry | Result | Note |
|---|---|---|
| formal/fifo_sync_apb_both_sv | PASS |  |
| formal/fifo_sync_apb_both_vhdl | PASS |  |
| formal/fifo_sync_apb_d1_sv | PASS |  |
| formal/fifo_sync_apb_d1_vhdl | PASS |  |
| formal/fifo_sync_apb_push_sv | PASS |  |
| formal/fifo_sync_apb_push_vhdl | PASS |  |
| formal/fifo_sync_apb_push_std_sv | PASS |  |
| formal/fifo_sync_apb_push_std_vhdl | PASS |  |
| formal/fifo_sync_apb_pop_sv | PASS |  |
| formal/fifo_sync_apb_pop_vhdl | PASS |  |
| formal/fifo_sync_apb_sram_sv | PASS |  |
| formal/fifo_sync_apb_sram_vhdl | PASS |  |
| formal/fifo_sync_ahb_both_sv | PASS |  |
| formal/fifo_sync_ahb_both_vhdl | PASS |  |
| formal/fifo_sync_ahb_d1_sv | PASS |  |
| formal/fifo_sync_ahb_d1_vhdl | PASS |  |
| formal/fifo_sync_ahb_push_sv | PASS |  |
| formal/fifo_sync_ahb_push_vhdl | PASS |  |
| formal/fifo_sync_ahb_push_std_sv | PASS |  |
| formal/fifo_sync_ahb_push_std_vhdl | PASS |  |
| formal/fifo_sync_ahb_pop_sv | PASS |  |
| formal/fifo_sync_ahb_pop_vhdl | PASS |  |
| formal/fifo_sync_ahb_w64_sv | PASS |  |
| formal/fifo_sync_ahb_w64_vhdl | PASS |  |
| formal/fifo_sync_ahb_sram_sv | PASS |  |
| formal/fifo_sync_ahb_sram_vhdl | PASS |  |
| formal/fifo_sync_axi4l_both_sv | PASS |  |
| formal/fifo_sync_axi4l_both_vhdl | PASS |  |
| formal/fifo_sync_axi4l_d1_sv | PASS |  |
| formal/fifo_sync_axi4l_d1_vhdl | PASS |  |
| formal/fifo_sync_axi4l_push_sv | PASS |  |
| formal/fifo_sync_axi4l_push_vhdl | PASS |  |
| formal/fifo_sync_axi4l_push_std_sv | PASS |  |
| formal/fifo_sync_axi4l_push_std_vhdl | PASS |  |
| formal/fifo_sync_axi4l_pop_sv | PASS |  |
| formal/fifo_sync_axi4l_pop_vhdl | PASS |  |
| formal/fifo_sync_axi4l_w64_sv | PASS |  |
| formal/fifo_sync_axi4l_w64_vhdl | PASS |  |
| formal/fifo_sync_axi4l_sram_sv | PASS |  |
| formal/fifo_sync_axi4l_sram_vhdl | PASS |  |
| formal/fifo_sync_wb_both_sv | PASS |  |
| formal/fifo_sync_wb_both_vhdl | PASS |  |
| formal/fifo_sync_wb_d1_sv | PASS |  |
| formal/fifo_sync_wb_d1_vhdl | PASS |  |
| formal/fifo_sync_wb_push_sv | PASS |  |
| formal/fifo_sync_wb_push_vhdl | PASS |  |
| formal/fifo_sync_wb_push_std_sv | PASS |  |
| formal/fifo_sync_wb_push_std_vhdl | PASS |  |
| formal/fifo_sync_wb_pop_sv | PASS |  |
| formal/fifo_sync_wb_pop_vhdl | PASS |  |
| formal/fifo_sync_wb_w64_sv | PASS |  |
| formal/fifo_sync_wb_w64_vhdl | PASS |  |
| formal/fifo_sync_wb_sram_sv | PASS |  |
| formal/fifo_sync_wb_sram_vhdl | PASS |  |
| formal/stale | FAIL | fifo/verification/tools/sim_fifo.py (2026-12-11 18:51) is newer than the oldest result (2026-12-10 17:56): re-run the step |

### firmware

| Entry | Result | Note |
|---|---|---|
| fw/host/build | PASS |  |
| fw/host/init/ok | PASS |  |
| fw/host/init/handle | PASS |  |
| fw/host/init/soft_reset | PASS |  |
| fw/host/init/flushed | PASS |  |
| fw/host/init/status_cleared | PASS |  |
| fw/host/init/std_ctrl_off | PASS |  |
| fw/host/init/thresh_default | PASS |  |
| fw/host/init/irq_disabled | PASS |  |
| fw/host/init/dma_off | PASS |  |
| fw/host/init/no_reg_error | PASS |  |
| fw/host/init/wrong_type | PASS |  |
| fw/host/init/wrong_type_no_write | PASS |  |
| fw/host/init/wrong_major | PASS |  |
| fw/host/init/options_mismatch | PASS |  |
| fw/host/init/dma_mismatch | PASS |  |
| fw/host/init/no_device | PASS |  |
| fw/host/init/timeout | PASS |  |
| fw/host/init/timeout_polls | PASS |  |
| fw/host/init/busy_waited | PASS |  |
| fw/host/init/null | PASS |  |
| fw/host/data/setup | PASS |  |
| fw/host/data/fill | PASS |  |
| fw/host/data/push_full | PASS |  |
| fw/host/data/push_full_no_write | PASS |  |
| fw/host/data/peek | PASS |  |
| fw/host/data/drain_order | PASS |  |
| fw/host/data/pop_empty | PASS |  |
| fw/host/data/peek_empty | PASS |  |
| fw/host/data/pop_empty_no_read | PASS |  |
| fw/host/data/clean | PASS |  |
| fw/host/data/null | PASS |  |
| fw/host/data/prefetch_lag | PASS |  |
| fw/host/data/prefetch_clean | PASS |  |
| fw/host/buf/write_until_full | PASS |  |
| fw/host/buf/write_level_reads | PASS |  |
| fw/host/buf/write_no_status_per_entry | PASS |  |
| fw/host/buf/read_until_empty | PASS |  |
| fw/host/buf/clean | PASS |  |
| fw/host/buf/write_zero | PASS |  |
| fw/host/buf/null | PASS |  |
| fw/host/buf/write_refill | PASS |  |
| fw/host/buf/refill_clean | PASS |  |
| fw/host/buf/read_prefetch | PASS |  |
| fw/host/buf/read_prefetch_clean | PASS |  |
| fw/host/dir/push_on_pop_side | PASS |  |
| fw/host/dir/write_buf_on_pop_side | PASS |  |
| fw/host/dir/pop_side_pop | PASS |  |
| fw/host/dir/pop_side_clean | PASS |  |
| fw/host/dir/pop_on_push_side | PASS |  |
| fw/host/dir/read_buf_on_push_side | PASS |  |
| fw/host/dir/peek_fwft0 | PASS |  |
| fw/host/dir/push_side_clean | PASS |  |
| fw/host/dir/peek_fwft1 | PASS |  |
| fw/host/width/push32_on_64 | PASS |  |
| fw/host/width/pop32_on_64 | PASS |  |
| fw/host/width/peek32_on_64 | PASS |  |
| fw/host/width/buf_on_64 | PASS |  |
| fw/host/width/push64 | PASS |  |
| fw/host/width/peek64 | PASS |  |
| fw/host/width/pop64 | PASS |  |
| fw/host/width/pop64_empty | PASS |  |
| fw/host/width/clean64 | PASS |  |
| fw/host/width/push64_full | PASS |  |
| fw/host/width/full64_clean | PASS |  |
| fw/host/width/push64_on_32 | PASS |  |
| fw/host/width/pop64_on_32 | PASS |  |
| fw/host/width/peek64_on_32 | PASS |  |
| fw/host/width/clean32 | PASS |  |
| fw/host/ctrl/flag_overflow | PASS |  |
| fw/host/ctrl/clear | PASS |  |
| fw/host/ctrl/clear_one_flag | PASS |  |
| fw/host/ctrl/clear_flags_arg | PASS |  |
| fw/host/thresh/set | PASS |  |
| fw/host/thresh/limits | PASS |  |
| fw/host/thresh/almost_empty | PASS |  |
| fw/host/ecc/inject1 | PASS |  |
| fw/host/ecc/inject2 | PASS |  |
| fw/host/ecc/counts | PASS |  |
| fw/host/ecc/clear_counts | PASS |  |
| fw/host/ecc/bits_arg | PASS |  |
| fw/host/ecc/clear_drops_arm | PASS |  |
| fw/host/ecc/clean | PASS |  |
| fw/host/ecc/noecc | PASS |  |
| fw/host/dbg/err_en_on | PASS |  |
| fw/host/dbg/freeze_on | PASS |  |
| fw/host/dbg/err_en_off | PASS |  |
| fw/host/dbg/no_soft_reset | PASS |  |
| fw/host/dbg/frozen_pop | PASS |  |
| fw/host/reset/soft | PASS |  |
| fw/host/reset/keeps_ctrl | PASS |  |
| fw/host/dbg/reg_error_seen | PASS |  |
| fw/host/dbg/reg_error_cleared | PASS |  |
| fw/host/dbg/version | PASS |  |
| fw/host/dbg/null | PASS |  |
| fw/host/irq/enable | PASS |  |
| fw/host/irq/disable | PASS |  |
| fw/host/irq/enable_arg | PASS |  |
| fw/host/irq/pending_level | PASS |  |
| fw/host/irq/pending_sticky | PASS |  |
| fw/host/irq/overflow | PASS |  |
| fw/host/irq/clear_level_arg | PASS |  |
| fw/host/irq/clear | PASS |  |
| fw/host/irq/raise | PASS |  |
| fw/host/irq/no_irq_set_read | PASS |  |
| fw/host/irq/null | PASS |  |
| fw/host/dma/nodma | PASS |  |
| fw/host/dma/config | PASS |  |
| fw/host/dma/burst_codes | PASS |  |
| fw/host/dma/burst_arg | PASS |  |
| fw/host/dma/wm_arg | PASS |  |
| fw/host/dma/errors_none | PASS |  |
| fw/host/dma/errors | PASS |  |
| fw/host/dma/clean | PASS |  |
| fw/host/dma/tx_on_pop_side | PASS |  |
| fw/host/dma/rx_on_push_side | PASS |  |
| fw/host/dma/null | PASS |  |
| fw/mutant/init_no_type_check | PASS |  |
| fw/mutant/init_no_major_check | PASS |  |
| fw/mutant/init_no_options_check | PASS |  |
| fw/mutant/init_no_params_check | PASS |  |
| fw/mutant/init_keeps_std_ctrl | PASS |  |
| fw/mutant/init_no_soft_reset | PASS |  |
| fw/mutant/init_no_thresh | PASS |  |
| fw/mutant/init_no_irq_off | PASS |  |
| fw/mutant/init_no_dma_off | PASS |  |
| fw/mutant/soft_reset_drops_ctrl | PASS |  |
| fw/mutant/soft_reset_timeout_plus_one | PASS |  |
| fw/mutant/soft_reset_no_wait | PASS |  |
| fw/mutant/push_no_full_check | PASS |  |
| fw/mutant/push64_no_full_check | PASS |  |
| fw/mutant/pop_no_empty_check | PASS |  |
| fw/mutant/pop64_no_empty_check | PASS |  |
| fw/mutant/push_any_side | PASS |  |
| fw/mutant/pop_any_side | PASS |  |
| fw/mutant/data_no_width_check | PASS |  |
| fw/mutant/peek_ignores_fwft | PASS |  |
| fw/mutant/peek_no_width_check | PASS |  |
| fw/mutant/peek_no_empty_check | PASS |  |
| fw/mutant/write_buf_level_per_entry | PASS |  |
| fw/mutant/write_buf_no_refill | PASS |  |
| fw/mutant/write_buf_full_as_ok | PASS |  |
| fw/mutant/read_buf_sized_by_level | PASS |  |
| fw/mutant/thresh_swapped | PASS |  |
| fw/mutant/thresh_no_depth_limit | PASS |  |
| fw/mutant/clear_flags_any_mask | PASS |  |
| fw/mutant/clear_with_inject | PASS |  |
| fw/mutant/irq_enable_overwrites | PASS |  |
| fw/mutant/irq_disable_inverted | PASS |  |
| fw/mutant/irq_pending_ignores_enable | PASS |  |
| fw/mutant/irq_clear_keeps_ovf | PASS |  |
| fw/mutant/irq_clear_level_allowed | PASS |  |
| fw/mutant/ecc_inject_swapped | PASS |  |
| fw/mutant/ecc_inject_bits_3 | PASS |  |
| fw/mutant/ecc_counts_swapped | PASS |  |
| fw/mutant/ecc_clear_corr_only | PASS |  |
| fw/mutant/std_ctrl_clobbers | PASS |  |
| fw/mutant/reg_error_not_cleared | PASS |  |
| fw/mutant/version_major_minor_swapped | PASS |  |
| fw/mutant/dma_burst8_as_4 | PASS |  |
| fw/mutant/dma_no_direction_check | PASS |  |
| fw/mutant/dma_no_wm_limit | PASS |  |
| fw/mutant/dma_no_nodma_check | PASS |  |
| fw/mutant/dma_errors_not_cleared | PASS |  |
| fw/compile/fifo.c | PASS |  |
| fw/compile/fifo_example.c | PASS |  |
| fw/compile/fifo.c_mmio64 | PASS |  |
| fw/cross/arm-cortex-m33/build | SKIPPED | (arm-none-eabi-gcc not on PATH) |
| fw/cross/arm-cortex-m33/header | SKIPPED | (arm-none-eabi-gcc not on PATH) |
| fw/cross/arm-cortex-m33/example | SKIPPED | (arm-none-eabi-gcc not on PATH) |
| fw/cross/riscv32/build | SKIPPED | (riscv-none-elf-gcc not on PATH) |
| fw/cross/riscv32/header | SKIPPED | (riscv-none-elf-gcc not on PATH) |
| fw/cross/riscv32/example | SKIPPED | (riscv-none-elf-gcc not on PATH) |
