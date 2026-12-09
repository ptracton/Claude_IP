/**
 * @file fifo.c
 * @brief fifo_sync_<proto> device driver: C99 bare-metal implementation.
 *
 * Register offsets and fields come from fifo_regs.h (generated from fifo.rdl); every access
 * goes through fifo_access.h (platform.h MMIO macros on targets, a register model in the
 * host unit tests). No OS, RTOS or dynamic allocation.
 */

#include "fifo.h"
#include "fifo_access.h"

/* STD_ID [15:0] instance options of fifo_sync (IP_SPEC_fifo.md, implementation notes v1.2):
 * [1:0] BUS_SIDE, [2] FWFT, [4:3] MEM_STYLE, [5] ECC_EN, [6] DATA_W = 64, [7] HAS_DMA. */
#define OPT_BUS_SIDE(o)   ((o) & 0x3u)
#define OPT_FWFT(o)       (((o) >> 2) & 0x1u)
#define OPT_MEM_STYLE(o)  (((o) >> 3) & 0x3u)
#define OPT_ECC_EN(o)     (((o) >> 5) & 0x1u)
#define OPT_DATA64(o)     (((o) >> 6) & 0x1u)
#define OPT_HAS_DMA(o)    (((o) >> 7) & 0x1u)

#define FIFO_THRESH_MAX   (0xFFFFu)  /* THRESH fields are 16 bits */
#define FIFO_WM_MAX       (0xFFFu)   /* DMA_CTRL watermarks are 12 bits */

/** Absolute address of a register. */
#define REG(base, off)    ((uintptr_t)(base) + (uintptr_t)(off))

/* =========================================================================
 * Internal helpers
 * ========================================================================= */

static uint32_t rd(const fifo_dev_t *dev, uint32_t off)
{
    return FIFO_RD32(REG(dev->base, off));
}

static void wr(const fifo_dev_t *dev, uint32_t off, uint32_t val)
{
    FIFO_WR32(REG(dev->base, off), val);
}

static int bus_pushes(const fifo_dev_t *dev)
{
    return dev->bus_side != FIFO_SIDE_POP;
}

static int bus_pops(const fifo_dev_t *dev)
{
    return dev->bus_side != FIFO_SIDE_PUSH;
}

/* Common checks of a DATA push / pop: handle, direction, width. */
static int data_check(const fifo_dev_t *dev, int push, int wide)
{
    if (dev == 0) {
        return FIFO_ERR_ARG;
    }
    if (push ? !bus_pushes(dev) : !bus_pops(dev)) {
        return FIFO_ERR_DIR;
    }
    if ((dev->data64 != 0u) != (wide != 0)) {
        return FIFO_ERR_WIDTH;
    }
    return FIFO_OK;
}

static int peek_check(const fifo_dev_t *dev, int wide)
{
    if (dev == 0) {
        return FIFO_ERR_ARG;
    }
    if ((dev->bus_side == FIFO_SIDE_PUSH) && (dev->fwft == 0u)) {
        return FIFO_ERR_UNSUPPORTED;   /* standard-read core: no visible head */
    }
    if ((dev->data64 != 0u) != (wide != 0)) {
        return FIFO_ERR_WIDTH;
    }
    if ((rd(dev, FIFO_STATUS_OFFSET) & FIFO_STATUS_EMPTY_MASK) != 0u) {
        return FIFO_ERR_EMPTY;
    }
    return FIFO_OK;
}

static int is_full(const fifo_dev_t *dev)
{
    return (rd(dev, FIFO_STATUS_OFFSET) & FIFO_STATUS_FULL_MASK) != 0u;
}

static int is_empty(const fifo_dev_t *dev)
{
    return (rd(dev, FIFO_STATUS_OFFSET) & FIFO_STATUS_EMPTY_MASK) != 0u;
}

/* =========================================================================
 * Raw register access
 * ========================================================================= */

void fifo_write_reg(uintptr_t base, uint32_t offset, uint32_t value)
{
    FIFO_WR32(REG(base, offset), value);
}

uint32_t fifo_read_reg(uintptr_t base, uint32_t offset)
{
    return FIFO_RD32(REG(base, offset));
}

/* =========================================================================
 * Initialisation and reset
 * ========================================================================= */

int fifo_init(fifo_dev_t *dev, uintptr_t base)
{
    uint32_t id;
    uint32_t opt;
    uint32_t cfg;
    int rc;

    if (dev == 0) {
        return FIFO_ERR_ARG;
    }
    dev->base = base;
    dev->timeout = FIFO_DEFAULT_TIMEOUT;

    /* Identify before writing anything: a wrong base must not be disturbed. */
    id = rd(dev, FIFO_STD_ID_OFFSET);
    if (FIFO_STD_ID_TYPE_GET(id) != FIFO_TYPE_CODE) {
        return FIFO_ERR_ID;
    }
    if (FIFO_STD_VERSION_MAJOR_GET(rd(dev, FIFO_STD_VERSION_OFFSET)) != FIFO_VERSION_MAJOR) {
        return FIFO_ERR_ID;
    }
    opt = FIFO_STD_ID_OPTIONS_GET(id);
    cfg = rd(dev, FIFO_CONFIG_OFFSET);
    dev->depth     = FIFO_CONFIG_DEPTH_GET(cfg);
    dev->bus_side  = (uint8_t)FIFO_CONFIG_BUS_SIDE_GET(cfg);
    dev->fwft      = (uint8_t)FIFO_CONFIG_FWFT_GET(cfg);
    dev->mem_style = (uint8_t)FIFO_CONFIG_MEM_STYLE_GET(cfg);
    dev->ecc_en    = (uint8_t)FIFO_CONFIG_ECC_EN_GET(cfg);
    dev->data64    = (uint8_t)OPT_DATA64(opt);
    dev->has_dma   = (uint8_t)OPT_HAS_DMA(opt);
    if ((dev->depth == 0u) || (dev->bus_side > FIFO_SIDE_POP) ||
        (OPT_BUS_SIDE(opt) != dev->bus_side) || (OPT_FWFT(opt) != dev->fwft) ||
        (OPT_MEM_STYLE(opt) != dev->mem_style) || (OPT_ECC_EN(opt) != dev->ecc_en) ||
        (FIFO_STD_PARAMS_HAS_DMA_GET(rd(dev, FIFO_STD_PARAMS_OFFSET)) != dev->has_dma)) {
        return FIFO_ERR_ID;
    }

    wr(dev, FIFO_STD_CTRL_OFFSET, 0u);
    rc = fifo_soft_reset(dev);
    if (rc != FIFO_OK) {
        return rc;
    }
    wr(dev, FIFO_THRESH_OFFSET, FIFO_THRESH_AF_THRESH_SET(0u, dev->depth));
    wr(dev, FIFO_IRQ_ENABLE_OFFSET, 0u);
    if (dev->has_dma != 0u) {
        wr(dev, FIFO_DMA_CTRL_OFFSET, 0u);
    }
    return FIFO_OK;
}

int fifo_soft_reset(const fifo_dev_t *dev)
{
    uint32_t ctrl;
    uint32_t n;

    if (dev == 0) {
        return FIFO_ERR_ARG;
    }
    ctrl = rd(dev, FIFO_STD_CTRL_OFFSET) & ~FIFO_STD_CTRL_SOFT_RST_MASK;
    wr(dev, FIFO_STD_CTRL_OFFSET, ctrl | FIFO_STD_CTRL_SOFT_RST_MASK);
    for (n = 0u; n < dev->timeout; n++) {
        if ((rd(dev, FIFO_STD_STAT_OFFSET) & FIFO_STD_STAT_SOFT_RST_BUSY_MASK) == 0u) {
            return FIFO_OK;
        }
    }
    return FIFO_ERR_TIMEOUT;
}

int fifo_clear(const fifo_dev_t *dev)
{
    if (dev == 0) {
        return FIFO_ERR_ARG;
    }
    /* CLEAR alone: CLEAR together with ECC_INJ* would drop the injection arm. */
    wr(dev, FIFO_CTRL_OFFSET, FIFO_CTRL_CLEAR_MASK);
    return FIFO_OK;
}

int fifo_get_version(const fifo_dev_t *dev, uint32_t *major, uint32_t *minor,
                     uint32_t *patch)
{
    uint32_t v;

    if (dev == 0) {
        return FIFO_ERR_ARG;
    }
    v = rd(dev, FIFO_STD_VERSION_OFFSET);
    if (major != 0) {
        *major = FIFO_STD_VERSION_MAJOR_GET(v);
    }
    if (minor != 0) {
        *minor = FIFO_STD_VERSION_MINOR_GET(v);
    }
    if (patch != 0) {
        *patch = FIFO_STD_VERSION_PATCH_GET(v);
    }
    return FIFO_OK;
}

/* =========================================================================
 * Data
 * ========================================================================= */

int fifo_push(const fifo_dev_t *dev, uint32_t value)
{
    int rc = data_check(dev, 1, 0);

    if (rc != FIFO_OK) {
        return rc;
    }
    if (is_full(dev)) {
        return FIFO_ERR_FULL;
    }
    wr(dev, FIFO_DATA_OFFSET, value);
    return FIFO_OK;
}

int fifo_pop(const fifo_dev_t *dev, uint32_t *value)
{
    int rc = data_check(dev, 0, 0);

    if (rc != FIFO_OK) {
        return rc;
    }
    if (value == 0) {
        return FIFO_ERR_ARG;
    }
    if (is_empty(dev)) {
        return FIFO_ERR_EMPTY;
    }
    *value = rd(dev, FIFO_DATA_OFFSET);
    return FIFO_OK;
}

int fifo_peek(const fifo_dev_t *dev, uint32_t *value)
{
    int rc;

    if (value == 0) {
        return FIFO_ERR_ARG;
    }
    rc = peek_check(dev, 0);
    if (rc != FIFO_OK) {
        return rc;
    }
    *value = rd(dev, FIFO_PEEK_OFFSET);
    return FIFO_OK;
}

int fifo_push64(const fifo_dev_t *dev, uint64_t value)
{
#if FIFO_HAS_MMIO64
    int rc = data_check(dev, 1, 1);

    if (rc != FIFO_OK) {
        return rc;
    }
    if (is_full(dev)) {
        return FIFO_ERR_FULL;
    }
    FIFO_WR64(REG(dev->base, FIFO_DATA_OFFSET), value);
    return FIFO_OK;
#else
    (void)dev;
    (void)value;
    return FIFO_ERR_UNSUPPORTED;
#endif
}

int fifo_pop64(const fifo_dev_t *dev, uint64_t *value)
{
#if FIFO_HAS_MMIO64
    int rc = data_check(dev, 0, 1);

    if (rc != FIFO_OK) {
        return rc;
    }
    if (value == 0) {
        return FIFO_ERR_ARG;
    }
    if (is_empty(dev)) {
        return FIFO_ERR_EMPTY;
    }
    *value = FIFO_RD64(REG(dev->base, FIFO_DATA_OFFSET));
    return FIFO_OK;
#else
    (void)dev;
    (void)value;
    return FIFO_ERR_UNSUPPORTED;
#endif
}

int fifo_peek64(const fifo_dev_t *dev, uint64_t *value)
{
#if FIFO_HAS_MMIO64
    int rc;

    if (value == 0) {
        return FIFO_ERR_ARG;
    }
    rc = peek_check(dev, 1);
    if (rc != FIFO_OK) {
        return rc;
    }
    *value = FIFO_RD64(REG(dev->base, FIFO_PEEK_OFFSET));
    return FIFO_OK;
#else
    (void)dev;
    (void)value;
    return FIFO_ERR_UNSUPPORTED;
#endif
}

int fifo_write_buf(const fifo_dev_t *dev, const uint32_t *buf, uint32_t n, uint32_t *done)
{
    uint32_t i = 0u;
    uint32_t room = 0u;
    uint32_t lvl;
    int rc = data_check(dev, 1, 0);

    if ((rc == FIFO_OK) && (buf == 0) && (n != 0u)) {
        rc = FIFO_ERR_ARG;
    }
    while ((rc == FIFO_OK) && (i < n)) {
        if (room == 0u) {
            lvl = FIFO_LEVEL_LEVEL_GET(rd(dev, FIFO_LEVEL_OFFSET));
            room = (lvl < dev->depth) ? (dev->depth - lvl) : 0u;
            if (room == 0u) {
                rc = FIFO_ERR_FULL;
                break;
            }
        }
        wr(dev, FIFO_DATA_OFFSET, buf[i]);
        i++;
        room--;
    }
    if (done != 0) {
        *done = i;
    }
    return rc;
}

int fifo_read_buf(const fifo_dev_t *dev, uint32_t *buf, uint32_t n, uint32_t *done)
{
    uint32_t i = 0u;
    int rc = data_check(dev, 0, 0);

    if ((rc == FIFO_OK) && (buf == 0) && (n != 0u)) {
        rc = FIFO_ERR_ARG;
    }
    while ((rc == FIFO_OK) && (i < n)) {
        if (is_empty(dev)) {
            rc = FIFO_ERR_EMPTY;
            break;
        }
        buf[i] = rd(dev, FIFO_DATA_OFFSET);
        i++;
    }
    if (done != 0) {
        *done = i;
    }
    return rc;
}

/* =========================================================================
 * Status, thresholds and flags
 * ========================================================================= */

uint32_t fifo_level(const fifo_dev_t *dev)
{
    return (dev == 0) ? 0u : FIFO_LEVEL_LEVEL_GET(rd(dev, FIFO_LEVEL_OFFSET));
}

uint32_t fifo_status(const fifo_dev_t *dev)
{
    return (dev == 0) ? 0u : rd(dev, FIFO_STATUS_OFFSET);
}

int fifo_set_thresholds(const fifo_dev_t *dev, uint32_t ae, uint32_t af)
{
    if ((dev == 0) || (ae > dev->depth) || (af > dev->depth) ||
        (ae > FIFO_THRESH_MAX) || (af > FIFO_THRESH_MAX)) {
        return FIFO_ERR_ARG;
    }
    wr(dev, FIFO_THRESH_OFFSET,
       FIFO_THRESH_AF_THRESH_SET(FIFO_THRESH_AE_THRESH_SET(0u, ae), af));
    return FIFO_OK;
}

uint32_t fifo_get_flags(const fifo_dev_t *dev)
{
    return (dev == 0) ? 0u : (rd(dev, FIFO_STATUS_OFFSET) & FIFO_FLAGS_MASK);
}

int fifo_clear_flags(const fifo_dev_t *dev, uint32_t mask)
{
    if ((dev == 0) || ((mask & ~FIFO_FLAGS_MASK) != 0u)) {
        return FIFO_ERR_ARG;
    }
    wr(dev, FIFO_STATUS_OFFSET, mask);
    return FIFO_OK;
}

/* =========================================================================
 * Interrupts
 * ========================================================================= */

int fifo_irq_enable(const fifo_dev_t *dev, uint32_t mask)
{
    if ((dev == 0) || ((mask & ~FIFO_IRQ_ALL_MASK) != 0u)) {
        return FIFO_ERR_ARG;
    }
    wr(dev, FIFO_IRQ_ENABLE_OFFSET, rd(dev, FIFO_IRQ_ENABLE_OFFSET) | mask);
    return FIFO_OK;
}

int fifo_irq_disable(const fifo_dev_t *dev, uint32_t mask)
{
    if ((dev == 0) || ((mask & ~FIFO_IRQ_ALL_MASK) != 0u)) {
        return FIFO_ERR_ARG;
    }
    wr(dev, FIFO_IRQ_ENABLE_OFFSET, rd(dev, FIFO_IRQ_ENABLE_OFFSET) & ~mask);
    return FIFO_OK;
}

uint32_t fifo_irq_pending(const fifo_dev_t *dev)
{
    if (dev == 0) {
        return 0u;
    }
    return rd(dev, FIFO_IRQ_STATUS_OFFSET) & rd(dev, FIFO_IRQ_ENABLE_OFFSET) &
           FIFO_IRQ_ALL_MASK;
}

int fifo_irq_clear(const fifo_dev_t *dev, uint32_t mask)
{
    if ((dev == 0) || ((mask & ~FIFO_IRQ_STICKY) != 0u)) {
        return FIFO_ERR_ARG;
    }
    wr(dev, FIFO_IRQ_STATUS_OFFSET, mask);
    wr(dev, FIFO_IRQ_OVF_OFFSET, mask);
    return FIFO_OK;
}

int fifo_irq_raise(const fifo_dev_t *dev, uint32_t mask)
{
    if ((dev == 0) || ((mask & ~FIFO_IRQ_STICKY) != 0u)) {
        return FIFO_ERR_ARG;
    }
    wr(dev, FIFO_IRQ_SET_OFFSET, mask);
    return FIFO_OK;
}

uint32_t fifo_irq_overflow(const fifo_dev_t *dev)
{
    return (dev == 0) ? 0u : rd(dev, FIFO_IRQ_OVF_OFFSET);
}

/* =========================================================================
 * ECC
 * ========================================================================= */

int fifo_ecc_inject(const fifo_dev_t *dev, uint32_t bits)
{
    if (dev == 0) {
        return FIFO_ERR_ARG;
    }
    if (dev->ecc_en == 0u) {
        return FIFO_ERR_NOECC;
    }
    if ((bits != 1u) && (bits != 2u)) {
        return FIFO_ERR_ARG;
    }
    wr(dev, FIFO_CTRL_OFFSET, (bits == 1u) ? FIFO_CTRL_ECC_INJ1_MASK : FIFO_CTRL_ECC_INJ2_MASK);
    return FIFO_OK;
}

int fifo_ecc_counts(const fifo_dev_t *dev, uint32_t *corr, uint32_t *uncorr)
{
    uint32_t v;

    if (dev == 0) {
        return FIFO_ERR_ARG;
    }
    if (dev->ecc_en == 0u) {
        return FIFO_ERR_NOECC;
    }
    v = rd(dev, FIFO_ECC_CNT_OFFSET);
    if (corr != 0) {
        *corr = FIFO_ECC_CNT_CORR_GET(v);
    }
    if (uncorr != 0) {
        *uncorr = FIFO_ECC_CNT_UNCORR_GET(v);
    }
    return FIFO_OK;
}

int fifo_ecc_clear_counts(const fifo_dev_t *dev)
{
    if (dev == 0) {
        return FIFO_ERR_ARG;
    }
    if (dev->ecc_en == 0u) {
        return FIFO_ERR_NOECC;
    }
    wr(dev, FIFO_ECC_CNT_OFFSET, FIFO_ECC_CNT_CORR_MASK | FIFO_ECC_CNT_UNCORR_MASK);
    return FIFO_OK;
}

/* =========================================================================
 * Debug and error reporting
 * ========================================================================= */

static int std_ctrl_bit(const fifo_dev_t *dev, uint32_t mask, int on)
{
    uint32_t v;

    if (dev == 0) {
        return FIFO_ERR_ARG;
    }
    /* SOFT_RST reads 0 (self-clearing), so a read-modify-write never re-triggers it. */
    v = rd(dev, FIFO_STD_CTRL_OFFSET) & ~FIFO_STD_CTRL_SOFT_RST_MASK;
    wr(dev, FIFO_STD_CTRL_OFFSET, on ? (v | mask) : (v & ~mask));
    return FIFO_OK;
}

int fifo_set_err_en(const fifo_dev_t *dev, int on)
{
    return std_ctrl_bit(dev, FIFO_STD_CTRL_ERR_EN_MASK, on);
}

int fifo_set_dbg_freeze(const fifo_dev_t *dev, int on)
{
    return std_ctrl_bit(dev, FIFO_STD_CTRL_DBG_FREEZE_EN_MASK, on);
}

int fifo_take_reg_error(const fifo_dev_t *dev)
{
    if (dev == 0) {
        return FIFO_ERR_ARG;
    }
    if ((rd(dev, FIFO_STD_STAT_OFFSET) & FIFO_STD_STAT_REG_ERR_MASK) == 0u) {
        return 0;
    }
    wr(dev, FIFO_STD_STAT_OFFSET, FIFO_STD_STAT_REG_ERR_MASK);
    return 1;
}

/* =========================================================================
 * DMA
 * ========================================================================= */

int fifo_dma_config(const fifo_dev_t *dev, int tx_en, int rx_en, uint32_t burst,
                    uint32_t tx_wm, uint32_t rx_wm)
{
    uint32_t code;
    uint32_t v = 0u;
    uint32_t wm_max;

    if (dev == 0) {
        return FIFO_ERR_ARG;
    }
    if (dev->has_dma == 0u) {
        return FIFO_ERR_NODMA;
    }
    if ((tx_en && !bus_pushes(dev)) || (rx_en && !bus_pops(dev))) {
        return FIFO_ERR_DIR;
    }
    switch (burst) {
    case 1u: code = 0u; break;
    case 2u: code = 1u; break;
    case 4u: code = 2u; break;
    case 8u: code = 3u; break;
    default: return FIFO_ERR_ARG;
    }
    wm_max = (dev->depth < FIFO_WM_MAX) ? dev->depth : FIFO_WM_MAX;
    if ((tx_wm > wm_max) || (rx_wm > wm_max)) {
        return FIFO_ERR_ARG;
    }
    v = FIFO_DMA_CTRL_TX_EN_SET(v, tx_en ? 1u : 0u);
    v = FIFO_DMA_CTRL_RX_EN_SET(v, rx_en ? 1u : 0u);
    v = FIFO_DMA_CTRL_BURST_SET(v, code);
    v = FIFO_DMA_CTRL_TX_WM_SET(v, tx_wm);
    v = FIFO_DMA_CTRL_RX_WM_SET(v, rx_wm);
    wr(dev, FIFO_DMA_CTRL_OFFSET, v);
    return FIFO_OK;
}

int fifo_dma_take_errors(const fifo_dev_t *dev, uint32_t *err)
{
    uint32_t v;

    if ((dev == 0) || (err == 0)) {
        return FIFO_ERR_ARG;
    }
    if (dev->has_dma == 0u) {
        return FIFO_ERR_NODMA;
    }
    v = rd(dev, FIFO_DMA_STAT_OFFSET) &
        (FIFO_DMA_STAT_TX_ACK_ERR_MASK | FIFO_DMA_STAT_RX_ACK_ERR_MASK);
    if (v != 0u) {
        wr(dev, FIFO_DMA_STAT_OFFSET, v);
    }
    *err = v;
    return FIFO_OK;
}
