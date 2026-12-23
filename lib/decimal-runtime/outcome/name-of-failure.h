/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "outcome-of-operation.h"

/* The first words of the message in docs/decimal.md, section 8.1. The outcome is a failure. */
const char *au_decimal_name_of_failure(au_decimal_outcome_t failure) {
  switch (failure) {
    case AU_DECIMAL_SUCCEEDED: break;
    case AU_DECIMAL_OVERFLOW: return "Overflow";
    case AU_DECIMAL_DIVISION_BY_ZERO: return "Division by zero";
    case AU_DECIMAL_INEXACT: return "Inexact";
    case AU_DECIMAL_NOT_FINITE: return "Not finite";
  }
  return "";
}
