"""divide(a, b, mode), of any two types, to Decimal[P, S]."""
import itertools
from fractions import Fraction

from coefficients_to_test import MAX_PRECISION, edge_types, edges_around, random_coefficient, random_type, signed_below
from exact_arithmetic import DIVISION_BY_ZERO, ROUNDING_MODES, rounded
from mutant_of_runtime import Mutant

LIMIT = 10**MAX_PRECISION


def dividends_with_quotient_near(kept, divisor, digits):
    """Dividends whose quotient, scaled by 10^digits, is kept, kept and a half, and next to both.

    With digits < 0, the quotient of the coefficients loses -digits digits. Then a half can
    also come with a remainder that only the division shows."""
    if digits < 0:
        unit = 10**-digits
        for dropped in (0, unit // 2 - 1, unit // 2, unit // 2 + 1, unit - 1):
            for remainder in {0, 1, divisor - 1}:
                yield (kept * unit + dropped) * divisor + remainder
    else:
        for halves in (2 * kept, 2 * kept + 1):
            nearest = halves * divisor // (2 * 10**digits)
            yield from (nearest - 1, nearest, nearest + 1)


def edge_operands(rng):
    for dividend in (0, 1, -1, LIMIT - 1):
        yield dividend, 0, 0, 0, 38, 0
        yield dividend, 38, 0, 38, 38, 38
    for dividend_scale, divisor_scale, (precision, scale) in itertools.product((0, 19, 38), (0, 19, 38), edge_types()):
        digits = divisor_scale + scale - dividend_scale
        # 2 * 10^digits as a factor of the divisor makes an exact half possible.
        halving = 2 * 10 ** max(0, digits)
        for divisor in [d for d in (1, 3, halving, 3 * halving, LIMIT // 2, LIMIT - 1) if d < LIMIT]:
            for kept in edges_around(10**precision):
                for dividend in signed_below(LIMIT, dividends_with_quotient_near(kept, divisor, digits)):
                    yield dividend, dividend_scale, rng.choice([1, -1]) * divisor, divisor_scale, precision, scale


def random_operands(rng):
    (dividend_precision, dividend_scale), (divisor_precision, divisor_scale) = random_type(rng), random_type(rng)
    divisor = random_coefficient(rng, divisor_precision)
    if rng.randrange(4) == 0:
        divisor = rng.choice([1, 2, 3, 7]) * 10 ** rng.randrange(divisor_precision)
    return random_coefficient(rng, dividend_precision), dividend_scale, divisor, divisor_scale, *random_type(rng)


def cases(rng, random_cases):
    randoms = (random_operands(rng) for _ in range(3 * random_cases))
    for operands in itertools.chain(edge_operands(rng), randoms):
        dividend, dividend_scale, divisor, divisor_scale, precision, scale = operands
        mode = rng.randrange(len(ROUNDING_MODES))
        if divisor == 0:
            expected = DIVISION_BY_ZERO
        else:
            exact = Fraction(dividend * 10**divisor_scale, divisor * 10**dividend_scale)
            expected = rounded(exact, precision, scale, mode)
        yield (*operands, mode), expected


MUTANTS = [
    Mutant("divide-multiplies-remainder-by-ten", "arithmetic/divide.h",
           """      for (int addition = 0; addition < 10; addition++) {
        tenfold += remainder;
        if (tenfold >= divided_by) { tenfold -= divided_by; digit++; }
      }""",
           "      tenfold = remainder * 10; digit = (unsigned)(tenfold / divided_by); tenfold %= divided_by;"),
    Mutant("divide-appends-digits-past-the-limit", "arithmetic/divide.h",
           "if (kept >= au_decimal_power_of_ten(37)) return AU_DECIMAL_OVERFLOW;", ""),
    Mutant("divide-calls-a-half-with-a-remainder-a-half", "arithmetic/divide.h",
           "else if (dropped == AU_DROPPED_HALF) dropped = AU_DROPPED_ABOVE_HALF;", ""),
    Mutant("divide-calls-a-quotient-with-a-remainder-exact", "arithmetic/divide.h",
           "if (dropped == AU_DROPPED_NOTHING) dropped = AU_DROPPED_BELOW_HALF;\n    else if", "if"),
]
