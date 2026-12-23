#include "operation-test-program.h"
#include "decimal-runtime/arithmetic/multiply-and-round.h"

void run_operation(void) {
  au_decimal_t left = next_coefficient(), product;
  int left_scale = next_int();
  au_decimal_t right = next_coefficient();
  int right_scale = next_int(), precision = next_int(), scale = next_int();
  au_rounding_mode_t mode = (au_rounding_mode_t)next_int();
  print_outcome(au_decimal_multiply_and_round(left, left_scale, right, right_scale, precision, scale, mode, &product),
                &product);
}
