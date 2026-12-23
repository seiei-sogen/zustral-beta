#include "decimal-runtime-under-check.h"
#include "decimal-runtime/change-of-scale/widen.h"

/* The compiler guarantees new_scale >= scale and that the result fits Decimal[38, new_scale]. */
int main(void) {
  int new_scale = nondet_scale_up_to(38), scale = nondet_scale_up_to(new_scale);
  au_decimal_t coefficient = nondet_coefficient(38);
  __CPROVER_assume(exact_coefficient_fits((exact_integer)coefficient * exact_power_of_ten(new_scale - scale), 38));
  au_decimal_widen(coefficient, scale, new_scale);
  return 0;
}
