Tests of the places where a number literal is a Decimal (issue #75,
`docs/decimal.md` sections 3.1, 3.2, 4.2, 4.3 and 14).

- 001 to 015: every place of the table in section 4.2 that the language has, and
  the expressions that a type goes through to a literal.
- 016 to 021: a value that the type of the place cannot hold.
- 022 to 029: a form that cannot be a Decimal, each in another place.
- 030 to 033: what is not a literal, and a place that no type reaches.
- 034: a constant, a function and constructors of another module.

The suite `021-decimal-type` has the same errors in a `let` (040 to 051).

The operands of `+`, `-` and the comparisons are not here. The work that adds
them (issue #76) tests them. An expression of literals, such as `1 - 0.0825`, is
not a Decimal yet: it waits for the decision on issue #37.
