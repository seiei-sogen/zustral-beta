mutant divide-multiplies-remainder-by-ten arithmetic/divide.h '      for (int addition = 0; addition < 10; addition++) {
        tenfold += remainder;
        if (tenfold >= divided_by) { tenfold -= divided_by; digit++; }
      }' '      tenfold = remainder * 10; digit = (unsigned)(tenfold / divided_by); tenfold %= divided_by;'
mutant divide-appends-digits-past-the-limit arithmetic/divide.h \
  'if (kept >= au_decimal_power_of_ten(37)) return AU_DECIMAL_OVERFLOW;' ''
