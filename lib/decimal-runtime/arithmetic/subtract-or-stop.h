/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "../outcome/stop-unless-succeeded.h"
#include "subtract.h"

/* The operator `-`, as one C expression. operation and position are those of au_decimal_stop_unless_succeeded. */
au_decimal_t au_decimal_subtract_or_stop(au_decimal_t left, au_decimal_t right, int precision, const char *operation,
                                         const char *position) {
  au_decimal_t difference = 0;
  au_decimal_stop_unless_succeeded(au_decimal_subtract(left, right, precision, &difference), operation, position);
  return difference;
}
