"""a + b, both of Decimal[P, S]."""
from coefficients_to_test import pairs_of_one_type
from exact_arithmetic import within_precision
from mutant_of_runtime import Mutant


def cases(rng, random_cases):
    for left, right, precision in pairs_of_one_type(rng, random_cases):
        yield (left, right, precision), within_precision(left + right, precision)


MUTANTS = [
    # Two coefficients that wrap at 128 bits give a sum that does not fit the precision either,
    # so every result stays right. This mutant shows that the sanitizer works (issue #68).
    Mutant("add-wraps", "arithmetic/add.h",
           "if (__builtin_add_overflow(left, right, &exact)) return AU_DECIMAL_OVERFLOW;",
           "exact = left + right;",
           detected_by_sanitizer=True),
]
