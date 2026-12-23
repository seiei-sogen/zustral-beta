"""parse reads the canonical text of every value of Decimal[P, S] back to the value (docs/decimal.md, section 11.3)."""
from operations.write_canonical_text import coefficients_with_their_type


def cases(rng, random_cases):
    for coefficient, precision, scale in coefficients_with_their_type(rng, random_cases):
        yield (coefficient, precision, scale), coefficient


MUTANTS = []
