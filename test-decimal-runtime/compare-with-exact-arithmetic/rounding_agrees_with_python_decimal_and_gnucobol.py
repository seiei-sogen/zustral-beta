"""Checks round_to_integer, which every expected result rests on, against two implementations
that are not ours: the decimal module of Python, and the run of GnuCOBOL recorded for issue #3."""
import decimal
import pathlib
import random
from fractions import Fraction

from exact_arithmetic import ROUNDING_MODES, round_to_integer

RECORD_OF_GNUCOBOL = pathlib.Path(__file__).resolve().parents[2] / "docs/research/cobol-decimal-semantics/expected/rounding.txt"

# In the order of ROUNDING_MODES.
PYTHON_MODES = [decimal.ROUND_HALF_EVEN, decimal.ROUND_HALF_UP, decimal.ROUND_HALF_DOWN, decimal.ROUND_UP,
                decimal.ROUND_DOWN, decimal.ROUND_CEILING, decimal.ROUND_FLOOR]
COBOL_MODES = ["NEAREST-EVEN", "NEAREST-AWAY-FROM-ZERO", "NEAREST-TOWARD-ZERO", "AWAY-FROM-ZERO",
               "TRUNCATION", "TOWARD-GREATER", "TOWARD-LESSER"]


def check_against_python_decimal() -> int:
    rng = random.Random(19)
    checked = 0
    for _ in range(5000):
        digits = rng.choice([1, 2, 3, 5, 8])
        coefficient = rng.choice([rng.randrange(-10**6, 10**6), rng.randrange(-200, 200) * 5 * 10 ** (digits - 1)])
        for mode, python_mode in zip(ROUNDING_MODES, PYTHON_MODES, strict=True):
            expected = decimal.Decimal(coefficient).scaleb(-digits).quantize(decimal.Decimal(1), rounding=python_mode)
            assert round_to_integer(Fraction(coefficient, 10**digits), mode) == expected, (coefficient, digits, mode)
            checked += 1
    return checked


def check_against_gnucobol() -> int:
    modes = dict(zip(COBOL_MODES, ROUNDING_MODES, strict=True))
    checked = 0
    for line in RECORD_OF_GNUCOBOL.read_text().splitlines():
        name, _, rest = line.partition(" ")
        if name not in modes or "=" not in rest or "size-error" in rest:
            continue
        value, result = rest.split("=")
        assert round_to_integer(Fraction(value) * 100, modes[name]) == Fraction(result) * 100, line
        checked += 1
    assert checked > 0, f"no rounding found in {RECORD_OF_GNUCOBOL}"
    return checked


def check() -> None:
    print(f"the expected roundings agree with python decimal on {check_against_python_decimal()} values"
          f" and with gnucobol on {check_against_gnucobol()}")
