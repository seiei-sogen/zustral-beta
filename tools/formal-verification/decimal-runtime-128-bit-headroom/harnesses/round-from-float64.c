#include "decimal-runtime-under-check.h"
#include "decimal-runtime/change-of-scale/raise-scale.h"

/* raise-scale.c checks au_decimal_raise_scale for |coefficient| < 10^38, and the first check of the
   function refuses a greater one. One harness for both runs for too long, so any outcome that
   raise-scale.c allows stands for the function here. */
static au_decimal_outcome_t any_outcome_of_raise_scale(au_decimal_t coefficient, int scale, int precision, int new_scale,
                                                       au_decimal_t *raised) {
  *raised = nondet_coefficient(precision);
  return nondet_int() ? AU_DECIMAL_SUCCEEDED : AU_DECIMAL_OVERFLOW;
}
#define au_decimal_raise_scale any_outcome_of_raise_scale
#include "decimal-runtime/conversion-with-float64/round-from-float64.h"

unsigned long long nondet_unsigned_long_long(void);

/* Every Float64 bit pattern, infinity and NaN included. */
int main(void) {
  au_float64_t value;
  value.bits = nondet_unsigned_long_long();
  int precision = nondet_precision(), scale = nondet_scale_up_to(precision);
  au_rounding_mode_t mode = nondet_rounding_mode();
  au_decimal_t rounded;
  if (au_decimal_round_from_float64(value.value, precision, scale, mode, &rounded) == AU_DECIMAL_SUCCEEDED)
    __CPROVER_assert(exact_coefficient_fits(rounded, precision), "an au_decimal_round_from_float64 result fits the result precision");
  return 0;
}
