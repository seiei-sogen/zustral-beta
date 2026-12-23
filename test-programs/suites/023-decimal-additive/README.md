Tests of `+`, `-`, the negation and the six comparisons of `Decimal[P, S]`
(issue #76, `docs/decimal.md` sections 4.3, 5.1, 5.4, 8.1 and 10).

Tests 001 to 013 print results. Tests 020 to 026 stop the program, and compare
the whole message. Tests 030 to 054 are compile errors.

Tests 045 to 047 show that an expression made of literals is an error where a
Decimal is expected. The decision on issue #37 replaces them.

Tests from 100 on are of `checkedAdd` and `checkedSubtract` (issue #80, sections
4.3, 5 and 5.4). Tests 100 to 105 print results, and tests from 110 on are
compile errors.
