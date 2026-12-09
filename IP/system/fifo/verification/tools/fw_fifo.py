#!/usr/bin/env python3
"""fw_fifo.py - Firmware build and test runner for fifo_sync_<proto> (Step 9).

Steps (one result row or more each):
  host     Host unit tests (firmware/test/): host gcc, C99, -Wall -Wextra -Werror -pedantic,
           -DFIFO_FW_HOST_TEST (register accesses go to the register model
           firmware/test/fifo_model.c), with -fsanitize=address,undefined when the host can
           link it. One row per check printed by test_fifo.
  mutants  Each entry of MUTANTS (one deliberate bug in src/fifo.c) is built into test_fifo,
           which must then fail (KILLED = PASS row; SURVIVED = FAIL row).
  compile  The driver and the example compiled by host gcc without FIFO_FW_HOST_TEST (real
           platform.h accessors), compile only; once more with MMIO_READ64 / MMIO_WRITE64
           defined (the 64-bit access path a platform enables).
  cross    firmware/build.sh for ARM Cortex-M33 (arm-none-eabi-gcc) and RISC-V 32
           (riscv-none-elf-gcc), the header syntax check and the example compiled by each
           cross compiler. A target whose compiler is not on PATH is SKIPPED (not a failure).
           Library sizes (text / data / bss) from <prefix>-size go into the results file.

Usage:
  source IP/system/fifo/setup.sh
  python3 $CLAUDE_FIFO_PATH/verification/tools/fw_fifo.py [--skip-host] [--skip-mutants]
      [--skip-compile] [--skip-cross] [--mutant <name>|all] [--list-mutants] [--clean]

Results: verification/firmware/fw_results.log - first line PASS / FAIL, then one
"PASS|FAIL|SKIPPED: fw <step>/<check>  (note)" row per check, then the size table.
Exit status 0 only when no row is FAIL. Build products: firmware/build/, firmware/lib/.
"""

import argparse
import os
import re
import shutil
import subprocess
import sys
from datetime import datetime

_HERE = os.path.dirname(os.path.abspath(__file__))
IP = os.path.normpath(os.path.join(_HERE, "..", ".."))
FW = os.path.join(IP, "firmware")
OUT_DIR = os.path.join(IP, "verification", "firmware")
LOG = os.path.join(OUT_DIR, "fw_results.log")
sys.path.insert(0, os.path.normpath(os.path.join(IP, "..", "..", "common", "verification",
                                                 "tools")))
from ip_tool_base import ON_CSUN  # noqa: E402

CFLAGS = ["-std=c99", "-Wall", "-Wextra", "-Werror", "-pedantic", "-O2", "-g"]
SAN = ["-fsanitize=address,undefined", "-fno-sanitize-recover=all", "-fno-omit-frame-pointer"]
CROSS = [("arm", "arm-cortex-m33", "arm-none-eabi", ["-mcpu=cortex-m33", "-mthumb",
                                                      "-mfloat-abi=soft"]),
         ("riscv", "riscv32", "riscv-none-elf", ["-march=rv32imac_zicsr", "-mabi=ilp32"])]
SRC = os.path.join(FW, "src", "fifo.c")
TESTS = [os.path.join(FW, "test", f) for f in ("fifo_model.c", "test_fifo.c")]
INC = ["-I" + os.path.join(FW, d) for d in ("include", "src", "test")]
TIMEOUT = 600

# Mutants of src/fifo.c: (name, original text, mutated text). Each must make test_fifo fail.
MUTANTS = [
    ("init_no_type_check", "if (FIFO_STD_ID_TYPE_GET(id) != FIFO_TYPE_CODE) {", "if (0) {"),
    ("init_no_major_check",
     "if (FIFO_STD_VERSION_MAJOR_GET(rd(dev, FIFO_STD_VERSION_OFFSET)) != FIFO_VERSION_MAJOR) {",
     "if (0) {"),
    ("init_no_options_check", "(OPT_BUS_SIDE(opt) != dev->bus_side) || ", ""),
    ("init_no_params_check",
     "(FIFO_STD_PARAMS_HAS_DMA_GET(rd(dev, FIFO_STD_PARAMS_OFFSET)) != dev->has_dma)",
     "0"),
    ("init_keeps_std_ctrl", "    wr(dev, FIFO_STD_CTRL_OFFSET, 0u);\n    rc =", "    rc ="),
    ("init_no_soft_reset", "rc = fifo_soft_reset(dev);", "rc = FIFO_OK;"),
    ("init_no_thresh", "wr(dev, FIFO_THRESH_OFFSET, FIFO_THRESH_AF_THRESH_SET(0u, dev->depth));",
     ";"),
    ("init_no_irq_off", "    wr(dev, FIFO_IRQ_ENABLE_OFFSET, 0u);\n", ""),
    ("init_no_dma_off", "        wr(dev, FIFO_DMA_CTRL_OFFSET, 0u);\n", ""),
    ("soft_reset_drops_ctrl",
     "ctrl = rd(dev, FIFO_STD_CTRL_OFFSET) & ~FIFO_STD_CTRL_SOFT_RST_MASK;", "ctrl = 0u;"),
    ("soft_reset_timeout_plus_one", "for (n = 0u; n < dev->timeout; n++) {",
     "for (n = 0u; n <= dev->timeout; n++) {"),
    ("soft_reset_no_wait",
     "    wr(dev, FIFO_STD_CTRL_OFFSET, ctrl | FIFO_STD_CTRL_SOFT_RST_MASK);\n",
     "    wr(dev, FIFO_STD_CTRL_OFFSET, ctrl | FIFO_STD_CTRL_SOFT_RST_MASK);\n"
     "    return FIFO_OK;\n"),
    ("push_no_full_check",
     "    if (is_full(dev)) {\n        return FIFO_ERR_FULL;\n    }\n"
     "    wr(dev, FIFO_DATA_OFFSET, value);",
     "    wr(dev, FIFO_DATA_OFFSET, value);"),
    ("push64_no_full_check",
     "    if (is_full(dev)) {\n        return FIFO_ERR_FULL;\n    }\n    FIFO_WR64(",
     "    FIFO_WR64("),
    ("pop_no_empty_check",
     "    if (is_empty(dev)) {\n        return FIFO_ERR_EMPTY;\n    }\n"
     "    *value = rd(dev, FIFO_DATA_OFFSET);",
     "    *value = rd(dev, FIFO_DATA_OFFSET);"),
    ("pop64_no_empty_check",
     "    if (is_empty(dev)) {\n        return FIFO_ERR_EMPTY;\n    }\n"
     "    *value = FIFO_RD64(REG(dev->base, FIFO_DATA_OFFSET));",
     "    *value = FIFO_RD64(REG(dev->base, FIFO_DATA_OFFSET));"),
    ("push_any_side", "if (push ? !bus_pushes(dev) : !bus_pops(dev)) {",
     "if (push ? 0 : !bus_pops(dev)) {"),
    ("pop_any_side", "if (push ? !bus_pushes(dev) : !bus_pops(dev)) {",
     "if (push ? !bus_pushes(dev) : 0) {"),
    ("data_no_width_check",
     "        return FIFO_ERR_WIDTH;\n    }\n    return FIFO_OK;\n}\n\nstatic int peek_check",
     "        return FIFO_OK;\n    }\n    return FIFO_OK;\n}\n\nstatic int peek_check"),
    ("peek_ignores_fwft", "if ((dev->bus_side == FIFO_SIDE_PUSH) && (dev->fwft == 0u)) {",
     "if (0) {"),
    ("peek_no_width_check",
     "        return FIFO_ERR_WIDTH;\n    }\n    if ((rd(dev, FIFO_STATUS_OFFSET)",
     "        return FIFO_OK;\n    }\n    if ((rd(dev, FIFO_STATUS_OFFSET)"),
    ("peek_no_empty_check",
     "if ((rd(dev, FIFO_STATUS_OFFSET) & FIFO_STATUS_EMPTY_MASK) != 0u) {\n"
     "        return FIFO_ERR_EMPTY;",
     "if (0) {\n        return FIFO_ERR_EMPTY;"),
    ("write_buf_level_per_entry", "        i++;\n        room--;", "        i++;\n        room = 0u;"),
    ("write_buf_no_refill", "        if (room == 0u) {\n            lvl",
     "        if (i == 0u) {\n            lvl"),
    ("write_buf_full_as_ok", "                rc = FIFO_ERR_FULL;\n                break;",
     "                break;"),
    ("read_buf_sized_by_level",
     "        if (is_empty(dev)) {\n            rc = FIFO_ERR_EMPTY;",
     "        if (fifo_level(dev) == 0u) {\n            rc = FIFO_ERR_EMPTY;"),
    ("thresh_swapped",
     "FIFO_THRESH_AF_THRESH_SET(FIFO_THRESH_AE_THRESH_SET(0u, ae), af));",
     "FIFO_THRESH_AF_THRESH_SET(FIFO_THRESH_AE_THRESH_SET(0u, af), ae));"),
    ("thresh_no_depth_limit", "(ae > dev->depth) || (af > dev->depth) ||", ""),
    ("clear_flags_any_mask", "if ((dev == 0) || ((mask & ~FIFO_FLAGS_MASK) != 0u)) {",
     "if (dev == 0) {"),
    ("clear_with_inject", "wr(dev, FIFO_CTRL_OFFSET, FIFO_CTRL_CLEAR_MASK);",
     "wr(dev, FIFO_CTRL_OFFSET, FIFO_CTRL_CLEAR_MASK | FIFO_CTRL_ECC_INJ1_MASK);"),
    ("irq_enable_overwrites", "rd(dev, FIFO_IRQ_ENABLE_OFFSET) | mask);", "mask);"),
    ("irq_disable_inverted", "rd(dev, FIFO_IRQ_ENABLE_OFFSET) & ~mask);",
     "rd(dev, FIFO_IRQ_ENABLE_OFFSET) & mask);"),
    ("irq_pending_ignores_enable",
     "return rd(dev, FIFO_IRQ_STATUS_OFFSET) & rd(dev, FIFO_IRQ_ENABLE_OFFSET) &",
     "return rd(dev, FIFO_IRQ_STATUS_OFFSET) &"),
    ("irq_clear_keeps_ovf", "    wr(dev, FIFO_IRQ_OVF_OFFSET, mask);\n", ""),
    ("irq_clear_level_allowed",
     "((mask & ~FIFO_IRQ_STICKY) != 0u)) {\n        return FIFO_ERR_ARG;\n    }\n"
     "    wr(dev, FIFO_IRQ_STATUS_OFFSET, mask);",
     "0) {\n        return FIFO_ERR_ARG;\n    }\n    wr(dev, FIFO_IRQ_STATUS_OFFSET, mask);"),
    ("ecc_inject_swapped",
     "(bits == 1u) ? FIFO_CTRL_ECC_INJ1_MASK : FIFO_CTRL_ECC_INJ2_MASK",
     "(bits == 1u) ? FIFO_CTRL_ECC_INJ2_MASK : FIFO_CTRL_ECC_INJ1_MASK"),
    ("ecc_inject_bits_3", "if ((bits != 1u) && (bits != 2u)) {", "if (bits > 3u) {"),
    ("ecc_counts_swapped", "*corr = FIFO_ECC_CNT_CORR_GET(v);", "*corr = FIFO_ECC_CNT_UNCORR_GET(v);"),
    ("ecc_clear_corr_only",
     "wr(dev, FIFO_ECC_CNT_OFFSET, FIFO_ECC_CNT_CORR_MASK | FIFO_ECC_CNT_UNCORR_MASK);",
     "wr(dev, FIFO_ECC_CNT_OFFSET, FIFO_ECC_CNT_CORR_MASK);"),
    ("std_ctrl_clobbers", "wr(dev, FIFO_STD_CTRL_OFFSET, on ? (v | mask) : (v & ~mask));",
     "wr(dev, FIFO_STD_CTRL_OFFSET, on ? mask : 0u);"),
    ("reg_error_not_cleared", "    wr(dev, FIFO_STD_STAT_OFFSET, FIFO_STD_STAT_REG_ERR_MASK);\n",
     ""),
    ("version_major_minor_swapped", "*major = FIFO_STD_VERSION_MAJOR_GET(v);",
     "*major = FIFO_STD_VERSION_MINOR_GET(v);"),
    ("dma_burst8_as_4", "case 8u: code = 3u; break;", "case 8u: code = 2u; break;"),
    ("dma_no_direction_check",
     "if ((tx_en && !bus_pushes(dev)) || (rx_en && !bus_pops(dev))) {", "if (0) {"),
    ("dma_no_wm_limit", "if ((tx_wm > wm_max) || (rx_wm > wm_max)) {",
     "if ((tx_wm > FIFO_WM_MAX) || (rx_wm > FIFO_WM_MAX)) {"),
    ("dma_no_nodma_check",
     "    if (dev->has_dma == 0u) {\n        return FIFO_ERR_NODMA;\n    }\n"
     "    if ((tx_en",
     "    if ((tx_en"),
    ("dma_errors_not_cleared", "        wr(dev, FIFO_DMA_STAT_OFFSET, v);\n", ""),
]


def run(cmd, cwd=None):
    try:
        p = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, timeout=TIMEOUT)
        return p.returncode, p.stdout + p.stderr
    except FileNotFoundError as exc:
        return 127, str(exc)
    except subprocess.TimeoutExpired:
        return 124, f"timed out after {TIMEOUT} s"


def tail(text, n=3):
    lines = [ln.strip() for ln in text.strip().splitlines() if ln.strip()]
    return " | ".join(lines[-n:])[:200]


def sanitizers_ok(cc, bdir):
    src = os.path.join(bdir, "san_probe.c")
    exe = os.path.join(bdir, "san_probe")
    with open(src, "w") as fh:
        fh.write("int main(void) { return 0; }\n")
    rc, _ = run([cc] + SAN + [src, "-o", exe])
    return rc == 0 and run([exe])[0] == 0


def step_host(cc):
    bdir = os.path.join(FW, "build", "host")
    os.makedirs(bdir, exist_ok=True)
    san = SAN if sanitizers_ok(cc, bdir) else []
    exe = os.path.join(bdir, "test_fifo")
    rc, out = run([cc] + CFLAGS + san + ["-DFIFO_FW_HOST_TEST"] + INC + [SRC] + TESTS +
                  ["-o", exe])
    tag = "sanitizers on" if san else "no sanitizers"
    if rc != 0:
        return [("FAIL", "host/build", f"{tag}: {tail(out)}")]
    rows = [("PASS", "host/build", tag)]
    rc, out = run([exe])
    checks = []
    for ln in out.splitlines():
        m = re.match(r"^(PASS|FAIL) (\S+?)(?::\s*(.*))?$", ln)
        if m:
            checks.append((m.group(1), f"host/{m.group(2)}", m.group(3) or ""))
    if not checks:
        checks.append(("FAIL", "host/run", f"no check rows, exit {rc}: {tail(out)}"))
    elif rc != 0 and all(st == "PASS" for st, _, _ in checks):
        checks.append(("FAIL", "host/run", f"exit status {rc}: {tail(out)}"))
    elif not re.search(r"^RESULT: ", out, re.M):
        checks.append(("FAIL", "host/run", f"no RESULT line (crash?): {tail(out)}"))
    return rows + checks


def step_mutants(cc, only):
    with open(SRC) as fh:
        orig = fh.read()
    rows = []
    for name, old, new in MUTANTS:
        if only not in ("all", name):
            continue
        n = orig.count(old)
        if n != 1:
            rows.append(("FAIL", f"mutant/{name}", f"original text found {n} times"))
            continue
        mdir = os.path.join(FW, "build", "mutants", name)
        os.makedirs(mdir, exist_ok=True)
        msrc = os.path.join(mdir, "fifo.c")
        with open(msrc, "w") as fh:
            fh.write(orig.replace(old, new))
        exe = os.path.join(mdir, "test_fifo")
        rc, out = run([cc, "-std=c99", "-O2", "-w", "-DFIFO_FW_HOST_TEST"] + INC + [msrc] +
                      TESTS + ["-o", exe])
        if rc != 0:
            rows.append(("FAIL", f"mutant/{name}", f"does not compile: {tail(out)}"))
            continue
        rc, out = run([exe])
        killers = [ln.split()[1].rstrip(":") for ln in out.splitlines()
                   if ln.startswith("FAIL ")]
        if rc != 0:
            rows.append(("PASS", f"mutant/{name}",
                         f"KILLED by {len(killers)} check(s), e.g. "
                         f"{killers[0] if killers else 'exit ' + str(rc)}"))
        else:
            rows.append(("FAIL", f"mutant/{name}", "SURVIVED (no check failed)"))
    return rows


def step_compile(cc):
    bdir = os.path.join(FW, "build", "host_compile")
    os.makedirs(bdir, exist_ok=True)
    inc = ["-I" + os.path.join(FW, d) for d in ("include", "src")]
    rows = []
    jobs = [("fifo.c", SRC, []),
            ("fifo_example.c", os.path.join(FW, "examples", "fifo_example.c"), []),
            ("fifo.c_mmio64", SRC,
             ["-DMMIO_READ64(a)=(*(volatile uint64_t *)(uintptr_t)(a))",
              "-DMMIO_WRITE64(a,v)=(*(volatile uint64_t *)(uintptr_t)(a) = (uint64_t)(v))"])]
    for name, src, extra in jobs:
        obj = os.path.join(bdir, name.replace(".", "_") + ".o")
        rc, out = run([cc] + CFLAGS + extra + inc + ["-c", src, "-o", obj])
        rows.append(("PASS" if rc == 0 else "FAIL", f"compile/{name}",
                     "" if rc == 0 else tail(out)))
    return rows


def lib_size(prefix, lib):
    rc, out = run([prefix + "-size", "-t", lib])
    if rc != 0:
        return "size failed"
    for ln in out.splitlines():
        f = ln.split()
        if len(f) >= 3 and "TOTALS" in ln:
            return f"text {f[0]} B, data {f[1]} B, bss {f[2]} B"
    return "size: no TOTALS row"


def step_cross():
    rows, sizes = [], []
    inc = ["-I" + os.path.join(FW, d) for d in ("include", "src")]
    for arg, tag, prefix, flags in CROSS:
        cc = prefix + "-gcc"
        if shutil.which(cc) is None:
            for chk in ("build", "header", "example"):
                rows.append(("SKIPPED", f"cross/{tag}/{chk}", f"{cc} not on PATH"))
            continue
        rc, out = run(["bash", os.path.join(FW, "build.sh"), arg])
        lib = os.path.join(FW, "lib", tag, "libfifo.a")
        warn = re.search(r"warning:", out)
        ok = rc == 0 and os.path.isfile(lib) and not warn
        rows.append(("PASS" if ok else "FAIL", f"cross/{tag}/build",
                     "" if ok else f"exit {rc}{', warnings' if warn else ''}: {tail(out)}"))
        rc, out = run([cc, "-fsyntax-only", "-std=c99", "-Wall", "-Wextra", "-Werror",
                       "-pedantic"] + flags + inc + [os.path.join(FW, "include", "fifo.h")])
        rows.append(("PASS" if rc == 0 else "FAIL", f"cross/{tag}/header",
                     "" if rc == 0 else tail(out)))
        obj = os.path.join(FW, "build", tag, "fifo_example.o")
        rc, out = run([cc] + CFLAGS + flags + inc +
                      ["-c", os.path.join(FW, "examples", "fifo_example.c"), "-o", obj])
        rows.append(("PASS" if rc == 0 else "FAIL", f"cross/{tag}/example",
                     "" if rc == 0 else tail(out)))
        if os.path.isfile(lib):
            sizes.append(f"{tag:<16} {lib_size(prefix, lib)}  ({cc} "
                         f"{run([cc, '-dumpversion'])[1].strip()})")
    return rows, sizes


def do_clean():
    for d in (os.path.join(FW, "build"), os.path.join(FW, "lib")):
        shutil.rmtree(d, ignore_errors=True)
    if os.path.isfile(LOG):
        os.remove(LOG)
    print("fw_fifo.py: removed firmware/build, firmware/lib and the results file")


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--skip-host", action="store_true", help="skip the host unit tests")
    ap.add_argument("--skip-mutants", action="store_true", help="skip the mutation check")
    ap.add_argument("--skip-compile", action="store_true", help="skip the host compile check")
    ap.add_argument("--skip-cross", action="store_true", help="skip the cross builds")
    ap.add_argument("--mutant", default="all", help="run one mutant by name (default all)")
    ap.add_argument("--list-mutants", action="store_true", help="list the mutants and exit")
    ap.add_argument("--clean", action="store_true", help="remove build products and results")
    args = ap.parse_args()
    if args.list_mutants:
        for name, _, _ in MUTANTS:
            print(name)
        return 0
    if args.clean:
        do_clean()
        return 0

    cc = shutil.which("gcc") or "gcc"
    rows, sizes = [], []
    if not args.skip_host:
        rows += step_host(cc)
    if not args.skip_mutants:
        rows += step_mutants(cc, args.mutant)
    if not args.skip_compile:
        rows += step_compile(cc)
    if not args.skip_cross:
        r, sizes = step_cross()
        rows += r

    n_fail = sum(1 for st, _, _ in rows if st == "FAIL")
    n_pass = sum(1 for st, _, _ in rows if st == "PASS")
    overall = "PASS" if n_fail == 0 and n_pass > 0 else "FAIL"
    host = "csun.edu" if ON_CSUN else "standard host"
    gccv = run([cc, "-dumpfullversion"])[1].strip()
    hdr = [overall,
           f"# fw_fifo.py {datetime.now().strftime('%Y-%m-%d %H:%M')} ({host}), host gcc {gccv}",
           f"# Pass {n_pass}  Fail {n_fail}  Skipped {len(rows) - n_pass - n_fail}"]
    body = [f"{st}: fw {name}" + (f"  ({note})" if note else "") for st, name, note in rows]
    body += ["", "# Library sizes (firmware/lib/<arch>/libfifo.a, -O2 Release):"]
    body += ["#   " + s for s in sizes] if sizes else ["#   none (no cross compiler on PATH)"]

    os.makedirs(OUT_DIR, exist_ok=True)
    with open(LOG, "w") as fh:
        fh.write("\n".join(hdr + body) + "\n")
    for ln in hdr[1:] + [b for b in body if not b.startswith("PASS: fw host/")]:
        print(ln)
    print(f"\nResult: {overall} -> {os.path.relpath(LOG, IP)}")
    return 0 if overall == "PASS" else 1


if __name__ == "__main__":
    sys.exit(main())
