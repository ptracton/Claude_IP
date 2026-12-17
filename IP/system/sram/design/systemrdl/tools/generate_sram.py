#!/usr/bin/env python3
# generate_sram.py - Generate all outputs from sram.rdl.
#
# Uses the shared generators in $IP_COMMON_PATH/design/systemrdl/tools/claude_rdl_gen.py
# (systemrdl-compiler, the PeakRDL front end). The standard block comes from
# $IP_COMMON_PATH/design/systemrdl/claude_std_regs.rdl.
#
# Outputs produced:
#   design/rtl/verilog/sram_reg_pkg.sv   - SV package: offsets, masks, resets, IDs
#   design/rtl/vhdl/sram_reg_pkg.vhd     - VHDL-2008 package equivalent
#   firmware/include/sram_regs.h         - C header with #define macros
#   doc/sram_regs.html                   - HTML register documentation
#
# The register file (sram_regfile.sv / .vhd) is hand-written against these packages
# (see claude_rdl_gen.py for why). Added with the side-band retrofit (2026-12-16).
#
# Usage: python3 generate_sram.py [--check]
#   --check : regenerate into a temporary directory and fail if any output differs

import argparse
import filecmp
import os
import sys
import tempfile


def _require_env():
    # type: () -> tuple
    sram_path = os.environ.get("CLAUDE_SRAM_PATH")
    common = os.environ.get("IP_COMMON_PATH")
    if not sram_path or not common:
        print("ERROR: CLAUDE_SRAM_PATH is not set.")
        print("       Please run:  source IP/system/sram/setup.sh")
        sys.exit(1)
    return sram_path, common


def _outputs(root):
    return {
        "sv_pkg": os.path.join(root, "design", "rtl", "verilog", "sram_reg_pkg.sv"),
        "vhdl_pkg": os.path.join(root, "design", "rtl", "vhdl", "sram_reg_pkg.vhd"),
        "c_header": os.path.join(root, "firmware", "include", "sram_regs.h"),
        "html": os.path.join(root, "doc", "sram_regs.html"),
    }


def main():
    parser = argparse.ArgumentParser(description="Generate the sram register outputs")
    parser.add_argument("--check", action="store_true",
                        help="fail if the checked-in outputs are not up to date")
    args = parser.parse_args()

    sram_path, common = _require_env()
    common_rdl = os.path.join(common, "design", "systemrdl")
    sys.path.insert(0, os.path.join(common_rdl, "tools"))
    import claude_rdl_gen  # noqa: E402  (path set above)

    rdl = os.path.join(sram_path, "design", "systemrdl", "sram.rdl")
    if not args.check:
        claude_rdl_gen.generate(rdl, "sram_regs", "SRAM", _outputs(sram_path), common_rdl,
                                "generate_sram.py")
        return 0

    with tempfile.TemporaryDirectory() as tmp:
        outs = _outputs(tmp)
        claude_rdl_gen.generate(rdl, "sram_regs", "SRAM", outs, common_rdl,
                                "generate_sram.py")
        stale = [k for k, p in _outputs(sram_path).items()
                 if not os.path.exists(p) or not filecmp.cmp(p, outs[k], shallow=False)]
    if stale:
        print("FAIL: outputs not up to date: %s (run generate_sram.py)" % ", ".join(stale))
        return 1
    print("PASS: generated outputs are up to date")
    return 0


if __name__ == "__main__":
    sys.exit(main())
