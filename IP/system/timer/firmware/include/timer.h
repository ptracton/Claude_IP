/**
 * @file timer.h
 * @brief Public API for the timer IP device driver (C99, bare-metal).
 *
 * This header declares every public function exposed by the timer driver.
 * Driver internals are not exposed here; they live exclusively in
 * firmware/src/timer.c.
 *
 * Usage
 * -----
 * 1. Define TIMER_BASE_ADDR to the peripheral's base address before including
 *    this header, OR pass the base address as the first argument to every
 *    driver function (preferred for multi-instance use).
 * 2. Call timer_init() once to configure the peripheral.
 * 3. Use the higher-level helpers to start, stop, and poll the timer.
 *
 * Dependencies
 * ------------
 * - timer_regs.h  : register offsets and bit-field macros, timer registers and
 *                  the standard block (generated from timer.rdl).
 * - platform.h    : MMIO_READ32 / MMIO_WRITE32 macros (replace for your MCU).
 *
 * No OS, RTOS, or dynamic-allocation dependencies.
 */

#ifndef TIMER_H
#define TIMER_H

#include <stdint.h>
#include "timer_regs.h"

#ifdef __cplusplus
extern "C" {
#endif

/** CTRL.MODE values (timer_init @p mode) */
#define TIMER_CTRL_MODE_REPEAT   (0U)  /**< reload from LOAD at each underflow */
#define TIMER_CTRL_MODE_ONESHOT  (1U)  /**< stop at the first underflow */

/* =========================================================================
 * Raw register access
 * ========================================================================= */

/**
 * @brief Write a 32-bit value to a timer register.
 *
 * @param base    Peripheral base address.
 * @param offset  Register byte offset (use TIMER_*_OFFSET macros).
 * @param value   Value to write.
 */
void timer_write_reg(uintptr_t base, uint32_t offset, uint32_t value);

/**
 * @brief Read a 32-bit value from a timer register.
 *
 * @param base    Peripheral base address.
 * @param offset  Register byte offset (use TIMER_*_OFFSET macros).
 * @return        Register value.
 */
uint32_t timer_read_reg(uintptr_t base, uint32_t offset);

/* =========================================================================
 * Initialisation
 * ========================================================================= */

/**
 * @brief Initialise the timer peripheral.
 *
 * Brings the timer to a known reset state, then programs the load value,
 * prescaler, and operating mode.  The timer is left disabled; call
 * timer_enable() to start counting.
 *
 * @param base      Peripheral base address.
 * @param load_val  Countdown reload value written to TIMER_LOAD.
 * @param prescale  8-bit prescale value (bits 11:4 of CTRL); effective clock
 *                  divisor = prescale + 1.  Range 0–255.
 * @param mode      Operating mode: TIMER_CTRL_MODE_REPEAT (0) for free-run,
 *                  TIMER_CTRL_MODE_ONESHOT (1) for one-shot.
 */
void timer_init(uintptr_t base, uint32_t load_val,
                uint8_t prescale, uint8_t mode);

/* =========================================================================
 * Enable / Disable
 * ========================================================================= */

/**
 * @brief Enable (start) the timer.
 *
 * Sets the EN bit in CTRL.  The timer begins counting from the current
 * LOAD value immediately.
 *
 * @param base  Peripheral base address.
 */
void timer_enable(uintptr_t base);

/**
 * @brief Disable (stop) the timer.
 *
 * Clears the EN bit in CTRL.  The counter freezes at its current value.
 *
 * @param base  Peripheral base address.
 */
void timer_disable(uintptr_t base);

/* =========================================================================
 * Load / Count
 * ========================================================================= */

/**
 * @brief Write a new countdown reload value to TIMER_LOAD.
 *
 * The new value takes effect on the next enable or reload event.
 *
 * @param base  Peripheral base address.
 * @param val   32-bit reload value.
 */
void timer_set_load(uintptr_t base, uint32_t val);

/**
 * @brief Read the current counter value from TIMER_COUNT (read-only).
 *
 * @param base  Peripheral base address.
 * @return      Current 32-bit counter value.
 */
uint32_t timer_get_count(uintptr_t base);

/* =========================================================================
 * Identification
 * ========================================================================= */

/** Return codes */
#define TIMER_OK      (0)   /**< success */
#define TIMER_ERR_ID  (-1)  /**< STD_ID type or STD_VERSION major does not match */

/**
 * @brief Check that @p base holds a timer this driver supports.
 *
 * Reads STD_ID (type code must be TIMER_TYPE_CODE) and STD_VERSION (major
 * version must be TIMER_VERSION_MAJOR).
 *
 * @param base  Peripheral base address.
 * @return      TIMER_OK, or TIMER_ERR_ID.
 */
int timer_check_id(uintptr_t base);

/* =========================================================================
 * Interrupt control (standard block: IRQ_STATUS / IRQ_ENABLE / IRQ_SET /
 * IRQ_OVF, cause TIMER_IRQ_UNDERFLOW, sticky)
 * ========================================================================= */

/**
 * @brief Enable the underflow interrupt (sets IRQ_ENABLE[UNDERFLOW]).
 *
 * irq_o is IRQ_STATUS & IRQ_ENABLE, registered (one cycle later).
 *
 * @param base  Peripheral base address.
 */
void timer_irq_enable(uintptr_t base);

/**
 * @brief Disable the underflow interrupt (clears IRQ_ENABLE[UNDERFLOW]).
 *
 * IRQ_STATUS still records underflows; only irq_o is masked.
 *
 * @param base  Peripheral base address.
 */
void timer_irq_disable(uintptr_t base);

/**
 * @brief Test whether an underflow is pending (IRQ_STATUS[UNDERFLOW]).
 *
 * @param base  Peripheral base address.
 * @return      Non-zero if pending, zero otherwise.
 */
int timer_irq_pending(uintptr_t base);

/**
 * @brief Clear a pending underflow (W1C to IRQ_STATUS[UNDERFLOW]).
 *
 * An underflow in the same cycle as the clear wins: the bit stays set.
 *
 * @param base  Peripheral base address.
 */
void timer_irq_clear(uintptr_t base);

/**
 * @brief Set IRQ_STATUS[UNDERFLOW] from software (IRQ_SET), e.g. to test the
 *        interrupt path.
 *
 * @param base  Peripheral base address.
 */
void timer_irq_force(uintptr_t base);

/**
 * @brief Test whether an overrun is recorded (IRQ_OVF[UNDERFLOW]).
 *
 * IRQ_OVF is set by hardware when an underflow occurs while
 * IRQ_STATUS[UNDERFLOW] is still set (the timer fired again before the
 * interrupt was cleared).
 *
 * @param base  Peripheral base address.
 * @return      Non-zero if an overrun has occurred, zero otherwise.
 */
int timer_ovf_pending(uintptr_t base);

/**
 * @brief Clear the overrun flag (W1C to IRQ_OVF[UNDERFLOW]).
 *
 * @param base  Peripheral base address.
 */
void timer_ovf_clear(uintptr_t base);

/* =========================================================================
 * Event output (evt_underflow_o, EVT_EN[0])
 * ========================================================================= */

/**
 * @brief Enable the underflow event output (sets EVT_EN[0]).
 *
 * When enabled, the peripheral drives a one-cycle pulse on evt_underflow_o
 * at every underflow without CPU involvement.
 *
 * @param base  Peripheral base address.
 */
void timer_event_enable(uintptr_t base);

/**
 * @brief Disable the underflow event output (clears EVT_EN[0]).
 *
 * @param base  Peripheral base address.
 */
void timer_event_disable(uintptr_t base);

/* =========================================================================
 * Status queries
 * ========================================================================= */

/**
 * @brief Test whether the timer is currently running (STATUS.ACTIVE, bit 1).
 *
 * STATUS.ACTIVE is a read-only hardware bit that reflects whether the
 * counter is actively decrementing.
 *
 * @param base  Peripheral base address.
 * @return      Non-zero if the timer is active, zero if it is stopped.
 */
int timer_is_active(uintptr_t base);

/* =========================================================================
 * Force-reload (RESTART)
 * ========================================================================= */

/**
 * @brief Force-reload the counter from LOAD without toggling EN (CTRL.RESTART).
 *
 * Writes the self-clearing RESTART command bit.  The counter reloads from
 * LOAD and the prescaler resets.  The timer continues running; EN is not
 * affected.  Has no effect if the timer is not running.
 *
 * @param base  Peripheral base address.
 */
void timer_restart(uintptr_t base);

/* =========================================================================
 * Standard control (STD_CTRL, STD_STAT)
 * ========================================================================= */

/**
 * @brief Soft reset of the timer core (STD_CTRL.SOFT_RST).
 *
 * Stops and clears the counter and clears IRQ_STATUS, IRQ_OVF and
 * STD_STAT.REG_ERR.  CTRL, LOAD, IRQ_ENABLE, EVT_EN and STD_CTRL keep their
 * values: with CTRL.EN still set the counter restarts from LOAD.
 *
 * @param base  Peripheral base address.
 */
void timer_soft_reset(uintptr_t base);

/**
 * @brief Select whether the counter stops while the CPU is halted
 *        (STD_CTRL.DBG_FREEZE_EN; reset value 1).
 *
 * @param base  Peripheral base address.
 * @param on    Non-zero: freeze on dbg_freeze_i.  Zero: keep counting.
 */
void timer_set_debug_freeze(uintptr_t base, int on);

/**
 * @brief Select whether register access errors are answered on the bus
 *        (STD_CTRL.ERR_EN; reset value 1).
 *
 * @param base  Peripheral base address.
 * @param on    Non-zero: error response.  Zero: OKAY response.
 */
void timer_set_err_en(uintptr_t base, int on);

/**
 * @brief Read and clear STD_STAT.REG_ERR (an access error has occurred).
 *
 * @param base  Peripheral base address.
 * @return      Non-zero if an access error was recorded since the last call.
 */
int timer_take_reg_err(uintptr_t base);

/* =========================================================================
 * Capture (race-free COUNT snapshot)
 * ========================================================================= */

/**
 * @brief Latch the current counter value into the CAPTURE register.
 *
 * Writes the self-clearing SNAPSHOT command bit in CTRL.  The hardware
 * latches the counter into CAPTURE two clock cycles after the write.  Read the captured value with timer_get_capture().
 *
 * @param base  Peripheral base address.
 */
void timer_snapshot(uintptr_t base);

/**
 * @brief Read the most recent captured counter value from TIMER_CAPTURE.
 *
 * The CAPTURE register holds the value latched by the last timer_snapshot()
 * call (or CTRL.SNAPSHOT write).  It is read-only and does not change until
 * another snapshot is triggered.
 *
 * @param base  Peripheral base address.
 * @return      Captured 32-bit counter value.
 */
uint32_t timer_get_capture(uintptr_t base);

#ifdef __cplusplus
}
#endif

#endif /* TIMER_H */
