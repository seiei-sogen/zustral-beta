#include "decimal-runtime-under-check.h"
#include "decimal-runtime/text/write-canonical-text.h"

/* P = 38 admits every coefficient and scale of every precision. The buffer has exactly the longest
   length, so --bounds-check covers the byte after it. */
int main(void) {
  unsigned char text[AU_DECIMAL_LONGEST_CANONICAL_TEXT];
  int length = au_decimal_write_canonical_text(nondet_coefficient(38), nondet_scale_up_to(38), text);
  __CPROVER_assert(0 < length && length <= AU_DECIMAL_LONGEST_CANONICAL_TEXT, "the canonical text fits its longest length");
  return 0;
}
