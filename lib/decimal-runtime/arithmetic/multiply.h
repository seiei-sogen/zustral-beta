/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "../coefficient/coefficient-type.h"

/* Decimal[P1, S1] * Decimal[P2, S2] is exact in Decimal[P1 + P2, S1 + S2]. The compiler
   rejects P1 + P2 > 38, so the product does not overflow. */
au_decimal_t au_decimal_multiply(au_decimal_t left, au_decimal_t right) {
  return left * right;
}
