#!/usr/bin/env python3
"""claude_stream_vec.py - reader / writer for claude stream test vectors.

The one text format shared by golden models, benches and the regression
(.agents/IP_SPEC_stream.md, "Test vectors"):

    # claude stream vectors v1
    # fields: tdata tlast tuser tid tkeep   (hex, no 0x; tuser/tid/tkeep only if present)
    # FMT=FIXED W=16 FRAC_W=15 SIGNED=1 CPLX=0 LANES=1 DW=16 UW=2 IW=0 HAS_KEEP=0
    7fff 0 1
    c000 0 0
    0123 1 2

One beat per line, '#' starts a comment, the format header line is required and
is checked against the bench's parameters. Comparisons are bit-exact on every
field. The SV and VHDL stream BFMs (IP/common/verification/tasks/tasks_stream.sv,
claude_stream_bfm_pkg.vhd) read and write exactly this layout, with the header
keys in this order.

Library:
    Beat                    named tuple (tdata, tlast, tuser, tid, tkeep), ints
    StreamFormat            DW, UW, IW, HAS_KEEP plus the number-format keys
    write(path, fmt, beats)
    read(path) -> (fmt, beats)
    compare(fmt, got, exp) -> [mismatch text]
    random_beats(fmt, n, seed) -> [Beat]   (tkeep packed: only a tlast beat partial)

Command line:
    claude_stream_vec.py gen OUT --dw 16 --uw 2 [--iw 0] [--keep 0] [-n 1000] [--seed 1]
    claude_stream_vec.py compare GOT EXPECTED
"""

import argparse
import random
import sys
from collections import namedtuple

MAGIC = "# claude stream vectors v1"
FIELDS = "# fields: tdata tlast tuser tid tkeep   (hex, no 0x; tuser/tid/tkeep only if present)"
# Header keys in the order the HDL readers expect them.
FMT_KEYS = ("FMT", "W", "FRAC_W", "SIGNED", "CPLX", "LANES", "DW", "UW", "IW", "HAS_KEEP")

Beat = namedtuple("Beat", "tdata tlast tuser tid tkeep")


class StreamFormat:
    """Stream interface parameters (IP_SPEC_stream.md "Parameters" / "Number formats")."""

    def __init__(self, DW=16, UW=2, IW=0, HAS_KEEP=0, FMT="FIXED", W=None, FRAC_W=0,
                 SIGNED=0, CPLX=0, LANES=1):
        self.DW, self.UW, self.IW, self.HAS_KEEP = int(DW), int(UW), int(IW), int(HAS_KEEP)
        self.FMT, self.FRAC_W, self.SIGNED = FMT, int(FRAC_W), int(SIGNED)
        self.CPLX, self.LANES = int(CPLX), int(LANES)
        self.W = int(W) if W is not None else self.DW
        if self.DW < 1 or self.UW < 0 or self.IW < 0 or self.HAS_KEEP not in (0, 1):
            raise ValueError(f"bad stream parameters {self.header()}")
        if self.HAS_KEEP and self.DW % 8:
            raise ValueError("HAS_KEEP = 1 needs DW a multiple of 8")

    @property
    def KW(self):
        return self.DW // 8 if self.HAS_KEEP else 0

    def values(self):
        return {k: getattr(self, k) for k in FMT_KEYS}

    def header(self):
        return "# " + " ".join(f"{k}={v}" for k, v in self.values().items())

    def same_interface(self, other):
        return all(getattr(self, k) == getattr(other, k) for k in ("DW", "UW", "IW", "HAS_KEEP"))

    def check(self, b):
        """Raise ValueError if beat b does not fit the format."""
        for name, val, w in (("tdata", b.tdata, self.DW), ("tlast", b.tlast, 1),
                             ("tuser", b.tuser, self.UW), ("tid", b.tid, self.IW),
                             ("tkeep", b.tkeep, self.KW)):
            if val < 0 or val >> w:
                raise ValueError(f"{name} = 0x{val:x} does not fit {w} bits")
        if self.KW:
            full = (1 << self.KW) - 1
            if not b.tlast and b.tkeep != full:
                raise ValueError("tkeep: only the tlast beat may be partial (packed rule)")
            if b.tkeep == 0 or b.tkeep & (b.tkeep + 1):
                raise ValueError(f"tkeep 0x{b.tkeep:x}: valid bytes must be contiguous from lane 0")


def _hexw(bits):
    return max(1, (bits + 3) // 4)


def format_beat(fmt, b):
    parts = [f"{b.tdata:0{_hexw(fmt.DW)}x}", f"{b.tlast}"]
    if fmt.UW:
        parts.append(f"{b.tuser:0{_hexw(fmt.UW)}x}")
    if fmt.IW:
        parts.append(f"{b.tid:0{_hexw(fmt.IW)}x}")
    if fmt.HAS_KEEP:
        parts.append(f"{b.tkeep:0{_hexw(fmt.KW)}x}")
    return " ".join(parts)


def write(path, fmt, beats):
    with open(path, "w") as fh:
        fh.write(MAGIC + "\n" + FIELDS + "\n" + fmt.header() + "\n")
        for b in beats:
            fmt.check(b)
            fh.write(format_beat(fmt, b) + "\n")


def read(path):
    """(StreamFormat, [Beat]); raises ValueError on a malformed file."""
    with open(path) as fh:
        lines = fh.read().splitlines()
    if not lines or lines[0].strip() != MAGIC:
        raise ValueError(f"{path}: first line must be '{MAGIC}'")
    fmt, beats = None, []
    for n, raw in enumerate(lines[1:], 2):
        line = raw.strip()
        if line.startswith("#"):
            body = line[1:].split()
            if body and body[0].startswith("FMT="):
                kv = dict(t.split("=", 1) for t in body)
                fmt = StreamFormat(**{k: kv[k] for k in FMT_KEYS if k in kv})
            continue
        line = line.split("#", 1)[0].strip()
        if not line:
            continue
        if fmt is None:
            raise ValueError(f"{path}:{n}: beat before the format header line")
        f = line.split()
        want = 2 + (fmt.UW > 0) + (fmt.IW > 0) + fmt.HAS_KEEP
        if len(f) != want:
            raise ValueError(f"{path}:{n}: {len(f)} fields, the header needs {want}")
        vals = [int(f[0], 16), int(f[1], 16)]
        i = 2
        rest = []
        for present in (fmt.UW > 0, fmt.IW > 0, fmt.HAS_KEEP == 1):
            if present:
                rest.append(int(f[i], 16))
                i += 1
            else:
                rest.append(0)
        b = Beat(vals[0], vals[1], *rest)
        try:
            fmt.check(b)
        except ValueError as e:
            raise ValueError(f"{path}:{n}: {e}")
        beats.append(b)
    if fmt is None:
        raise ValueError(f"{path}: no format header line")
    return fmt, beats


def compare(fmt, got, exp, limit=10):
    """Bit-exact comparison; [] when equal, else mismatch lines (at most limit + 1)."""
    out = []
    for i, (g, e) in enumerate(zip(got, exp)):
        if g != e:
            out.append(f"beat {i}: got {format_beat(fmt, g)}, expected {format_beat(fmt, e)}")
            if len(out) >= limit:
                break
    if len(got) != len(exp):
        out.append(f"{len(got)} beats, expected {len(exp)}")
    return out


def random_beats(fmt, n, seed=1, frame_max=16):
    """n random beats with random frame lengths (1..frame_max); tkeep packed."""
    rng = random.Random(seed)
    beats, left = [], rng.randint(1, frame_max)
    for _ in range(n):
        left -= 1
        last = 1 if left == 0 else 0
        if last:
            left = rng.randint(1, frame_max)
        keep = 0
        if fmt.KW:
            keep = (1 << (rng.randint(1, fmt.KW) if last else fmt.KW)) - 1
        beats.append(Beat(rng.getrandbits(fmt.DW), last,
                          rng.getrandbits(fmt.UW) if fmt.UW else 0,
                          rng.getrandbits(fmt.IW) if fmt.IW else 0, keep))
    return beats


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    g = sub.add_parser("gen", help="write random vectors")
    g.add_argument("out")
    g.add_argument("--dw", type=int, default=16)
    g.add_argument("--uw", type=int, default=2)
    g.add_argument("--iw", type=int, default=0)
    g.add_argument("--keep", type=int, default=0)
    g.add_argument("-n", type=int, default=1000)
    g.add_argument("--seed", type=int, default=1)
    c = sub.add_parser("compare", help="bit-exact comparison of two vector files")
    c.add_argument("got")
    c.add_argument("expected")
    a = ap.parse_args(argv)
    if a.cmd == "gen":
        fmt = StreamFormat(DW=a.dw, UW=a.uw, IW=a.iw, HAS_KEEP=a.keep)
        write(a.out, fmt, random_beats(fmt, a.n, a.seed))
        return 0
    gf, gb = read(a.got)
    ef, eb = read(a.expected)
    if not gf.same_interface(ef):
        print(f"FAIL: interface differs: {gf.header()} vs {ef.header()}")
        return 1
    bad = compare(ef, gb, eb)
    for line in bad:
        print("FAIL: " + line)
    if not bad:
        print(f"PASS: {len(gb)} beats identical")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
