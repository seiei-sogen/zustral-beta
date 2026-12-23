"""exact(x), from Decimal[P, S] to an integer type. A result that is both inexact and out of range is Inexact."""
from fractions import Fraction

from exact_arithmetic import INEXACT
from integers_to_test import coefficients_and_integer_types, within_integer_type
from mutant_of_runtime import Mutant


def cases(rng, random_cases):
    for coefficient, scale, integer_type in coefficients_and_integer_types(rng, random_cases):
        value = Fraction(coefficient, 10**scale)
        expected = within_integer_type(int(value), integer_type) if value.denominator == 1 else INEXACT
        yield (coefficient, scale, *integer_type), expected


MUTANTS = [
    Mutant("exact-to-integer-ignores-the-least-value", "outcome/store-within-integer-range.h",
           "integer < least || ", ""),
]
