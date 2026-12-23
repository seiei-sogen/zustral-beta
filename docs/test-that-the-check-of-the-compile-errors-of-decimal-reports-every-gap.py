#!/usr/bin/env python3
"""Tests docs/check-that-every-compile-error-of-decimal-has-a-test.py.

  python3 docs/test-that-the-check-of-the-compile-errors-of-decimal-reports-every-gap.py

Runs the check on copies of docs/decimal.md and of the table of tests, with one change in each
copy. The check must exit 0 without a change, and 1 with a FINDING for each change below.
Exits 1 when it does not.
"""
import pathlib
import shutil
import subprocess
import sys
import tempfile

root = pathlib.Path(__file__).resolve().parent.parent
check = "check-that-every-compile-error-of-decimal-has-a-test.py"
spec = "decimal.md"
table = "compile-errors-of-decimal-and-the-tests-of-each.txt"
line = "- `round` の元が `Float32` である。\n"
test = "  026-decimal-conversions/133-round-of-a-float32\n"

# What changes, the file, the text that goes, and the text that comes in its place.
changes = [
    ("a new line", spec, line, line + "- 新しい。\n"),
    ("a new line with another bullet", spec, line, line + "* 新しい。\n"),
    ("a new line with a number", spec, line, line + "1. 新しい。\n"),
    ("a new line after a tab", spec, line, line + "\t- 新しい。\n"),
    ("a new line above the first group", spec, "**型**\n", "- 新しい。\n\n**型**\n"),
    ("a line that goes on below", spec, line, line + "  新しい。\n"),
    ("a new paragraph", spec, line, line + "\n新しい。\n"),
    ("a line that is there twice", spec, line, line * 2),
    ("a line that is gone", spec, line, ""),
    ("a line cut in two", spec, line, line.replace("が ", "が\n  ")),
    ("a line that is not in the table", table, line, ""),
    ("a line without a test", table, test, ""),
    ("a test that does not exist", table, test, "  026-decimal-conversions/133\n"),
    ("a test that expects no error", table, test, "  026-decimal-conversions/001-example-of-the-operations\n"),
]


def findings_after(name: str, old: str, new: str) -> tuple[int, str]:
    with tempfile.TemporaryDirectory() as copy:
        docs = pathlib.Path(copy) / "docs"
        docs.mkdir()
        (docs.parent / "test-programs").symlink_to(root / "test-programs")
        for file in (check, spec, table):
            shutil.copy(root / "docs" / file, docs / file)
        text = (docs / name).read_text(encoding="utf-8")
        assert old in text, f"{name} does not have {old!r}"
        (docs / name).write_text(text.replace(old, new, 1), encoding="utf-8")
        run = subprocess.run([sys.executable, docs / check], capture_output=True, text=True)
        return run.returncode, run.stdout


missed = []
if findings_after(spec, line, line)[0] != 0:
    missed.append("the check fails without a change")
for what, file, old, new in changes:
    status, output = findings_after(file, old, new)
    if status != 1 or "FINDING" not in output:
        missed.append(f"the check does not report {what}")

print(f"changes: {len(changes)}, missed: {len(missed)}")
for message in missed:
    print("FAIL:", message)
sys.exit(1 if missed else 0)
