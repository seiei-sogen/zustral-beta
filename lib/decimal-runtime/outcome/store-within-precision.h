/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "../coefficient/coefficient-type.h"
#include "../coefficient/magnitude-of-coefficient.h"
#include "../coefficient/power-of-ten.h"
#include "outcome-of-operation.h"

/* The last step of every operation that can overflow: |coefficient| < 10^precision. */
au_decimal_outcome_t au_decimal_store_within_precision(au_decimal_t coefficient, int precision, au_decimal_t *result) {
  if (au_decimal_magnitude_of(coefficient) >= au_decimal_power_of_ten(precision)) return AU_DECIMAL_OVERFLOW;
  *result = coefficient;
  return AU_DECIMAL_SUCCEEDED;
}
