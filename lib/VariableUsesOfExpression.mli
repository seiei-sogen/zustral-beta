(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open Identifier
open Stages

(** How an expression uses a variable it names: by value, in a path or with
    `&x`; with `&!x`; with `&~x`. *)
type variable_use =
  | ReadOrBorrowedImmutably
  | BorrowedMutably
  | Reborrowed

(** Every variable the expression names, with how it uses it. The name of a
    called function is not one of them, also when it is a function pointer
    variable. *)
val variable_uses_of_expression : Ast.aexpr -> (qident * variable_use) list

(** The variables that the index expressions of a path name. The variable at
    the head of the path is not one of them. *)
val variable_uses_of_index_expressions_of_path : Ast.path_elem list -> (qident * variable_use) list
