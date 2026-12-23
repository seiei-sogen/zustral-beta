/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "coefficient-type.h"

/* 0 <= exponent <= 38. */
au_decimal_magnitude_t au_decimal_power_of_ten(int exponent) {
  au_decimal_magnitude_t power = 1;
  for (int i = 0; i < exponent; i++) power *= 10;
  return power;
}
