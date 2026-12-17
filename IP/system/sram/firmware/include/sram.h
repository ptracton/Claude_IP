/**
 * @file sram.h
 * @brief Public API of the sram IP firmware: memory tests and the register-port
 *        driver (C99, bare-metal).
 *
 * Side-band retrofit (2026-12-16): the sram has a register port (a second bus slave,
 * 4 KiB window, layout in sram_regs.h, generated from sram.rdl). The clear engine,
 * BIST start, ECC error injection, status, power-mode acknowledge, interrupts and
 * events are registers there. Two things stay pins: pwr_mode_req_i (driven by the
 * SoC's power controller, reached through one integrator hook) and the BIST pins
 * kept for a future memory-BIST controller. This firmware has two parts:
 *
 *  1. Memory tests (sram_test_*): run directly on the memory through a base
 *     address and a size. No register access needed.
 *  2. Register-port driver (sram_init, sram_pwr_*, sram_clear, sram_bist_run,
 *     sram_ecc_inject, sram_irq_*, sram_evt_enable): register accesses through
 *     SRAM_REG_RD / SRAM_REG_WR (src/sram_access.h).
 *
 * Usage
 * -----
 * Memory tests:
 *     sram_fail_t f;
 *     if (sram_test_march_c(SRAM_BASE, SRAM_SIZE, 0u, &f) != SRAM_OK) { ... }
 *
 * Register port:
 *     sram_dev_t dev;
 *     sram_init(&dev, SRAM_REGS, my_set_pwr_req, my_ctx, 2u, 100000u);
 *     sram_pwr_set_mode(&dev, 1u, SRAM_PWR_DS);  // bank 1 to deep sleep
 *     sram_clear(&dev);
 *
 * Rules the hardware imposes (README "Power Management"):
 *  - A bus access to a domain requested into DEEP_SLEEP or SHUTDOWN returns a
 *    bus error. Do not run a memory test on such a domain.
 *  - LIGHT_SLEEP wakes automatically on an access (wait states).
 *  - SHUTDOWN loses the contents; the IP zeroes the domain before it
 *    acknowledges RUN again.
 *  - The memory tests and BIST destroy the contents of the tested range.
 *    The stack, the code and the data of the program running the test must
 *    not be in that range.
 *  - With BYTE_EN = 0 and PARTIAL_WR_ERR = 1 a byte or halfword write is a bus
 *    error: do not run sram_test_byte_lanes() on such a configuration.
 *  - sram_clear() and sram_bist_run() wait for the sticky CLR_DONE / BIST_DONE
 *    interrupt causes and clear them (W1C). An interrupt handler that also clears
 *    them must not run during these calls.
 *
 * Dependencies
 * ------------
 * - stdint.h and sram_regs.h only. Memory accesses go through SRAM_RD* / SRAM_WR*,
 *   register accesses through SRAM_REG_RD / SRAM_REG_WR (src/sram_access.h; volatile
 *   pointers, replace them for your platform).
 *
 * No OS, RTOS, or dynamic-allocation dependencies.
 */

#ifndef SRAM_H
#define SRAM_H

#include <stdint.h>
#include "sram_regs.h"

#ifdef __cplusplus
extern "C" {
#endif

/* =========================================================================
 * Return codes
 * ========================================================================= */

#define SRAM_OK              0   /**< success / test passed                     */
#define SRAM_ERR_FAIL      (-1)  /**< memory test or BIST found a fault          */
#define SRAM_ERR_ARG       (-2)  /**< bad argument (NULL, alignment, size, mode) */
#define SRAM_ERR_TIMEOUT   (-3)  /**< the IP did not respond in time (also: BIST
                                      started on an instance without BIST_EN) */
#define SRAM_ERR_STATE     (-4)  /**< not allowed in the current power state     */
#define SRAM_ERR_NOHOOK    (-5)  /**< the power-request hook is NULL             */
#define SRAM_ERR_ID        (-6)  /**< STD_ID is not an sram (wrong base address) */

/* =========================================================================
 * Power modes (values of pwr_mode_req_i / pwr_mode_ack_o, sram_pkg::PWR_*)
 * ========================================================================= */

#define SRAM_PWR_RUN  0u  /**< normal operation                                  */
#define SRAM_PWR_LS   1u  /**< light sleep: kept; an access wakes the domain     */
#define SRAM_PWR_DS   2u  /**< deep sleep: kept; an access is a bus error        */
#define SRAM_PWR_SD   3u  /**< shutdown: lost (zeroed on wake); bus error        */

/* =========================================================================
 * Memory tests
 * ========================================================================= */

/** First failure found by a memory test. */
typedef struct {
    uintptr_t addr;      /**< byte address of the failing access            */
    uint32_t  expected;  /**< value expected (byte / halfword tests: zero-extended) */
    uint32_t  actual;    /**< value read                                    */
} sram_fail_t;

/** Test selection for sram_test_all(). */
#define SRAM_TEST_ADDR_BUS    (1u << 0)
#define SRAM_TEST_WALKING     (1u << 1)
#define SRAM_TEST_ADDR_IN     (1u << 2)
#define SRAM_TEST_MARCH_C     (1u << 3)
#define SRAM_TEST_BYTE_LANES  (1u << 4)
#define SRAM_TEST_ALL_WORD    (SRAM_TEST_ADDR_BUS | SRAM_TEST_WALKING | \
                               SRAM_TEST_ADDR_IN | SRAM_TEST_MARCH_C)
#define SRAM_TEST_ALL         (SRAM_TEST_ALL_WORD | SRAM_TEST_BYTE_LANES)

/*
 * Common arguments of every test:
 *   base  byte address of the first word; must be 4-byte aligned.
 *   size  bytes to test; a non-zero multiple of 4.
 *   fail  filled with the first failure (may be NULL).
 * Return SRAM_OK, SRAM_ERR_FAIL, or SRAM_ERR_ARG.
 */

/**
 * @brief Address-bus test: finds stuck and shorted address lines.
 *
 * Writes a pattern at base and at every power-of-two word offset below size,
 * then checks that writing one location never changes another. 2 x log2(words)
 * accesses, so it is cheap to run first. Faults in address bits beyond the
 * largest power of two below size are not covered.
 */
int sram_test_addr_bus(uintptr_t base, uint32_t size, sram_fail_t *fail);

/**
 * @brief Walking 1s and walking 0s in every word: stuck and bridged data bits.
 *
 * Each word: a single 1 walked through all 32 bits, then a single 0. 128
 * accesses per word. Pass size = 4 for a quick data-bus test on one word.
 */
int sram_test_walking(uintptr_t base, uint32_t size, sram_fail_t *fail);

/**
 * @brief Address-in-address: each word holds its own address, then its
 *        complement. Finds address-decoder faults (aliased and unreachable
 *        words) over the whole range.
 */
int sram_test_addr_in_addr(uintptr_t base, uint32_t size, sram_fail_t *fail);

/**
 * @brief March C- over words with data background bg (bit-wise):
 *        up/dn(w bg); up(r bg, w ~bg); up(r ~bg, w bg);
 *        dn(r bg, w ~bg); dn(r ~bg, w bg); up/dn(r bg).
 *
 * 10 accesses per word. Detects stuck-at, transition, address-decoder and
 * unlinked coupling faults between words. Use bg = 0 (solid) and, for faults
 * between neighbouring bits, bg = 0x55555555 (checkerboard).
 */
int sram_test_march_c(uintptr_t base, uint32_t size, uint32_t bg,
                      sram_fail_t *fail);

/**
 * @brief Byte lanes: byte and halfword writes change only their own lanes,
 *        and byte / halfword reads return the right lane (little-endian).
 *
 * Runs on the first and the last word of the range (size >= 4). Needs
 * BYTE_EN = 1, or BYTE_EN = 0 with PARTIAL_WR_ERR = 0 (then a narrow write
 * writes the full word, and this test reports the failure).
 */
int sram_test_byte_lanes(uintptr_t base, uint32_t size, sram_fail_t *fail);

/**
 * @brief Run the selected tests (SRAM_TEST_* mask) in the order addr bus,
 *        walking, address-in-address, March C- (bg 0, then 0x55555555),
 *        byte lanes. Stops at the first failing test.
 * @return SRAM_OK, SRAM_ERR_FAIL, SRAM_ERR_ARG (also for an empty mask).
 */
int sram_test_all(uintptr_t base, uint32_t size, uint32_t tests,
                  sram_fail_t *fail);

/* =========================================================================
 * Register-port driver
 * ========================================================================= */

/**
 * Drives pwr_mode_req_i of one domain (still a pin: the SoC's power controller or
 * a system-control register). ctx is passed back unchanged. The request is held
 * until changed.
 */
typedef void (*sram_pwr_req_fn)(void *ctx, uint32_t domain, uint32_t mode);

/** One sram instance. Fill with sram_init(); the fields are read-only after. */
typedef struct {
    uintptr_t       regs;         /**< register-port base address             */
    sram_pwr_req_fn set_pwr_req;  /**< power-request hook (may be NULL)       */
    void           *ctx;          /**< passed to set_pwr_req                  */
    uint32_t        num_domains;  /**< NUM_BANKS with BANK_PG, else 1         */
    uint32_t        timeout;      /**< max register polls per wait            */
} sram_dev_t;

/**
 * @brief Bind an instance to its register port and check STD_ID.
 * @param regs         register-port base address.
 * @param set_pwr_req  power-request hook; NULL if software does not drive the
 *                     power modes (sram_pwr_set_mode* then return SRAM_ERR_NOHOOK).
 * @param num_domains  power domains, 1..16 (NUM_BANKS with BANK_PG, else 1).
 * @param timeout      maximum number of register polls in each wait (>= 1).
 * @return SRAM_OK, SRAM_ERR_ARG (NULL dev, num_domains out of range, zero timeout)
 *         or SRAM_ERR_ID (STD_ID type code is not SRAM_TYPE_CODE).
 */
int sram_init(sram_dev_t *dev, uintptr_t regs, sram_pwr_req_fn set_pwr_req, void *ctx,
              uint32_t num_domains, uint32_t timeout);

/**
 * @brief Request a power mode for one domain and wait until PWR_ACK shows it.
 *
 * A move between two sleep modes passes through RUN in hardware; this helper
 * waits for the final mode only. Leaving SHUTDOWN waits for the zeroing pass
 * too (the IP acknowledges RUN after it).
 * @return SRAM_OK, SRAM_ERR_ARG (domain / mode out of range), SRAM_ERR_NOHOOK,
 *         SRAM_ERR_TIMEOUT.
 */
int sram_pwr_set_mode(const sram_dev_t *dev, uint32_t domain, uint32_t mode);

/**
 * @brief Request a mode in every domain at once, then wait for all of them.
 */
int sram_pwr_set_mode_all(const sram_dev_t *dev, uint32_t mode);

/**
 * @brief Mode in effect (PWR_ACK) of one domain, or SRAM_ERR_ARG.
 */
int sram_pwr_get_mode(const sram_dev_t *dev, uint32_t domain);

/**
 * @brief Byte range [*offset, *offset + *len) of one domain within an array
 *        of size bytes (domains are equal slices, domain 0 at the lowest
 *        address).
 * @return SRAM_OK or SRAM_ERR_ARG (NULL output, domain out of range, size not
 *         a multiple of 4 x num_domains).
 */
int sram_pwr_domain_range(const sram_dev_t *dev, uint32_t size, uint32_t domain,
                          uint32_t *offset, uint32_t *len);

/**
 * @brief Wait until STATUS.BUSY is low (no clear, BIST, power transition or ECC
 *        read-modify-write in progress).
 * @return SRAM_OK, SRAM_ERR_ARG or SRAM_ERR_TIMEOUT.
 */
int sram_wait_idle(const sram_dev_t *dev);

/**
 * @brief Zero the whole array with the clear engine (CTRL.CLR) and wait for the
 *        CLR_DONE interrupt cause (cleared again before returning).
 *
 * The engine skips domains that are in DEEP_SLEEP or SHUTDOWN, so this helper
 * refuses (SRAM_ERR_STATE) unless every domain is in RUN or LIGHT_SLEEP.
 * @return SRAM_OK, SRAM_ERR_ARG, SRAM_ERR_STATE, SRAM_ERR_TIMEOUT.
 */
int sram_clear(const sram_dev_t *dev);

/**
 * @brief Run the March C- BIST engine (CTRL.BIST_START; BIST_EN) and wait for the
 *        BIST_DONE interrupt cause (cleared again before returning).
 *
 * Destroys the contents of the whole array. The IP holds every domain in RUN
 * while the test runs and restores the requested modes after it. Without BIST_EN
 * nothing starts and the call times out.
 * @param fail_word  first failing word index (BIST_FAIL_ADDR) on SRAM_ERR_FAIL
 *                   (may be NULL).
 * @return SRAM_OK, SRAM_ERR_ARG, SRAM_ERR_FAIL, SRAM_ERR_TIMEOUT.
 */
int sram_bist_run(const sram_dev_t *dev, uint32_t *fail_word);

/**
 * @brief Arm an ECC error on the next port-A write (CTRL.ECC_INJ1 / ECC_INJ2;
 *        ECC_EN): bits = 1 flips one stored bit (corrected on read), 2 flips two
 *        (uncorrectable). STATUS.ECC_ARMED shows it until the write.
 * @return SRAM_OK or SRAM_ERR_ARG (bits not 1 or 2).
 */
int sram_ecc_inject(const sram_dev_t *dev, uint32_t bits);

/**
 * @brief Interrupts. Causes (bit numbers, SRAM_IRQ_* in sram_regs.h): BUS_ERR,
 *        ECC_CORR, ECC_UNCORR, CLR_DONE, BIST_DONE; all sticky.
 *        sram_irq_enable writes IRQ_ENABLE, sram_irq_status reads IRQ_STATUS,
 *        sram_irq_clear writes 1s to IRQ_STATUS (W1C).
 * @return SRAM_OK / the IRQ_STATUS value, or SRAM_ERR_ARG (NULL dev, mask bits
 *         beyond SRAM_IRQ_STICKY_MASK).
 */
int sram_irq_enable(const sram_dev_t *dev, uint32_t mask);
int sram_irq_status(const sram_dev_t *dev);
int sram_irq_clear(const sram_dev_t *dev, uint32_t mask);

/**
 * @brief Enable the event outputs (EVT_EN): bit 0 evt_bus_err_o, 1 evt_ecc_corr_o,
 *        2 evt_ecc_uncorr_o, 3 evt_clr_done_o.
 * @return SRAM_OK or SRAM_ERR_ARG (NULL dev, mask beyond bits 3:0).
 */
int sram_evt_enable(const sram_dev_t *dev, uint32_t mask);

#ifdef __cplusplus
}
#endif

#endif /* SRAM_H */
