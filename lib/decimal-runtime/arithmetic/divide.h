/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "../coefficient/magnitude-of-coefficient.h"
#include "../coefficient/power-of-ten.h"
#include "../rounding/store-rounded.h"

/* dividend: Decimal[P1, dividend_scale]. divisor: Decimal[P2, divisor_scale]. quotient: Decimal[precision, scale]. */
au_decimal_outcome_t au_decimal_divide(au_decimal_t dividend, int dividend_scale, au_decimal_t divisor, int divisor_scale,
                                       int precision, int scale, au_rounding_mode_t mode, au_decimal_t *quotient) {
  if (divisor == 0) return AU_DECIMAL_DIVISION_BY_ZERO;
  int negative = (dividend < 0) != (divisor < 0);
  au_decimal_magnitude_t divided_by = au_decimal_magnitude_of(divisor);
  au_decimal_magnitude_t kept = au_decimal_magnitude_of(dividend) / divided_by;
  au_decimal_magnitude_t remainder = au_decimal_magnitude_of(dividend) % divided_by;
  /* The coefficient of the quotient is dividend / divisor * 10^digits. */
  int digits = divisor_scale + scale - dividend_scale;

  if (digits >= 0) {
    for (int i = 0; i < digits; i++) {
      if (kept >= au_decimal_power_of_ten(37)) return AU_DECIMAL_OVERFLOW;
      /* Long division. remainder * 10 may not fit 128 bits, so it is added ten times,
         and the sum stays below divided_by * 2. */
      au_decimal_magnitude_t tenfold = 0;
      unsigned digit = 0;
      for (int addition = 0; addition < 10; addition++) {
        tenfold += remainder;
        if (tenfold >= divided_by) { tenfold -= divided_by; digit++; }
      }
      kept = kept * 10 + digit;
      remainder = tenfold;
    }
    au_dropped_part_t dropped = au_decimal_compare_dropped_part_with_half(remainder, divided_by);
    return au_decimal_store_rounded(negative, kept, dropped, precision, mode, quotient);
  }

  au_decimal_magnitude_t unit = au_decimal_power_of_ten(-digits);
  au_dropped_part_t dropped = au_decimal_compare_dropped_part_with_half(kept % unit, unit);
  /* The remainder lies below the dropped digits, so it moves the dropped part up, by less than one digit. */
  if (remainder != 0) {
    if (dropped == AU_DROPPED_NOTHING) dropped = AU_DROPPED_BELOW_HALF;
    else if (dropped == AU_DROPPED_HALF) dropped = AU_DROPPED_ABOVE_HALF;
  }
  return au_decimal_store_rounded(negative, kept / unit, dropped, precision, mode, quotient);
}
