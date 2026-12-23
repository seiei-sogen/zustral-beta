"""The canonical text of a value of Decimal[P, S] (docs/decimal.md, section 11.1).

The expected text is the one that the decimal module of Python writes, which is not ours."""
import decimal

from coefficients_to_test import MAX_PRECISION, edge_coefficients, random_coefficient, random_type, signed_below
from mutant_of_runtime import Mutant

EXAMPLES_OF_THE_SPECIFICATION = [(150, 2, "1.50"), (-5, 2, "-0.05"), (0, 2, "0.00")]


def canonical_text(coefficient: int, scale: int) -> str:
    digits = tuple(int(digit) for digit in str(abs(coefficient)))
    return format(decimal.Decimal((int(coefficient < 0), digits, -scale)), "f")


def coefficients_with_their_type(rng, random_cases: int):
    """A coefficient, P and S. The edges are, for every P and S, the least and the greatest
    coefficients, and the ones next to 10^S, where the integer part gets its first digit."""
    for precision in range(1, MAX_PRECISION + 1):
        for scale in range(precision + 1):
            around_one = signed_below(10**precision, [10**scale - 1, 10**scale, 10**scale + 1])
            for coefficient in sorted({*edge_coefficients(precision), *around_one}):
                yield coefficient, precision, scale
    for _ in range(random_cases):
        precision, scale = random_type(rng)
        yield random_coefficient(rng, precision), precision, scale


def buffer_after_writing(text: str) -> str:
    return f"{len(text)} {text.ljust(42, '#')}"


def cases(rng, random_cases):
    for coefficient, scale, text in EXAMPLES_OF_THE_SPECIFICATION:
        yield (coefficient, scale), buffer_after_writing(text)
    for coefficient, precision, scale in coefficients_with_their_type(rng, random_cases):
        text = canonical_text(coefficient, scale)
        assert len(text) <= precision + 3
        yield (coefficient, scale), buffer_after_writing(text)


MUTANTS = [
    Mutant("text-omits-the-zero-before-the-point", "text/write-canonical-text.h", "digits <= scale", "digits < scale"),
    Mutant("text-ends-with-a-point-at-scale-zero", "text/write-canonical-text.h", "scale != 0 && ", ""),
]
