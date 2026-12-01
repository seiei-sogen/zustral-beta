(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Stages

(** Lift complex expressions in control structures. The names of the
    temporaries that hold them come from the supply. It raises a linearity
    error when it would put two expressions of one statement in separate
    statements, and one borrows a variable mutably that the other uses: the
    two bounds of a `for`, or the right side of an assignment and the index
    expressions of its left side. *)
val lift: Supply.t -> Ast.astmt -> AstLC.astmt * Supply.t

val transform: Ast.aexpr -> AstLC.aexpr