#!/usr/bin/env python3
"""Recomputes the tables in docs/decimal.md that can be derived mechanically.

  python3 docs/check-decimal-tables.py

Checks the rounding examples (section 7.2) against Python's decimal module,
and the literal types (section 3.2, second table) against the rule in the text:
where no type reaches, an integer literal is Decimal[digits of its value, 0],
and a literal with a decimal point is a compile error, so it has no row.
Exits 1 when a cell differs, or when a row of that table is anything other than
an integer literal of at most 38 digits and its type.
"""
import pathlib
import re
import sys
from decimal import (
    ROUND_CEILING,
    ROUND_DOWN,
    ROUND_FLOOR,
    ROUND_HALF_DOWN,
    ROUND_HALF_EVEN,
    ROUND_HALF_UP,
    ROUND_UP,
    Decimal,
)

MODES = {
    "NearestEven": ROUND_HALF_EVEN,
    "NearestAwayFromZero": ROUND_HALF_UP,
    "NearestTowardZero": ROUND_HALF_DOWN,
    "AwayFromZero": ROUND_UP,
    "TowardZero": ROUND_DOWN,
    "TowardGreater": ROUND_CEILING,
    "TowardLesser": ROUND_FLOOR,
}
ROUNDING_INPUTS = ["2.345", "2.355", "-2.345", "2.344"]

spec = (pathlib.Path(__file__).parent / "decimal.md").read_text()
mismatches = 0


def between(start: str, end: str) -> str:
    return spec[spec.index(start) : spec.index(end)]


cells = 0
for line in between("### 7.2", "### 7.3").splitlines():
    row = re.match(r"\| `(\w+)` \| (.*) \|$", line)
    if not row or row.group(1) not in MODES:
        continue
    written = [c.strip().replace("−", "-") for c in row.group(2).split("|")]
    for value, cell in zip(ROUNDING_INPUTS, written, strict=True):
        expected = str(Decimal(value).quantize(Decimal("0.01"), rounding=MODES[row.group(1)]))
        cells += 1
        if cell != expected:
            mismatches += 1
            print(f"7.2 {row.group(1)} {value}: document {cell}, computed {expected}")
print(f"rounding cells checked: {cells}")

rows = 0
# The first two lines of the table are its heading and the separator under it.
for line in between("| リテラル | 型 |", "**どちらでもない位置。**").splitlines()[2:]:
    if not line.startswith("|"):
        break
    rows += 1
    row = re.fullmatch(r"\| `([+-]?\d+(?:'\d+)*)` \| `Decimal\[(\d+), (\d+)\]` \|", line)
    if not row:
        mismatches += 1
        print(f"3.2 {line}: not an integer literal and its type")
        continue
    literal, precision, scale = row.groups()
    computed_precision = len(str(abs(int(literal.replace("'", "")))))
    if computed_precision > 38:
        mismatches += 1
        print(f"3.2 {literal}: has {computed_precision} digits, and more than 38 is a compile error")
    elif (computed_precision, 0) != (int(precision), int(scale)):
        mismatches += 1
        print(f"3.2 {literal}: document Decimal[{precision}, {scale}], computed Decimal[{computed_precision}, 0]")
print(f"literal rows checked: {rows}")

if cells != 28 or rows == 0:
    print("a table was not found where expected")
    sys.exit(1)
sys.exit(1 if mismatches else 0)
