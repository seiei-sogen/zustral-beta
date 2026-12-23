#include "decimal-runtime-under-check.h"
#include "decimal-runtime/change-of-scale/raise-scale.h"

/* Stands in for au_decimal_raise_scale. exact.c and round.c check that function for every
   coefficient of 38 digits and every scale; this checks that au_decimal_parse passes no other. */
static au_decimal_outcome_t raise_scale_of_checked_arguments(au_decimal_t coefficient, int scale, int precision,
                                                             int new_scale, au_decimal_t *result) {
  __CPROVER_assert(exact_coefficient_fits(coefficient, 38), "the digits that were read fit 38 digits");
  __CPROVER_assert(0 <= scale && scale <= new_scale, "no more digits after the point than the scale were kept");
  *result = coefficient;
  return AU_DECIMAL_SUCCEEDED;
}
#define au_decimal_raise_scale raise_scale_of_checked_arguments
#include "decimal-runtime/text/parse.h"

/* Every text of at most 40 bytes. 2^128 has 39 digits, so 40 are enough to wrap the magnitude.
   An empty text has no byte to read, so it comes as a null pointer. */
int main(void) {
  int precision = nondet_precision(), scale = nondet_scale_up_to(precision);
  unsigned char text[40]; /* Not initialized: every byte is nondeterministic. */
  int length = nondet_int();
  __CPROVER_assume(0 <= length && length <= 40);
  au_decimal_t parsed;
  au_decimal_parse(length > 0 ? &text[0] : (unsigned char *)0, (__SIZE_TYPE__)length, precision, scale, &parsed);
  return 0;
}
