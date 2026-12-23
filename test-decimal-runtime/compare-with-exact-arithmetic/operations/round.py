"""round(x, mode), from Decimal[P, S] to Decimal[P', S']."""
from fractions import Fraction

from coefficients_to_test import changes_of_scale
from exact_arithmetic import ROUNDING_MODES, rounded
from mutant_of_runtime import Mutant


def cases(rng, random_cases):
    for coefficient, scale, new_precision, new_scale in changes_of_scale(rng, random_cases):
        for mode in range(len(ROUNDING_MODES)):
            expected = rounded(Fraction(coefficient, 10**scale), new_precision, new_scale, mode)
            yield (coefficient, scale, new_precision, new_scale, mode), expected


MUTANTS = [
    Mutant("nearest-even-takes-odd", "rounding/rounds-away-from-zero.h",
           "(dropped == AU_DROPPED_HALF && kept_is_odd)", "(dropped == AU_DROPPED_HALF && !kept_is_odd)"),
    Mutant("toward-greater-ignores-sign", "rounding/rounds-away-from-zero.h",
           "case AU_ROUND_TOWARD_GREATER: return !negative;", "case AU_ROUND_TOWARD_GREATER: return 1;"),
]
