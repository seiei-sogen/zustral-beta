#include "operation-test-program.h"
#include "decimal-runtime/text/parse.h"
#include "decimal-runtime/text/write-canonical-text.h"

void run_operation(void) {
  au_decimal_t coefficient = next_coefficient(), parsed;
  int precision = next_int(), scale = next_int();
  unsigned char text[AU_DECIMAL_LONGEST_CANONICAL_TEXT];
  int length = au_decimal_write_canonical_text(coefficient, scale, text);
  if (au_decimal_parse(text, (size_t)length, precision, scale, &parsed)) print_coefficient(parsed);
  else puts("None");
}
