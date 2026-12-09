/**
 * @file test_fifo.c
 * @brief Host unit tests of the fifo driver against the register model (never shipped).
 *
 * Built by verification/tools/fw_fifo.py with -DFIFO_FW_HOST_TEST. Prints one
 * "PASS <name>" / "FAIL <name>: <detail>" row per check and a final "RESULT: PASS|FAIL";
 * exit status 1 when any check failed.
 */

#include <stdio.h>
#include <string.h>
#include "fifo.h"
#include "fifo_model.h"

static int n_fail;

static void check(const char *name, int ok, const char *detail)
{
    if (ok) {
        printf("PASS %s\n", name);
    } else {
        printf("FAIL %s: %s\n", name, detail);
        n_fail++;
    }
}

#define CHECK(name, cond) check((name), (cond), #cond)

#define OFF(o)  ((o) >> 2)

/* Fresh model with the given build parameters, initialised driver. */
static int setup(fifo_dev_t *dev, uint32_t depth, uint32_t side, uint32_t fwft,
                 uint32_t ecc, uint32_t d64, uint32_t dma, uint32_t lag)
{
    int rc;

    fm_defaults();
    fm.depth = depth;
    fm.bus_side = side;
    fm.fwft = fwft;
    fm.ecc_en = ecc;
    fm.mem_style = ecc ? 1u : 0u;
    fm.data64 = d64;
    fm.has_dma = dma;
    fm.head_lag = lag;
    fm_reset();
    rc = fifo_init(dev, fm.base);
    /* counters start after init */
    memset(fm.n_rd, 0, sizeof(fm.n_rd));
    memset(fm.n_wr, 0, sizeof(fm.n_wr));
    fm.reg_errs = fm.stray = fm.width_errs = fm.overflows = fm.underflows = 0u;
    fm.soft_resets = fm.ctrl_multi = 0u;
    return rc;
}

/* No register error, stray access, width error or refused access caused by the driver. */
static void clean(const char *name)
{
    char buf[160];

    snprintf(buf, sizeof(buf), "reg_errs %u stray %u width %u ovf %u unf %u ctrl_multi %u",
             fm.reg_errs, fm.stray, fm.width_errs, fm.overflows, fm.underflows,
             fm.ctrl_multi);
    check(name, (fm.reg_errs | fm.stray | fm.width_errs | fm.overflows | fm.underflows |
                 fm.ctrl_multi) == 0u, buf);
}

static void test_init(void)
{
    fifo_dev_t d;
    uint32_t i;
    int rc;

    /* identification and handle */
    fm_defaults();
    fm.depth = 12u;
    fm.bus_side = 2u;
    fm.fwft = 1u;
    fm.ecc_en = 1u;
    fm.mem_style = 2u;
    fm.has_dma = 1u;
    fm_reset();
    /* dirty state left by earlier software */
    fm.std_ctrl = FIFO_STD_CTRL_ERR_EN_MASK | FIFO_STD_CTRL_DBG_FREEZE_EN_MASK;
    for (i = 0u; i < 5u; i++) {
        (void)fm_native_push(i);
    }
    fm.status_stk = FIFO_FLAGS_MASK;
    fm.irq_stk = FIFO_IRQ_STICKY;
    fm.irq_ovf = FIFO_IRQ_STICKY;
    fm.irq_en = 0x7Fu;
    fm.thresh = 0x00030002u;
    fm.ecc_corr = 7u;
    fm.ecc_unc = 9u;
    fm.dma_ctrl = 0x123u;
    fm.dma_stat = 3u;
    fm.std_stat = FIFO_STD_STAT_REG_ERR_MASK;
    rc = fifo_init(&d, fm.base);
    CHECK("init/ok", rc == FIFO_OK);
    CHECK("init/handle", d.base == fm.base && d.depth == 12u && d.bus_side == 2u &&
          d.fwft == 1u && d.mem_style == 2u && d.ecc_en == 1u && d.data64 == 0u &&
          d.has_dma == 1u && d.timeout == FIFO_DEFAULT_TIMEOUT);
    CHECK("init/soft_reset", fm.soft_resets == 1u);
    CHECK("init/flushed", fm.count == 0u);
    CHECK("init/status_cleared", fm.status_stk == 0u && fm.irq_stk == 0u &&
          fm.irq_ovf == 0u && fm.ecc_corr == 0u && fm.ecc_unc == 0u && fm.dma_stat == 0u &&
          fm.std_stat == 0u);
    CHECK("init/std_ctrl_off", fm.std_ctrl == 0u);
    CHECK("init/thresh_default", fm.thresh == FIFO_THRESH_AF_THRESH_SET(0u, 12u));
    CHECK("init/irq_disabled", fm.irq_en == 0u);
    CHECK("init/dma_off", fm.dma_ctrl == 0u);
    CHECK("init/no_reg_error", fm.reg_errs == 0u && fm.stray == 0u);

    /* wrong type code: nothing written */
    fm_defaults();
    fm.type_code = 0x0011u;
    fm_reset();
    rc = fifo_init(&d, fm.base);
    for (i = 0u; i < 0x400u && fm.n_wr[i] == 0u; i++) {
    }
    CHECK("init/wrong_type", rc == FIFO_ERR_ID);
    CHECK("init/wrong_type_no_write", i == 0x400u);

    fm_defaults();
    fm.ver_major = FIFO_VERSION_MAJOR + 1u;
    fm_reset();
    rc = fifo_init(&d, fm.base);
    for (i = 0u; i < 0x400u && fm.n_wr[i] == 0u; i++) {
    }
    CHECK("init/wrong_major", rc == FIFO_ERR_ID && i == 0x400u);

    /* STD_ID options disagree with CONFIG (e.g. another IP's layout) */
    fm_defaults();
    fm.opt_override = 0x0001u;   /* BUS_SIDE 1, CONFIG says 0 */
    fm_reset();
    CHECK("init/options_mismatch", fifo_init(&d, fm.base) == FIFO_ERR_ID);
    fm_defaults();
    fm.has_dma = 1u;
    fm.opt_override = 0x0100u;   /* HAS_DMA option 0 vs STD_PARAMS 1 (bit 8 unused) */
    fm_reset();
    CHECK("init/dma_mismatch", fifo_init(&d, fm.base) == FIFO_ERR_ID);

    /* no device at the address: all ones */
    fm_defaults();
    CHECK("init/no_device", fifo_init(&d, fm.base + 0x10000u) == FIFO_ERR_ID);

    /* soft reset never completes */
    fm_defaults();
    fm.busy_stuck = 1;
    rc = fifo_init(&d, fm.base);
    CHECK("init/timeout", rc == FIFO_ERR_TIMEOUT);
    CHECK("init/timeout_polls", fm.n_rd[OFF(FIFO_STD_STAT_OFFSET)] == FIFO_DEFAULT_TIMEOUT);
    fm_defaults();
    fm.busy_reads = 3u;
    CHECK("init/busy_waited", fifo_init(&d, fm.base) == FIFO_OK &&
          fm.n_rd[OFF(FIFO_STD_STAT_OFFSET)] == 4u);

    CHECK("init/null", fifo_init(0, fm.base) == FIFO_ERR_ARG);
}

static void test_push_pop(void)
{
    fifo_dev_t d;
    uint32_t i;
    uint32_t v = 0u;
    int ok = 1;

    CHECK("data/setup", setup(&d, 8u, 0u, 0u, 0u, 0u, 0u, 0u) == FIFO_OK);
    for (i = 0u; i < 8u; i++) {
        ok &= fifo_push(&d, 0xA0000000u + i) == FIFO_OK;
    }
    CHECK("data/fill", ok && fifo_level(&d) == 8u);
    CHECK("data/push_full", fifo_push(&d, 0xDEADu) == FIFO_ERR_FULL);
    CHECK("data/push_full_no_write", fm.n_wr[OFF(FIFO_DATA_OFFSET)] == 8u);
    CHECK("data/peek", fifo_peek(&d, &v) == FIFO_OK && v == 0xA0000000u &&
          fifo_level(&d) == 8u);
    for (i = 0u; i < 8u; i++) {
        ok &= (fifo_pop(&d, &v) == FIFO_OK) && (v == 0xA0000000u + i);
    }
    CHECK("data/drain_order", ok);
    CHECK("data/pop_empty", fifo_pop(&d, &v) == FIFO_ERR_EMPTY);
    CHECK("data/peek_empty", fifo_peek(&d, &v) == FIFO_ERR_EMPTY);
    CHECK("data/pop_empty_no_read", fm.n_rd[OFF(FIFO_DATA_OFFSET)] == 8u);
    clean("data/clean");
    CHECK("data/null", fifo_pop(&d, 0) == FIFO_ERR_ARG && fifo_peek(&d, 0) == FIFO_ERR_ARG &&
          fifo_push(0, 1u) == FIFO_ERR_ARG && fifo_pop(0, &v) == FIFO_ERR_ARG);

    /* prefetch: the head becomes readable 3 accesses after the push */
    (void)setup(&d, 4u, 0u, 0u, 1u, 0u, 0u, 3u);
    (void)fifo_push(&d, 0x55u);
    for (i = 0u; i < 10u && fifo_pop(&d, &v) == FIFO_ERR_EMPTY; i++) {
    }
    CHECK("data/prefetch_lag", i > 0u && i < 10u && v == 0x55u);
    clean("data/prefetch_clean");
}

static void test_bufs(void)
{
    fifo_dev_t d;
    uint32_t src[10];
    uint32_t dst[10];
    uint32_t n = 0u;
    uint32_t i;
    uint64_t pv;
    int rc;

    for (i = 0u; i < 10u; i++) {
        src[i] = 0x100u + i;
    }
    (void)setup(&d, 8u, 0u, 0u, 0u, 0u, 0u, 0u);
    (void)fifo_push(&d, 0x99u);
    rc = fifo_write_buf(&d, src, 10u, &n);
    CHECK("buf/write_until_full", rc == FIFO_ERR_FULL && n == 7u && fm.count == 8u);
    CHECK("buf/write_level_reads", fm.n_rd[OFF(FIFO_LEVEL_OFFSET)] == 2u);
    CHECK("buf/write_no_status_per_entry", fm.n_rd[OFF(FIFO_STATUS_OFFSET)] == 1u);
    rc = fifo_read_buf(&d, dst, 10u, &n);
    CHECK("buf/read_until_empty", rc == FIFO_ERR_EMPTY && n == 8u && dst[0] == 0x99u &&
          dst[1] == 0x100u && dst[7] == 0x106u);
    clean("buf/clean");
    CHECK("buf/write_zero", fifo_write_buf(&d, src, 0u, &n) == FIFO_OK && n == 0u);
    CHECK("buf/null", fifo_write_buf(&d, 0, 2u, &n) == FIFO_ERR_ARG &&
          fifo_read_buf(&d, 0, 2u, &n) == FIFO_ERR_ARG);

    /* native reader frees room while the bus writes: LEVEL re-read */
    (void)setup(&d, 4u, 1u, 1u, 0u, 0u, 0u, 0u);
    fm.native_pop_on_level = 2u;
    rc = fifo_write_buf(&d, src, 6u, &n);
    CHECK("buf/write_refill", rc == FIFO_OK && n == 6u);
    clean("buf/refill_clean");

    /* native writer, entries still on their way: LEVEL 4, only 1 readable */
    (void)setup(&d, 4u, 2u, 1u, 1u, 0u, 0u, 6u);
    for (i = 0u; i < 4u; i++) {
        (void)fm_native_push(0x200u + i);
        fm.ready[i] = (i == 0u) ? 0u : ~(uint64_t)0u;
    }
    rc = fifo_read_buf(&d, dst, 4u, &n);
    CHECK("buf/read_prefetch", rc == FIFO_ERR_EMPTY && n == 1u && dst[0] == 0x200u);
    clean("buf/read_prefetch_clean");
    (void)pv;
}

static void test_direction_width(void)
{
    fifo_dev_t d;
    uint32_t v = 0u;
    uint32_t n = 0u;
    uint64_t w = 0u;
    uint32_t src[2] = {1u, 2u};

    /* BUS_SIDE 2: the bus only pops */
    (void)setup(&d, 4u, 2u, 1u, 0u, 0u, 0u, 0u);
    CHECK("dir/push_on_pop_side", fifo_push(&d, 1u) == FIFO_ERR_DIR);
    CHECK("dir/write_buf_on_pop_side", fifo_write_buf(&d, src, 2u, &n) == FIFO_ERR_DIR &&
          n == 0u);
    (void)fm_native_push(0x77u);
    CHECK("dir/pop_side_pop", fifo_pop(&d, &v) == FIFO_OK && v == 0x77u);
    clean("dir/pop_side_clean");

    /* BUS_SIDE 1: the bus only pushes; PEEK only with FWFT 1 */
    (void)setup(&d, 4u, 1u, 0u, 0u, 0u, 0u, 0u);
    (void)fifo_push(&d, 0x66u);
    CHECK("dir/pop_on_push_side", fifo_pop(&d, &v) == FIFO_ERR_DIR);
    CHECK("dir/read_buf_on_push_side", fifo_read_buf(&d, &v, 1u, &n) == FIFO_ERR_DIR);
    CHECK("dir/peek_fwft0", fifo_peek(&d, &v) == FIFO_ERR_UNSUPPORTED);
    clean("dir/push_side_clean");
    (void)setup(&d, 4u, 1u, 1u, 0u, 0u, 0u, 0u);
    (void)fifo_push(&d, 0x65u);
    CHECK("dir/peek_fwft1", fifo_peek(&d, &v) == FIFO_OK && v == 0x65u);

    /* 64-bit instance */
    (void)setup(&d, 4u, 0u, 0u, 0u, 1u, 0u, 0u);
    CHECK("width/push32_on_64", fifo_push(&d, 1u) == FIFO_ERR_WIDTH);
    CHECK("width/pop32_on_64", fifo_pop(&d, &v) == FIFO_ERR_WIDTH);
    CHECK("width/peek32_on_64", fifo_peek(&d, &v) == FIFO_ERR_WIDTH);
    CHECK("width/buf_on_64", fifo_write_buf(&d, src, 2u, &n) == FIFO_ERR_WIDTH);
    CHECK("width/push64", fifo_push64(&d, 0x0123456789ABCDEFull) == FIFO_OK);
    CHECK("width/peek64", fifo_peek64(&d, &w) == FIFO_OK && w == 0x0123456789ABCDEFull);
    CHECK("width/pop64", fifo_pop64(&d, &w) == FIFO_OK && w == 0x0123456789ABCDEFull);
    CHECK("width/pop64_empty", fifo_pop64(&d, &w) == FIFO_ERR_EMPTY);
    clean("width/clean64");
    (void)setup(&d, 2u, 0u, 0u, 0u, 1u, 0u, 0u);
    (void)fifo_push64(&d, 1u);
    (void)fifo_push64(&d, 2u);
    CHECK("width/push64_full", fifo_push64(&d, 3u) == FIFO_ERR_FULL);
    clean("width/full64_clean");

    /* 32-bit instance refuses the 64-bit calls */
    (void)setup(&d, 4u, 0u, 0u, 0u, 0u, 0u, 0u);
    CHECK("width/push64_on_32", fifo_push64(&d, 1u) == FIFO_ERR_WIDTH);
    CHECK("width/pop64_on_32", fifo_pop64(&d, &w) == FIFO_ERR_WIDTH);
    CHECK("width/peek64_on_32", fifo_peek64(&d, &w) == FIFO_ERR_WIDTH);
    clean("width/clean32");
}

static void test_ctrl(void)
{
    fifo_dev_t d;
    uint32_t v = 0u;
    uint32_t c = 0u;
    uint32_t u = 0u;
    uint32_t i;

    /* CLEAR keeps the sticky flags */
    (void)setup(&d, 8u, 0u, 0u, 1u, 0u, 0u, 0u);
    for (i = 0u; i < 8u; i++) {
        (void)fifo_push(&d, i);
    }
    fifo_write_reg(d.base, FIFO_DATA_OFFSET, 9u);          /* deliberate overflow */
    CHECK("ctrl/flag_overflow", fifo_get_flags(&d) == FIFO_STATUS_OVERFLOW_MASK);
    CHECK("ctrl/clear", fifo_clear(&d) == FIFO_OK && fifo_level(&d) == 0u &&
          fifo_get_flags(&d) == FIFO_STATUS_OVERFLOW_MASK);
    fifo_write_reg(d.base, FIFO_DATA_OFFSET, 0u);
    (void)fifo_read_reg(d.base, FIFO_DATA_OFFSET);
    (void)fifo_read_reg(d.base, FIFO_DATA_OFFSET);           /* deliberate underflow */
    CHECK("ctrl/clear_one_flag", fifo_clear_flags(&d, FIFO_STATUS_OVERFLOW_MASK) == FIFO_OK &&
          fifo_get_flags(&d) == FIFO_STATUS_UNDERFLOW_MASK);
    CHECK("ctrl/clear_flags_arg", fifo_clear_flags(&d, FIFO_STATUS_EMPTY_MASK) == FIFO_ERR_ARG);

    /* thresholds */
    CHECK("thresh/set", fifo_set_thresholds(&d, 2u, 6u) == FIFO_OK &&
          fm.thresh == ((6u << 16) | 2u));
    CHECK("thresh/limits", fifo_set_thresholds(&d, 0u, 8u) == FIFO_OK &&
          fifo_set_thresholds(&d, 9u, 8u) == FIFO_ERR_ARG &&
          fifo_set_thresholds(&d, 0u, 9u) == FIFO_ERR_ARG && fm.thresh == (8u << 16));
    (void)fifo_set_thresholds(&d, 1u, 3u);
    (void)fifo_push(&d, 1u);
    v = fifo_status(&d);
    CHECK("thresh/almost_empty", (v & FIFO_STATUS_ALMOST_EMPTY_MASK) != 0u &&
          (v & FIFO_STATUS_ALMOST_FULL_MASK) == 0u);

    /* ECC: injection, flags, counters; CTRL never carries two bits */
    (void)setup(&d, 8u, 0u, 0u, 1u, 0u, 0u, 0u);
    CHECK("ecc/inject1", fifo_ecc_inject(&d, 1u) == FIFO_OK && fifo_push(&d, 0x10u) == FIFO_OK &&
          fifo_pop(&d, &v) == FIFO_OK && v == 0x10u &&
          fifo_get_flags(&d) == FIFO_STATUS_ECC_CORR_MASK);
    CHECK("ecc/inject2", fifo_ecc_inject(&d, 2u) == FIFO_OK && fifo_push(&d, 0x20u) == FIFO_OK &&
          fifo_pop(&d, &v) == FIFO_OK &&
          (fifo_get_flags(&d) & FIFO_STATUS_ECC_UNCORR_MASK) != 0u);
    (void)fifo_ecc_inject(&d, 1u);
    (void)fifo_push(&d, 0x11u);
    (void)fifo_pop(&d, &v);
    CHECK("ecc/counts", fifo_ecc_counts(&d, &c, &u) == FIFO_OK && c == 2u && u == 1u);
    CHECK("ecc/clear_counts", fifo_ecc_clear_counts(&d) == FIFO_OK &&
          fifo_ecc_counts(&d, &c, &u) == FIFO_OK && c == 0u && u == 0u);
    CHECK("ecc/bits_arg", fifo_ecc_inject(&d, 0u) == FIFO_ERR_ARG &&
          fifo_ecc_inject(&d, 3u) == FIFO_ERR_ARG);
    (void)fifo_ecc_inject(&d, 2u);
    (void)fifo_clear(&d);
    (void)fifo_push(&d, 0x30u);
    (void)fifo_clear_flags(&d, FIFO_FLAGS_MASK);
    (void)fifo_pop(&d, &v);
    CHECK("ecc/clear_drops_arm", v == 0x30u && fifo_get_flags(&d) == 0u);
    clean("ecc/clean");
    (void)setup(&d, 8u, 0u, 0u, 0u, 0u, 0u, 0u);
    CHECK("ecc/noecc", fifo_ecc_inject(&d, 1u) == FIFO_ERR_NOECC &&
          fifo_ecc_counts(&d, &c, &u) == FIFO_ERR_NOECC &&
          fifo_ecc_clear_counts(&d) == FIFO_ERR_NOECC && fm.n_wr[OFF(FIFO_CTRL_OFFSET)] == 0u);
}

static void test_reset_debug(void)
{
    fifo_dev_t d;
    uint32_t v = 0u;
    uint32_t a;
    uint32_t b;
    uint32_t c;

    (void)setup(&d, 8u, 0u, 0u, 0u, 0u, 0u, 0u);
    CHECK("dbg/err_en_on", fifo_set_err_en(&d, 1) == FIFO_OK &&
          fm.std_ctrl == FIFO_STD_CTRL_ERR_EN_MASK);
    CHECK("dbg/freeze_on", fifo_set_dbg_freeze(&d, 1) == FIFO_OK &&
          fm.std_ctrl == (FIFO_STD_CTRL_ERR_EN_MASK | FIFO_STD_CTRL_DBG_FREEZE_EN_MASK));
    CHECK("dbg/err_en_off", fifo_set_err_en(&d, 0) == FIFO_OK &&
          fm.std_ctrl == FIFO_STD_CTRL_DBG_FREEZE_EN_MASK);
    CHECK("dbg/no_soft_reset", fm.soft_resets == 0u);

    /* frozen: a pop returns the head and keeps it */
    (void)fifo_push(&d, 0x42u);
    fm.freeze_pin = 1;
    CHECK("dbg/frozen_pop", fifo_pop(&d, &v) == FIFO_OK && v == 0x42u && fifo_level(&d) == 1u);
    fm.freeze_pin = 0;

    /* soft reset: status cleared, STD_CTRL kept */
    (void)fifo_set_thresholds(&d, 1u, 5u);
    fifo_write_reg(d.base, FIFO_LEVEL_OFFSET, 0u);      /* deliberate RO write */
    CHECK("reset/soft", fifo_soft_reset(&d) == FIFO_OK && fm.soft_resets == 1u &&
          fifo_level(&d) == 0u && fm.std_stat == 0u);
    CHECK("reset/keeps_ctrl", fm.std_ctrl == FIFO_STD_CTRL_DBG_FREEZE_EN_MASK &&
          fm.thresh == ((5u << 16) | 1u));

    /* register access error */
    fifo_write_reg(d.base, FIFO_CONFIG_OFFSET, 0u);
    CHECK("dbg/reg_error_seen", fifo_take_reg_error(&d) == 1);
    CHECK("dbg/reg_error_cleared", fifo_take_reg_error(&d) == 0);

    /* version */
    CHECK("dbg/version", fifo_get_version(&d, &a, &b, &c) == FIFO_OK &&
          a == FIFO_VERSION_MAJOR && b == FIFO_VERSION_MINOR && c == FIFO_VERSION_PATCH &&
          fifo_get_version(&d, 0, 0, 0) == FIFO_OK);
    CHECK("dbg/null", fifo_soft_reset(0) == FIFO_ERR_ARG && fifo_clear(0) == FIFO_ERR_ARG &&
          fifo_set_err_en(0, 1) == FIFO_ERR_ARG && fifo_take_reg_error(0) == FIFO_ERR_ARG &&
          fifo_get_version(0, &a, &b, &c) == FIFO_ERR_ARG && fifo_level(0) == 0u &&
          fifo_status(0) == 0u && fifo_get_flags(0) == 0u);
}

static void test_irq(void)
{
    fifo_dev_t d;
    uint32_t ne = 1u << FIFO_IRQ_NOT_EMPTY;
    uint32_t ov = 1u << FIFO_IRQ_OVERFLOW;
    uint32_t un = 1u << FIFO_IRQ_UNDERFLOW;
    uint32_t i;

    (void)setup(&d, 2u, 0u, 0u, 0u, 0u, 0u, 0u);
    CHECK("irq/enable", fifo_irq_enable(&d, ne) == FIFO_OK &&
          fifo_irq_enable(&d, ov) == FIFO_OK && fm.irq_en == (ne | ov));
    CHECK("irq/disable", fifo_irq_disable(&d, ne) == FIFO_OK && fm.irq_en == ov);
    CHECK("irq/enable_arg", fifo_irq_enable(&d, 0x80u) == FIFO_ERR_ARG &&
          fifo_irq_disable(&d, 0x100u) == FIFO_ERR_ARG);
    (void)fifo_irq_enable(&d, ne);
    (void)fifo_push(&d, 1u);
    CHECK("irq/pending_level", fifo_irq_pending(&d) == ne);
    (void)fifo_push(&d, 2u);
    for (i = 0u; i < 2u; i++) {
        fifo_write_reg(d.base, FIFO_DATA_OFFSET, 3u);   /* two deliberate overflows */
    }
    CHECK("irq/pending_sticky", fifo_irq_pending(&d) == (ne | ov));
    CHECK("irq/overflow", fifo_irq_overflow(&d) == ov);
    CHECK("irq/clear_level_arg", fifo_irq_clear(&d, ne) == FIFO_ERR_ARG);
    CHECK("irq/clear", fifo_irq_clear(&d, ov) == FIFO_OK && fifo_irq_pending(&d) == ne &&
          fifo_irq_overflow(&d) == 0u);
    CHECK("irq/raise", fifo_irq_raise(&d, un) == FIFO_OK && fm.irq_stk == un &&
          fifo_irq_raise(&d, ne) == FIFO_ERR_ARG);
    CHECK("irq/no_irq_set_read", fm.n_rd[OFF(FIFO_IRQ_SET_OFFSET)] == 0u);
    CHECK("irq/null", fifo_irq_pending(0) == 0u && fifo_irq_overflow(0) == 0u &&
          fifo_irq_clear(0, ov) == FIFO_ERR_ARG && fifo_irq_raise(0, ov) == FIFO_ERR_ARG);
}

static void test_dma(void)
{
    fifo_dev_t d;
    uint32_t e = 0u;

    (void)setup(&d, 8u, 0u, 0u, 0u, 0u, 0u, 0u);
    CHECK("dma/nodma", fifo_dma_config(&d, 1, 0, 1u, 0u, 0u) == FIFO_ERR_NODMA &&
          fifo_dma_take_errors(&d, &e) == FIFO_ERR_NODMA);

    (void)setup(&d, 8u, 0u, 0u, 0u, 0u, 1u, 0u);
    CHECK("dma/config", fifo_dma_config(&d, 1, 1, 8u, 3u, 5u) == FIFO_OK &&
          fm.dma_ctrl == (1u | 2u | (3u << 2) | (3u << 4) | (5u << 16)));
    CHECK("dma/burst_codes", fifo_dma_config(&d, 1, 0, 1u, 0u, 0u) == FIFO_OK &&
          fm.dma_ctrl == 1u && fifo_dma_config(&d, 0, 1, 2u, 0u, 0u) == FIFO_OK &&
          fm.dma_ctrl == (2u | (1u << 2)) && fifo_dma_config(&d, 0, 0, 4u, 0u, 0u) == FIFO_OK &&
          fm.dma_ctrl == (2u << 2));
    CHECK("dma/burst_arg", fifo_dma_config(&d, 1, 0, 3u, 0u, 0u) == FIFO_ERR_ARG &&
          fifo_dma_config(&d, 1, 0, 16u, 0u, 0u) == FIFO_ERR_ARG);
    CHECK("dma/wm_arg", fifo_dma_config(&d, 1, 0, 1u, 9u, 0u) == FIFO_ERR_ARG &&
          fifo_dma_config(&d, 1, 0, 1u, 0u, 9u) == FIFO_ERR_ARG &&
          fifo_dma_config(&d, 1, 0, 1u, 8u, 8u) == FIFO_OK);
    CHECK("dma/errors_none", fifo_dma_take_errors(&d, &e) == FIFO_OK && e == 0u &&
          fm.n_wr[OFF(FIFO_DMA_STAT_OFFSET)] == 0u);
    fm_dma_ack_err(FIFO_DMA_STAT_RX_ACK_ERR_MASK);
    CHECK("dma/errors", fifo_dma_take_errors(&d, &e) == FIFO_OK &&
          e == FIFO_DMA_STAT_RX_ACK_ERR_MASK && fm.dma_stat == 0u);
    clean("dma/clean");

    (void)setup(&d, 8u, 2u, 1u, 0u, 0u, 1u, 0u);
    CHECK("dma/tx_on_pop_side", fifo_dma_config(&d, 1, 0, 1u, 0u, 0u) == FIFO_ERR_DIR &&
          fifo_dma_config(&d, 0, 1, 1u, 0u, 0u) == FIFO_OK);
    (void)setup(&d, 8u, 1u, 0u, 0u, 0u, 1u, 0u);
    CHECK("dma/rx_on_push_side", fifo_dma_config(&d, 0, 1, 1u, 0u, 0u) == FIFO_ERR_DIR &&
          fifo_dma_config(&d, 1, 0, 1u, 0u, 0u) == FIFO_OK);
    CHECK("dma/null", fifo_dma_config(0, 1, 0, 1u, 0u, 0u) == FIFO_ERR_ARG &&
          fifo_dma_take_errors(&d, 0) == FIFO_ERR_ARG);
}

int main(void)
{
    test_init();
    test_push_pop();
    test_bufs();
    test_direction_width();
    test_ctrl();
    test_reset_debug();
    test_irq();
    test_dma();
    printf("RESULT: %s (%d failed)\n", n_fail ? "FAIL" : "PASS", n_fail);
    return n_fail ? 1 : 0;
}
