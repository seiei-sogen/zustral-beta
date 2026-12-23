"""parse(text), to Decimal[P, S] (docs/decimal.md, section 11.3)."""
import itertools
import re
from fractions import Fraction

from coefficients_to_test import MAX_PRECISION, edge_types, edges_around
from exact_arithmetic import exact
from mutant_of_runtime import Mutant
from operations.write_canonical_text import canonical_text, coefficients_with_their_type

NONE = "None"

# Of Decimal[7, 2]. The first ones are the examples of the specification.
TEXTS_READ_AS = {
    b"+1.50": 150, b"1.5": 150, b"1.500": 150, b"007.50": 750, b"1.234": NONE, b"100000.00": NONE,
    b"-0": 0, b"-0.00": 0, b"+0": 0, b"-1.50": -150, b"99999.99": 9999999, b"-99999.99000": -9999999,
    # The digit separator of Zustral, and the ones of data.
    b"1'000.25": NONE, b"1,000.25": NONE, b"1_000.25": NONE, b"1 000.25": NONE, b"1,5": NONE,
    b"1e3": NONE, b"1.5e3": NONE, b"1E3": NONE, b"1.5e-1": NONE,
    b" 1.50": NONE, b"1.50 ": NONE, b"\t1.50": NONE, b"1.50\n": NONE, b"1.50\r\n": NONE, b"- 1.50": NONE, b" ": NONE,
    b".5": NONE, b"5.": NONE, b"-.5": NONE, b"-5.": NONE, b".": NONE, b"-.": NONE,
    b"": NONE, b"-": NONE, b"+": NONE, b"--1": NONE, b"+-1": NONE, b"1-": NONE, b"1.-5": NONE,
    b"1.2.3": NONE, b"1..2": NONE, b"1.50.": NONE,
    b"\0": NONE, b"1.50\0": NONE, b"\0001.50": NONE, b"1\0.50": NONE,
    b"NaN": NONE, b"Infinity": NONE, b"0x1": NONE, "\uff11".encode(): NONE, "\u0661".encode(): NONE, "\u22121".encode(): NONE,
}


def parsed(text: bytes, precision: int, scale: int) -> int | str:
    if not re.fullmatch(rb"[+-]?[0-9]+(\.[0-9]+)?", text):
        return NONE
    coefficient = exact(Fraction(text.decode()), precision, scale)
    return coefficient if isinstance(coefficient, int) else NONE


def short_texts():
    """Every text of at most 5 bytes of the format, and every byte in every position next to digits."""
    for length in range(6):
        for text in itertools.product(b"01.-+", repeat=length):
            yield bytes(text)
    for byte in range(256):
        for text in (b"%c", b"1%c", b"%c1", b"1%c1", b"1.%c", b"1.1%c1"):
            yield text % byte


def texts_around_the_precision(precision: int, scale: int):
    """Values next to 10^P, and integers that wrap to a small one at 128 bits. Each is written with
    zeros before and after it, more of them than any counter of digits up to 38 holds."""
    for coefficient in [*edges_around(10**precision), 2**127 + 1, 2**128 - 1, 2**128, 2**128 + 1, 2**128 * 10 + 1]:
        text = canonical_text(abs(coefficient), scale)
        point = "" if scale else "."
        for sign, zeros_before in itertools.product(("", "+", "-"), (0, 1, 38, 300, 4000)):
            yield f"{sign}{'0' * zeros_before}{text}".encode()
        for zeros_after, last in itertools.product((1, 38, 300, 4000), ("", "1")):
            yield f"{text}{point}{'0' * zeros_after}{last}".encode()


def random_text(rng, text: str) -> bytes:
    """The canonical text, or one with a byte dropped, doubled or replaced."""
    at = rng.randrange(len(text))
    middle = rng.choice([text[at], "", text[at] * 2, rng.choice("0123456789.+- ")])
    return f"{text[:at]}{middle}{text[at + 1:]}".encode()


def cases(rng, random_cases):
    def case(text, precision, scale, expected):
        return (precision, scale, len(text), *text), expected

    for text, expected in TEXTS_READ_AS.items():
        assert parsed(text, 7, 2) == expected, text
        yield case(text, 7, 2, expected)
    for text in short_texts():
        for precision, scale in ((1, 0), (1, 1), (2, 1), (MAX_PRECISION, 2)):
            yield case(text, precision, scale, parsed(text, precision, scale))
    for precision, scale in edge_types():
        for text in texts_around_the_precision(precision, scale):
            yield case(text, precision, scale, parsed(text, precision, scale))
    for coefficient, precision, scale in coefficients_with_their_type(rng, random_cases):
        text = random_text(rng, canonical_text(coefficient, scale))
        yield case(text, precision, scale, parsed(text, precision, scale))


MUTANTS = [
    Mutant("parse-wraps-at-128-bits", "text/parse.h", "if (magnitude >= limit_before_next_digit) return 0;", ""),
    Mutant("parse-drops-digits-below-the-scale", "text/parse.h", "if (digit != 0) return 0;", ""),
    Mutant("parse-takes-a-text-that-needs-a-digit", "text/parse.h", "if (needs_digit) return 0;", ""),
    Mutant("parse-takes-a-second-point", "text/parse.h", "!after_point && ", ""),
    Mutant("parse-reads-past-the-end", "text/parse.h", "at < length", "at <= length"),
    Mutant("parse-ignores-the-sign", "text/parse.h", "negative ? -coefficient : coefficient", "coefficient"),
    Mutant("parse-writes-a-result-when-it-fails", "text/parse.h", "magnitude = 0;", "magnitude = 0; *parsed = 0;"),
]
