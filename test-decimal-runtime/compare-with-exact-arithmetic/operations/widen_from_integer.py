"""widen(x), from an integer type to Decimal[P', S']. The compiler sees to it that P' - S' holds the digits of the type."""
from coefficients_to_test import MAX_PRECISION
from integers_to_test import INTEGER_TYPES


def cases(rng, random_cases):
    for integer_type in INTEGER_TYPES:
        for new_scale in range(MAX_PRECISION - integer_type.digits + 1):
            for value in (*integer_type.edges(), rng.randint(integer_type.least, integer_type.greatest)):
                yield (value, 0, new_scale), value * 10**new_scale


MUTANTS = []
