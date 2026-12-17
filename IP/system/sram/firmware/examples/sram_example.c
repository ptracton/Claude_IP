/**
 * @file sram_example.c
 * @brief Example: power-on self test, interrupts and bank power management for one
 *        sram instance (BANK_PG = 1, NUM_BANKS = 2, ECC_EN, BIST_EN).
 *
 * Side-band retrofit (2026-12-16): the sram's register port sits at SRAM_REGS
 * (sram_regs.h). Only pwr_mode_req_i is still a pin; in this example SoC it is the
 * low bits of a system-control register SYSCTL_SRAM_PWR at SYSCTL_SRAM_PWR_ADDR:
 *     [1:0] domain 0, [3:2] domain 1
 * Replace pwr_req() with whatever the real SoC provides.
 *
 * The program runs from another memory; the tested sram holds no stack or data.
 */

#include <stdint.h>

#include "sram.h"

#define SRAM_BASE             0x20000000u   /* sram memory on the bus      */
#define SRAM_SIZE             0x00001000u   /* 32 x 1024 = 4 KiB           */
#define SRAM_REGS             0x40002000u   /* sram register port (4 KiB)  */
#define SRAM_DOMAINS          2u            /* NUM_BANKS with BANK_PG      */
#define SYSCTL_SRAM_PWR_ADDR  0x40001000u   /* example power-request register */

#define SYSCTL_SRAM_PWR (*(volatile uint32_t *)(uintptr_t)SYSCTL_SRAM_PWR_ADDR)

/* ---- power-request hook: example SoC wiring --------------------------- */

static void pwr_req(void *ctx, uint32_t domain, uint32_t mode)
{
    uint32_t sh = 2u * domain;

    (void)ctx;
    SYSCTL_SRAM_PWR = (SYSCTL_SRAM_PWR & ~(3u << sh)) | ((mode & 3u) << sh);
}

/* ---- example flow ------------------------------------------------------- */

int main(void)
{
    sram_dev_t  dev;
    sram_fail_t fail;
    uint32_t    word;
    uint32_t    off;
    uint32_t    len;
    int         rc;

    if (sram_init(&dev, SRAM_REGS, pwr_req, (void *)0, SRAM_DOMAINS, 100000u) != SRAM_OK) {
        return 1;                                  /* wrong address or no sram  */
    }

    /* 1. Power-on self test: hardware BIST, then the software tests. */
    rc = sram_pwr_set_mode_all(&dev, SRAM_PWR_RUN);
    if (rc == SRAM_OK) {
        rc = sram_bist_run(&dev, &word);           /* word = first failing word */
    }
    if (rc == SRAM_OK) {
        rc = sram_test_all(SRAM_BASE, SRAM_SIZE, SRAM_TEST_ALL, &fail);
    }
    if (rc != SRAM_OK) {
        return 2;                                  /* report fail.addr etc.     */
    }

    /* 2. Start from a zeroed array (the clear engine is faster than a loop). */
    if (sram_clear(&dev) != SRAM_OK) {
        return 3;
    }

    /* 3. Report ECC and bus errors through irq_o (the handler reads and clears
     *    IRQ_STATUS with sram_irq_status / sram_irq_clear). */
    (void)sram_irq_clear(&dev, SRAM_IRQ_STICKY_MASK);
    (void)sram_irq_enable(&dev, (1u << SRAM_IRQ_BUS_ERR) | (1u << SRAM_IRQ_ECC_CORR) |
                                (1u << SRAM_IRQ_ECC_UNCORR));

    /* 4. Only bank 0 is needed for now: test it, keep bank 1 in deep sleep
     *    (contents kept; an access to it would be a bus error). */
    if ((sram_pwr_domain_range(&dev, SRAM_SIZE, 0u, &off, &len) != SRAM_OK) ||
        (sram_pwr_set_mode(&dev, 1u, SRAM_PWR_DS) != SRAM_OK) ||
        (sram_test_march_c(SRAM_BASE + off, len, 0u, &fail) != SRAM_OK)) {
        return 4;
    }

    /* 5. Idle: bank 0 to light sleep (wakes by itself on an access). */
    if (sram_pwr_set_mode(&dev, 0u, SRAM_PWR_LS) != SRAM_OK) {
        return 5;
    }

    /* 6. Bank 1 is not needed any more: shut it down. It reads as zero after
     *    it is woken again. */
    if (sram_pwr_set_mode(&dev, 1u, SRAM_PWR_SD) != SRAM_OK) {
        return 6;
    }
    return 0;
}
