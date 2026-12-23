/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "coefficient-type.h"

au_decimal_magnitude_t au_decimal_magnitude_of(au_decimal_t coefficient) {
  return coefficient < 0 ? -(au_decimal_magnitude_t)coefficient : (au_decimal_magnitude_t)coefficient;
}
