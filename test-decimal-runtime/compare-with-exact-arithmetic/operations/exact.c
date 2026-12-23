#include "operation-test-program.h"
#include "decimal-runtime/change-of-scale/exact.h"

void run_operation(void) {
  au_decimal_t coefficient = next_coefficient(), result;
  int scale = next_int(), new_precision = next_int(), new_scale = next_int();
  print_outcome(au_decimal_exact(coefficient, scale, new_precision, new_scale, &result), &result);
}
