(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open Identifier
open Stages

(** How an expression uses a variable it names: by value, in a path, in
    `&(path)` or with `&x`; with `&!x`; with `&~x`. *)
type variable_use =
  | ReadOrBorrowedImmutably
  | BorrowedMutably
  | Reborrowed

(** Every variable the expression names, with how it uses it. The name a call
    calls is one of them, as a read: it can be a function pointer variable.
    When it is a function, it is the name of no variable.

    A variable is given by the name the program wrote. Its qualified name
    does not tell it apart: a variable named as a nickname of an import has
    the qualified name of the imported declaration, and so has a variable
    named as another nickname of it. *)
val variable_uses_of_expression : Ast.aexpr -> (identifier * variable_use) list

(** The variables that the index expressions of a path name. The variable at
    the head of the path is not one of them. *)
val variable_uses_of_index_expressions_of_path : Ast.path_elem list -> (identifier * variable_use) list
