"""approximate(x), from Decimal[P, S] to the nearest Float64, ties to the even significand (docs/decimal.md, section 9.4)."""
from coefficients_to_test import MAX_PRECISION, edge_coefficients, random_coefficient, random_type, signed_below
from floats_to_test import FLOATING_POINT_ROUNDING_SETTINGS, bits_of
from mutant_of_runtime import Mutant

LIMIT = 10**MAX_PRECISION


def coefficients_near_powers_of_two(scale):
    for exponent in range(-126, 127):
        nearest = 10**scale * 2**exponent if exponent >= 0 else 10**scale // 2**-exponent
        yield from (nearest - 1, nearest, nearest + 1)


def coefficients_near_halves(rng, scale):
    """An odd number of 54 bits lies in the middle of two Float64 values, also when it is multiplied by
    a power of two. It is a value of the scale when it is multiplied by 5^scale. The greatest one,
    2^54 - 1, rounds up to the next power of two."""
    for exponent in range(MAX_PRECISION * 4):
        step = 5**scale * 2**exponent
        for significand in (2**52, 2**52 + 1, rng.randrange(2**52, 2**53), 2**53 - 1):
            half = (2 * significand + 1) * step
            yield from (half - 1, half, half + 1)


def coefficients_and_scales(rng, random_cases):
    for scale in range(MAX_PRECISION + 1):
        near_powers, near_halves = coefficients_near_powers_of_two(scale), coefficients_near_halves(rng, scale)
        for coefficient in signed_below(LIMIT, (*near_powers, *near_halves, *edge_coefficients(MAX_PRECISION))):
            yield coefficient, scale
    for _ in range(random_cases):
        precision, scale = random_type(rng)
        yield random_coefficient(rng, precision), scale


def cases(rng, random_cases):
    for coefficient, scale in coefficients_and_scales(rng, random_cases):
        # Python divides two integers to the nearest float, ties to even.
        expected = int(bits_of(coefficient / 10**scale), 16)
        for setting in FLOATING_POINT_ROUNDING_SETTINGS:
            yield (coefficient, scale, setting), expected


RUNTIME_FILE = "conversion-with-float64/approximate.h"
COMPARISON_WITH_HALF = "au_decimal_compare_dropped_part_with_half(remainder, unit)"
# With exponent > 0 the remainder holds the bits of the integer part that do not fit, times 10^scale,
# and below them the decimal fraction, which is this.
DECIMAL_FRACTION = "remainder % au_decimal_power_of_ten(scale)"

MUTANTS = [
    # The first five are the mistakes that the plan of issue #68 made in its candidate (observation 5).
    Mutant("approximate-takes-the-odd-significand-at-a-tie", RUNTIME_FILE, "significand % 2", "!(significand % 2)"),
    Mutant("approximate-calls-more-than-a-half-a-half", RUNTIME_FILE,
           COMPARISON_WITH_HALF, "remainder * 2 >= unit ? AU_DROPPED_HALF : AU_DROPPED_NOTHING"),
    Mutant("approximate-forgets-the-bits-of-the-integer-part-that-do-not-fit", RUNTIME_FILE, COMPARISON_WITH_HALF,
           f"exponent > 0 && remainder * 2 > unit && {DECIMAL_FRACTION} == 0 ? AU_DROPPED_HALF : {COMPARISON_WITH_HALF}"),
    Mutant("approximate-forgets-the-remainder-of-the-division", RUNTIME_FILE, COMPARISON_WITH_HALF,
           f"exponent > 0 ? au_decimal_compare_dropped_part_with_half(remainder - {DECIMAL_FRACTION}, unit)"
           " : remainder * 2 >= unit ? AU_DROPPED_HALF : AU_DROPPED_NOTHING"),
    Mutant("approximate-forgets-the-carry-into-the-next-power-of-two", RUNTIME_FILE,
           "+ significand)", "+ (significand >> 53 ? 1ULL << 52 : significand))"),
    # Right under the default setting only, so the other three settings must detect it.
    Mutant("approximate-calls-strtod", RUNTIME_FILE, "  au_float64_t nearest = {.bits = 0};\n", """\
  char text[64];
  au_decimal_magnitude_t digits = au_decimal_magnitude_of(coefficient);
  unsigned long long split = 10000000000000000000ULL;
  snprintf(text, sizeof text, "%s%llu%019llue-%d", coefficient < 0 ? "-" : "",
           (unsigned long long)(digits / split), (unsigned long long)(digits % split), scale);
  return strtod(text, NULL);
  au_float64_t nearest = {.bits = 0};
"""),
]
