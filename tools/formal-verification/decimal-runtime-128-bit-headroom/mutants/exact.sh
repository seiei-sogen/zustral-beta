mutant exact-skips-precision-check outcome/store-within-precision.h \
  'if (au_decimal_magnitude_of(coefficient) >= au_decimal_power_of_ten(precision)) return AU_DECIMAL_OVERFLOW;' ''
