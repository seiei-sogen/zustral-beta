/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "../change-of-scale/raise-scale.h"
#include "../rounding/store-rounded.h"
#include "bits-of-float64.h"

/* From Float64 to Decimal[precision, scale]. The binary value is the exact one, and it is rounded
   once (docs/decimal.md, section 9.3). */
au_decimal_outcome_t au_decimal_round_from_float64(double value, int precision, int scale, au_rounding_mode_t mode,
                                                   au_decimal_t *rounded) {
  au_float64_t from = {.value = value};
  int negative = (int)(from.bits >> 63), biased_exponent = (int)(from.bits >> 52 & 0x7ff);
  if (biased_exponent == 0x7ff) return AU_DECIMAL_NOT_FINITE;
  /* The magnitude is significand * 2^exponent. A subnormal value has the least exponent, and no hidden top bit. */
  unsigned long long significand = from.bits & 0xfffffffffffff;
  if (biased_exponent != 0) significand |= 1ULL << 52;
  int exponent = (biased_exponent != 0 ? biased_exponent : 1) - 1075;

  if (exponent >= 0) {
    if (exponent > 74) return AU_DECIMAL_OVERFLOW; /* 2^(52 + 75) > 10^38. */
    au_decimal_t integer = (au_decimal_t)significand << exponent;
    return au_decimal_raise_scale(negative ? -integer : integer, 0, precision, scale, rounded);
  }

  /* The coefficient is significand * 10^scale / 2^-exponent. The product is high * 2^64 + low, of up to 180 bits. */
  au_decimal_magnitude_t unit = au_decimal_power_of_ten(scale);
  au_decimal_magnitude_t low_product = (au_decimal_magnitude_t)significand * (unsigned long long)unit;
  au_decimal_magnitude_t high = (au_decimal_magnitude_t)significand * (unsigned long long)(unit >> 64) + (low_product >> 64);
  unsigned long long low = (unsigned long long)low_product;
  int half_bit = 0, bits_below_half = 0;
  /* After 181 places both the product and the half bit are zero, and more places change nothing. */
  for (int place = 0; place < -exponent && place < 181; place++) {
    bits_below_half |= half_bit;
    half_bit = (int)(low % 2);
    low = low >> 1 | (unsigned long long)high << 63;
    high >>= 1;
  }
  au_decimal_magnitude_t kept = high << 64 | low;
  if (high >> 64 != 0 || kept >= au_decimal_power_of_ten(38)) return AU_DECIMAL_OVERFLOW;
  au_dropped_part_t dropped = half_bit ? (bits_below_half ? AU_DROPPED_ABOVE_HALF : AU_DROPPED_HALF)
                                       : (bits_below_half ? AU_DROPPED_BELOW_HALF : AU_DROPPED_NOTHING);
  return au_decimal_store_rounded(negative, kept, dropped, precision, mode, rounded);
}
