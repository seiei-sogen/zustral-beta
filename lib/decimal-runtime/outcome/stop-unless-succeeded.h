/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "stop-with-message.h"

/* The form that stops, of every operation that can fail: the generated C passes the outcome here,
   and then reads the result. operation is what the compiler knows, as in "add (Decimal[7, 2])", and
   position is the file and the line of the call, as in "Interest.zum:42". Success costs one branch.
   The buffer of the message is in the other function, because the stack protector of the C compiler
   would add a second one. */
void au_decimal_stop_unless_succeeded(au_decimal_outcome_t outcome, const char *operation, const char *position) {
  if (outcome != AU_DECIMAL_SUCCEEDED) au_decimal_stop_with_message(outcome, operation, position);
}
