/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "../coefficient/magnitude-of-coefficient.h"
#include "../outcome/outcome-of-operation.h"
#include "widen.h"

/* scale <= new_scale <= precision. Nothing is dropped, so only the precision can be exceeded.
   It is checked before the multiplication, whose product may not fit 128 bits. */
au_decimal_outcome_t au_decimal_raise_scale(au_decimal_t coefficient, int scale, int precision, int new_scale,
                                            au_decimal_t *result) {
  int digits_before_raise = precision - (new_scale - scale);
  if (au_decimal_magnitude_of(coefficient) >= au_decimal_power_of_ten(digits_before_raise)) return AU_DECIMAL_OVERFLOW;
  *result = au_decimal_widen(coefficient, scale, new_scale);
  return AU_DECIMAL_SUCCEEDED;
}
