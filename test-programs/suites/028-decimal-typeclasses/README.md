Tests of Decimal types with typeclasses, with imported and exported functions,
and of the name `Decimal` (issue #82, `docs/decimal.md` sections 1, 11.2, 13 and
the last group of 14).

The suite `021-decimal-type` has more of them: two instances for one type (028),
a record named `Decimal` (029), `print` from a generic function (037) and an
instance of `Printable` for a Decimal (052).

One line of section 14 has no test yet: the operations of `Zustral.Decimal`, with
named arguments or as a value. The work that adds that module (issue #78) adds
it.
