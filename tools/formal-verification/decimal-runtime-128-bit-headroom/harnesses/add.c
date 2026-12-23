#include "decimal-runtime-under-check.h"
#include "decimal-runtime/arithmetic/add.h"

int main(void) {
  int precision = nondet_precision();
  au_decimal_t left = nondet_coefficient(precision), right = nondet_coefficient(precision), sum;
  au_decimal_outcome_t outcome = au_decimal_add(left, right, precision, &sum);
  exact_integer exact = (exact_integer)left + (exact_integer)right;
  __CPROVER_assert(outcome == (exact_coefficient_fits(exact, precision) ? AU_DECIMAL_SUCCEEDED : AU_DECIMAL_OVERFLOW),
                   "au_decimal_add overflows exactly when the sum does not fit the precision");
  if (outcome == AU_DECIMAL_SUCCEEDED) __CPROVER_assert((exact_integer)sum == exact, "au_decimal_add returns the exact sum");
  return 0;
}
