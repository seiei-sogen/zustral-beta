#include "operation-test-program.h"
#include "decimal-runtime/text/write-canonical-text.h"

void run_operation(void) {
  au_decimal_t coefficient = next_coefficient();
  int scale = next_int();
  /* Prints the whole buffer and a byte after it, so a byte written past the length shows. */
  unsigned char text[] = "##########################################";
  _Static_assert(sizeof text == AU_DECIMAL_LONGEST_CANONICAL_TEXT + 2, "one byte more than the longest text, and the NUL");
  int length = au_decimal_write_canonical_text(coefficient, scale, text);
  printf("%d %s\n", length, (char *)text);
}
