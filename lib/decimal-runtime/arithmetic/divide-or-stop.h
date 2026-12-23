/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "../outcome/stop-unless-succeeded.h"
#include "divide.h"

/* `divide`, as one C expression. operation and position are those of au_decimal_stop_unless_succeeded. */
au_decimal_t au_decimal_divide_or_stop(au_decimal_t dividend, int dividend_scale, au_decimal_t divisor, int divisor_scale,
                                       int precision, int scale, au_rounding_mode_t mode, const char *operation,
                                       const char *position) {
  au_decimal_t quotient = 0;
  au_decimal_stop_unless_succeeded(
      au_decimal_divide(dividend, dividend_scale, divisor, divisor_scale, precision, scale, mode, &quotient), operation,
      position);
  return quotient;
}
