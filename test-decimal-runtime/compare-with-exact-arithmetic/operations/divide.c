#include "operation-test-program.h"
#include "decimal-runtime/arithmetic/divide.h"

void run_operation(void) {
  au_decimal_t dividend = next_coefficient(), quotient;
  int dividend_scale = next_int();
  au_decimal_t divisor = next_coefficient();
  int divisor_scale = next_int(), precision = next_int(), scale = next_int();
  au_rounding_mode_t mode = (au_rounding_mode_t)next_int();
  print_outcome(au_decimal_divide(dividend, dividend_scale, divisor, divisor_scale, precision, scale, mode, &quotient),
                &quotient);
}
