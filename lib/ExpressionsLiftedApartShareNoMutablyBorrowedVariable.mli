(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open Identifier
open VariableUsesOfExpression

(** The lifting puts some expressions of one statement in separate statements:
    the two bounds of a `for`, and the right side of an assignment apart from
    the index expressions of its left side. Each then borrows on its own, so
    the linearity check does not see two of them overlap (#192). Before the
    lifting, raise the linearity error that one expression would get when one
    part borrows a variable mutably and another part uses it.

    Each part is given as the variables it uses. *)
val check_expressions_lifted_apart_share_no_mutably_borrowed_variable : Error.place -> (qident * variable_use) list list -> unit
