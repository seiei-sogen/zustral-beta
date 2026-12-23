#include "decimal-runtime-under-check.h"
#include "decimal-runtime/arithmetic/divide.h"

/* P1 = P2 = 38 admits every coefficient of every precision, and every scale. The check script
   replaces the long-division loop by its invariant (inject-long-division-loop-invariant.py), so
   every number of digits from -38 to 76 is covered in one run. */
int main(void) {
  int dividend_scale = nondet_scale_up_to(38), divisor_scale = nondet_scale_up_to(38);
  int precision = nondet_precision(), scale = nondet_scale_up_to(precision);
  au_rounding_mode_t mode = nondet_rounding_mode();
  au_decimal_t dividend = nondet_coefficient(38), divisor = nondet_coefficient(38), quotient;
  au_decimal_outcome_t outcome =
      au_decimal_divide(dividend, dividend_scale, divisor, divisor_scale, precision, scale, mode, &quotient);
  __CPROVER_assert((outcome == AU_DECIMAL_DIVISION_BY_ZERO) == (divisor == 0),
                   "au_decimal_divide reports a division by zero exactly when the divisor is zero");
  if (outcome == AU_DECIMAL_SUCCEEDED)
    __CPROVER_assert(exact_coefficient_fits(quotient, precision), "an au_decimal_divide result fits the result precision");
  return 0;
}
