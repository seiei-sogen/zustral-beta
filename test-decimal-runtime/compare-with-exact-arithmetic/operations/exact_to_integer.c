#include "operation-test-program.h"
#include "decimal-runtime/conversion-to-integer/exact-to-integer.h"

void run_operation(void) {
  au_decimal_t coefficient = next_coefficient(), result;
  int scale = next_int();
  au_decimal_t least = next_coefficient(), greatest = next_coefficient();
  print_outcome(au_decimal_exact_to_integer(coefficient, scale, least, greatest, &result), &result);
}
