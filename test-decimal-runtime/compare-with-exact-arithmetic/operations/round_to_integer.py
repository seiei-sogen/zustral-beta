"""round(x, mode), from Decimal[P, S] to an integer type. The range is checked after the rounding."""
from fractions import Fraction

from exact_arithmetic import ROUNDING_MODES, round_to_integer
from integers_to_test import coefficients_and_integer_types, within_integer_type
from mutant_of_runtime import Mutant


def cases(rng, random_cases):
    for coefficient, scale, integer_type in coefficients_and_integer_types(rng, random_cases):
        for mode, name in enumerate(ROUNDING_MODES):
            rounded = round_to_integer(Fraction(coefficient, 10**scale), name)
            yield (coefficient, scale, *integer_type, mode), within_integer_type(rounded, integer_type)


MUTANTS = [
    Mutant("round-to-integer-ignores-the-greatest-value", "outcome/store-within-integer-range.h",
           " || integer > greatest", ""),
]
