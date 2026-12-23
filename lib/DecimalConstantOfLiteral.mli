(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** The constant that a number literal is where a Decimal type is expected
    (docs/decimal.md, sections 3.1 and 3.2). It has that type, and exactly the
    value of the literal: nothing is rounded, and nothing goes through a binary
    floating-point number. A literal whose value the type cannot hold, or that
    is not written in decimal digits without an exponent, is a type error at the
    place.

    The value of an expression of integer literals, such as `4 / 3`, is an error
    too: it was computed with integers before the type of the place was known.
    shortcut: every such expression is rejected, until issue #37 decides how it
    is computed. *)
val constant_of_literal : Error.place -> PrecisionAndScaleOfDecimal.t -> NumberLiteral.t -> Stages.Tast.texpr
