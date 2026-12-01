(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open Stages

(** Raise the linearity error of
    `ExpressionsLiftedApartShareNoMutablyBorrowedVariable` for the first
    statement, in the order of the source, whose expressions the lifting
    would put in separate statements while one borrows a variable mutably
    that another uses (#192). The statement and every statement inside it are
    looked at: a `for` before its body, a `then` branch before the `else`
    branch, a statement of a block before the rest of the block.

    This runs before the lifting, which goes through the statements from the
    last to the first to keep the names of its temporaries. *)
val check_expressions_lifted_apart_of_every_statement_share_no_mutably_borrowed_variable : Ast.astmt -> unit
