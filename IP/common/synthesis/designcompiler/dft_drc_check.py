"""dft_drc_check.py — judge a Design Compiler pre-scan dft_drc report.

Shared by the IP synthesis runners whose synth.tcl sources claude_dft.tcl (timer, sram,
bus_matrix; 2026-12-17). The judgement is the one of verify_mst_if.py's judge_dft_drc()
(mst_if, 2026-11-28), copied here so the signed-off mst_if runner is not touched, plus one
rule (TEST-332 floating sub-module input pins, 2026-12-17):
gate (.agents/synthesis.md "DFT"): zero DRC violations and every flop scan-ready; clock-gate
latches held open in test mode (TEST-505) and SRAM macro black boxes (TEST-451, cells
matching macro_cell_re) and floating sub-module input pins (TEST-332, no driver and no load)
are not counted; "DFT DRC: SKIPPED" (no DFT Compiler license) is
not a failure.

    judge_dft_drc(path, macro_cell_re="") -> (failed: bool, note: str)

CLI: python3 dft_drc_check.py <report> [macro_cell_re]  (exit 1 when failed)
"""

import os
import re
import sys


def judge_dft_drc(path, macro_cell_re=""):
    """(failed, note) from synth.tcl's <name>_dft_drc.rpt (pre-scan dft_drc).

    Gate (synthesis.md "DFT"): zero DRC violations and every flop a valid scan
    cell. No DFT Compiler license: SKIPPED, not a failure (the rule's fallback
    is the SpyGlass DFT goal; an IP without test ports has nothing more to check)."""
    if not os.path.isfile(path):
        return True, "no dft_drc report"
    with open(path, errors="replace") as fh:
        text = fh.read()
    if "DFT DRC: SKIPPED" in text:
        return False, "dft_drc SKIPPED"
    viol = re.search(r"Total violations:\s*(\d+)", text)
    seq = re.search(r"(\d+) out of (\d+) sequential cells have violations", text)
    if viol and not seq and "There are no sequential cells in this design" in text:
        # A purely combinational design (e.g. claude_apb_if_err): nothing to scan. Its
        # only possible finding is D8 "clock cannot capture data" (no flop to capture
        # into); any other violation class still fails.
        classes = set(re.findall(r"^\s*\d+ .*\((\w+)\)\s*$", text.split("DRC Report", 1)[-1],
                                 re.MULTILINE))
        if classes <= {"D8"}:
            return False, "dft_drc n/a (no sequential cells; D8 only)"
        return True, f"dft_drc violations {sorted(classes)} in a design without flops"
    if not viol or not seq:
        return True, "dft_drc report unreadable"
    nv, nbad, nseq = int(viol.group(1)), int(seq.group(1)), int(seq.group(2))
    summary = text.split("DRC Report", 1)[-1].split("Sequential Cell Report", 1)[0]
    # Clock gating (synthesis.md, new IP; first: fifo_sync_<proto>, 2026-12-08): each gate's
    # test enable is scan_en_i | test_mode_i, so with test_mode_i Constant 1 the gate's latch
    # is constant 1 (TEST-505): the gate is held open in test mode, as the DFT rule wants.
    # Not counted when every cell reported for TEST-505 is a clock-gate latch (DC names them
    # clk_gate_<register>/latch); such a latch is not a flop to scan either.
    n505 = sum(int(n) for n in re.findall(r"^\s*(\d+) .*\(TEST-505\)\s*$", summary, re.MULTILINE))
    cg_note = ""
    if n505:
        cells = []
        for m in re.finditer(r"Warning: Cell (\S+) has constant [01] value\. \(TEST-505\)\s*\n"
                             r"(?:Information: Cells with this violation :(.*?)\. \(TEST-283\))?",
                             text, re.S):
            cells += [m.group(1)] + [c.strip() for c in (m.group(2) or "").split(",") if c.strip()]
        cells = set(cells)
        if (len(cells) == n505 and n505 <= nbad
                and all(re.search(r"(?:^|/)clk_gate_[^/]*/latch$", c) for c in cells)):
            nv, nbad, nseq = nv - n505, nbad - n505, nseq - n505
            summary = re.sub(r"^\s*\d+ .*\(TEST-505\)\s*$", "", summary, flags=re.MULTILINE)
            cg_note = f" ({n505} clock-gate latches held open in test mode, TEST-505)"
    # Allowed violation classes (each one only when every cell / pin it lists qualifies, and
    # only when every flop is scan-ready):
    #   TEST-332  floating sub-module input pins (2026-12-17, first seen on the timer): with
    #             compile_ultra -no_autoungroup, boundary optimization disconnects sub-module
    #             input pins whose value it propagated inside, so the pin has neither driver
    #             nor load (checked on the timer SAED32 netlist: timer_regfile rd_addr[1:0] has
    #             no reference). Every pin listed (TEST-284) must be a sub-cell pin (has '/').
    #   TEST-451  SRAM macros (no test model: unknown / black box; DFT rule 5 tests them by
    #             MBIST). Every cell listed (TEST-283) must match macro_cell_re, one per
    #             violation.
    classes = {}
    for n, tag in re.findall(r"^\s*(\d+) .*\((TEST-\d+)\)\s*$", summary, re.MULTILINE):
        classes[tag] = classes.get(tag, 0) + int(n)

    def listed(tag, info):
        out = []
        for m in re.finditer(r"\(%s\)\s*\n(?:Information: (?:Cells|Pins) with this violation :"
                             r"(.*?)\. \(%s\))?" % (tag, info), text, re.S):
            out += [c.strip() for c in (m.group(1) or "").split(",") if c.strip()]
        return out

    notes = []
    if nv and not nbad and classes and sum(classes.values()) == nv:
        allowed = True
        for tag, n in classes.items():
            if tag == "TEST-332":
                pins = listed("TEST-332", "TEST-284")
                ok = bool(pins) and all("/" in c for c in pins)
                note = f"{n} floating sub-module input pins, TEST-332"
            elif tag == "TEST-451" and macro_cell_re:
                cells = set(listed("TEST-451", "TEST-283"))
                rx = re.compile(macro_cell_re)
                ok = len(cells) == n and all(rx.search(c) for c in cells)
                note = f"{n} SRAM macros, TEST-451"
            else:
                ok = False
            if not ok:
                allowed = False
                break
            notes.append(note)
        if allowed:
            return False, (f"dft_drc 0 violations outside {'; '.join(notes)}, "
                           f"{nseq}/{nseq} scan-ready{cg_note}")
    if nv or nbad:
        return True, f"dft_drc {nv} violations, {nbad}/{nseq} flops not scannable{cg_note}"
    return False, f"dft_drc 0 violations, {nseq}/{nseq} scan-ready{cg_note}"


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    failed, note = judge_dft_drc(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "")
    print(("FAIL: " if failed else "PASS: ") + note)
    sys.exit(1 if failed else 0)
