"""ip_meta.py hooks for the timer: compile file lists (IP_SPEC_ip_meta.md rule 3).

files(proto, lang, params) -> paths in analysis order, from lint_timer.py's lists
(SV_COMMON_FILES + SV_VARIANTS, VHDL_FILES restricted to the protocol's bridge and top).
"""

import os

import lint_timer as lt

_IP = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
_COMMON = os.environ.get("IP_COMMON_PATH", os.path.join(_IP, "..", "..", "common"))


def _resolve(f, lang):
    if f.startswith("common:"):
        sub = "verilog" if lang == "sv" else "vhdl"
        return os.path.join(_COMMON, "design", "rtl", sub, f[len("common:"):])
    return os.path.join(_IP, f)


def files(proto, lang, params):
    top = "timer_" + proto
    if lang == "sv":
        extra = dict(lt.SV_VARIANTS)[top]
        return [_resolve(f, lang) for f in lt.SV_COMMON_FILES + extra]
    # VHDL_FILES lists every bridge and top: keep the shared files and this protocol's pair
    pair = ("common:claude_%s_if_err.vhd" % proto, "design/rtl/vhdl/%s.vhd" % top)
    tops = tuple("design/rtl/vhdl/timer_%s.vhd" % x for x in ("apb", "ahb", "axi4l", "wb"))
    shared = [f for f in lt.VHDL_FILES
              if not (f.startswith("common:claude_") and f.endswith("_if_err.vhd"))
              and f not in tops]
    return [_resolve(f, lang) for f in shared + list(pair)]
