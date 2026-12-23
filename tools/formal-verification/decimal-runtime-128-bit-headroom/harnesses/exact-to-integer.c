#include "decimal-runtime-under-check.h"
#include "decimal-runtime/conversion-to-integer/exact-to-integer.h"

/* The ends of the type are any two numbers from -2^63 to 2^64 - 1. */
int main(void) {
  au_decimal_t least = nondet_int128(), greatest = nondet_int128(), result;
  __CPROVER_assume(-((au_decimal_t)1 << 63) <= least && least <= greatest && greatest < (au_decimal_t)1 << 64);
  if (au_decimal_exact_to_integer(nondet_coefficient(38), nondet_scale_up_to(38), least, greatest, &result) ==
      AU_DECIMAL_SUCCEEDED)
    __CPROVER_assert(least <= result && result <= greatest, "an au_decimal_exact_to_integer result is a value of the type");
  return 0;
}
