/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
#include "decimal-runtime/text/write-canonical-text.h"

/* Writes the canonical text to stdout. au_printf and au_unit_t are in prelude.c, which stands before
   this file. The files of decimal-runtime/ need nothing from the prelude. */
au_unit_t au_decimal_print(au_decimal_t coefficient, int scale) {
  unsigned char text[AU_DECIMAL_LONGEST_CANONICAL_TEXT];
  int length = au_decimal_write_canonical_text(coefficient, scale, text);
  return au_printf("%.*s", length, (const char *)text);
}
