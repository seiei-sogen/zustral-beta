"""widen(x), from Decimal[P, S] to Decimal[P', S']. The compiler sees to it that S' >= S and P' - S' >= P - S."""
from coefficients_to_test import MAX_PRECISION, edge_coefficients, random_coefficient, random_type


def cases(rng, random_cases):
    for scale in range(MAX_PRECISION + 1):
        for new_scale in range(scale, MAX_PRECISION + 1):
            greatest_precision = MAX_PRECISION - (new_scale - scale)
            for coefficient in edge_coefficients(greatest_precision) if greatest_precision else [0]:
                yield (coefficient, scale, new_scale), coefficient * 10 ** (new_scale - scale)
    for _ in range(random_cases):
        precision, scale = random_type(rng)
        new_scale = rng.randint(scale, scale + MAX_PRECISION - precision)
        coefficient = random_coefficient(rng, precision)
        yield (coefficient, scale, new_scale), coefficient * 10 ** (new_scale - scale)


MUTANTS = []
