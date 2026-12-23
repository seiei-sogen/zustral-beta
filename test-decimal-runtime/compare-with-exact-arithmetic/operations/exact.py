"""exact(x), from Decimal[P, S] to Decimal[P', S']. A result that is both inexact and too great is Inexact."""
from fractions import Fraction

from coefficients_to_test import changes_of_scale
from exact_arithmetic import exact
from mutant_of_runtime import Mutant


def cases(rng, random_cases):
    for coefficient, scale, new_precision, new_scale in changes_of_scale(rng, random_cases):
        expected = exact(Fraction(coefficient, 10**scale), new_precision, new_scale)
        yield (coefficient, scale, new_precision, new_scale), expected


MUTANTS = [
    Mutant("exact-drops-digits", "change-of-scale/exact.h",
           "if (coefficient % unit != 0) return AU_DECIMAL_INEXACT;", ""),
]
