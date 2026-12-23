/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "../change-of-scale/raise-scale.h"
#include "../coefficient/power-of-ten.h"

/* Reads a Decimal[precision, scale] from a text of any length (docs/decimal.md, section 11.3).
   Returns 0, and leaves *parsed alone, when the text has another form or its value is not one of
   the type. */
int au_decimal_parse(const unsigned char *text, __SIZE_TYPE__ length, int precision, int scale, au_decimal_t *parsed) {
  /* From this limit on, one more digit does not fit the precision. Zeros before the value stay
     below it, so their number does not matter. */
  au_decimal_magnitude_t limit_before_next_digit = au_decimal_power_of_ten(precision - 1);
  au_decimal_magnitude_t magnitude = 0;
  int scale_of_magnitude = 0, after_point = 0, needs_digit = 1;
  int negative = length > 0 && text[0] == '-';
  int signed_text = negative || (length > 0 && text[0] == '+');

  for (__SIZE_TYPE__ at = signed_text ? 1 : 0; at < length; at++) {
    if (text[at] == '.' && !after_point && !needs_digit) {
      after_point = needs_digit = 1;
      continue;
    }
    if (text[at] < '0' || text[at] > '9') return 0;
    int digit = text[at] - '0';
    needs_digit = 0;
    if (after_point && scale_of_magnitude == scale) {
      if (digit != 0) return 0;
      continue;
    }
    if (magnitude >= limit_before_next_digit) return 0;
    magnitude = magnitude * 10 + (unsigned)digit;
    scale_of_magnitude += after_point;
  }
  if (needs_digit) return 0;

  au_decimal_t coefficient = (au_decimal_t)magnitude;
  return au_decimal_raise_scale(negative ? -coefficient : coefficient, scale_of_magnitude, precision, scale, parsed) ==
         AU_DECIMAL_SUCCEEDED;
}
