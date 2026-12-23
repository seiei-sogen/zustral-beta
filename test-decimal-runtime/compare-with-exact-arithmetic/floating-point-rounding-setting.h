/* A conversion between Decimal and Float64 does not depend on the floating-point rounding
   setting of the C program (docs/decimal.md, section 9.4). strtod of glibc does (issue #68).
   floats_to_test.py numbers the settings in this order. */
#include <fenv.h>

void set_next_floating_point_rounding(void) {
  static const int settings[] = {FE_TONEAREST, FE_UPWARD, FE_DOWNWARD, FE_TOWARDZERO};
  if (fesetround(settings[next_int()]) != 0) {
    fputs("this target does not have the floating-point rounding setting\n", stderr);
    exit(2);
  }
}
