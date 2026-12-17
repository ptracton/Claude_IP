/**
 * @file sram_sideband.c
 * @brief Register-port driver of the sram IP: power modes, clear, BIST, ECC error
 *        injection, interrupts and events (C99, bare-metal).
 *
 * Side-band retrofit (2026-12-16): the old control pins are registers on the
 * register port (sram_regs.h). pwr_mode_req_i is still a pin, driven through the
 * integrator's hook; its acknowledge is read from PWR_ACK. Every wait polls at most
 * dev->timeout times. No global state, no OS, RTOS, or dynamic-allocation
 * dependencies.
 */

#include "sram.h"
#include "sram_access.h"

/* =========================================================================
 * Internal helpers
 * ========================================================================= */

#define SRAM_MAX_DOMAINS  16u          /**< PWR_ACK holds 2 bits per domain */
#define SRAM_EVT_MASK     0x0000000FUL /**< EVT_EN bits 3:0                 */

static uint32_t reg_rd(const sram_dev_t *dev, uint32_t off)
{
    return SRAM_REG_RD(dev->regs + off);
}

static void reg_wr(const sram_dev_t *dev, uint32_t off, uint32_t v)
{
    SRAM_REG_WR(dev->regs + off, v);
}

static int dev_ok(const sram_dev_t *dev)
{
    return dev != (const sram_dev_t *)0;
}

/** Mode in effect of one domain (PWR_ACK). */
static uint32_t ack_of(const sram_dev_t *dev, uint32_t domain)
{
    return (reg_rd(dev, SRAM_PWR_ACK_OFFSET) >> (2u * domain)) & 3u;
}

/** Poll PWR_ACK until domain shows mode. */
static int wait_ack(const sram_dev_t *dev, uint32_t domain, uint32_t mode)
{
    uint32_t n;

    for (n = 0u; n < dev->timeout; n++) {
        if (ack_of(dev, domain) == mode) {
            return SRAM_OK;
        }
    }
    return SRAM_ERR_TIMEOUT;
}

/**
 * Write a CTRL command and wait for its sticky interrupt cause (cause), which is
 * cleared before (stale) and after (W1C).
 */
static int cmd_and_wait(const sram_dev_t *dev, uint32_t cmd, uint32_t cause)
{
    uint32_t bit = 1u << cause;
    uint32_t n;

    reg_wr(dev, SRAM_IRQ_STATUS_OFFSET, bit);
    reg_wr(dev, SRAM_CTRL_OFFSET, cmd);
    for (n = 0u; n < dev->timeout; n++) {
        if ((reg_rd(dev, SRAM_IRQ_STATUS_OFFSET) & bit) != 0u) {
            reg_wr(dev, SRAM_IRQ_STATUS_OFFSET, bit);
            return SRAM_OK;
        }
    }
    return SRAM_ERR_TIMEOUT;
}

/* =========================================================================
 * Initialisation
 * ========================================================================= */

int sram_init(sram_dev_t *dev, uintptr_t regs, sram_pwr_req_fn set_pwr_req, void *ctx,
              uint32_t num_domains, uint32_t timeout)
{
    if ((dev == (sram_dev_t *)0) || (num_domains == 0u) ||
        (num_domains > SRAM_MAX_DOMAINS) || (timeout == 0u)) {
        return SRAM_ERR_ARG;
    }
    dev->regs        = regs;
    dev->set_pwr_req = set_pwr_req;
    dev->ctx         = ctx;
    dev->num_domains = num_domains;
    dev->timeout     = timeout;
    if ((reg_rd(dev, SRAM_STD_ID_OFFSET) >> 16) != SRAM_TYPE_CODE) {
        return SRAM_ERR_ID;
    }
    return SRAM_OK;
}

/* =========================================================================
 * Power modes
 * ========================================================================= */

int sram_pwr_set_mode(const sram_dev_t *dev, uint32_t domain, uint32_t mode)
{
    if (!dev_ok(dev) || (domain >= dev->num_domains) || (mode > SRAM_PWR_SD)) {
        return SRAM_ERR_ARG;
    }
    if (dev->set_pwr_req == (sram_pwr_req_fn)0) {
        return SRAM_ERR_NOHOOK;
    }
    dev->set_pwr_req(dev->ctx, domain, mode);
    return wait_ack(dev, domain, mode);
}

int sram_pwr_set_mode_all(const sram_dev_t *dev, uint32_t mode)
{
    uint32_t d;

    if (!dev_ok(dev) || (mode > SRAM_PWR_SD)) {
        return SRAM_ERR_ARG;
    }
    if (dev->set_pwr_req == (sram_pwr_req_fn)0) {
        return SRAM_ERR_NOHOOK;
    }
    /* request every domain first, so the transitions run in parallel */
    for (d = 0u; d < dev->num_domains; d++) {
        dev->set_pwr_req(dev->ctx, d, mode);
    }
    for (d = 0u; d < dev->num_domains; d++) {
        int rc = wait_ack(dev, d, mode);

        if (rc != SRAM_OK) {
            return rc;
        }
    }
    return SRAM_OK;
}

int sram_pwr_get_mode(const sram_dev_t *dev, uint32_t domain)
{
    if (!dev_ok(dev) || (domain >= dev->num_domains)) {
        return SRAM_ERR_ARG;
    }
    return (int)ack_of(dev, domain);
}

int sram_pwr_domain_range(const sram_dev_t *dev, uint32_t size, uint32_t domain,
                          uint32_t *offset, uint32_t *len)
{
    uint32_t slice;

    if (!dev_ok(dev) || (offset == (uint32_t *)0) || (len == (uint32_t *)0) ||
        (domain >= dev->num_domains) || (size == 0u) ||
        ((size % dev->num_domains) != 0u)) {
        return SRAM_ERR_ARG;
    }
    slice = size / dev->num_domains;
    if ((slice & 3u) != 0u) {
        return SRAM_ERR_ARG;
    }
    *offset = slice * domain;
    *len    = slice;
    return SRAM_OK;
}

/* =========================================================================
 * Status, clear, BIST
 * ========================================================================= */

int sram_wait_idle(const sram_dev_t *dev)
{
    uint32_t n;

    if (!dev_ok(dev)) {
        return SRAM_ERR_ARG;
    }
    for (n = 0u; n < dev->timeout; n++) {
        if ((reg_rd(dev, SRAM_STATUS_OFFSET) & SRAM_STATUS_BUSY_MASK) == 0u) {
            return SRAM_OK;
        }
    }
    return SRAM_ERR_TIMEOUT;
}

/**
 * Sequence:
 *  1. every domain must be in RUN or LIGHT_SLEEP (the engine skips the
 *     others, which would leave them uncleared);
 *  2. clear CLR_DONE, write CTRL.CLR, wait for CLR_DONE (STATUS.BUSY lags the
 *     command by a cycle or two, so it is not used for the start).
 */
int sram_clear(const sram_dev_t *dev)
{
    uint32_t d;

    if (!dev_ok(dev)) {
        return SRAM_ERR_ARG;
    }
    for (d = 0u; d < dev->num_domains; d++) {
        uint32_t m = ack_of(dev, d);

        if ((m != SRAM_PWR_RUN) && (m != SRAM_PWR_LS)) {
            return SRAM_ERR_STATE;
        }
    }
    return cmd_and_wait(dev, SRAM_CTRL_CLR_MASK, SRAM_IRQ_CLR_DONE);
}

/**
 * Sequence: clear BIST_DONE, write CTRL.BIST_START, wait for BIST_DONE; then
 * STATUS.BIST_FAIL / BIST_FAIL_ADDR hold the result until the next start.
 */
int sram_bist_run(const sram_dev_t *dev, uint32_t *fail_word)
{
    int rc;

    if (!dev_ok(dev)) {
        return SRAM_ERR_ARG;
    }
    rc = cmd_and_wait(dev, SRAM_CTRL_BIST_START_MASK, SRAM_IRQ_BIST_DONE);
    if (rc != SRAM_OK) {
        return rc;
    }
    if ((reg_rd(dev, SRAM_STATUS_OFFSET) & SRAM_STATUS_BIST_FAIL_MASK) != 0u) {
        if (fail_word != (uint32_t *)0) {
            *fail_word = reg_rd(dev, SRAM_BIST_FAIL_ADDR_OFFSET);
        }
        return SRAM_ERR_FAIL;
    }
    return SRAM_OK;
}

/* =========================================================================
 * ECC error injection
 * ========================================================================= */

int sram_ecc_inject(const sram_dev_t *dev, uint32_t bits)
{
    if (!dev_ok(dev) || ((bits != 1u) && (bits != 2u))) {
        return SRAM_ERR_ARG;
    }
    reg_wr(dev, SRAM_CTRL_OFFSET,
           (bits == 1u) ? SRAM_CTRL_ECC_INJ1_MASK : SRAM_CTRL_ECC_INJ2_MASK);
    return SRAM_OK;
}

/* =========================================================================
 * Interrupts and events
 * ========================================================================= */

int sram_irq_enable(const sram_dev_t *dev, uint32_t mask)
{
    if (!dev_ok(dev) || ((mask & ~SRAM_IRQ_STICKY_MASK) != 0u)) {
        return SRAM_ERR_ARG;
    }
    reg_wr(dev, SRAM_IRQ_ENABLE_OFFSET, mask);
    return SRAM_OK;
}

int sram_irq_status(const sram_dev_t *dev)
{
    if (!dev_ok(dev)) {
        return SRAM_ERR_ARG;
    }
    return (int)(reg_rd(dev, SRAM_IRQ_STATUS_OFFSET) & SRAM_IRQ_STICKY_MASK);
}

int sram_irq_clear(const sram_dev_t *dev, uint32_t mask)
{
    if (!dev_ok(dev) || ((mask & ~SRAM_IRQ_STICKY_MASK) != 0u)) {
        return SRAM_ERR_ARG;
    }
    reg_wr(dev, SRAM_IRQ_STATUS_OFFSET, mask);
    return SRAM_OK;
}

int sram_evt_enable(const sram_dev_t *dev, uint32_t mask)
{
    if (!dev_ok(dev) || ((mask & ~SRAM_EVT_MASK) != 0u)) {
        return SRAM_ERR_ARG;
    }
    reg_wr(dev, SRAM_EVT_EN_OFFSET, mask);
    return SRAM_OK;
}
