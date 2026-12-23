"""a * b, of Decimal[P1, S1] and Decimal[P2, S2]. The compiler sees to it that P1 + P2 <= 38."""
import itertools

from coefficients_to_test import MAX_PRECISION, edge_coefficients, random_coefficient


def cases(rng, random_cases):
    for left_precision in range(1, MAX_PRECISION):
        for right_precision in {1, MAX_PRECISION - left_precision}:
            for left, right in itertools.product(edge_coefficients(left_precision), edge_coefficients(right_precision)):
                yield (left, right), left * right
    for _ in range(random_cases):
        left_precision = rng.randrange(1, MAX_PRECISION)
        left = random_coefficient(rng, left_precision)
        right = random_coefficient(rng, rng.randint(1, MAX_PRECISION - left_precision))
        yield (left, right), left * right


MUTANTS = []
