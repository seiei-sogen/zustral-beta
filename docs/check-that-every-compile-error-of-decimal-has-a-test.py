#!/usr/bin/env python3
"""Checks that every compile error in section 14 of docs/decimal.md has a test.

  python3 docs/check-that-every-compile-error-of-decimal-has-a-test.py

docs/compile-errors-of-decimal-and-the-tests-of-each.txt has the lines of section 14, word for
word, and under each the directories of its tests. Reports
  - a line of section 14 that the file does not have, or has without a test,
  - a line of section 14 that is there twice, or that is neither a group nor starts with "- ",
  - a line of the file that section 14 does not have,
  - a test that does not exist, or that does not expect a compile error (zustral-stderr.txt).
Exits 1 on any finding. Whether a test shows the error of its line is for a person to read.
"""
import pathlib
import re
import sys

docs = pathlib.Path(__file__).resolve().parent
suites = docs.parent / "test-programs" / "suites"
tests_file = "compile-errors-of-decimal-and-the-tests-of-each.txt"

spec = (docs / "decimal.md").read_text(encoding="utf-8")
section = spec[spec.index("\n## 14. ") : spec.index("\n## 15. ")]
errors: list[str] = []
findings = []
# The section starts with an introduction. From the first group or error on, every line is one of the two.
for line in section[re.search(r"^(\*\*|- )", section, re.M).start() :].splitlines():
    if line.startswith("- "):
        if line[2:] in errors:
            findings.append(f"this line of section 14 is there twice: {line[2:]}")
        errors.append(line[2:])
    elif line and not re.fullmatch(r"\*\*.*\*\*", line):
        findings.append(f'section 14 has a line that is neither a group nor starts with "- ": {line}')

tests_of: dict[str, list[str]] = {}
current = None
for number, line in enumerate((docs / tests_file).read_text(encoding="utf-8").splitlines(), 1):
    if not line or line.startswith("#"):
        continue
    if line.startswith("- "):
        current = line[2:]
        if current in tests_of:
            findings.append(f"{tests_file}:{number}: this line is there twice: {current}")
        tests_of.setdefault(current, [])
    elif current is not None and (test := re.fullmatch(r"  (\S+)(?: #37待ち)?", line)):
        tests_of[current].append(test.group(1))
    else:
        findings.append(f"{tests_file}:{number}: neither a line of section 14 nor a test: {line}")

for error in errors:
    if error not in tests_of:
        findings.append(f"this line of section 14 is not in {tests_file}: {error}")
for error, tests in tests_of.items():
    if error not in errors:
        findings.append(f"this line of {tests_file} is not in section 14: {error}")
    if not tests:
        findings.append(f"this line of {tests_file} has no test: {error}")
    for test in tests:
        if not (suites / test).is_dir():
            findings.append(f"the test {test} does not exist. It is for the line: {error}")
        elif not (suites / test / "zustral-stderr.txt").is_file():
            findings.append(f"the test {test} expects no compile error. It is for the line: {error}")

print(f"lines of section 14: {len(errors)}, tests: {sum(map(len, tests_of.values()))}, findings: {len(findings)}")
for finding in findings:
    print("FINDING:", finding)
sys.exit(1 if findings else 0)
