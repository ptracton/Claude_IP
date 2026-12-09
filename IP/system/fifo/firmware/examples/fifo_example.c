/**
 * @file fifo_example.c
 * @brief Example use of every fifo driver function (bare-metal, illustrative).
 *
 * Assumed system (an EXAMPLE, not part of the IP): two fifo_sync_<proto> instances,
 *   FIFO0 at 0x40010000: BUS_SIDE 0 (the CPU pushes and pops), 32-bit, ECC, HAS_DMA 1;
 *   FIFO1 at 0x40011000: BUS_SIDE 2 (a peripheral pushes on the native port, the CPU pops).
 * The interrupt controller and the dbg_freeze_i source are board-specific and not shown.
 */

#include <stdint.h>
#include "fifo.h"

#define FIFO0_BASE  ((uintptr_t)0x40010000u)   /* example address */
#define FIFO1_BASE  ((uintptr_t)0x40011000u)   /* example address */

static volatile uint32_t g_sink;   /* keeps results observable */

/* What an interrupt handler for FIFO1 would do: drain, then acknowledge sticky causes. */
static void fifo1_irq_handler(const fifo_dev_t *dev)
{
    uint32_t buf[8];
    uint32_t n = 0u;
    uint32_t pending = fifo_irq_pending(dev);

    if ((pending & (1u << FIFO_IRQ_ALMOST_FULL)) != 0u) {
        (void)fifo_read_buf(dev, buf, 8u, &n);
        g_sink = n;
    }
    if ((pending & FIFO_IRQ_STICKY) != 0u) {
        (void)fifo_irq_clear(dev, pending & FIFO_IRQ_STICKY);
    }
}

int main(void)
{
    fifo_dev_t f0;
    fifo_dev_t f1;
    uint32_t data[4] = {0x11u, 0x22u, 0x33u, 0x44u};
    uint32_t out[4];
    uint32_t n = 0u;
    uint32_t v = 0u;
    uint32_t major = 0u;
    uint32_t minor = 0u;
    uint32_t patch = 0u;
    uint32_t corr = 0u;
    uint32_t uncorr = 0u;
    uint32_t err = 0u;
    uint64_t w = 0u;

    /* Identify and reset both instances. */
    if ((fifo_init(&f0, FIFO0_BASE) != FIFO_OK) || (fifo_init(&f1, FIFO1_BASE) != FIFO_OK)) {
        return 1;
    }
    (void)fifo_get_version(&f0, &major, &minor, &patch);
    g_sink = fifo_read_reg(f0.base, FIFO_CONFIG_OFFSET);   /* raw access */

    /* FIFO0: single entries, peek, bursts, level and status. */
    (void)fifo_set_thresholds(&f0, 1u, f0.depth - 1u);
    (void)fifo_push(&f0, 0xCAFEu);
    (void)fifo_peek(&f0, &v);
    (void)fifo_pop(&f0, &v);
    (void)fifo_write_buf(&f0, data, 4u, &n);
    g_sink = fifo_level(&f0) | fifo_status(&f0);
    (void)fifo_read_buf(&f0, out, 4u, &n);

    /* 64-bit calls: FIFO_ERR_WIDTH here (32-bit instance), shown for completeness. */
    if (fifo_push64(&f0, 1u) == FIFO_OK) {
        (void)fifo_peek64(&f0, &w);
        (void)fifo_pop64(&f0, &w);
    }

    /* ECC self-test: a 1-bit error is corrected, a 2-bit error is flagged. */
    (void)fifo_ecc_inject(&f0, 1u);
    (void)fifo_push(&f0, 0x5A5Au);
    (void)fifo_pop(&f0, &v);
    (void)fifo_ecc_inject(&f0, 2u);
    (void)fifo_push(&f0, 0xA5A5u);
    (void)fifo_pop(&f0, &v);
    g_sink = fifo_get_flags(&f0);
    (void)fifo_ecc_counts(&f0, &corr, &uncorr);
    (void)fifo_ecc_clear_counts(&f0);
    (void)fifo_clear_flags(&f0, FIFO_FLAGS_MASK);

    /* DMA pushes into FIFO0 in bursts of 4 once 4 entries are free. */
    (void)fifo_dma_config(&f0, 1, 0, 4u, 4u, 0u);
    (void)fifo_dma_take_errors(&f0, &err);

    /* Debug and error reporting. */
    (void)fifo_set_err_en(&f0, 1);
    (void)fifo_set_dbg_freeze(&f0, 1);
    if (fifo_take_reg_error(&f0) == 1) {
        g_sink = 0xBADu;
    }
    (void)fifo_clear(&f0);
    (void)fifo_soft_reset(&f0);
    fifo_write_reg(f0.base, FIFO_IRQ_ENABLE_OFFSET, 0u);   /* raw access */

    /* FIFO1: interrupt-driven drain of what the native side pushes. */
    (void)fifo_set_thresholds(&f1, 0u, 8u);
    (void)fifo_irq_enable(&f1, (1u << FIFO_IRQ_ALMOST_FULL) | (1u << FIFO_IRQ_OVERFLOW));
    (void)fifo_irq_raise(&f1, 1u << FIFO_IRQ_OVERFLOW);   /* handler test */
    fifo1_irq_handler(&f1);
    g_sink = fifo_irq_overflow(&f1);
    (void)fifo_irq_disable(&f1, 1u << FIFO_IRQ_OVERFLOW);

    g_sink = corr + uncorr + err;
    return 0;
}
