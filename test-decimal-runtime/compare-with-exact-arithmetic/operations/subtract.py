"""a - b, both of Decimal[P, S]."""
from coefficients_to_test import pairs_of_one_type
from exact_arithmetic import within_precision


def cases(rng, random_cases):
    for left, right, precision in pairs_of_one_type(rng, random_cases):
        yield (left, right, precision), within_precision(left - right, precision)


MUTANTS = []
