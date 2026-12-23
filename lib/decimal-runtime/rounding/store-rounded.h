/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "../outcome/store-within-precision.h"
#include "rounds-away-from-zero.h"

/* Rounds the kept digits of an exact result once, then checks the precision (docs/decimal.md, section 6).
   kept < 10^38. */
au_decimal_outcome_t au_decimal_store_rounded(int negative, au_decimal_magnitude_t kept, au_dropped_part_t dropped,
                                              int precision, au_rounding_mode_t mode, au_decimal_t *result) {
  if (au_decimal_rounds_away_from_zero(mode, negative, (int)(kept % 2), dropped)) kept++;
  au_decimal_t coefficient = (au_decimal_t)kept;
  return au_decimal_store_within_precision(negative ? -coefficient : coefficient, precision, result);
}
