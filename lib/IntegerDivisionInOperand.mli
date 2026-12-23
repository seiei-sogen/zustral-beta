(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** Whether the operand of an operation on Decimals has an integer `/` in it
    (docs/decimal.md, section 5.3), which drops the fraction of its result
    without a word. The search goes through a negation, `+`, `-`, `*` and the
    branches of an `if` expression, and not through a type annotation or a call.
    The operand has a Decimal type or an integer type, so every `/` it goes to
    is one of integers. *)
type t =
  | NoDivision
  | Division
  | ComputedFromLiterals
  (** An expression of integer literals, such as `7 / 2`, was computed before
      type checking, and nothing tells whether it had a `/`. shortcut: every
      such expression counts, until issue #37 decides how it is computed. *)

val integer_division_in_operand : Stages.AstDB.aexpr -> t
