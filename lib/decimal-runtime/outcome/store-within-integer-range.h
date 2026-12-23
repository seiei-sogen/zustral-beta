/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "../coefficient/coefficient-type.h"
#include "outcome-of-operation.h"

/* The last step of a conversion to an integer type, whose values are least to greatest. */
au_decimal_outcome_t au_decimal_store_within_integer_range(au_decimal_t integer, au_decimal_t least, au_decimal_t greatest,
                                                           au_decimal_t *result) {
  if (integer < least || integer > greatest) return AU_DECIMAL_OVERFLOW;
  *result = integer;
  return AU_DECIMAL_SUCCEEDED;
}
