"""The result of an operation, by its definition (docs/decimal.md, sections 6, 7 and 8.1).

A value is a Fraction, so nothing is cut off before the one rounding. A result is the
coefficient, or the name of the failure as the message of section 8.1 writes it.
"""
from fractions import Fraction

OVERFLOW = "Overflow"
DIVISION_BY_ZERO = "Division by zero"
INEXACT = "Inexact"

# The index of a mode is its number in lib/decimal-runtime/rounding/rounding-mode.h.
ROUNDING_MODES = [
    "NearestEven",
    "NearestAwayFromZero",
    "NearestTowardZero",
    "AwayFromZero",
    "TowardZero",
    "TowardGreater",
    "TowardLesser",
]


def round_to_integer(value: Fraction, mode: str) -> int:
    lesser = value.numerator // value.denominator
    if value == lesser:
        return lesser
    greater = lesser + 1
    toward_zero, away_from_zero = (lesser, greater) if value > 0 else (greater, lesser)
    if mode == "TowardLesser":
        return lesser
    if mode == "TowardGreater":
        return greater
    if mode == "TowardZero":
        return toward_zero
    if mode == "AwayFromZero":
        return away_from_zero
    if value - lesser != Fraction(1, 2):
        return lesser if value - lesser < Fraction(1, 2) else greater
    return {
        "NearestEven": lesser if lesser % 2 == 0 else greater,
        "NearestAwayFromZero": away_from_zero,
        "NearestTowardZero": toward_zero,
    }[mode]


def within_precision(coefficient: int, precision: int) -> int | str:
    return coefficient if abs(coefficient) < 10**precision else OVERFLOW


def rounded(value: Fraction, precision: int, scale: int, mode: int) -> int | str:
    return within_precision(round_to_integer(value * 10**scale, ROUNDING_MODES[mode]), precision)


def exact(value: Fraction, precision: int, scale: int) -> int | str:
    coefficient = value * 10**scale
    return within_precision(int(coefficient), precision) if coefficient.denominator == 1 else INEXACT
