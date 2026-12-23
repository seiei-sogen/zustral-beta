Tests of the conversions of `Zustral.Decimal`: `widen`, `exact`, `checkedExact`,
`round`, `checkedRound` and `approximate` (issues #79 and #70, `docs/decimal.md`
sections 3.2, 4, 5.3, 5.5, 6, 8.1 and 9).

Tests 001 to 003 are examples of the specification and of the error messages. Tests
010 to 041 print the values that the conversions give. Tests 050 to 053 show from
where a type reaches a conversion, and in what order the operands are evaluated.
Tests 060 to 069 stop the program, and compare the whole message.
The other tests are compile errors: of `widen` to a type that is too narrow (100 to
108, and 126 to 128), of the type of the result (110 to 125), of an operand or the
mode (130 to 146), of an integer `/` in an operand (150 to 154), and of the form of
the call or its place (160 to 165).

Tests 144 and 145 show that an expression made of literals is an error as an
operand, or inside one. The decision on issue #37 replaces them.
