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
    out, section = Counter(), None
    rx = re.compile(exclude) if exclude else None
    for line in text.splitlines():
        head = line.strip()
        if re.fullmatch(r"[a-z_/]+", head):
            section = head
        elif "(VIOLATED" in line and section in DRV_SECTIONS:
            if rx and head and rx.search(head.split()[0]):
                continue
            out[section] += 1
    return out


def count_drv_violations(text: str, exclude: str = "") -> int:
    """VIOLATED rows in the design-rule sections of report_constraint -all_violators."""
    return sum(drv_by_section(text, exclude).values())
