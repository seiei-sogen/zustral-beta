"""multiply(a, b, mode), of any two types, to Decimal[P, S]."""
import itertools
from fractions import Fraction

from coefficients_to_test import MAX_PRECISION, edge_types, edges_around, random_coefficient, random_type, signed_below
from exact_arithmetic import ROUNDING_MODES, rounded
from mutant_of_runtime import Mutant

LIMIT = 10**MAX_PRECISION


def operands_with_product_near(kept, digits):
    """Pairs whose product, divided by 10^digits, is kept, kept and a half, and next to both."""
    if digits > 0:
        # right * left is halves * 10^digits / 2, which is an exact half when halves is odd.
        dropped_by_right = min(digits, 38)
        right = 5 * 10 ** (dropped_by_right - 1)
        for halves in (2 * kept, 2 * kept + 1):
            left = halves * 10 ** (digits - dropped_by_right)
            yield from ((left - 1, right), (left, right), (left + 1, right), (left, right - 1), (left, right + 1))
    for right in (1, 3, 10**19 - 1, 10**19, 10**19 + 1, LIMIT // 2, LIMIT - 1):
        for halves in (2 * kept, 2 * kept + 1):
            nearest = int(Fraction(halves * Fraction(10) ** digits, 2 * right))
            yield from ((nearest - 1, right), (nearest, right), (nearest + 1, right))


def edge_operands(rng):
    for left_scale, right_scale, (precision, scale) in itertools.product((0, 19, 38), (0, 19, 38), edge_types()):
        for kept in edges_around(10**precision):
            for left, right in operands_with_product_near(kept, left_scale + right_scale - scale):
                if 0 <= right < LIMIT:
                    for signed_left in signed_below(LIMIT, [left]):
                        yield signed_left, left_scale, rng.choice([1, -1]) * right, right_scale, precision, scale


def random_operands(rng):
    (left_precision, left_scale), (right_precision, right_scale) = random_type(rng), random_type(rng)
    return random_coefficient(rng, left_precision), left_scale, random_coefficient(rng, right_precision), right_scale, *random_type(rng)


def cases(rng, random_cases):
    randoms = (random_operands(rng) for _ in range(3 * random_cases))
    for operands in itertools.chain(edge_operands(rng), randoms):
        left, left_scale, right, right_scale, precision, scale = operands
        mode = rng.randrange(len(ROUNDING_MODES))
        yield (*operands, mode), rounded(Fraction(left * right, 10 ** (left_scale + right_scale)), precision, scale, mode)


HEADER = "arithmetic/multiply-and-round.h"
MUTANTS = [
    Mutant("multiply-forgets-the-carry-into-the-upper-half", HEADER, "left_upper * right_upper + middle / half", "left_upper * right_upper"),
    Mutant("multiply-forgets-the-carry-into-the-middle", HEADER, " + lowest / half", ""),
    Mutant("multiply-ignores-the-upper-half-when-it-adds-digits", HEADER, "upper != 0 || ", ""),
    Mutant("multiply-lets-the-result-wrap-when-it-adds-digits", HEADER, " || lower >= au_decimal_power_of_ten(38 + digits)", ""),
    Mutant("multiply-lets-the-kept-digits-pass-the-limit", HEADER, "if (upper >= unit) return AU_DECIMAL_OVERFLOW;", ""),
    Mutant("multiply-calls-a-half-with-a-lower-half-a-half", HEADER,
           "else if (dropped == AU_DROPPED_HALF) dropped = AU_DROPPED_ABOVE_HALF;", ""),
    Mutant("multiply-calls-a-product-with-a-lower-half-exact", HEADER,
           "if (dropped == AU_DROPPED_NOTHING) dropped = AU_DROPPED_BELOW_HALF;\n    else if", "if"),
]
