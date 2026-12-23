#include "operation-test-program.h"
#include "decimal-runtime/conversion-to-integer/round-to-integer.h"

void run_operation(void) {
  au_decimal_t coefficient = next_coefficient(), rounded;
  int scale = next_int();
  au_decimal_t least = next_coefficient(), greatest = next_coefficient();
  au_rounding_mode_t mode = (au_rounding_mode_t)next_int();
  print_outcome(au_decimal_round_to_integer(coefficient, scale, least, greatest, mode, &rounded), &rounded);
}
