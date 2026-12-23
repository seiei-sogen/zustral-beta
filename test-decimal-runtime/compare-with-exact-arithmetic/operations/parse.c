#include "operation-test-program.h"
#include "decimal-runtime/text/parse.h"

/* The text comes as its length and the number of each byte, so it can hold a space or a NUL. */
void run_operation(void) {
  int precision = next_int(), scale = next_int(), length = next_int();
  unsigned char *text = malloc((size_t)length + 1);
  if (!text) exit(2);
  for (int i = 0; i < length; i++) text[i] = (unsigned char)next_int();
  text[length] = '1'; /* A digit read past the end changes the result. */
  au_decimal_t parsed = 73; /* A failure must leave it alone. */
  if (au_decimal_parse(text, (size_t)length, precision, scale, &parsed)) print_coefficient(parsed);
  else puts(parsed == 73 ? "None" : "None, but it wrote a result");
  free(text);
}
