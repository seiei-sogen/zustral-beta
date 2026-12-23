/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "../rounding/store-rounded.h"
#include "raise-scale.h"

/* From Decimal[P, scale] to Decimal[precision, new_scale]. */
au_decimal_outcome_t au_decimal_round(au_decimal_t coefficient, int scale, int precision, int new_scale,
                                      au_rounding_mode_t mode, au_decimal_t *rounded) {
  if (new_scale >= scale) return au_decimal_raise_scale(coefficient, scale, precision, new_scale, rounded);
  au_decimal_magnitude_t magnitude = au_decimal_magnitude_of(coefficient);
  au_decimal_magnitude_t unit = au_decimal_power_of_ten(scale - new_scale);
  au_dropped_part_t dropped = au_decimal_compare_dropped_part_with_half(magnitude % unit, unit);
  return au_decimal_store_rounded(coefficient < 0, magnitude / unit, dropped, precision, mode, rounded);
}
