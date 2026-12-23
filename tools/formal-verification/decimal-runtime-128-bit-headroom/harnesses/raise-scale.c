#include "decimal-runtime-under-check.h"
#include "decimal-runtime/change-of-scale/raise-scale.h"

/* au_decimal_round and au_decimal_exact call it when new_scale >= scale. P = 38 admits every
   coefficient of every precision. */
int main(void) {
  int precision = nondet_precision(), new_scale = nondet_scale_up_to(precision), scale = nondet_scale_up_to(new_scale);
  au_decimal_t raised;
  if (au_decimal_raise_scale(nondet_coefficient(38), scale, precision, new_scale, &raised) == AU_DECIMAL_SUCCEEDED)
    __CPROVER_assert(exact_coefficient_fits(raised, precision), "an au_decimal_raise_scale result fits the result precision");
  return 0;
}
