/**
 * @file fifo_model.c
 * @brief Host-test model of the fifo_sync_<proto> register file (see fifo_model.h).
 */

#include <string.h>
#include "fifo_regs.h"
#include "fifo_model.h"

fifo_model_t fm;

#define IRQ_OVFL   (1u << FIFO_IRQ_OVERFLOW)
#define IRQ_UNFL   (1u << FIFO_IRQ_UNDERFLOW)
#define IRQ_CORR   (1u << FIFO_IRQ_ECC_CORR)
#define IRQ_UNC    (1u << FIFO_IRQ_ECC_UNCORR)
#define IRQ_STK    ((uint32_t)FIFO_IRQ_STICKY_MASK)
#define IRQ_ALL    (0x7Fu)

void fm_defaults(void)
{
    memset(&fm, 0, sizeof(fm));
    fm.base = 0x40010000u;
    fm.depth = 8u;
    fm.type_code = FIFO_TYPE_CODE;
    fm.ver_major = FIFO_VERSION_MAJOR;
    fm.ver_minor = FIFO_VERSION_MINOR;
    fm.ver_patch = FIFO_VERSION_PATCH;
    fm.busy_reads = 1u;
    fm_reset();
}

void fm_reset(void)
{
    memset(fm.mem, 0, sizeof(fm.mem));
    memset(fm.tag, 0, sizeof(fm.tag));
    memset(fm.ready, 0, sizeof(fm.ready));
    memset(fm.n_rd, 0, sizeof(fm.n_rd));
    memset(fm.n_wr, 0, sizeof(fm.n_wr));
    fm.rp = fm.count = fm.inj_arm = fm.status_stk = 0u;
    fm.thresh = FIFO_THRESH_AF_THRESH_SET(0u, fm.depth);
    fm.irq_en = fm.irq_stk = fm.irq_ovf = fm.std_ctrl = fm.std_stat = 0u;
    fm.dma_ctrl = fm.dma_stat = fm.ecc_corr = fm.ecc_unc = fm.busy_left = 0u;
    fm.now = 0u;
    fm.reg_errs = fm.stray = fm.width_errs = fm.overflows = fm.underflows = 0u;
    fm.soft_resets = fm.ctrl_multi = fm.n_access = 0u;
    fm.native_pop_on_level = 0u;
}

/* ---- FIFO state ---- */

static int head_valid(void)
{
    return (fm.count != 0u) && (fm.ready[fm.rp] <= fm.now);
}

static uint32_t clip(uint32_t v)
{
    return (v < fm.depth) ? v : fm.depth;
}

static void event(uint32_t irq_bit, uint32_t status_mask)
{
    fm.status_stk |= status_mask;
    if ((fm.irq_stk & irq_bit) != 0u) {
        fm.irq_ovf |= irq_bit;
    }
    fm.irq_stk |= irq_bit;
}

static void reg_error(void)
{
    fm.reg_errs++;
    fm.std_stat |= FIFO_STD_STAT_REG_ERR_MASK;
}

static void flush(void)
{
    fm.count = 0u;
    fm.rp = 0u;
}

static int push(uint64_t v)
{
    uint32_t wp;

    if (fm.count == fm.depth) {
        return 0;
    }
    wp = (fm.rp + fm.count) % fm.depth;
    fm.mem[wp] = fm.data64 ? v : (v & 0xFFFFFFFFu);
    fm.tag[wp] = fm.ecc_en ? fm.inj_arm : 0u;
    fm.ready[wp] = fm.now + fm.head_lag;
    fm.inj_arm = 0u;
    fm.count++;
    return 1;
}

static uint64_t pop(void)
{
    uint64_t v = fm.mem[fm.rp];
    uint32_t t = fm.tag[fm.rp];

    fm.rp = (fm.rp + 1u) % fm.depth;
    fm.count--;
    if (t == 1u) {
        event(IRQ_CORR, FIFO_STATUS_ECC_CORR_MASK);
        if (fm.ecc_corr < 0xFFFFu) {
            fm.ecc_corr++;
        }
    } else if (t == 2u) {
        event(IRQ_UNC, FIFO_STATUS_ECC_UNCORR_MASK);
        if (fm.ecc_unc < 0xFFFFu) {
            fm.ecc_unc++;
        }
        v ^= 0x3u;   /* two flipped bits reach the reader */
    }
    return v;
}

int fm_native_push(uint64_t v)
{
    return (fm.bus_side == 2u) ? push(v) : 0;
}

int fm_native_pop(uint64_t *v)
{
    if ((fm.bus_side != 1u) || !head_valid()) {
        return 0;
    }
    *v = pop();
    return 1;
}

void fm_dma_ack_err(uint32_t bits)
{
    fm.dma_stat |= bits & (FIFO_DMA_STAT_TX_ACK_ERR_MASK | FIFO_DMA_STAT_RX_ACK_ERR_MASK);
}

static uint32_t status_value(void)
{
    uint32_t v = fm.status_stk;

    if (!head_valid()) {
        v |= FIFO_STATUS_EMPTY_MASK;
    }
    if (fm.count == fm.depth) {
        v |= FIFO_STATUS_FULL_MASK;
    }
    if (fm.count <= clip(FIFO_THRESH_AE_THRESH_GET(fm.thresh))) {
        v |= FIFO_STATUS_ALMOST_EMPTY_MASK;
    }
    if (fm.count >= clip(FIFO_THRESH_AF_THRESH_GET(fm.thresh))) {
        v |= FIFO_STATUS_ALMOST_FULL_MASK;
    }
    return v;
}

static uint32_t irq_status(void)
{
    uint32_t s = status_value();
    uint32_t lvl = 0u;

    if ((s & FIFO_STATUS_EMPTY_MASK) == 0u) {
        lvl |= 1u << FIFO_IRQ_NOT_EMPTY;
    }
    if ((s & FIFO_STATUS_ALMOST_FULL_MASK) != 0u) {
        lvl |= 1u << FIFO_IRQ_ALMOST_FULL;
    }
    if ((s & FIFO_STATUS_ALMOST_EMPTY_MASK) != 0u) {
        lvl |= 1u << FIFO_IRQ_ALMOST_EMPTY;
    }
    return (fm.irq_stk & IRQ_STK) | (lvl & ~IRQ_STK);
}

static uint32_t options(void)
{
    if (fm.opt_override != 0u) {
        return fm.opt_override & 0xFFFFu;
    }
    return fm.bus_side | (fm.fwft << 2) | (fm.mem_style << 3) | (fm.ecc_en << 5) |
           (fm.data64 << 6) | (fm.has_dma << 7);
}

/* ---- DATA / PEEK ---- */

static uint64_t data_read(void)
{
    if (fm.bus_side == 1u) {
        reg_error();
        return 0u;
    }
    if (((fm.std_ctrl & FIFO_STD_CTRL_DBG_FREEZE_EN_MASK) != 0u) && fm.freeze_pin) {
        return head_valid() ? fm.mem[fm.rp] : 0u;   /* rd_peek rule */
    }
    if (!head_valid()) {
        fm.underflows++;
        event(IRQ_UNFL, FIFO_STATUS_UNDERFLOW_MASK);
        return 0u;
    }
    return pop();
}

static void data_write(uint64_t v)
{
    if (fm.bus_side == 2u) {
        reg_error();
        return;
    }
    if (!push(v)) {
        fm.overflows++;
        event(IRQ_OVFL, FIFO_STATUS_OVERFLOW_MASK);
    }
}

static uint64_t peek_value(void)
{
    if ((fm.bus_side == 1u) && (fm.fwft == 0u)) {
        return 0u;
    }
    return head_valid() ? fm.mem[fm.rp] : 0u;
}

/* ---- address decode ---- */

static int decode(uintptr_t addr, uint32_t *off)
{
    fm.now++;
    fm.n_access++;
    if ((addr < fm.base) || (addr >= fm.base + 0x1000u) || ((addr & 3u) != 0u)) {
        fm.stray++;
        return 0;
    }
    *off = (uint32_t)(addr - fm.base);
    return 1;
}

uint32_t fifo_model_rd32(uintptr_t addr)
{
    uint32_t off;
    uint32_t v = 0u;
    uint64_t pv;

    if (!decode(addr, &off)) {
        return 0xFFFFFFFFu;
    }
    fm.n_rd[off >> 2]++;
    switch (off) {
    case FIFO_DATA_OFFSET:
        if (fm.data64) {
            fm.width_errs++;
        }
        return (uint32_t)data_read();
    case FIFO_STATUS_OFFSET:   return status_value();
    case FIFO_LEVEL_OFFSET:
        for (v = 0u; v < fm.native_pop_on_level; v++) {
            (void)fm_native_pop(&pv);
        }
        return fm.count;
    case FIFO_CTRL_OFFSET:     return 0u;
    case FIFO_THRESH_OFFSET:   return fm.thresh;
    case FIFO_PEEK_OFFSET:
        if (fm.data64) {
            fm.width_errs++;
        }
        return (uint32_t)peek_value();
    case FIFO_CONFIG_OFFSET:
        return fm.depth | (fm.bus_side << 16) | (fm.fwft << 18) | (fm.mem_style << 19) |
               (fm.ecc_en << 21);
    case FIFO_ECC_CNT_OFFSET:  return fm.ecc_corr | (fm.ecc_unc << 16);
    case FIFO_STD_ID_OFFSET:   return (fm.type_code << 16) | options();
    case FIFO_STD_VERSION_OFFSET:
        return (fm.ver_major << 16) | (fm.ver_minor << 8) | fm.ver_patch;
    case FIFO_STD_PARAMS_OFFSET:
        return fm.has_dma | (1u << FIFO_STD_PARAMS_IRQ_W_LSB);
    case FIFO_STD_CTRL_OFFSET: return fm.std_ctrl;
    case FIFO_IRQ_STATUS_OFFSET: return irq_status();
    case FIFO_IRQ_ENABLE_OFFSET: return fm.irq_en;
    case FIFO_IRQ_SET_OFFSET:  reg_error(); return 0u;   /* write-only */
    case FIFO_IRQ_OVF_OFFSET:  return fm.irq_ovf;
    case FIFO_EVT_EN_OFFSET:
    case FIFO_EVT_MISS_OFFSET:
    case FIFO_OWNER_OFFSET:
    case 0xFF8u:
    case 0xFFCu:               return 0u;
    case FIFO_DMA_CTRL_OFFSET: return fm.has_dma ? fm.dma_ctrl : 0u;
    case FIFO_DMA_STAT_OFFSET:
        return fm.has_dma ? (fm.dma_stat | (fm.count << 16)) : 0u;
    case FIFO_STD_STAT_OFFSET:
        v = fm.std_stat;
        if (fm.busy_stuck || (fm.busy_left != 0u)) {
            v |= FIFO_STD_STAT_SOFT_RST_BUSY_MASK;
            if (fm.busy_left != 0u) {
                fm.busy_left--;
            }
        }
        return v;
    default:
        reg_error();
        return 0u;
    }
}

static void soft_reset(void)
{
    fm.soft_resets++;
    flush();
    fm.status_stk = fm.irq_stk = fm.irq_ovf = 0u;
    fm.ecc_corr = fm.ecc_unc = 0u;
    fm.dma_stat = 0u;
    fm.std_stat = 0u;
    fm.inj_arm = 0u;
    fm.busy_left = fm.busy_reads;
}

void fifo_model_wr32(uintptr_t addr, uint32_t val)
{
    uint32_t off;
    uint32_t bits;

    if (!decode(addr, &off)) {
        return;
    }
    fm.n_wr[off >> 2]++;
    switch (off) {
    case FIFO_DATA_OFFSET:
        if (fm.data64) {
            fm.width_errs++;
        }
        data_write(val);
        break;
    case FIFO_STATUS_OFFSET:
        fm.status_stk &= ~(val & 0x00000F00u);
        break;
    case FIFO_CTRL_OFFSET:
        bits = val & (FIFO_CTRL_CLEAR_MASK | FIFO_CTRL_ECC_INJ1_MASK | FIFO_CTRL_ECC_INJ2_MASK);
        if ((bits & (bits - 1u)) != 0u) {
            fm.ctrl_multi++;
        }
        if ((val & FIFO_CTRL_CLEAR_MASK) != 0u) {
            flush();
            fm.inj_arm = 0u;           /* CLEAR with ECC_INJ drops the arm */
        } else if (fm.ecc_en && ((val & FIFO_CTRL_ECC_INJ2_MASK) != 0u)) {
            fm.inj_arm = 2u;
        } else if (fm.ecc_en && ((val & FIFO_CTRL_ECC_INJ1_MASK) != 0u)) {
            fm.inj_arm = 1u;
        }
        break;
    case FIFO_THRESH_OFFSET:   fm.thresh = val; break;
    case FIFO_ECC_CNT_OFFSET:
        fm.ecc_corr &= ~(val & 0xFFFFu);
        fm.ecc_unc &= ~(val >> 16);
        break;
    case FIFO_STD_CTRL_OFFSET:
        fm.std_ctrl = val & (FIFO_STD_CTRL_DBG_FREEZE_EN_MASK | FIFO_STD_CTRL_ERR_EN_MASK);
        if ((val & FIFO_STD_CTRL_SOFT_RST_MASK) != 0u) {
            soft_reset();
        }
        break;
    case FIFO_IRQ_STATUS_OFFSET: fm.irq_stk &= ~(val & IRQ_STK); break;
    case FIFO_IRQ_ENABLE_OFFSET: fm.irq_en = val & IRQ_ALL; break;
    case FIFO_IRQ_SET_OFFSET:    fm.irq_stk |= val & IRQ_STK; break;
    case FIFO_IRQ_OVF_OFFSET:    fm.irq_ovf &= ~(val & IRQ_STK); break;
    case FIFO_EVT_EN_OFFSET:
    case FIFO_EVT_MISS_OFFSET:
    case FIFO_OWNER_OFFSET:
    case 0xFF8u:
    case 0xFFCu:
        break;
    case FIFO_DMA_CTRL_OFFSET:
        if (fm.has_dma) {
            fm.dma_ctrl = val & 0x0FFFFFFFu;
        }
        break;
    case FIFO_DMA_STAT_OFFSET:
        if (fm.has_dma) {
            fm.dma_stat &= ~(val & 3u);
        }
        break;
    case FIFO_STD_STAT_OFFSET:
        fm.std_stat &= ~(val & (FIFO_STD_STAT_FRAME_ERR_MASK | FIFO_STD_STAT_REG_ERR_MASK));
        break;
    default:                     /* read-only registers and unmapped offsets */
        reg_error();
        break;
    }
}

uint64_t fifo_model_rd64(uintptr_t addr)
{
    uint32_t off;

    if (!decode(addr, &off)) {
        return ~(uint64_t)0u;
    }
    fm.n_rd[off >> 2]++;
    if (!fm.data64 || ((off != FIFO_DATA_OFFSET) && (off != FIFO_PEEK_OFFSET))) {
        fm.width_errs++;
        return 0u;
    }
    return (off == FIFO_DATA_OFFSET) ? data_read() : peek_value();
}

void fifo_model_wr64(uintptr_t addr, uint64_t val)
{
    uint32_t off;

    if (!decode(addr, &off)) {
        return;
    }
    fm.n_wr[off >> 2]++;
    if (!fm.data64 || (off != FIFO_DATA_OFFSET)) {
        fm.width_errs++;
        return;
    }
    data_write(val);
}
