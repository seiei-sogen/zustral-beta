#include "decimal-runtime-under-check.h"
#include "decimal-runtime/arithmetic/multiply.h"

/* The compiler guarantees P1 + P2 <= 38. The overflow checks cover the product. */
int main(void) {
  int left_precision = nondet_precision(), right_precision = nondet_precision();
  __CPROVER_assume(left_precision + right_precision <= 38);
  au_decimal_t left = nondet_coefficient(left_precision), right = nondet_coefficient(right_precision);
  au_decimal_multiply(left, right);
  return 0;
}
