/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "../change-of-scale/exact.h"
#include "../outcome/store-within-integer-range.h"

/* From Decimal[P, scale] to the integer type whose values are least to greatest. An integer type
   has the values of scale 0, and every integer that a Decimal holds fits precision 38. */
au_decimal_outcome_t au_decimal_exact_to_integer(au_decimal_t coefficient, int scale, au_decimal_t least,
                                                 au_decimal_t greatest, au_decimal_t *result) {
  au_decimal_t integer;
  au_decimal_outcome_t outcome = au_decimal_exact(coefficient, scale, 38, 0, &integer);
  if (outcome != AU_DECIMAL_SUCCEEDED) return outcome;
  return au_decimal_store_within_integer_range(integer, least, greatest, result);
}
