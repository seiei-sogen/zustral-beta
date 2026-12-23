/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "../outcome/store-within-precision.h"
#include "raise-scale.h"

/* From Decimal[P, scale] to Decimal[precision, new_scale]. A value that is both inexact and out
   of range is inexact (docs/decimal.md, section 8.1). */
au_decimal_outcome_t au_decimal_exact(au_decimal_t coefficient, int scale, int precision, int new_scale,
                                      au_decimal_t *result) {
  if (new_scale >= scale) return au_decimal_raise_scale(coefficient, scale, precision, new_scale, result);
  au_decimal_t unit = (au_decimal_t)au_decimal_power_of_ten(scale - new_scale);
  if (coefficient % unit != 0) return AU_DECIMAL_INEXACT;
  return au_decimal_store_within_precision(coefficient / unit, precision, result);
}
