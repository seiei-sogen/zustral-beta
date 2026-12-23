(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** `*` with a Decimal operand (docs/decimal.md, section 5.2), after both
    operands have their types. The product of a `Decimal[P1, S1]` and a
    `Decimal[P2, S2]` is exact, and is a `Decimal[P1 + P2, S1 + S2]`. A
    precision above 38 is a type error at the place, and so is an operand of
    any other type. When that is an integer type, the error names the Decimal
    type to convert the operand to. *)
val product_of_decimals : Error.place -> Stages.Tast.texpr -> Stages.Tast.texpr -> Stages.Tast.texpr
