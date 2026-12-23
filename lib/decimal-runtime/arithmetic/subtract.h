/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "../outcome/store-within-precision.h"

/* Both operands and the difference are Decimal[precision, S]. */
au_decimal_outcome_t au_decimal_subtract(au_decimal_t left, au_decimal_t right, int precision, au_decimal_t *difference) {
  au_decimal_t exact;
  if (__builtin_sub_overflow(left, right, &exact)) return AU_DECIMAL_OVERFLOW;
  return au_decimal_store_within_precision(exact, precision, difference);
}
