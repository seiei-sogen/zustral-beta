mutant parse-appends-digits-past-the-limit text/parse.h 'if (magnitude >= limit_before_next_digit) return 0;' ''
mutant parse-reads-past-the-end text/parse.h 'at < length' 'at <= length'
mutant parse-reads-the-sign-of-an-empty-text text/parse.h "length > 0 && text[0] == '-'" "text[0] == '-'"
