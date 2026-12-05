#!/usr/bin/env python3
"""claude_ecc.py - Python golden model of the claude SECDED code (.agents/IP_SPEC_ecc.md).

Bit-exact reference for claude_ecc_enc / claude_ecc_dec (and therefore the sram's
sram_ecc_enc / sram_ecc_dec): codeword {overall, check[R-1:0], data[K-1:0]} with data bit
j at Hamming position p(j), the (j+1)-th integer >= 3 that is not a power of two.

Used by verify_ecc.py (golden vector pass) and by golden models of blocks that store
ECC-protected words (claude_fifo_sync with ECC_EN = 1).

Golden vector file (one line per case, hex without 0x, '#' comments):
  # claude ecc vectors v1 K=<k>
  <data> <error mask over the codeword> <codeword> <decoded data> <single> <double>

Command line:
  claude_ecc.py --k 32 --n 1000 --seed 7 --out vec.txt     write a vector file
  claude_ecc.py --self-test                                check the model itself
"""

import argparse
import random
import sys


def hamming_bits(k: int) -> int:
    """r: the smallest value with 2**r >= k + r + 1."""
    r = 1
    while (1 << r) < k + r + 1:
        r += 1
    return r


def check_bits(k: int) -> int:
    return hamming_bits(k) + 1


def data_positions(k: int):
    """Hamming position of every data bit."""
    pos, out = 2, []
    for _ in range(k):
        pos += 1
        if pos & (pos - 1) == 0:
            pos += 1
        out.append(pos)
    return out


def _parity(x: int) -> int:
    return bin(x).count("1") & 1


def encode(data: int, k: int) -> int:
    r = hamming_bits(k)
    pos = data_positions(k)
    check = 0
    for i in range(r):
        bit = 0
        for j in range(k):
            if (data >> j) & 1 and (pos[j] >> i) & 1:
                bit ^= 1
        check |= bit << i
    overall = _parity(data) ^ _parity(check)
    return (overall << (k + r)) | (check << k) | data


def decode(code: int, k: int):
    """(data, single, double) as claude_ecc_dec."""
    r = hamming_bits(k)
    pos = data_positions(k)
    data = code & ((1 << k) - 1)
    stored = (code >> k) & ((1 << r) - 1)
    recomputed = (encode(data, k) >> k) & ((1 << r) - 1)
    syndrome = stored ^ recomputed
    parity = _parity(code)
    if parity:
        for j in range(k):
            if pos[j] == syndrome:
                data ^= 1 << j
        return data, 1, 0
    return data, 0, 1 if syndrome else 0


def random_cases(k: int, n: int, seed: int):
    """[(data, err)]: corner data, every single flip of a random word, random doubles,
    random words without error."""
    rnd = random.Random(seed)
    nbits = k + check_bits(k)
    mask = (1 << k) - 1
    datas = [0, mask, 0x5555555555555555 & mask, 0xAAAAAAAAAAAAAAAA & mask]
    datas += [1 << j for j in range(min(k, 16))]
    cases = [(d, 0) for d in datas]
    word = rnd.getrandbits(k)
    cases += [(word, 1 << i) for i in range(nbits)]
    while len(cases) < n:
        d = rnd.getrandbits(k)
        kind = rnd.randrange(3)
        if kind == 0:
            e = 0
        elif kind == 1:
            e = 1 << rnd.randrange(nbits)
        else:
            a, b = rnd.sample(range(nbits), 2)
            e = (1 << a) | (1 << b)
        cases.append((d, e))
    return cases[:max(n, len(datas))]


def write_vectors(path: str, k: int, n: int, seed: int) -> int:
    nbits = k + check_bits(k)
    hd, hc = (k + 3) // 4, (nbits + 3) // 4
    cases = random_cases(k, n, seed)
    with open(path, "w") as fh:
        fh.write(f"# claude ecc vectors v1 K={k}\n")
        fh.write("# data err code dec_data single double (hex)\n")
        for d, e in cases:
            c = encode(d, k)
            dd, s, dbl = decode(c ^ e, k)
            fh.write(f"{d:0{hd}x} {e:0{hc}x} {c:0{hc}x} {dd:0{hd}x} {s} {dbl}\n")
    return len(cases)


def self_test() -> int:
    errs = 0
    for k in (1, 2, 4, 8, 11, 26, 32, 57, 64, 120, 128, 247, 1024):
        rnd = random.Random(k)
        nbits = k + check_bits(k)
        if encode(0, k) != 0:
            errs += 1
        for _ in range(20):
            d = rnd.getrandbits(k)
            c = encode(d, k)
            if decode(c, k) != (d, 0, 0):
                errs += 1
            for i in range(nbits):
                if decode(c ^ (1 << i), k) != (d, 1, 0):
                    errs += 1
            a, b = rnd.sample(range(nbits), 2)
            e = (1 << a) | (1 << b)
            got = decode(c ^ e, k)
            if got[1:] != (0, 1) or got[0] != (c ^ e) & ((1 << k) - 1):
                errs += 1
    print(f"claude_ecc.py self-test: {'PASS' if not errs else 'FAIL'} ({errs} errors)")
    return 1 if errs else 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--k", type=int, default=32)
    ap.add_argument("--n", type=int, default=1000)
    ap.add_argument("--seed", type=int, default=7)
    ap.add_argument("--out")
    ap.add_argument("--self-test", action="store_true")
    a = ap.parse_args()
    if a.self_test:
        return self_test()
    if not a.out:
        ap.error("--out or --self-test")
    print(f"wrote {write_vectors(a.out, a.k, a.n, a.seed)} cases to {a.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
