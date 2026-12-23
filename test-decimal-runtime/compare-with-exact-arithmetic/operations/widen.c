#include "operation-test-program.h"
#include "decimal-runtime/change-of-scale/widen.h"

void run_operation(void) {
  au_decimal_t coefficient = next_coefficient();
  int scale = next_int(), new_scale = next_int();
  print_coefficient(au_decimal_widen(coefficient, scale, new_scale));
}
