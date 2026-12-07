"""drv_check.py — design-rule violators in a `report_constraint -all_violators` report.

Shared by the Design Compiler and PrimeTime flows (mst_if, sram, bus_matrix). Only the
design-rule sections count: max_transition, max_capacitance, max_fanout. The other
sections are not design rules: max_delay/setup and min_delay/hold are timing (judged
from the timing reports), max_leakage_power is compile_ultra's built-in 0 target, and
SAED14 lists min_capacitance 0.00 vs 0.00 ("increase significant digits") on
dont_touch nets.

Works with and without -nosplit: a section starts at a line holding only its name.
"""

import re
from collections import Counter

DRV_SECTIONS = ("max_transition", "max_capacitance", "max_fanout")


def drv_by_section(text: str, exclude: str = "") -> Counter:
    """{section: VIOLATED rows} for the design-rule sections.

    exclude: regex on the row's pin / net name (first field); matching rows are not
    counted (e.g. the sram's vendor SRAM macro pins, whose limits are left to physical
    design: IP/system/sram/synthesis/known_issues.md)."""
    out, section, name = Counter(), None, ""
    rx = re.compile(exclude) if exclude else None
    for line in text.splitlines():
        head = line.strip()
        if re.fullmatch(r"[a-z_/]+", head):
            section, name = head, ""
        elif "(VIOLATED" in line and section in DRV_SECTIONS:
            # Without -nosplit a long pin / net name sits alone on the line before its
            # values; the row's name is then that line's.
            m = re.match(r"PIN\s*:\s*(\S+)", head)      # DC: "PIN : <pin>" rows
            first = m.group(1) if m else (head.split()[0] if head else "")
            if not re.fullmatch(r"-?[\d.]+", first):
                name = first
            if rx and name and rx.search(name):
                continue
            out[section] += 1
            name = ""
        elif section in DRV_SECTIONS and len(head.split()) == 1 and not head.startswith("-"):
            name = head
        elif section in DRV_SECTIONS and re.fullmatch(r"PIN\s*:\s*\S+", head):
            name = head.split()[-1]
    return out


def count_drv_violations(text: str, exclude: str = "") -> int:
    """VIOLATED rows in the design-rule sections of report_constraint -all_violators."""
    return sum(drv_by_section(text, exclude).values())
