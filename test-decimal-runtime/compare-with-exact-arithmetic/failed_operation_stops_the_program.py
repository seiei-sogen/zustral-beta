"""A failed operation stops the program with the message of docs/decimal.md, section 8.1, and in the
way of the overflow of an integer: one line on stderr, exit code 255, and stdout written out."""
import pathlib
import subprocess
import tempfile

MODE = "AU_ROUND_NEAREST_EVEN"

# The call of the runtime, what the compiler knows of it, and the line on stderr before the position
# (None: it succeeds).
CASES = [
    # The nine rows of the table.
    ("au_decimal_add(9999999, 1, 7, &result)", "add (Decimal[7, 2])", "Overflow in add (Decimal[7, 2])"),
    ("au_decimal_subtract(-9999999, 1, 7, &result)", "subtract (Decimal[7, 2])", "Overflow in subtract (Decimal[7, 2])"),
    (f"au_decimal_multiply_and_round(100000000000, 0, 1, 0, 11, 0, {MODE}, &result)", "multiply (Decimal[11, 0])",
     "Overflow in multiply (Decimal[11, 0])"),
    (f"au_decimal_divide(1, 0, 0, 0, 9, 4, {MODE}, &result)", "divide (Decimal[9, 4])",
     "Division by zero in divide (Decimal[9, 4])"),
    (f"au_decimal_divide(100000, 0, 1, 0, 9, 4, {MODE}, &result)", "divide (Decimal[9, 4])",
     "Overflow in divide (Decimal[9, 4])"),
    (f"au_decimal_round(99995, 2, 4, 1, {MODE}, &result)", "round (Decimal[4, 1])", "Overflow in round (Decimal[4, 1])"),
    (f"au_decimal_round_from_float64(__builtin_nan(\"\"), 4, 1, {MODE}, &result)", "round (Decimal[4, 1])",
     "Not finite in round (Decimal[4, 1])"),
    ("au_decimal_exact(12345, 3, 7, 2, &result)", "exact (Decimal[7, 2])", "Inexact in exact (Decimal[7, 2])"),
    ("au_decimal_exact_to_integer(2147483648, 0, INT32_MIN, INT32_MAX, &result)", "exact (Int32)",
     "Overflow in exact (Int32)"),
    # Both inexact and out of range.
    ("au_decimal_exact(123456785, 3, 7, 2, &result)", "exact (Decimal[7, 2])", "Inexact in exact (Decimal[7, 2])"),
    ("au_decimal_exact_to_integer(21474836485, 1, INT32_MIN, INT32_MAX, &result)", "exact (Int32)",
     "Inexact in exact (Int32)"),
    # The operations that the table does not tell apart.
    (f"au_decimal_round_from_float64(1000.0, 4, 1, {MODE}, &result)", "round (Decimal[4, 1])",
     "Overflow in round (Decimal[4, 1])"),
    (f"au_decimal_round_to_integer(1275, 1, INT8_MIN, INT8_MAX, {MODE}, &result)", "round (Int8)",
     "Overflow in round (Int8)"),
    # The longest message.
    (f"au_decimal_divide(1, 0, 0, 0, 38, 38, {MODE}, &result)", "divide (Decimal[38, 38])",
     "Division by zero in divide (Decimal[38, 38])"),
    ("au_decimal_add(9999998, 1, 7, &result)", "add (Decimal[7, 2])", None),
]

# As in the generated C, the prelude stands before the runtime. It declares stdout as another type
# than stdio.h does. The argument is the number of the case.
TEST_PROGRAM = """
#include "check-that-the-c-compiler-and-target-are-supported.h"
#include <stdlib.h>
#include "prelude.c"
#include "decimal-runtime/arithmetic/add.h"
#include "decimal-runtime/arithmetic/divide.h"
#include "decimal-runtime/arithmetic/multiply-and-round.h"
#include "decimal-runtime/arithmetic/subtract.h"
#include "decimal-runtime/conversion-to-integer/exact-to-integer.h"
#include "decimal-runtime/conversion-to-integer/round-to-integer.h"
#include "decimal-runtime/conversion-with-float64/round-from-float64.h"
#include "decimal-runtime/outcome/stop-unless-succeeded.h"

int main(int argc, char **argv) {
  au_decimal_t result = 0;
  au_printf("before");
  switch (atoi(argv[argc - 1])) {
%s
  }
  au_printf(", result %%lld", (long long)result);
  return 0;
}
"""


def check(c_compiler: str, lib: pathlib.Path) -> None:
    calls = "\n".join(f'    case {number}: au_decimal_stop_unless_succeeded({call}, "{operation}", "Interest.zum:42"); break;'
                      for number, (call, operation, _) in enumerate(CASES))
    with tempfile.TemporaryDirectory() as directory:
        program = pathlib.Path(directory) / "test-program"
        # -fwrapv: as cli/Os.ml compiles the generated C.
        subprocess.run([c_compiler, "-fwrapv", "-w", "-I", lib, "-x", "c", "-o", program, "-"],
                       input=TEST_PROGRAM % calls, text=True, check=True)
        for number, (call, _, message) in enumerate(CASES):
            run = subprocess.run([program, str(number)], capture_output=True, text=True)
            expected = (255, "before", f"{message} at Interest.zum:42\n") if message else (0, "before, result 9999999", "")
            actual = (run.returncode, run.stdout, run.stderr)
            assert actual == expected, f"{call}: {actual}, expected {expected}"
    print(f"a failed operation stops the program as section 8.1 says in {len(CASES)} cases")
