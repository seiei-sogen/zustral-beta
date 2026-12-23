"""Puts CBMC loop invariants on the loops of the Float64 conversions, which are too long to unroll.

    inject-float64-conversion-loop-invariants.py <copy of lib/decimal-runtime>

Rewrites the copy in place. The invariants are annotations: they do not change what the code
computes. Each stands on lines of its own, so the lines below a loop's header move down. CBMC checks
that each holds on entry and after one arbitrary iteration. A header that is not found exactly once
has changed, and its invariant has to be written again (see the skill).
"""
import pathlib
import sys

INVARIANTS = {
    "conversion-with-float64/approximate.h": [
        # Each doubling needs unit <= magnitude / 2^53 < 2^74, so there are at most 74. The
        # significand is not zero after one, because the unit does not pass the magnitude.
        ("  while (magnitude >> 53 >= unit) {",
         "0 <= exponent && exponent <= 74 && unit >> exponent >= 1"
         " && unit <= (au_decimal_magnitude_t)10000000000000000000ULL * 10000000000000000000ULL"
         " && (exponent == 0 || unit <= magnitude)"),
        # While the significand is zero, the remainder doubles from at least 1 and stays below
        # the unit, which is below 2^127. Then the significand doubles from at least 1 and stays
        # below 2^53. So there are at most 127 + 52 steps.
        ("  while (significand >> 52 == 0) {",
         "-179 <= exponent && exponent <= 74 && remainder < unit && significand >> 53 == 0"
         " && (significand == 0 ? 0 <= -exponent && -exponent < 127 && remainder >> -exponent >= 1"
         " : -exponent < 127 || significand >> (-exponent - 127) >= 1)"),
    ],
    "conversion-with-float64/round-from-float64.h": [
        ("  for (int place = 0; place < -exponent && place < 181; place++) {",
         "0 <= place && place <= 181 && half_bit >> 1 == 0 && bits_below_half >> 1 == 0"),
    ],
}


def main() -> int:
    for file, invariants in INVARIANTS.items():
        path = pathlib.Path(sys.argv[1]) / file
        source = path.read_text()
        for header, invariant in invariants:
            if source.count(header) != 1:
                sys.stderr.write(f"the loop is not found exactly once in {path}: {header!r}\n")
                return 1
            source = source.replace(header, f"{header.removesuffix(' {')}\n    __CPROVER_loop_invariant({invariant})\n  {{")
        path.write_text(source)
    return 0


if __name__ == "__main__":
    sys.exit(main())
