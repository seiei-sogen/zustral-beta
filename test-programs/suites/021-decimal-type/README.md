Tests of the type `Decimal[P, S]` (issue #74, `docs/decimal.md` sections 1, 2,
3.1, 3.2, 11.1, 11.2 and 14): where it can be written, its size, which arguments
it takes, the literal that a `let` gives the type, and `print` and `printLn`.

Tests 003 to 008 and 011 make a value from its coefficient, with an `@embed` of a
C expression, and read it back in the same way. They look at the representation,
which a literal and `printLn` do not show.

Tests 030 and 031 show that arithmetic and comparisons are not there yet. The
work that adds them (issue #76) replaces both. Tests 050 and 051 show that an
expression of integer literals is an error. The decision on issue #37 replaces
them.
