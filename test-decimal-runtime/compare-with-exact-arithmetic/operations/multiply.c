#include "operation-test-program.h"
#include "decimal-runtime/arithmetic/multiply.h"

void run_operation(void) {
  au_decimal_t left = next_coefficient(), right = next_coefficient();
  print_coefficient(au_decimal_multiply(left, right));
}
