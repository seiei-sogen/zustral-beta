#!/usr/bin/env python3
"""Compares the Decimal runtime (lib/decimal-runtime/) with exact arithmetic, operation by operation.

  CC=clang python3 test-decimal-runtime/compare-with-exact-arithmetic/compare-every-operation-and-its-mutants.py [OPERATION...]

For each operation in operations/: compiles its test program with the C compiler that CC names
(default: cc), runs it on the cases, and compares each line of the output with the expected
result. Then it does the same with each mutant of the runtime that the operation lists, and must
detect it. Before that, it checks how a failed operation stops the program. README.md says how to add
an operation.
"""
import importlib
import multiprocessing
import os
import pathlib
import random
import shutil
import signal
import subprocess
import sys
import tempfile

import failed_operation_stops_the_program
import rounding_agrees_with_python_decimal_and_gnucobol
from mutant_of_runtime import write_mutant

HERE = pathlib.Path(__file__).resolve().parent
LIB = HERE.parents[1] / "lib"
CC = os.environ.get("CC", "cc")
RANDOM_CASES = 10000

# The sanitizer stops the program instead of calling its library, which some clang do not have.
# The compiler wrappers of nix add -fno-strict-overflow, which hides the overflow of signed
# integers from the sanitizer; -fstrict-overflow after it brings the check back (issue #68).
SANITIZER = ["-O1", "-fsanitize=undefined", "-fsanitize-undefined-trap-on-error", "-fstrict-overflow"]


def print_version_of_c_compiler() -> None:
    version = subprocess.run([CC, "--version"], capture_output=True, text=True, check=True).stdout.splitlines()[0]
    print(f"{CC}: {version}", flush=True)
    # nix-shell leaves the clang of the system in PATH, and its version is not pinned (issue #68).
    if "clang" in version and not shutil.which(CC).startswith("/nix/store/"):
        sys.exit(f"{shutil.which(CC)} is not the clang of nix. Run this in: nix-shell --arg withClang16ForChecksThatCompileCWithClang true")


def compare(operation: str, cases: list, directory: pathlib.Path, flags: list) -> tuple[str, list[str]]:
    """The signal that stopped the test program ("" if none), and the lines that differ from the expected result."""
    program = directory / "test-program"
    source = HERE / "operations" / f"{operation}.c"
    # -lm: glibc keeps fesetround, which floating-point-rounding-setting.h calls, in libm.
    subprocess.run([CC, *SANITIZER, *flags, "-I", LIB, "-I", HERE, "-o", program, source, "-lm"], check=True)
    lines = [" ".join(map(str, arguments)) for arguments, _ in cases]
    run = subprocess.run([program], input="\n".join([str(len(cases)), *lines]), stdout=subprocess.PIPE, text=True)
    if run.returncode < 0:
        return signal.Signals(-run.returncode).name, []
    run.check_returncode()
    results = run.stdout.splitlines()
    return "", [f"{line} -> {result}, expected {expected}"
                for line, result, (_, expected) in zip(lines, results, cases, strict=True) if result != str(expected)]


def compare_operation_and_its_mutants(operation: str) -> dict:
    module = importlib.import_module(f"operations.{operation}")
    cases = list(module.cases(random.Random(73), RANDOM_CASES))
    with tempfile.TemporaryDirectory() as temporary:
        stopped, mismatches = compare(operation, cases, pathlib.Path(temporary), ["-Wall", "-Wextra", "-Werror"])
        if stopped:
            mismatches = [f"the test program was stopped by {stopped}"] * len(cases)
        report = [f"{operation}: {len(cases)} cases, {len(mismatches)} mismatches"]
        report += [f"  {mismatch}" for mismatch in mismatches[:5]]
        detected = 0
        for mutant in module.MUTANTS:
            directory = pathlib.Path(temporary) / mutant.name
            write_mutant(mutant, LIB / "decimal-runtime", directory / "decimal-runtime")
            mutant_stopped, mutant_mismatches = compare(operation, cases, directory, ["-w", "-I", directory])
            is_detected = bool(mutant_stopped if mutant.detected_by_sanitizer else mutant_mismatches)
            detected += is_detected
            how = f"stopped by {mutant_stopped}" if mutant_stopped else f"{len(mutant_mismatches)} mismatches"
            report.append(f"  mutant {mutant.name}: {'detected' if is_detected else 'NOT detected'} ({how})")
    print("\n".join(report), flush=True)
    return {"cases": len(cases), "mismatches": len(mismatches), "mutants": len(module.MUTANTS), "detected": detected}


def main() -> int:
    operations = sys.argv[1:] or sorted(path.stem for path in (HERE / "operations").glob("*.c"))
    print_version_of_c_compiler()
    rounding_agrees_with_python_decimal_and_gnucobol.check()
    failed_operation_stops_the_program.check(CC, LIB)
    with multiprocessing.Pool() as pool:
        reports = pool.map(compare_operation_and_its_mutants, operations, chunksize=1)
    total = {key: sum(report[key] for report in reports) for key in reports[0]}
    missed = total["mutants"] - total["detected"]
    print(f"match {total['cases'] - total['mismatches']} / mismatch {total['mismatches']}")
    print(f"mutants detected {total['detected']} / not detected {missed}")
    return 1 if total["mismatches"] or missed else 0


if __name__ == "__main__":
    sys.exit(main())
