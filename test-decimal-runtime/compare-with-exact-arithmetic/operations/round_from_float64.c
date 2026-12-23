#include "operation-test-program.h"
#include "floating-point-rounding-setting.h"
#include "decimal-runtime/conversion-with-float64/round-from-float64.h"

void run_operation(void) {
  au_float64_t value;
  value.bits = strtoull(next_argument(), NULL, 16);
  int precision = next_int(), scale = next_int();
  au_rounding_mode_t mode = (au_rounding_mode_t)next_int();
  set_next_floating_point_rounding();
  au_decimal_t rounded;
  print_outcome(au_decimal_round_from_float64(value.value, precision, scale, mode, &rounded), &rounded);
}
