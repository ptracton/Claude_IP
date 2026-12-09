/**
 * @file fifo_access.h
 * @brief Register accessors of the fifo driver (private to firmware/src/).
 *
 * Target builds: MMIO_READ32 / MMIO_WRITE32 from platform.h (the common stub, or your
 * port of it). 64-bit DATA / PEEK accesses use MMIO_READ64 / MMIO_WRITE64 when the
 * platform defines them, as ONE 64-bit bus access each; the common platform.h does not,
 * so the 64-bit calls report FIFO_ERR_UNSUPPORTED there.
 *
 * Host unit tests (-DFIFO_FW_HOST_TEST, firmware/test/): every access goes to the register
 * model in firmware/test/fifo_model.c. Never shipped.
 */

#ifndef FIFO_ACCESS_H
#define FIFO_ACCESS_H

#include <stdint.h>

#if defined(FIFO_FW_HOST_TEST)

#include "fifo_model.h"
#define FIFO_RD32(addr)       fifo_model_rd32((uintptr_t)(addr))
#define FIFO_WR32(addr, val)  fifo_model_wr32((uintptr_t)(addr), (uint32_t)(val))
#define FIFO_RD64(addr)       fifo_model_rd64((uintptr_t)(addr))
#define FIFO_WR64(addr, val)  fifo_model_wr64((uintptr_t)(addr), (uint64_t)(val))
#define FIFO_HAS_MMIO64       1

#else

#include "platform.h"
#define FIFO_RD32(addr)       MMIO_READ32(addr)
#define FIFO_WR32(addr, val)  MMIO_WRITE32(addr, val)
#if defined(MMIO_READ64) && defined(MMIO_WRITE64)
#define FIFO_RD64(addr)       MMIO_READ64(addr)
#define FIFO_WR64(addr, val)  MMIO_WRITE64(addr, val)
#define FIFO_HAS_MMIO64       1
#else
#define FIFO_HAS_MMIO64       0
#endif

#endif

#endif /* FIFO_ACCESS_H */
