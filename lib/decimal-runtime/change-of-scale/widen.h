/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "../coefficient/power-of-ten.h"

/* new_scale >= scale. The compiler rejects a type that cannot hold every value of the first
   one (docs/decimal.md, section 9.2), so the product does not overflow. */
au_decimal_t au_decimal_widen(au_decimal_t coefficient, int scale, int new_scale) {
  return coefficient * (au_decimal_t)au_decimal_power_of_ten(new_scale - scale);
}
