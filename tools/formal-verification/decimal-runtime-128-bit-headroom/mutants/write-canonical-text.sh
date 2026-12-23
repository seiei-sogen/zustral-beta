mutant write-canonical-text-digits-too-short text/write-canonical-text.h 'last_digit_first[39]' 'last_digit_first[38]'
mutant write-canonical-text-appends-nul text/write-canonical-text.h '  return length;' '  text[length] = 0; return length;'
