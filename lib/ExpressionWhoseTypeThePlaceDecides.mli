(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** The expressions that do not decide their type themselves (docs/decimal.md,
    section 4.3), so that a Decimal type goes into them from the place they are
    in, or from the other operand. *)

(** Whether the expression is made of number literals, `-`, `+`, `*` and `/`
    only. A Decimal type does not go into one that is more than one literal:
    the whole is one literal (section 3.3). shortcut: it is an error where a
    Decimal is expected, until issue #37 decides how it is computed. *)
val is_made_of_literals : Stages.AstDB.aexpr -> bool

(** Whether the expression is made of literals, a call of an operation that
    takes the type of its result from its place, a sum or a difference of two
    such expressions, an `if` expression with such a branch, or the negation of
    such an expression. The function tells whether the name a call calls is such
    an operation, and not a variable that hides it. *)
val place_decides_type : (Identifier.qident -> bool) -> Stages.AstDB.aexpr -> bool

(** Whether an expression that does not decide its type itself has such a call
    in it, and not only literals. Only then does a type that is no Decimal type,
    such as an integer type for `exact`, go into it as a Decimal type does:
    literals alone keep the types they have next to integers and floats. The
    function is that of [place_decides_type]. *)
val calls_operation_typed_by_place : (Identifier.qident -> bool) -> Stages.AstDB.aexpr -> bool
