/* Shared by every CBMC harness in this directory: the inputs that the compiler can pass, and a
   256-bit integer to state exact values in. A harness includes this file, then the file of the
   Decimal runtime that it checks, from the copy that the check script puts on the include path.
   See ../../../../.claude/skills/verify-decimal-runtime-128-bit-headroom/SKILL.md. */
#include "decimal-runtime/coefficient/coefficient-type.h"
#include "decimal-runtime/rounding/rounding-mode.h"

int nondet_int(void);
__int128 nondet_int128(void);

/* Wide enough for every exact value below: 10^38 * 10^38 < 2^253. */
typedef signed __CPROVER_bitvector[256] exact_integer;

static exact_integer exact_power_of_ten(int n) {
  exact_integer power = 1;
  for (int i = 0; i < n; i++) power = power * 10;
  return power;
}

/* |coefficient| < 10^precision, computed without the runtime's own helpers. */
static int exact_coefficient_fits(exact_integer coefficient, int precision) {
  exact_integer limit = exact_power_of_ten(precision);
  return -limit < coefficient && coefficient < limit;
}

static int nondet_precision(void) {
  int precision = nondet_int();
  __CPROVER_assume(1 <= precision && precision <= 38);
  return precision;
}

static int nondet_scale_up_to(int precision) {
  int scale = nondet_int();
  __CPROVER_assume(0 <= scale && scale <= precision);
  return scale;
}

static au_rounding_mode_t nondet_rounding_mode(void) {
  int mode = nondet_int();
  __CPROVER_assume(AU_ROUND_NEAREST_EVEN <= mode && mode <= AU_ROUND_TOWARD_LESSER);
  return (au_rounding_mode_t)mode;
}

/* A coefficient of Decimal[precision, S], for any S. */
static au_decimal_t nondet_coefficient(int precision) {
  au_decimal_t coefficient = nondet_int128();
  __CPROVER_assume(exact_coefficient_fits(coefficient, precision));
  return coefficient;
}
