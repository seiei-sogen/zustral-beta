/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "name-of-failure.h"

/* lib/prelude.c defines it, and au_unit_t is unsigned char. */
unsigned char au_abort_at(const char *message, const char *position);

/* Stops the program with the message of docs/decimal.md, section 8.1. */
void au_decimal_stop_with_message(au_decimal_outcome_t failure, const char *operation, const char *position) {
  /* The longest message without its position, "Division by zero in divide (Decimal[38, 38])", takes 45 bytes.
     The builtin needs no declaration of snprintf, which the program may import itself. */
  char message[64];
  __builtin_snprintf(message, sizeof message, "%s in %s", au_decimal_name_of_failure(failure), operation);
  au_abort_at(message, position);
}
