/**
 * @file fifo.h
 * @brief Public API of the fifo_sync_<proto> device driver (C99, bare-metal).
 *
 * One driver for all four bus versions (APB, AHB, AXI4-Lite, Wishbone): they share the
 * register map of fifo_regs.h. Driver internals live in firmware/src/fifo.c.
 *
 * Usage
 * -----
 *   fifo_dev_t dev;
 *   if (fifo_init(&dev, FIFO0_BASE) == FIFO_OK) {
 *       (void)fifo_push(&dev, 0x1234u);
 *       ...
 *   }
 *
 * fifo_init() checks STD_ID, reads the build parameters (CONFIG, STD_ID options) into the
 * handle and brings the instance to its reset state. Every other call takes the handle,
 * so several instances can be driven at once.
 *
 * Rules the driver enforces (each would otherwise be a register access error or a silent
 * flag in the hardware, IP_SPEC_fifo.md "Bus versions"):
 *   - DATA is pushed only when the bus owns the push side (BUS_SIDE 0 / 1) and popped only
 *     when it owns the pop side (BUS_SIDE 0 / 2): FIFO_ERR_DIR otherwise.
 *   - A pop is issued only while STATUS.EMPTY = 0 (the head-valid flag), a push only while
 *     STATUS.FULL = 0: FIFO_ERR_EMPTY / FIFO_ERR_FULL, and no OVERFLOW / UNDERFLOW flag.
 *   - A DATA_W = 64 instance is accessed only with the 64-bit calls, a 32-bit instance only
 *     with the 32-bit calls (FIFO_ERR_WIDTH): DATA ignores the byte strobes, so a narrow
 *     access would push or pop a whole entry with half of it undefined.
 *   - The 64-bit calls need one 64-bit bus access per entry. The platform provides it as
 *     MMIO_READ64 / MMIO_WRITE64 (next to MMIO_READ32 / MMIO_WRITE32 in platform.h); without
 *     them the 64-bit calls return FIFO_ERR_UNSUPPORTED instead of splitting an entry.
 *
 * Dependencies: fifo_regs.h (generated from fifo.rdl), platform.h (MMIO macros; replace
 * for your MCU). No OS, RTOS or dynamic allocation.
 */

#ifndef FIFO_H
#define FIFO_H

#include <stdint.h>
#include "fifo_regs.h"

#ifdef __cplusplus
extern "C" {
#endif

/* =========================================================================
 * Return codes
 * ========================================================================= */

#define FIFO_OK               (0)   /**< success */
#define FIFO_ERR_ARG          (-1)  /**< NULL pointer or argument out of range */
#define FIFO_ERR_ID           (-2)  /**< STD_ID type / major version / CONFIG do not match */
#define FIFO_ERR_EMPTY        (-3)  /**< nothing to pop (STATUS.EMPTY = 1) */
#define FIFO_ERR_FULL         (-4)  /**< no room (STATUS.FULL = 1) */
#define FIFO_ERR_DIR          (-5)  /**< the bus does not own this side (BUS_SIDE) */
#define FIFO_ERR_WIDTH        (-6)  /**< 32-bit call on a 64-bit FIFO or the reverse */
#define FIFO_ERR_NOECC        (-7)  /**< instance built with ECC_EN = 0 */
#define FIFO_ERR_NODMA        (-8)  /**< instance built with HAS_DMA = 0 */
#define FIFO_ERR_TIMEOUT      (-9)  /**< a poll exceeded dev->timeout reads */
#define FIFO_ERR_UNSUPPORTED  (-10) /**< not available in this build / configuration */

/* =========================================================================
 * Build parameters and handle
 * ========================================================================= */

#define FIFO_SIDE_BOTH  (0u)  /**< BUS_SIDE 0: the bus pushes and pops */
#define FIFO_SIDE_PUSH  (1u)  /**< BUS_SIDE 1: the bus pushes, the native port pops */
#define FIFO_SIDE_POP   (2u)  /**< BUS_SIDE 2: the native port pushes, the bus pops */

/** Default poll limit (register reads) set by fifo_init(). */
#define FIFO_DEFAULT_TIMEOUT  (1000u)

/** STATUS sticky flags (fifo_get_flags / fifo_clear_flags). */
#define FIFO_FLAGS_MASK  (FIFO_STATUS_OVERFLOW_MASK | FIFO_STATUS_UNDERFLOW_MASK | \
                          FIFO_STATUS_ECC_CORR_MASK | FIFO_STATUS_ECC_UNCORR_MASK)

/** Interrupt cause masks (bit numbers FIFO_IRQ_* from fifo_regs.h). */
#define FIFO_IRQ_ALL_MASK     (0x7Fu)
#define FIFO_IRQ_STICKY       ((uint32_t)FIFO_IRQ_STICKY_MASK)

/**
 * @brief Driver handle: the instance's base address and build parameters.
 *
 * Filled by fifo_init(); read-only for the caller except @c timeout.
 */
typedef struct {
    uintptr_t base;       /**< bus base address */
    uint32_t  depth;      /**< DEPTH (entries) */
    uint32_t  timeout;    /**< poll limit in register reads (soft reset) */
    uint8_t   bus_side;   /**< FIFO_SIDE_* */
    uint8_t   fwft;       /**< FWFT parameter (native read port, BUS_SIDE 1) */
    uint8_t   mem_style;  /**< 0 flops, 1 RAM, 2 sram macro */
    uint8_t   ecc_en;     /**< 1 = SECDED on every entry */
    uint8_t   data64;     /**< 1 = DATA_W 64 */
    uint8_t   has_dma;    /**< 1 = DMA request / acknowledge ports */
} fifo_dev_t;

/* =========================================================================
 * Raw register access
 * ========================================================================= */

/**
 * @brief Write a 32-bit value to a FIFO register.
 *
 * No checks: a DATA write pushes, a write to a read-only register is a register access
 * error. Prefer the functions below.
 *
 * @param base    Peripheral base address.
 * @param offset  Register byte offset (FIFO_*_OFFSET).
 * @param value   Value to write.
 */
void fifo_write_reg(uintptr_t base, uint32_t offset, uint32_t value);

/**
 * @brief Read a 32-bit value from a FIFO register.
 *
 * No checks: a DATA read pops (or flags UNDERFLOW while empty).
 *
 * @param base    Peripheral base address.
 * @param offset  Register byte offset (FIFO_*_OFFSET).
 * @return        Register value.
 */
uint32_t fifo_read_reg(uintptr_t base, uint32_t offset);

/* =========================================================================
 * Initialisation and reset
 * ========================================================================= */

/**
 * @brief Identify the instance at @p base and bring it to its reset state.
 *
 * Checks STD_ID (type code FIFO_TYPE_CODE, major version FIFO_VERSION_MAJOR) and that the
 * STD_ID options agree with CONFIG, fills @p dev, then: STD_CTRL = 0 (error responses and
 * debug freeze off), soft reset (flush plus every status register cleared), THRESH =
 * {AE 0, AF DEPTH}, IRQ_ENABLE = 0, DMA_CTRL = 0.
 *
 * @param dev   Handle to fill.
 * @param base  Peripheral base address.
 * @return      FIFO_OK, FIFO_ERR_ARG, FIFO_ERR_ID or FIFO_ERR_TIMEOUT.
 */
int fifo_init(fifo_dev_t *dev, uintptr_t base);

/**
 * @brief Soft reset: flush plus every status register cleared; configuration kept.
 *
 * Writes STD_CTRL.SOFT_RST (keeping the other STD_CTRL bits) and polls
 * STD_STAT.SOFT_RST_BUSY low for at most dev->timeout reads.
 *
 * @param dev  Handle from fifo_init().
 * @return     FIFO_OK, FIFO_ERR_ARG or FIFO_ERR_TIMEOUT.
 */
int fifo_soft_reset(const fifo_dev_t *dev);

/**
 * @brief Flush the FIFO (CTRL.CLEAR); sticky STATUS flags are kept.
 *
 * @param dev  Handle from fifo_init().
 * @return     FIFO_OK or FIFO_ERR_ARG.
 */
int fifo_clear(const fifo_dev_t *dev);

/**
 * @brief Read the IP version from STD_VERSION.
 *
 * @param dev    Handle from fifo_init().
 * @param major  Major version (may be NULL).
 * @param minor  Minor version (may be NULL).
 * @param patch  Patch level (may be NULL).
 * @return       FIFO_OK or FIFO_ERR_ARG.
 */
int fifo_get_version(const fifo_dev_t *dev, uint32_t *major, uint32_t *minor,
                     uint32_t *patch);

/* =========================================================================
 * Data
 * ========================================================================= */

/**
 * @brief Push one entry (32-bit FIFO).
 *
 * @param dev    Handle from fifo_init().
 * @param value  Entry.
 * @return       FIFO_OK, FIFO_ERR_FULL, FIFO_ERR_DIR, FIFO_ERR_WIDTH or FIFO_ERR_ARG.
 */
int fifo_push(const fifo_dev_t *dev, uint32_t value);

/**
 * @brief Pop one entry (32-bit FIFO).
 *
 * With ECC an uncorrectable entry is still returned; STATUS.ECC_UNCORR and the interrupt
 * report it (fifo_get_flags).
 *
 * @param dev    Handle from fifo_init().
 * @param value  Popped entry.
 * @return       FIFO_OK, FIFO_ERR_EMPTY, FIFO_ERR_DIR, FIFO_ERR_WIDTH or FIFO_ERR_ARG.
 */
int fifo_pop(const fifo_dev_t *dev, uint32_t *value);

/**
 * @brief Read the head entry without popping it (32-bit FIFO).
 *
 * @param dev    Handle from fifo_init().
 * @param value  Head entry.
 * @return       FIFO_OK, FIFO_ERR_EMPTY, FIFO_ERR_UNSUPPORTED (BUS_SIDE 1 with FWFT 0:
 *               no visible head), FIFO_ERR_WIDTH or FIFO_ERR_ARG.
 */
int fifo_peek(const fifo_dev_t *dev, uint32_t *value);

/**
 * @brief Push one entry (64-bit FIFO, one 64-bit access).
 *
 * @param dev    Handle from fifo_init().
 * @param value  Entry.
 * @return       As fifo_push(), or FIFO_ERR_UNSUPPORTED without MMIO_WRITE64.
 */
int fifo_push64(const fifo_dev_t *dev, uint64_t value);

/**
 * @brief Pop one entry (64-bit FIFO, one 64-bit access).
 *
 * @param dev    Handle from fifo_init().
 * @param value  Popped entry.
 * @return       As fifo_pop(), or FIFO_ERR_UNSUPPORTED without MMIO_READ64.
 */
int fifo_pop64(const fifo_dev_t *dev, uint64_t *value);

/**
 * @brief Read the head entry without popping it (64-bit FIFO).
 *
 * @param dev    Handle from fifo_init().
 * @param value  Head entry.
 * @return       As fifo_peek(), or FIFO_ERR_UNSUPPORTED without MMIO_READ64.
 */
int fifo_peek64(const fifo_dev_t *dev, uint64_t *value);

/**
 * @brief Push up to @p n entries (32-bit FIFO), as many as there is room for.
 *
 * Room is taken from LEVEL once (DEPTH - LEVEL; native pops only add room), then refreshed
 * when it runs out, so a burst costs one LEVEL read per refill instead of a STATUS read
 * per entry.
 *
 * @param dev   Handle from fifo_init().
 * @param buf   Entries to push.
 * @param n     Number of entries.
 * @param done  Number pushed (may be NULL).
 * @return      FIFO_OK when all @p n were pushed, FIFO_ERR_FULL when the FIFO filled
 *              first, or the error of fifo_push().
 */
int fifo_write_buf(const fifo_dev_t *dev, const uint32_t *buf, uint32_t n, uint32_t *done);

/**
 * @brief Pop up to @p n entries (32-bit FIFO), as many as are readable.
 *
 * Checks STATUS.EMPTY before every pop: LEVEL also counts entries still on their way to the
 * head (prefetch), so it cannot size a burst of reads.
 *
 * @param dev   Handle from fifo_init().
 * @param buf   Destination.
 * @param n     Number of entries wanted.
 * @param done  Number popped (may be NULL).
 * @return      FIFO_OK when all @p n were popped, FIFO_ERR_EMPTY when the FIFO ran dry
 *              first, or the error of fifo_pop().
 */
int fifo_read_buf(const fifo_dev_t *dev, uint32_t *buf, uint32_t n, uint32_t *done);

/* =========================================================================
 * Status, thresholds and flags
 * ========================================================================= */

/**
 * @brief Fill level (LEVEL), including entries still on their way to the head.
 *
 * @param dev  Handle from fifo_init().
 * @return     Level, or 0 when @p dev is NULL.
 */
uint32_t fifo_level(const fifo_dev_t *dev);

/**
 * @brief STATUS register (levels EMPTY / FULL / ALMOST_* and the sticky flags).
 *
 * @param dev  Handle from fifo_init().
 * @return     STATUS, or 0 when @p dev is NULL.
 */
uint32_t fifo_status(const fifo_dev_t *dev);

/**
 * @brief Set the almost-empty / almost-full thresholds (THRESH).
 *
 * ALMOST_EMPTY = level <= @p ae, ALMOST_FULL = level >= @p af.
 *
 * @param dev  Handle from fifo_init().
 * @param ae   Almost-empty threshold, 0 .. DEPTH.
 * @param af   Almost-full threshold, 0 .. DEPTH.
 * @return     FIFO_OK or FIFO_ERR_ARG.
 */
int fifo_set_thresholds(const fifo_dev_t *dev, uint32_t ae, uint32_t af);

/**
 * @brief Sticky STATUS flags (OVERFLOW, UNDERFLOW, ECC_CORR, ECC_UNCORR).
 *
 * @param dev  Handle from fifo_init().
 * @return     STATUS & FIFO_FLAGS_MASK, or 0 when @p dev is NULL.
 */
uint32_t fifo_get_flags(const fifo_dev_t *dev);

/**
 * @brief Clear sticky STATUS flags (W1C).
 *
 * @param dev   Handle from fifo_init().
 * @param mask  Flags to clear, within FIFO_FLAGS_MASK.
 * @return      FIFO_OK or FIFO_ERR_ARG.
 */
int fifo_clear_flags(const fifo_dev_t *dev, uint32_t mask);

/* =========================================================================
 * Interrupts
 * ========================================================================= */

/**
 * @brief Enable interrupt causes (IRQ_ENABLE |= mask).
 *
 * @param dev   Handle from fifo_init().
 * @param mask  Causes, bit (1u << FIFO_IRQ_*), within FIFO_IRQ_ALL_MASK.
 * @return      FIFO_OK or FIFO_ERR_ARG.
 */
int fifo_irq_enable(const fifo_dev_t *dev, uint32_t mask);

/**
 * @brief Disable interrupt causes (IRQ_ENABLE &= ~mask).
 *
 * @param dev   Handle from fifo_init().
 * @param mask  Causes, within FIFO_IRQ_ALL_MASK.
 * @return      FIFO_OK or FIFO_ERR_ARG.
 */
int fifo_irq_disable(const fifo_dev_t *dev, uint32_t mask);

/**
 * @brief Pending enabled causes (IRQ_STATUS & IRQ_ENABLE): what drives irq_o.
 *
 * @param dev  Handle from fifo_init().
 * @return     Cause mask, or 0 when @p dev is NULL.
 */
uint32_t fifo_irq_pending(const fifo_dev_t *dev);

/**
 * @brief Acknowledge sticky causes (IRQ_STATUS W1C) and their IRQ_OVF bits.
 *
 * Level causes (NOT_EMPTY, ALMOST_*) follow the FIFO and cannot be acknowledged: a mask
 * with one of them is FIFO_ERR_ARG.
 *
 * @param dev   Handle from fifo_init().
 * @param mask  Sticky causes, within FIFO_IRQ_STICKY.
 * @return      FIFO_OK or FIFO_ERR_ARG.
 */
int fifo_irq_clear(const fifo_dev_t *dev, uint32_t mask);

/**
 * @brief Raise sticky causes from software (IRQ_SET), e.g. to test the handler.
 *
 * @param dev   Handle from fifo_init().
 * @param mask  Sticky causes, within FIFO_IRQ_STICKY.
 * @return      FIFO_OK or FIFO_ERR_ARG.
 */
int fifo_irq_raise(const fifo_dev_t *dev, uint32_t mask);

/**
 * @brief Interrupt overflow: sticky causes that fired again while still pending (IRQ_OVF).
 *
 * @param dev  Handle from fifo_init().
 * @return     IRQ_OVF, or 0 when @p dev is NULL.
 */
uint32_t fifo_irq_overflow(const fifo_dev_t *dev);

/* =========================================================================
 * ECC (ECC_EN = 1)
 * ========================================================================= */

/**
 * @brief Arm a 1-bit or 2-bit error on the next accepted push (CTRL.ECC_INJ1 / 2).
 *
 * @param dev   Handle from fifo_init().
 * @param bits  1 (corrected on pop) or 2 (uncorrectable on pop).
 * @return      FIFO_OK, FIFO_ERR_NOECC or FIFO_ERR_ARG.
 */
int fifo_ecc_inject(const fifo_dev_t *dev, uint32_t bits);

/**
 * @brief Read the saturating ECC counters (ECC_CNT).
 *
 * @param dev     Handle from fifo_init().
 * @param corr    Corrected entries delivered (may be NULL).
 * @param uncorr  Uncorrectable entries delivered (may be NULL).
 * @return        FIFO_OK, FIFO_ERR_NOECC or FIFO_ERR_ARG.
 */
int fifo_ecc_counts(const fifo_dev_t *dev, uint32_t *corr, uint32_t *uncorr);

/**
 * @brief Clear both ECC counters (ECC_CNT, write 1s).
 *
 * @param dev  Handle from fifo_init().
 * @return     FIFO_OK, FIFO_ERR_NOECC or FIFO_ERR_ARG.
 */
int fifo_ecc_clear_counts(const fifo_dev_t *dev);

/* =========================================================================
 * Debug and error reporting
 * ========================================================================= */

/**
 * @brief Enable or disable bus error responses for register access errors (STD_CTRL.ERR_EN).
 *
 * @param dev  Handle from fifo_init().
 * @param on   Non-zero = enable.
 * @return     FIFO_OK or FIFO_ERR_ARG.
 */
int fifo_set_err_en(const fifo_dev_t *dev, int on);

/**
 * @brief Let dbg_freeze_i stop DATA pops (STD_CTRL.DBG_FREEZE_EN): while frozen a DATA read
 *        returns the head without popping.
 *
 * @param dev  Handle from fifo_init().
 * @param on   Non-zero = enable.
 * @return     FIFO_OK or FIFO_ERR_ARG.
 */
int fifo_set_dbg_freeze(const fifo_dev_t *dev, int on);

/**
 * @brief Report and clear STD_STAT.REG_ERR (an access to an unmapped / read-only register or
 *        DATA in a direction the bus does not own).
 *
 * @param dev  Handle from fifo_init().
 * @return     1 if REG_ERR was set (now cleared), 0 if not, FIFO_ERR_ARG.
 */
int fifo_take_reg_error(const fifo_dev_t *dev);

/* =========================================================================
 * DMA (HAS_DMA = 1)
 * ========================================================================= */

/**
 * @brief Configure the DMA requests (DMA_CTRL).
 *
 * TX (dma_tx_req_o) = room for max(burst, tx_wm) entries, for a DMA that pushes; RX
 * (dma_rx_req_o) = max(burst, rx_wm) readable entries, for a DMA that pops.
 *
 * @param dev    Handle from fifo_init().
 * @param tx_en  Enable TX requests (bus push side: BUS_SIDE 0 / 1).
 * @param rx_en  Enable RX requests (bus pop side: BUS_SIDE 0 / 2).
 * @param burst  Entries per request: 1, 2, 4 or 8.
 * @param tx_wm  TX watermark, 0 .. min(DEPTH, 4095).
 * @param rx_wm  RX watermark, 0 .. min(DEPTH, 4095).
 * @return       FIFO_OK, FIFO_ERR_NODMA, FIFO_ERR_DIR or FIFO_ERR_ARG.
 */
int fifo_dma_config(const fifo_dev_t *dev, int tx_en, int rx_en, uint32_t burst,
                    uint32_t tx_wm, uint32_t rx_wm);

/**
 * @brief Report and clear the DMA acknowledge errors (DMA_STAT, an ack with no request).
 *
 * @param dev  Handle from fifo_init().
 * @param err  DMA_STAT TX_ACK_ERR / RX_ACK_ERR bits found (now cleared).
 * @return     FIFO_OK, FIFO_ERR_NODMA or FIFO_ERR_ARG.
 */
int fifo_dma_take_errors(const fifo_dev_t *dev, uint32_t *err);

#ifdef __cplusplus
}
#endif

#endif /* FIFO_H */
