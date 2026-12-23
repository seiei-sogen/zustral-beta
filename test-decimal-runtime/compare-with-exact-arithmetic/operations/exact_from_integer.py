"""exact(x), from an integer type to Decimal[P', S']."""
from fractions import Fraction

from exact_arithmetic import exact
from integers_to_test import integers_and_decimal_types


def cases(rng, random_cases):
    for value, new_precision, new_scale in integers_and_decimal_types(rng, random_cases):
        yield (value, 0, new_precision, new_scale), exact(Fraction(value), new_precision, new_scale)


MUTANTS = []
