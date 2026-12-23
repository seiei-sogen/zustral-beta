mutant subtract-wraps arithmetic/subtract.h \
  'if (__builtin_sub_overflow(left, right, &exact)) return AU_DECIMAL_OVERFLOW;' 'exact = left - right;'
