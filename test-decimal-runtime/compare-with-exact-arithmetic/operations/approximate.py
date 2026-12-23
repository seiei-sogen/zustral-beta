"""approximate(x), from Decimal[P, S] to the nearest Float64, ties to the even significand (docs/decimal.md, section 9.4)."""
from coefficients_to_test import MAX_PRECISION, edge_coefficients, random_coefficient, random_type, signed_below
from floats_to_test import FLOATING_POINT_ROUNDING_SETTINGS, bits_of

LIMIT = 10**MAX_PRECISION


def coefficients_near_powers_of_two(scale):
    for exponent in range(-126, 127):
        nearest = 10**scale * 2**exponent if exponent >= 0 else 10**scale // 2**-exponent
        yield from (nearest - 1, nearest, nearest + 1)


def coefficients_near_halves(rng, scale):
    """An odd number of 54 bits lies in the middle of two Float64 values, also when it is multiplied by
    a power of two. It is a value of the scale when it is multiplied by 5^scale. The greatest one,
    2^54 - 1, rounds up to the next power of two."""
    for exponent in range(MAX_PRECISION * 4):
        step = 5**scale * 2**exponent
        for significand in (2**52, 2**52 + 1, rng.randrange(2**52, 2**53), 2**53 - 1):
            half = (2 * significand + 1) * step
            yield from (half - 1, half, half + 1)


def coefficients_and_scales(rng, random_cases):
    for scale in range(MAX_PRECISION + 1):
        near_powers, near_halves = coefficients_near_powers_of_two(scale), coefficients_near_halves(rng, scale)
        for coefficient in signed_below(LIMIT, (*near_powers, *near_halves, *edge_coefficients(MAX_PRECISION))):
            yield coefficient, scale
    for _ in range(random_cases):
        precision, scale = random_type(rng)
        yield random_coefficient(rng, precision), scale


def cases(rng, random_cases):
    for coefficient, scale in coefficients_and_scales(rng, random_cases):
        # Python divides two integers to the nearest float, ties to even.
        expected = int(bits_of(coefficient / 10**scale), 16)
        for setting in FLOATING_POINT_ROUNDING_SETTINGS:
            yield (coefficient, scale, setting), expected


MUTANTS = []
