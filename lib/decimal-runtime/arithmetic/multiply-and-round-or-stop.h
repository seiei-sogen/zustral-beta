/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "../outcome/stop-unless-succeeded.h"
#include "multiply-and-round.h"

/* `multiply`, as one C expression. operation and position are those of au_decimal_stop_unless_succeeded. */
au_decimal_t au_decimal_multiply_and_round_or_stop(au_decimal_t left, int left_scale, au_decimal_t right, int right_scale,
                                                   int precision, int scale, au_rounding_mode_t mode, const char *operation,
                                                   const char *position) {
  au_decimal_t product = 0;
  au_decimal_stop_unless_succeeded(
      au_decimal_multiply_and_round(left, left_scale, right, right_scale, precision, scale, mode, &product), operation,
      position);
  return product;
}
