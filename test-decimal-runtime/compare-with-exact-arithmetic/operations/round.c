#include "operation-test-program.h"
#include "decimal-runtime/change-of-scale/round.h"

void run_operation(void) {
  au_decimal_t coefficient = next_coefficient(), rounded;
  int scale = next_int(), new_precision = next_int(), new_scale = next_int();
  au_rounding_mode_t mode = (au_rounding_mode_t)next_int();
  print_outcome(au_decimal_round(coefficient, scale, new_precision, new_scale, mode, &rounded), &rounded);
}
