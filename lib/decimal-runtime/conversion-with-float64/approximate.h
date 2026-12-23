/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "../coefficient/magnitude-of-coefficient.h"
#include "../coefficient/power-of-ten.h"
#include "../rounding/rounds-away-from-zero.h"
#include "bits-of-float64.h"

/* From Decimal[P, scale] to the nearest Float64 (docs/decimal.md, section 9.4). Integers only:
   floating-point arithmetic and the conversions of libc follow the floating-point rounding setting. */
double au_decimal_approximate(au_decimal_t coefficient, int scale) {
  au_float64_t nearest = {.bits = 0};
  if (coefficient == 0) return nearest.value;
  /* The magnitude of the value is (significand + remainder / unit) * 2^exponent, and the significand
     gets the 53 bits of a Float64. Doubling the unit takes a bit away from the significand. */
  au_decimal_magnitude_t magnitude = au_decimal_magnitude_of(coefficient);
  au_decimal_magnitude_t unit = au_decimal_power_of_ten(scale);
  int exponent = 0;
  while (magnitude >> 53 >= unit) { unit *= 2; exponent++; }
  unsigned long long significand = (unsigned long long)(magnitude / unit);
  au_decimal_magnitude_t remainder = magnitude % unit;
  /* Long division in binary adds a bit. It runs only where the unit is still 10^scale. */
  while (significand >> 52 == 0) {
    remainder *= 2;
    significand *= 2;
    exponent--;
    if (remainder >= unit) { remainder -= unit; significand++; }
  }
  au_dropped_part_t dropped = au_decimal_compare_dropped_part_with_half(remainder, unit);
  if (au_decimal_rounds_away_from_zero(AU_ROUND_NEAREST_EVEN, 0, (int)(significand % 2), dropped)) significand++;
  /* 10^-38 <= the magnitude < 10^38, so the Float64 is neither subnormal nor infinite. The top bit of
     the significand is added to the exponent, and so is the carry when it rounds up to 2^53. */
  nearest.bits = (unsigned long long)(coefficient < 0) << 63 | (((unsigned long long)(exponent + 1074) << 52) + significand);
  return nearest.value;
}
