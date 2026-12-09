/**
 * @file fifo_model.h
 * @brief Host-test model of the fifo_sync_<proto> register file (never shipped).
 *
 * Behaviour from IP_SPEC_fifo.md "Bus versions" + implementation notes v1.2 and
 * claude_std_regs.sv: DATA push / pop by BUS_SIDE, levels, sticky W1C flags, CLEAR,
 * ECC injection (CLEAR in the same write drops the arm), THRESH, PEEK, CONFIG, ECC_CNT,
 * the standard block (STD_ID / VERSION / PARAMS / CTRL incl. SOFT_RST / STAT, IRQ
 * sticky + level causes, IRQ_SET write-only, IRQ_OVF, DMA_CTRL / DMA_STAT), register access
 * errors (read-only writes, unmapped offsets, DATA in a direction the bus does not own,
 * narrow DATA access on a 64-bit instance). Time is counted in register accesses:
 * an entry becomes readable (STATUS.EMPTY = 0 for it) head_lag accesses after its push,
 * as the prefetch pipeline makes it in hardware, while LEVEL counts it at once.
 */

#ifndef FIFO_MODEL_H
#define FIFO_MODEL_H

#include <stdint.h>

#define FM_MAX_DEPTH  64u

typedef struct {
    /* build parameters (set before fm_reset) */
    uintptr_t base;
    uint32_t  depth;
    uint32_t  bus_side, fwft, mem_style, ecc_en, data64, has_dma;
    uint32_t  type_code, ver_major, ver_minor, ver_patch;
    uint32_t  opt_override;      /* != 0: STD_ID options read this instead (mismatch tests) */
    uint32_t  head_lag;          /* accesses until a pushed entry is readable */
    uint32_t  busy_reads;        /* STD_STAT reads with SOFT_RST_BUSY = 1 after SOFT_RST */
    int       busy_stuck;        /* SOFT_RST_BUSY never drops */
    int       freeze_pin;        /* dbg_freeze_i */
    uint32_t  native_pop_on_level;  /* native pops performed on each LEVEL read (once armed) */

    /* state */
    uint64_t  mem[FM_MAX_DEPTH];
    uint32_t  tag[FM_MAX_DEPTH];     /* 0 clean, 1 / 2 injected bits */
    uint64_t  ready[FM_MAX_DEPTH];   /* access number from which the entry is readable */
    uint32_t  rp, count;
    uint32_t  inj_arm;               /* 0, 1, 2 */
    uint32_t  status_stk;            /* STATUS [11:8] */
    uint32_t  thresh, irq_en, irq_stk, irq_ovf, std_ctrl, std_stat, dma_ctrl, dma_stat;
    uint32_t  ecc_corr, ecc_unc;
    uint32_t  busy_left;

    /* observation */
    uint64_t  now;                   /* access counter */
    uint32_t  n_rd[0x400], n_wr[0x400];   /* per word offset */
    uint32_t  reg_errs, stray, width_errs;
    uint32_t  overflows, underflows;  /* refused bus accesses */
    uint32_t  soft_resets, ctrl_multi; /* CTRL writes with more than one bit set */
    uint32_t  n_access;
} fifo_model_t;

extern fifo_model_t fm;

/** Default configuration: 32-bit, BUS_SIDE 0, DEPTH 8, no ECC / DMA, lag 0. */
void fm_defaults(void);
/** Power-on reset of the state and the counters (keeps the build parameters). */
void fm_reset(void);
/** Native side (BUS_SIDE 2 pushes / 1 pops). Return 1 when accepted. */
int fm_native_push(uint64_t v);
int fm_native_pop(uint64_t *v);
/** Hardware events for tests. */
void fm_dma_ack_err(uint32_t bits);

uint32_t fifo_model_rd32(uintptr_t addr);
void     fifo_model_wr32(uintptr_t addr, uint32_t val);
uint64_t fifo_model_rd64(uintptr_t addr);
void     fifo_model_wr64(uintptr_t addr, uint64_t val);

#endif /* FIFO_MODEL_H */
