/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "../change-of-scale/round.h"
#include "../outcome/store-within-integer-range.h"

/* From Decimal[P, scale] to the integer type whose values are least to greatest. An integer type
   has the values of scale 0, and every integer that a Decimal rounds to fits precision 38. */
au_decimal_outcome_t au_decimal_round_to_integer(au_decimal_t coefficient, int scale, au_decimal_t least,
                                                 au_decimal_t greatest, au_rounding_mode_t mode, au_decimal_t *rounded) {
  au_decimal_t integer;
  au_decimal_outcome_t outcome = au_decimal_round(coefficient, scale, 38, 0, mode, &integer);
  if (outcome != AU_DECIMAL_SUCCEEDED) return outcome;
  return au_decimal_store_within_integer_range(integer, least, greatest, rounded);
}
