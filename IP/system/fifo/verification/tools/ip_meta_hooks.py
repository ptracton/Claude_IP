"""ip_meta_hooks.py - compile file lists of the fifo tops for IP/common/tools/ip_meta.py.

ip_meta.py --check elaborates every top at the boundary values of each parameter range in
fifo.ip.yaml. It uses the lint file lists (lint_fifo.lint_files): with MEM_STYLE 2 they hold
the sram macro black box (verify_fifo.lint_rtl), which is enough to elaborate.
Needs CLAUDE_FIFO_PATH and IP_COMMON_PATH (source IP/system/fifo/setup.sh).
"""

import lint_fifo  # noqa: E402  (verification/tools is on sys.path when ip_meta loads this)


def files(proto, lang, params):
    """Analysis-ordered file list of fifo_sync_<proto> in lang ('sv' / 'vhdl')."""
    return lint_fifo.lint_files(proto)(lang, params)
