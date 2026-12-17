"""ip_meta.py hooks for the bus_matrix: compile file lists (IP_SPEC_ip_meta.md rule 3).

files(proto, lang, params) -> paths in analysis order, from lint_bus_matrix.py's lists
(SV_COMMON_FILES + the protocol's SV_VARIANTS entry; VHDL_FILES restricted to the shared files
and this protocol's adapters and top). No IP/common files: the matrix has its own adapters.
"""

import os

import lint_bus_matrix as lb

_IP = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))


def files(proto, lang, params):
    top = "bus_matrix_" + proto
    if lang == "sv":
        extra = dict(lb.SV_VARIANTS)[top]
        return [os.path.join(_IP, f) for f in lb.SV_COMMON_FILES + extra]
    own = tuple("design/rtl/vhdl/%s%s.vhd" % (top, s) for s in ("_tgt", "_ini", ""))
    shared = [f for f in lb.VHDL_FILES
              if not any(f == "design/rtl/vhdl/bus_matrix_%s%s.vhd" % (p, s)
                         for p in lb.PROTOS for s in ("_tgt", "_ini", ""))]
    return [os.path.join(_IP, f) for f in shared + list(own)]
