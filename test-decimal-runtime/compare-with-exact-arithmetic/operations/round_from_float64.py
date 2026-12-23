"""round(x, mode), from Float64 to Decimal[P, S]. The binary value is the exact one (docs/decimal.md, section 9.3)."""
from fractions import Fraction

from coefficients_to_test import edge_types
from exact_arithmetic import ROUNDING_MODES, rounded
from floats_to_test import FLOATING_POINT_ROUNDING_SETTINGS, INFINITY_AND_NAN_BITS, bits_of, floats_and_decimal_types
from mutant_of_runtime import Mutant

NOT_FINITE = "Not finite"


def cases(rng, random_cases):
    for bits in INFINITY_AND_NAN_BITS:
        for precision, scale in edge_types():
            for setting in FLOATING_POINT_ROUNDING_SETTINGS:
                yield (bits, precision, scale, 0, setting), NOT_FINITE
    for value, precision, scale in floats_and_decimal_types(rng, random_cases):
        mode = rng.randrange(len(ROUNDING_MODES))
        expected = rounded(Fraction(value), precision, scale, mode)
        for setting in FLOATING_POINT_ROUNDING_SETTINGS:
            yield (bits_of(value), precision, scale, mode, setting), expected


RUNTIME_FILE = "conversion-with-float64/round-from-float64.h"
MUTANTS = [
    Mutant("round-from-float64-calls-more-than-a-half-a-half", RUNTIME_FILE,
           "bits_below_half ? AU_DROPPED_ABOVE_HALF : AU_DROPPED_HALF", "AU_DROPPED_HALF"),
    Mutant("round-from-float64-drops-the-product-above-128-bits", RUNTIME_FILE,
           "+ (low_product >> 64);", "+ (low_product >> 64); high = (unsigned long long)high;"),
    Mutant("round-from-float64-keeps-a-coefficient-past-the-limit", RUNTIME_FILE,
           " || kept >= au_decimal_power_of_ten(38)", ""),
    Mutant("round-from-float64-takes-infinity-and-nan-for-numbers", RUNTIME_FILE,
           "if (biased_exponent == 0x7ff) return AU_DECIMAL_NOT_FINITE;", ""),
]
