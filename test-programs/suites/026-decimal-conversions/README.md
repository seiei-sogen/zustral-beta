Tests of the conversions of `Zustral.Decimal`: `widen`, `exact`, `checkedExact`,
`round`, `checkedRound` and `approximate` (issue #79, `docs/decimal.md` sections 3.2,
4, 5.3, 5.5, 6, 8.1 and 9).

Tests 001 to 003 are examples of the specification and of the error messages. Tests
010 to 041 print the values that the conversions give. Tests 050 to 053 show from
where a type reaches a conversion, and in what order the operands are evaluated.
Tests 060 to 069 stop the program, and compare the whole message.
