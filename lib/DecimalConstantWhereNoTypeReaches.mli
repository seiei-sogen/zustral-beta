(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** The constant that a number literal is as an argument of an operation on
    Decimals that gives it no type (docs/decimal.md, section 3.2): an operand
    of `*` next to a Decimal, and an argument of `divide`, of
    `multiply` and of the conversions.

    - An integer literal in decimal digits is a `Decimal[P, 0]`, where P is the
      number of digits of its value. The sign and the leading zeros do not
      count, and `0` has one digit. More than 38 digits are a type error at the
      place.
    - Any other literal is a type error at the place: one with a decimal point
      (`5.` too), with an exponent, in another radix, or of a character. The
      program writes its type, which is then the type of the place.
    - The value of an expression of integer literals, such as `7 / 100`, is a
      type error too. shortcut: also without `/`, until issue #37 decides how
      such an expression is computed.

    [TypeCheckExpr.infer_argument_without_type_of_place] finds the literals:
    the place goes through parentheses, a negation and the branches of an `if`
    expression. *)
val constant_where_no_type_reaches : Error.place -> NumberLiteral.t -> Stages.Tast.texpr
