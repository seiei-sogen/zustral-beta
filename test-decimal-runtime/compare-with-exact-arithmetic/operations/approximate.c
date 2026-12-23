#include "operation-test-program.h"
#include "floating-point-rounding-setting.h"
#include "decimal-runtime/conversion-with-float64/approximate.h"

void run_operation(void) {
  au_decimal_t coefficient = next_coefficient();
  int scale = next_int();
  set_next_floating_point_rounding();
  au_float64_t nearest;
  nearest.value = au_decimal_approximate(coefficient, scale);
  /* As a number, so that a mismatch shows how many Float64 values lie between. */
  printf("%llu\n", nearest.bits);
}
