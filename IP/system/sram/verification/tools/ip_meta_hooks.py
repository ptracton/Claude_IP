"""ip_meta.py hooks for the sram: compile file lists (IP_SPEC_ip_meta.md rule 3).

files(top_key, lang, params) -> paths in analysis order, from lint_sram.py's lists
(sv_files / vhdl_files). top_key is an ip.yaml tops key: a protocol (apb, ahb, axi4l, wb:
the single-port tops) or <protocol>_dp (the dual-port tops, spec v1.3 variants).
"""

import os

import lint_sram as ls

_IP = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))


def files(top_key, lang, params):
    proto = top_key[:-3] if top_key.endswith("_dp") else top_key
    if lang == "sv":
        return ls.sv_files(_IP, proto, "sram_" + top_key)
    # vhdl_files lists every bridge and top (analysis order: entities before their users)
    return ls.vhdl_files(_IP)


def width_names(env):
    """Names the top port widths use beyond the parameters (ip_meta.py spec v1.3): the SV
    localparam NPD and the VHDL sram_pkg functions pick() / num_domains()."""
    npd = env.get("NUM_BANKS", 1) if env.get("BANK_PG", 0) else 1
    return {
        "NPD": npd,
        "pick": lambda v, unset, d: d if v == unset else v,
        "num_domains": lambda bank_pg, num_banks: num_banks if bank_pg else 1,
    }
