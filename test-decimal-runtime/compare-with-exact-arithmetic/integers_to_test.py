"""The integer types, and the values that the conversions with them are compared on: every edge, then random ones."""
import random
from typing import NamedTuple

from coefficients_to_test import MAX_PRECISION, edge_types, edges_around, random_coefficient, random_type, signed_below
from exact_arithmetic import OVERFLOW


class IntegerType(NamedTuple):
    least: int
    greatest: int

    def edges(self) -> list[int]:
        return sorted({value for value in (self.least, self.least + 1, -1, 0, 1, self.greatest - 1, self.greatest)
                       if value in self})

    def __contains__(self, value) -> bool:
        return self.least <= value <= self.greatest

    @property
    def digits(self) -> int:
        """The digits that widen asks for (docs/decimal.md, section 9.2)."""
        return len(str(self.greatest))


# Nat8 to Nat64 and Int8 to Int64. Index and ByteSize have the values of Nat64.
INTEGER_TYPES = [IntegerType(0, 2**bits - 1) for bits in (8, 16, 32, 64)] + [
    IntegerType(-(2 ** (bits - 1)), 2 ** (bits - 1) - 1) for bits in (8, 16, 32, 64)]


def within_integer_type(integer: int, integer_type: IntegerType) -> int | str:
    return integer if integer in integer_type else OVERFLOW


def integers_and_decimal_types(rng: random.Random, random_cases: int):
    """A value of an integer type, and the precision and scale it is changed to.

    The edges are the ends of the integer type and the limit of the Decimal, 10^(P - S)."""
    for integer_type in INTEGER_TYPES:
        around_digits = [(integer_digits + scale, scale) for scale in (0, 1, MAX_PRECISION - integer_type.digits - 1)
                         for integer_digits in range(integer_type.digits - 1, integer_type.digits + 2)]
        for precision, scale in sorted({*edge_types(), *around_digits}):
            limit = 10 ** (precision - scale)
            for value in sorted({*integer_type.edges(), *signed_below(limit + 2, edges_around(limit))}):
                if value in integer_type:
                    yield value, precision, scale
    for _ in range(random_cases):
        integer_type = rng.choice(INTEGER_TYPES)
        yield rng.randint(integer_type.least, integer_type.greatest) >> rng.choice([0, 0, 8, 24, 56]), *random_type(rng)


def coefficients_and_integer_types(rng: random.Random, random_cases: int):
    """A coefficient, its scale, and the integer type it is changed to.

    The edges are the coefficients next to zero and to both ends of the type, with a part to
    drop that is nothing, next to a half, a half, or almost one."""
    for integer_type in INTEGER_TYPES:
        for scale in (0, 1, 18, 19, 28, 35, 37, 38):
            unit = 10**scale
            for integer in {0, *(end + step for end in integer_type for step in (-1, 0, 1)), 10**MAX_PRECISION // unit - 1}:
                for dropped in {0, 1, unit // 2 - 1, unit // 2, unit // 2 + 1, unit - 1}:
                    for coefficient in {integer * unit + dropped, integer * unit - dropped}:
                        if abs(coefficient) < 10**MAX_PRECISION:
                            yield coefficient, scale, integer_type
    for _ in range(random_cases):
        precision, scale = random_type(rng)
        yield random_coefficient(rng, precision), scale, rng.choice(INTEGER_TYPES)
