"""The Float64 values that the conversions are compared on, and the settings that must not change a result."""
import math
import random
import struct
from fractions import Fraction

from coefficients_to_test import MAX_PRECISION, edge_types, random_type

# Each case runs once under each setting of floating-point-rounding-setting.h.
FLOATING_POINT_ROUNDING_SETTINGS = range(4)

INFINITY_AND_NAN_BITS = ["7ff0000000000000", "fff0000000000000", "7ff8000000000000", "fff8000000000000",
                         "7ff0000000000001", "ffffffffffffffff"]


def bits_of(value: float) -> str:
    return struct.pack(">d", value).hex()


def with_neighbours(value: float) -> list[float]:
    """The value and the next Float64 on both sides, with both signs."""
    return [sign * near for near in (math.nextafter(value, -math.inf), value, math.nextafter(value, math.inf))
            for sign in (1, -1)]


def halves_at_scale(rng: random.Random, scale: int):
    """The Float64 values that lie in the middle of two values of the scale are odd * 2^-(scale + 1)."""
    for odd in (1, 3, 5, 2 * rng.randrange(2**30) + 1, 2 * rng.randrange(2**52) + 1, 2**53 - 1):
        yield math.ldexp(odd, -(scale + 1))


def floats_and_decimal_types(rng: random.Random, random_cases: int):
    """A finite Float64, and the precision and scale it is rounded to.

    The edges are every power of two, the exact halves, the coefficient 3 * 10^38, the limit of the
    Decimal and half a unit below it, one unit and a half, zero, and their neighbours."""
    for exponent in range(-1074, 1024):
        for value in with_neighbours(math.ldexp(1.0, exponent)):
            yield value, *rng.choice([(MAX_PRECISION, 0), (MAX_PRECISION, MAX_PRECISION), random_type(rng)])
    for scale in range(MAX_PRECISION + 1):
        for half in halves_at_scale(rng, scale):
            for value in with_neighbours(half):
                yield value, MAX_PRECISION, scale
        # As a signed number of 128 bits, this coefficient would be negative, with a magnitude below 10^38.
        for value in with_neighbours(3 * 10.0 ** (MAX_PRECISION - scale)):
            yield value, MAX_PRECISION, scale
    for precision, scale in edge_types():
        limit, unit = Fraction(10 ** (precision - scale)), Fraction(1, 10**scale)
        for exact in (Fraction(0), unit / 2, unit, limit - unit, limit - unit / 2, limit, limit + unit):
            for value in with_neighbours(float(exact)):
                yield value, precision, scale
    for _ in range(random_cases):
        if rng.randrange(4) == 0:
            value = struct.unpack(">d", rng.randbytes(8))[0]
        else:
            value = rng.uniform(-1, 1) * 10.0 ** rng.randrange(-40, 40)
        if math.isfinite(value):
            yield value, *random_type(rng)
