Tests of the type `Decimal[P, S]` (issue #74, `docs/decimal.md` sections 1, 2
and 14): where it can be written, its size, and which arguments it takes.

Nothing in the language makes a value of the type yet, except an `@embed` of a C
expression. A test that needs a value makes it so, from its coefficient, and
reads it back in the same way.

Tests 030 and 031 show that arithmetic and comparisons are not there yet. The
work that adds them (issue #76) replaces both.
