#include "decimal-runtime-under-check.h"
#include "decimal-runtime/change-of-scale/exact.h"

/* P = 38 admits every coefficient of every precision. When new_scale >= scale, au_decimal_exact
   returns what au_decimal_raise_scale returns, and raise-scale.c checks that: one harness for
   both cases runs a hundred times longer. */
int main(void) {
  int scale = nondet_scale_up_to(38), precision = nondet_precision(), new_scale = nondet_scale_up_to(precision);
  __CPROVER_assume(new_scale < scale);
  au_decimal_t result;
  if (au_decimal_exact(nondet_coefficient(38), scale, precision, new_scale, &result) == AU_DECIMAL_SUCCEEDED)
    __CPROVER_assert(exact_coefficient_fits(result, precision), "an au_decimal_exact result fits the result precision");
  return 0;
}
