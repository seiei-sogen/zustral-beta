mutant round-raises-scale-without-precision-check change-of-scale/raise-scale.h \
  'if (au_decimal_magnitude_of(coefficient) >= au_decimal_power_of_ten(digits_before_raise)) return AU_DECIMAL_OVERFLOW;' ''
