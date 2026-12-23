"""Writes divide.h with CBMC loop invariants on the two long-division loops of au_decimal_divide.

    inject-long-division-loop-invariant.py <divide.h> > <copy of divide.h>

The invariants are annotations: they do not change what the code computes.
Each goes on a line of its own, so lines after the digit loop's header are 2
lines (4 after the inner loop's) below their line in divide.h. CBMC
checks that each holds on entry and after one arbitrary iteration, so the check
covers every number of digits, not just the ones it could unroll. The digit
loop must be found exactly once: if it is not, au_decimal_divide has changed, and
the invariant has to be written again for the new loop (see the skill). The inner
loop is annotated where it is found. Where it is gone, the digit loop needs no
inner invariant, and if its header changed, CBMC stops because an inner loop of
an annotated loop has no invariant.
"""
import sys

TEN_TO_THE_38 = "((au_decimal_magnitude_t)10000000000000000000ULL * 10000000000000000000ULL)"

DIGIT_LOOP, INNER_LOOP = [
    # The digit loop: kept stays below 10^38 because each step runs only when kept < 10^37.
    ("    for (int i = 0; i < digits; i++) {\n",
     "    for (int i = 0; i < digits; i++)\n"
     f"      __CPROVER_loop_invariant(0 <= i && i <= digits && remainder < divided_by && kept < {TEN_TO_THE_38})\n"
     "    {\n"),
    # Adding the remainder ten times: the running sum stays below the divisor after each step,
    # and since remainder < divided_by, the first addition cannot reach the divisor, so the
    # digit ends below 10.
    ("      for (int addition = 0; addition < 10; addition++) {\n",
     "      for (int addition = 0; addition < 10; addition++)\n"
     "        __CPROVER_loop_invariant((addition == 0 && tenfold == 0 && digit == 0)"
     " || (1 <= addition && addition <= 10 && tenfold < divided_by && digit < (unsigned)addition))\n"
     "      {\n"),
]


def main() -> int:
    source = open(sys.argv[1]).read()
    header, annotated = DIGIT_LOOP
    if source.count(header) != 1:
        sys.stderr.write(f"the long-division digit loop is not found exactly once in {sys.argv[1]}: {header!r}\n")
        return 1
    source = source.replace(header, annotated)
    header, annotated = INNER_LOOP
    if source.count(header) == 1:
        source = source.replace(header, annotated)
    sys.stdout.write(source)
    return 0


if __name__ == "__main__":
    sys.exit(main())
