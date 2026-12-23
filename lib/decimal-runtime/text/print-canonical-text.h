/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "write-canonical-text.h"

/* Writes the canonical text to stdout. This file needs lib/prelude.c before it, for au_printf and
   au_unit_t. */
au_unit_t au_decimal_print(au_decimal_t coefficient, int scale) {
  unsigned char text[AU_DECIMAL_LONGEST_CANONICAL_TEXT];
  int length = au_decimal_write_canonical_text(coefficient, scale, text);
  return au_printf("%.*s", length, (const char *)text);
}
