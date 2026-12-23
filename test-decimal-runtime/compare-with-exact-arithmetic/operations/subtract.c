#include "operation-test-program.h"
#include "decimal-runtime/arithmetic/subtract.h"

void run_operation(void) {
  au_decimal_t left = next_coefficient(), right = next_coefficient(), difference;
  int precision = next_int();
  print_outcome(au_decimal_subtract(left, right, precision, &difference), &difference);
}
