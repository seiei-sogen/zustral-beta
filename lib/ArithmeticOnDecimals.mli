(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** An arithmetic operator whose operand is a Decimal (docs/decimal.md, sections
    5.1 to 5.3), after both operands have their types. [None] when neither is a
    Decimal.

    The operands of `+` and `-` have the same type. The operands of `*` are two
    Decimals of any types ({!ProductOfDecimals}). `/` is an error for every
    Decimal. *)
val arithmetic_on_decimals :
  Error.place -> Span.span -> Common.arithmetic_operator -> Stages.Tast.texpr -> Stages.Tast.texpr -> Stages.Tast.texpr option
