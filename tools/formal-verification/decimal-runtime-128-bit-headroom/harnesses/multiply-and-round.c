#include "decimal-runtime-under-check.h"
#include "decimal-runtime/arithmetic/multiply-and-round.h"

/* P1 = P2 = 38 admits every coefficient of every precision, and every scale. */
int main(void) {
  int left_scale = nondet_scale_up_to(38), right_scale = nondet_scale_up_to(38);
  int precision = nondet_precision(), scale = nondet_scale_up_to(precision);
  au_rounding_mode_t mode = nondet_rounding_mode();
  au_decimal_t left = nondet_coefficient(38), right = nondet_coefficient(38), product;
  au_decimal_outcome_t outcome =
      au_decimal_multiply_and_round(left, left_scale, right, right_scale, precision, scale, mode, &product);
  if (outcome == AU_DECIMAL_SUCCEEDED)
    __CPROVER_assert(exact_coefficient_fits(product, precision),
                     "an au_decimal_multiply_and_round result fits the result precision");
  return 0;
}
