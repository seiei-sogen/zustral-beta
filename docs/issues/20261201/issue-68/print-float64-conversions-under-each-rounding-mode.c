/* Prints zd_to_double and zd_from_double of the runtime on the include path, once under each
   floating-point rounding mode (issue #68). Throwaway probe.
   docs/decimal.md 9.4 says: approximate does not depend on the floating-point rounding mode. */
#include <fenv.h>
#include <stdio.h>
#include <stdlib.h>

#include "decimal.h"

unsigned char au_abort_internal(const char *message) {
  fprintf(stderr, "%s\n", message);
  exit(3);
}

static void zd_write_line(const char *text) {
  puts(text);
}

#include "decimal.c"

int main(void) {
  const int modes[] = { FE_TONEAREST, FE_UPWARD, FE_DOWNWARD, FE_TOWARDZERO };
  const char *names[] = { "FE_TONEAREST", "FE_UPWARD", "FE_DOWNWARD", "FE_TOWARDZERO" };
  for (int i = 0; i < 4; i++) {
    union { double f; unsigned long long bits; } positive, negative;
    au_decimal_t back = 0;
    char text[48];
    fesetround(modes[i]);
    positive.f = zd_to_double(1, 1);
    negative.f = zd_to_double(-1, 1);
    zd_from_double(0.1, 38, 20, ZD_NEAREST_EVEN, &back);
    zd_format(back, 20, text);
    printf("%-13s  0.1 -> %016llx  -0.1 -> %016llx  round(Float64 0.1) -> %s\n", names[i], positive.bits, negative.bits, text);
  }
  return 0;
}
