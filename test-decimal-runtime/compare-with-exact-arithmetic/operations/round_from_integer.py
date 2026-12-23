"""round(x, mode), from an integer type to Decimal[P', S']. Nothing is dropped, so the mode is not used."""
from fractions import Fraction

from exact_arithmetic import ROUNDING_MODES, exact
from integers_to_test import integers_and_decimal_types


def cases(rng, random_cases):
    for value, new_precision, new_scale in integers_and_decimal_types(rng, random_cases):
        mode = rng.randrange(len(ROUNDING_MODES))
        yield (value, 0, new_precision, new_scale, mode), exact(Fraction(value), new_precision, new_scale)


MUTANTS = []
