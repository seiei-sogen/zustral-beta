#include "decimal-runtime-under-check.h"
#include "decimal-runtime/conversion-with-float64/approximate.h"

/* P = 38 admits every coefficient of every precision. The exponent of the result shows that no bit
   is shifted out of the Float64: CBMC does not check the << of unsigned integers. */
int main(void) {
  int scale = nondet_scale_up_to(38);
  au_decimal_t coefficient = nondet_coefficient(38);
  au_float64_t nearest;
  nearest.value = au_decimal_approximate(coefficient, scale);
  int biased_exponent = (int)(nearest.bits >> 52 & 0x7ff);
  if (coefficient == 0) __CPROVER_assert(nearest.bits == 0, "au_decimal_approximate gives the positive zero for zero");
  else {
    __CPROVER_assert(nearest.bits >> 63 == (coefficient < 0), "au_decimal_approximate keeps the sign");
    __CPROVER_assert(1023 - 127 <= biased_exponent && biased_exponent <= 1023 + 127,
                     "au_decimal_approximate gives a normal Float64 between 2^-127 and 2^128");
  }
  return 0;
}
