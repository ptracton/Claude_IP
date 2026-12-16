/**
 * @file timer.c
 * @brief Timer IP device driver — C99 bare-metal implementation.
 *
 * All register accesses go through the MMIO_READ32 / MMIO_WRITE32 macros
 * defined in platform.h.  No OS, RTOS, or dynamic-allocation dependencies.
 * No magic numbers: every bit position and mask comes from timer_regs.h.
 */

#include "timer.h"
#include "platform.h"

/* =========================================================================
 * Internal helper — compute absolute register address
 * ========================================================================= */

/**
 * @brief Compute the absolute address of a register given base + offset.
 *
 * The cast chain (uintptr_t)(base) + (uintptr_t)(offset) keeps the
 * arithmetic in the integer domain before the final volatile-pointer cast
 * inside MMIO_READ32 / MMIO_WRITE32.
 */
#define TIMER_REG_ADDR(base, offset) ((uintptr_t)(base) + (uintptr_t)(offset))

/* =========================================================================
 * Raw register access
 * ========================================================================= */

/**
 * @brief Write a 32-bit value to a timer register.
 */
void timer_write_reg(uintptr_t base, uint32_t offset, uint32_t value)
{
    MMIO_WRITE32(TIMER_REG_ADDR(base, offset), value);
}

/**
 * @brief Read a 32-bit value from a timer register.
 */
uint32_t timer_read_reg(uintptr_t base, uint32_t offset)
{
    return MMIO_READ32(TIMER_REG_ADDR(base, offset));
}

/* =========================================================================
 * Initialisation
 * ========================================================================= */

/**
 * @brief Initialise the timer peripheral to a known state.
 *
 * Sequence:
 *  1. Disable the timer (clear EN) and write reset defaults to CTRL.
 *  2. Write the load value.
 *  3. Program prescaler and mode into CTRL (timer still disabled).
 *  4. Clear any stale interrupt in IRQ_STATUS and IRQ_OVF.
 */
void timer_init(uintptr_t base, uint32_t load_val,
                uint8_t prescale, uint8_t mode)
{
    uint32_t ctrl;

    /* Step 1: disable and reset the control register. */
    MMIO_WRITE32(TIMER_REG_ADDR(base, TIMER_CTRL_OFFSET),
                 TIMER_CTRL_RESET);

    /* Step 2: program the reload value. */
    MMIO_WRITE32(TIMER_REG_ADDR(base, TIMER_LOAD_OFFSET), load_val);

    /* Step 3: build CTRL with prescaler and mode; EN stays 0. */
    ctrl = TIMER_CTRL_RESET;
    ctrl = TIMER_CTRL_PRESCALE_SET(ctrl, (uint32_t)prescale);
    ctrl = TIMER_CTRL_MODE_SET(ctrl, (uint32_t)mode);
    MMIO_WRITE32(TIMER_REG_ADDR(base, TIMER_CTRL_OFFSET), ctrl);

    /* Step 4: clear any stale interrupt and overrun (W1C). */
    MMIO_WRITE32(TIMER_REG_ADDR(base, TIMER_IRQ_STATUS_OFFSET),
                 TIMER_IRQ_STATUS_CAUSE_MASK);
    MMIO_WRITE32(TIMER_REG_ADDR(base, TIMER_IRQ_OVF_OFFSET),
                 TIMER_IRQ_OVF_OVF_MASK);
}

/* =========================================================================
 * Enable / Disable
 * ========================================================================= */

/**
 * @brief Enable (start) the timer by setting CTRL.EN.
 */
void timer_enable(uintptr_t base)
{
    uint32_t ctrl = MMIO_READ32(TIMER_REG_ADDR(base, TIMER_CTRL_OFFSET));
    ctrl = TIMER_CTRL_EN_SET(ctrl, 1U);
    MMIO_WRITE32(TIMER_REG_ADDR(base, TIMER_CTRL_OFFSET), ctrl);
}

/**
 * @brief Disable (stop) the timer by clearing CTRL.EN.
 */
void timer_disable(uintptr_t base)
{
    uint32_t ctrl = MMIO_READ32(TIMER_REG_ADDR(base, TIMER_CTRL_OFFSET));
    ctrl = TIMER_CTRL_EN_SET(ctrl, 0U);
    MMIO_WRITE32(TIMER_REG_ADDR(base, TIMER_CTRL_OFFSET), ctrl);
}

/* =========================================================================
 * Load / Count
 * ========================================================================= */

/**
 * @brief Write a new countdown reload value to TIMER_LOAD.
 */
void timer_set_load(uintptr_t base, uint32_t val)
{
    MMIO_WRITE32(TIMER_REG_ADDR(base, TIMER_LOAD_OFFSET), val);
}

/**
 * @brief Read the current counter value from TIMER_COUNT (read-only register).
 */
uint32_t timer_get_count(uintptr_t base)
{
    return MMIO_READ32(TIMER_REG_ADDR(base, TIMER_COUNT_OFFSET));
}

/* =========================================================================
 * Internal helper — read-modify-write of one register
 * ========================================================================= */

static void timer_rmw(uintptr_t base, uint32_t offset, uint32_t mask, int on)
{
    uint32_t v = MMIO_READ32(TIMER_REG_ADDR(base, offset));
    v = on ? (v | mask) : (v & ~mask);
    MMIO_WRITE32(TIMER_REG_ADDR(base, offset), v);
}

/* =========================================================================
 * Identification
 * ========================================================================= */

/**
 * @brief Check STD_ID type code and STD_VERSION major version.
 */
int timer_check_id(uintptr_t base)
{
    uint32_t id  = MMIO_READ32(TIMER_REG_ADDR(base, TIMER_STD_ID_OFFSET));
    uint32_t ver = MMIO_READ32(TIMER_REG_ADDR(base, TIMER_STD_VERSION_OFFSET));

    if ((TIMER_STD_ID_TYPE_GET(id) != TIMER_TYPE_CODE) ||
        (TIMER_STD_VERSION_MAJOR_GET(ver) != TIMER_VERSION_MAJOR)) {
        return TIMER_ERR_ID;
    }
    return TIMER_OK;
}

/* =========================================================================
 * Interrupt control
 * ========================================================================= */

/**
 * @brief Enable the underflow interrupt (IRQ_ENABLE[UNDERFLOW] = 1).
 */
void timer_irq_enable(uintptr_t base)
{
    timer_rmw(base, TIMER_IRQ_ENABLE_OFFSET, (1UL << TIMER_IRQ_UNDERFLOW), 1);
}

/**
 * @brief Disable the underflow interrupt (IRQ_ENABLE[UNDERFLOW] = 0).
 */
void timer_irq_disable(uintptr_t base)
{
    timer_rmw(base, TIMER_IRQ_ENABLE_OFFSET, (1UL << TIMER_IRQ_UNDERFLOW), 0);
}

/**
 * @brief Return non-zero if IRQ_STATUS[UNDERFLOW] is set.
 */
int timer_irq_pending(uintptr_t base)
{
    uint32_t st = MMIO_READ32(TIMER_REG_ADDR(base, TIMER_IRQ_STATUS_OFFSET));
    return (int)((st >> TIMER_IRQ_UNDERFLOW) & 1U);
}

/**
 * @brief Clear IRQ_STATUS[UNDERFLOW] (W1C).
 */
void timer_irq_clear(uintptr_t base)
{
    MMIO_WRITE32(TIMER_REG_ADDR(base, TIMER_IRQ_STATUS_OFFSET), (1UL << TIMER_IRQ_UNDERFLOW));
}

/**
 * @brief Set IRQ_STATUS[UNDERFLOW] from software (IRQ_SET, write-only).
 */
void timer_irq_force(uintptr_t base)
{
    MMIO_WRITE32(TIMER_REG_ADDR(base, TIMER_IRQ_SET_OFFSET), (1UL << TIMER_IRQ_UNDERFLOW));
}

/**
 * @brief Return non-zero if IRQ_OVF[UNDERFLOW] is set.
 */
int timer_ovf_pending(uintptr_t base)
{
    uint32_t ovf = MMIO_READ32(TIMER_REG_ADDR(base, TIMER_IRQ_OVF_OFFSET));
    return (int)((ovf >> TIMER_IRQ_UNDERFLOW) & 1U);
}

/**
 * @brief Clear IRQ_OVF[UNDERFLOW] (W1C).
 */
void timer_ovf_clear(uintptr_t base)
{
    MMIO_WRITE32(TIMER_REG_ADDR(base, TIMER_IRQ_OVF_OFFSET), (1UL << TIMER_IRQ_UNDERFLOW));
}

/* =========================================================================
 * Event output
 * ========================================================================= */

/**
 * @brief Enable evt_underflow_o (EVT_EN[0] = 1).
 */
void timer_event_enable(uintptr_t base)
{
    timer_rmw(base, TIMER_EVT_EN_OFFSET, 1UL, 1);
}

/**
 * @brief Disable evt_underflow_o (EVT_EN[0] = 0).
 */
void timer_event_disable(uintptr_t base)
{
    timer_rmw(base, TIMER_EVT_EN_OFFSET, 1UL, 0);
}

/* =========================================================================
 * Status queries
 * ========================================================================= */

/**
 * @brief Return non-zero if the timer is actively counting (STATUS.ACTIVE).
 */
int timer_is_active(uintptr_t base)
{
    uint32_t status = MMIO_READ32(TIMER_REG_ADDR(base, TIMER_STATUS_OFFSET));
    return (int)TIMER_STATUS_ACTIVE_GET(status);
}

/* =========================================================================
 * Force-reload (RESTART)
 * ========================================================================= */

/**
 * @brief Force-reload the counter from LOAD without toggling EN.
 *
 * Writes the self-clearing RESTART bit in CTRL (RESTART reads 0, so the
 * read-modify-write does not repeat an earlier command).
 */
void timer_restart(uintptr_t base)
{
    uint32_t ctrl = MMIO_READ32(TIMER_REG_ADDR(base, TIMER_CTRL_OFFSET));
    MMIO_WRITE32(TIMER_REG_ADDR(base, TIMER_CTRL_OFFSET),
                 ctrl | TIMER_CTRL_RESTART_MASK);
}

/* =========================================================================
 * Standard control
 * ========================================================================= */

/**
 * @brief Soft reset of the core (STD_CTRL.SOFT_RST, self-clearing).
 */
void timer_soft_reset(uintptr_t base)
{
    timer_rmw(base, TIMER_STD_CTRL_OFFSET, TIMER_STD_CTRL_SOFT_RST_MASK, 1);
}

/**
 * @brief STD_CTRL.DBG_FREEZE_EN.
 */
void timer_set_debug_freeze(uintptr_t base, int on)
{
    timer_rmw(base, TIMER_STD_CTRL_OFFSET, TIMER_STD_CTRL_DBG_FREEZE_EN_MASK, on);
}

/**
 * @brief STD_CTRL.ERR_EN.
 */
void timer_set_err_en(uintptr_t base, int on)
{
    timer_rmw(base, TIMER_STD_CTRL_OFFSET, TIMER_STD_CTRL_ERR_EN_MASK, on);
}

/**
 * @brief Read STD_STAT.REG_ERR and clear it (W1C) if set.
 */
int timer_take_reg_err(uintptr_t base)
{
    uint32_t st = MMIO_READ32(TIMER_REG_ADDR(base, TIMER_STD_STAT_OFFSET));
    if (TIMER_STD_STAT_REG_ERR_GET(st) != 0U) {
        MMIO_WRITE32(TIMER_REG_ADDR(base, TIMER_STD_STAT_OFFSET),
                     TIMER_STD_STAT_REG_ERR_MASK);
        return 1;
    }
    return 0;
}

/* =========================================================================
 * Capture (race-free COUNT snapshot)
 * ========================================================================= */

/**
 * @brief Latch the current counter value into the CAPTURE register.
 *
 * Writes the self-clearing SNAPSHOT command bit in CTRL.
 */
void timer_snapshot(uintptr_t base)
{
    uint32_t ctrl = MMIO_READ32(TIMER_REG_ADDR(base, TIMER_CTRL_OFFSET));
    MMIO_WRITE32(TIMER_REG_ADDR(base, TIMER_CTRL_OFFSET),
                 ctrl | TIMER_CTRL_SNAPSHOT_MASK);
}

/**
 * @brief Read the most recent captured counter value from TIMER_CAPTURE.
 */
uint32_t timer_get_capture(uintptr_t base)
{
    return MMIO_READ32(TIMER_REG_ADDR(base, TIMER_CAPTURE_OFFSET));
}
