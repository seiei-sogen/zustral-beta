Tests that compare the Decimal type with `docs/decimal.md` as a whole (issue #83). Each
operation has a suite of its own, `021-decimal-type` to `028-decimal-typeclasses`. This
suite holds what those leave out.

Tests 001 and 100 are the examples of section 16 that no other suite has. The others are in
`026-decimal-conversions` (002). Tests 010 to 015 show that every operand is evaluated
once, in order (section 5.4). Tests 110 to 161 are cases of the compile errors of section 14.

`docs/compile-errors-of-decimal-and-the-tests-of-each.txt` lists the tests of every line of
section 14.
