Tests of `*` on `Decimal[P, S]` (issue #77, `docs/decimal.md` sections 3.2, 3.3,
5.2 and 5.4).

Tests 001 to 009 print results. Tests 030 to 080 are compile errors: 030 to 038
are about the type of the product, 040 to 054 about a literal next to `*`, 060
to 078 about an operand that is not a Decimal, and 080 about a linear value.

A literal next to `*` is in a place that no type reaches. The arguments of
`divide` (issue #78) and of the conversions (issue #79) are such places too.

Test 050 shows that an expression made of integer literals is an error there.
The decision on issue #37 replaces it.
