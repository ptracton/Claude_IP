#!/usr/bin/env python3
# generate_timer.py - Generate all outputs from timer.rdl.
#
# Uses the shared generators in $IP_COMMON_PATH/design/systemrdl/tools/claude_rdl_gen.py
# (systemrdl-compiler, the PeakRDL front end). The standard block comes from
# $IP_COMMON_PATH/design/systemrdl/claude_std_regs.rdl.
#
# Outputs produced:
#   design/rtl/verilog/timer_reg_pkg.sv   - SV package: offsets, masks, resets, IDs
#   design/rtl/vhdl/timer_reg_pkg.vhd     - VHDL-2008 package equivalent
#   firmware/include/timer_regs.h         - C header with #define macros
#   doc/timer_regs.html                   - HTML register documentation
#
# The register file (timer_regfile.sv / .vhd) is hand-written against these packages
# (see claude_rdl_gen.py for why). Before the side-band retrofit (2026-12-16) this script
# wrote built-in text and never read timer.rdl; it now reads it as generate_timer.py does.
#
# Usage: python3 generate_timer.py [--check]
#   --check : regenerate into a temporary directory and fail if any output differs

import argparse
import filecmp
import os
import sys
import tempfile


def _require_env():
    # type: () -> tuple
    timer_path = os.environ.get("CLAUDE_TIMER_PATH")
    common = os.environ.get("IP_COMMON_PATH")
    if not timer_path or not common:
        print("ERROR: CLAUDE_TIMER_PATH is not set.")
        print("       Please run:  source IP/system/timer/setup.sh")
        sys.exit(1)
    return timer_path, common


def _outputs(root):
    return {
        "sv_pkg": os.path.join(root, "design", "rtl", "verilog", "timer_reg_pkg.sv"),
        "vhdl_pkg": os.path.join(root, "design", "rtl", "vhdl", "timer_reg_pkg.vhd"),
        "c_header": os.path.join(root, "firmware", "include", "timer_regs.h"),
        "html": os.path.join(root, "doc", "timer_regs.html"),
    }


def main():
    parser = argparse.ArgumentParser(description="Generate the timer register outputs")
    parser.add_argument("--check", action="store_true",
                        help="fail if the checked-in outputs are not up to date")
    args = parser.parse_args()

    timer_path, common = _require_env()
    common_rdl = os.path.join(common, "design", "systemrdl")
    sys.path.insert(0, os.path.join(common_rdl, "tools"))
    import claude_rdl_gen  # noqa: E402  (path set above)

    rdl = os.path.join(timer_path, "design", "systemrdl", "timer.rdl")
    if not args.check:
        claude_rdl_gen.generate(rdl, "timer_regs", "TIMER", _outputs(timer_path), common_rdl,
                                "generate_timer.py")
        return 0

    with tempfile.TemporaryDirectory() as tmp:
        outs = _outputs(tmp)
        claude_rdl_gen.generate(rdl, "timer_regs", "TIMER", outs, common_rdl,
                                "generate_timer.py")
        stale = [k for k, p in _outputs(timer_path).items()
                 if not os.path.exists(p) or not filecmp.cmp(p, outs[k], shallow=False)]
    if stale:
        print("FAIL: outputs not up to date: %s (run generate_timer.py)" % ", ".join(stale))
        return 1
    print("PASS: generated outputs are up to date")
    return 0


if __name__ == "__main__":
    sys.exit(main())
