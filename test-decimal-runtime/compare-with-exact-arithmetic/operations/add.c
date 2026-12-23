#include "operation-test-program.h"
#include "decimal-runtime/arithmetic/add.h"

void run_operation(void) {
  au_decimal_t left = next_coefficient(), right = next_coefficient(), sum;
  int precision = next_int();
  print_outcome(au_decimal_add(left, right, precision, &sum), &sum);
}
