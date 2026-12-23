/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "../coefficient/magnitude-of-coefficient.h"
#include "../coefficient/power-of-ten.h"
#include "../rounding/store-rounded.h"

/* left: Decimal[P1, left_scale]. right: Decimal[P2, right_scale]. product: Decimal[precision, scale]. */
au_decimal_outcome_t au_decimal_multiply_and_round(au_decimal_t left, int left_scale, au_decimal_t right, int right_scale,
                                                   int precision, int scale, au_rounding_mode_t mode, au_decimal_t *product) {
  int negative = (left < 0) != (right < 0);
  /* The exact product has up to 76 digits. It is upper * 10^38 + lower, with both below 10^38. The
     operands are split into halves of 19 digits, so no product of two halves reaches 10^38. */
  au_decimal_magnitude_t half = au_decimal_power_of_ten(19);
  au_decimal_magnitude_t left_upper = au_decimal_magnitude_of(left) / half, left_lower = au_decimal_magnitude_of(left) % half;
  au_decimal_magnitude_t right_upper = au_decimal_magnitude_of(right) / half, right_lower = au_decimal_magnitude_of(right) % half;
  au_decimal_magnitude_t lowest = left_lower * right_lower;
  au_decimal_magnitude_t middle = left_upper * right_lower + left_lower * right_upper + lowest / half;
  au_decimal_magnitude_t upper = left_upper * right_upper + middle / half;
  au_decimal_magnitude_t lower = middle % half * half + lowest % half;
  /* The digits of the product below the last digit of the result. */
  int digits = left_scale + right_scale - scale;

  if (digits <= 0) {
    if (upper != 0 || lower >= au_decimal_power_of_ten(38 + digits)) return AU_DECIMAL_OVERFLOW;
    return au_decimal_store_rounded(negative, lower * au_decimal_power_of_ten(-digits), AU_DROPPED_NOTHING, precision, mode, product);
  }
  if (digits <= 38) {
    au_decimal_magnitude_t unit = au_decimal_power_of_ten(digits);
    if (upper >= unit) return AU_DECIMAL_OVERFLOW;
    au_decimal_magnitude_t kept = upper * au_decimal_power_of_ten(38 - digits) + lower / unit;
    return au_decimal_store_rounded(negative, kept, au_decimal_compare_dropped_part_with_half(lower % unit, unit), precision, mode, product);
  }
  au_decimal_magnitude_t unit = au_decimal_power_of_ten(digits - 38);
  au_dropped_part_t dropped = au_decimal_compare_dropped_part_with_half(upper % unit, unit);
  /* The lower half lies below the dropped digits of the upper one, so it moves the dropped part up, by less than one digit. */
  if (lower != 0) {
    if (dropped == AU_DROPPED_NOTHING) dropped = AU_DROPPED_BELOW_HALF;
    else if (dropped == AU_DROPPED_HALF) dropped = AU_DROPPED_ABOVE_HALF;
  }
  return au_decimal_store_rounded(negative, upper / unit, dropped, precision, mode, product);
}
