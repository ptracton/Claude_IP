#!/usr/bin/env python3
# generate_std_regs.py - Generate the shared C header of the standard register block.
#
# Outputs:
#   $IP_COMMON_PATH/firmware/include/claude_std_regs.h - byte offsets of the standard
#     block inside an IP's 4 KiB window (0xFC0-0xFFF) and every field, for drivers that
#     work on any IP (IP_SPEC_sideband.md: "one C header ... cover all IP"). Offsets are
#     relative to the IP base address; there is no base-address macro.
#   $IP_COMMON_PATH/design/rtl/verilog/claude_std_regs_pkg.sv and
#   $IP_COMMON_PATH/design/rtl/vhdl/claude_std_regs_pkg.vhd - the same constants for the
#     shared RTL block claude_std_regs (word offsets in a 10-bit regfile address).
#
# Source: $IP_COMMON_PATH/design/systemrdl/claude_std_regs.rdl.

import os
import sys
import tempfile


def main():
    common = os.environ.get("IP_COMMON_PATH")
    if not common:
        print("ERROR: IP_COMMON_PATH is not set.")
        print("       Please source any IP's setup.sh (for example IP/system/fifo/setup.sh)")
        return 1
    common_rdl = os.path.join(common, "design", "systemrdl")
    sys.path.insert(0, os.path.join(common_rdl, "tools"))
    import claude_rdl_gen  # noqa: E402  (path set above)

    # A wrapper addrmap places the block at 0xFC0, as every IP does.
    with tempfile.TemporaryDirectory() as tmp:
        wrapper = os.path.join(tmp, "claude_std_regs_top.rdl")
        with open(wrapper, "w") as fh:
            fh.write('`include "claude_std_regs.rdl"\n'
                     'addrmap claude_std_regs_top {\n'
                     '    desc = "Standard register block (IP_SPEC_sideband.md), relative '
                     'to the IP base address";\n'
                     '    claude_std_regs STD @ 0xFC0;\n'
                     '};\n')
        rtl = os.path.join(common, "design", "rtl")
        outputs = {
            "c_header": os.path.join(common, "firmware", "include", "claude_std_regs.h"),
            "c_base": False,
            "sv_pkg": os.path.join(rtl, "verilog", "claude_std_regs_pkg.sv"),
            "vhdl_pkg": os.path.join(rtl, "vhdl", "claude_std_regs_pkg.vhd"),
        }
        claude_rdl_gen.generate(wrapper, "claude_std_regs_top", "CLAUDE",
                                outputs, common_rdl,
                                "generate_std_regs.py", rdl_name="claude_std_regs.rdl")
    return 0


if __name__ == "__main__":
    sys.exit(main())
