/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "../coefficient/coefficient-type.h"

/* What lies below the last digit that is kept, compared with half a unit of that digit. */
typedef enum {
  AU_DROPPED_NOTHING,
  AU_DROPPED_BELOW_HALF,
  AU_DROPPED_HALF,
  AU_DROPPED_ABOVE_HALF
} au_dropped_part_t;

/* The dropped part is remainder / unit, with remainder < unit <= 10^38, so remainder * 2 does not wrap. */
au_dropped_part_t au_decimal_compare_dropped_part_with_half(au_decimal_magnitude_t remainder, au_decimal_magnitude_t unit) {
  if (remainder == 0) return AU_DROPPED_NOTHING;
  if (remainder * 2 == unit) return AU_DROPPED_HALF;
  return remainder * 2 < unit ? AU_DROPPED_BELOW_HALF : AU_DROPPED_ABOVE_HALF;
}
