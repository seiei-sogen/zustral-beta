Tests of the module `Zustral.Decimal`: the type `RoundingMode`, and the operations
`divide` and `checkedDivide` (issue #78, `docs/decimal.md` sections 3.2, 4.1, 4.3,
5.3, 7.2, 7.3, 8.1, 9 and 12).

Tests 001 to 003 are about the module and its names. Tests 010 to 019 print
quotients. Tests 020 to 025 stop the program, and compare the whole message.
Tests 030 and 031 are about `checkedDivide`. Tests 040 to 042, and 060, show from
where a type reaches a quotient. The other tests from 050 on are compile errors:
of the type of the result (050 to 064), of an operand or the mode (070 to 083), of
an integer `/` in an operand (090 to 094), and of the form of the call (100 to 105).

Tests 077, 078 and 093 show that an expression made of literals is an error as an
operand, or inside one. The decision on issue #37 replaces them.
