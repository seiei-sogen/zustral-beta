/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once

/* How an operation ended. The failures are the ones of docs/decimal.md, section 8.1.
   An operation that can fail returns this, and writes its result only when it succeeded. */
typedef enum {
  AU_DECIMAL_SUCCEEDED,
  AU_DECIMAL_OVERFLOW,
  AU_DECIMAL_DIVISION_BY_ZERO,
  AU_DECIMAL_INEXACT,
  AU_DECIMAL_NOT_FINITE
} au_decimal_outcome_t;
