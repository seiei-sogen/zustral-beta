/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "../coefficient/magnitude-of-coefficient.h"

/* The text of a Decimal[P, S] has at most P + 3 bytes: the digits, "-", ".", and the "0" before
   the point when S = P. */
enum { AU_DECIMAL_LONGEST_CANONICAL_TEXT = 41 };

/* Writes the canonical text (docs/decimal.md, section 11.1) and returns its length.
   No NUL follows the text. */
int au_decimal_write_canonical_text(au_decimal_t coefficient, int scale, unsigned char *text) {
  unsigned char last_digit_first[39];
  int digits = 0;
  au_decimal_magnitude_t rest = au_decimal_magnitude_of(coefficient);
  do {
    last_digit_first[digits++] = (unsigned char)('0' + (int)(rest % 10));
    rest /= 10;
  } while (rest != 0 || digits <= scale);

  int length = 0;
  if (coefficient < 0) text[length++] = '-';
  while (digits > 0) {
    text[length++] = last_digit_first[--digits];
    if (scale != 0 && digits == scale) text[length++] = '.';
  }
  return length;
}
