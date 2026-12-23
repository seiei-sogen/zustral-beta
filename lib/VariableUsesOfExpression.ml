(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open Identifier
open Common
open Stages

type variable_use =
  | ReadOrBorrowedImmutably
  | BorrowedMutably
  | Reborrowed

let rec variable_uses_of_expression (expr: Ast.aexpr): (identifier * variable_use) list =
  match expr with
  | Ast.NilConstant | Ast.BoolConstant _ | Ast.IntConstant _ | Ast.FloatConstant _ | Ast.StringConstant _ | Ast.SizeOf _ ->
     []
  | Ast.Variable name | Ast.BorrowExpr (ReadBorrow, name) ->
     [(local_name name, ReadOrBorrowedImmutably)]
  | Ast.BorrowExpr (WriteBorrow, name) ->
     [(local_name name, BorrowedMutably)]
  | Ast.Reborrow name ->
     [(local_name name, Reborrowed)]
  | Ast.Path (head, elems) | Ast.RefPath (head, elems) ->
     (local_name head, ReadOrBorrowedImmutably) :: variable_uses_of_index_expressions_of_path elems
  | Ast.ArithmeticNegation (_, operand) | Ast.Negation operand | Ast.Deref operand | Ast.Typecast (operand, _) ->
     variable_uses_of_expression operand
  | Ast.ArithmeticExpression (_, _, left, right) | Ast.Comparison (_, left, right) | Ast.Conjunction (left, right) | Ast.Disjunction (left, right) ->
     variable_uses_of_expressions [left; right]
  | Ast.IfExpression (condition, then_value, else_value) ->
     variable_uses_of_expressions [condition; then_value; else_value]
  | Ast.Embed (_, _, arguments) ->
     variable_uses_of_expressions arguments
  (* The call of a function pointer variable reads the variable (#216). The
     name of a called function is in the list too: it is not the name of a
     variable in scope, as such a variable would be the one called, so no
     borrow in the statement can name it. *)
  | Ast.FunctionCall (_, called, Ast.Positional arguments) ->
     (local_name called, ReadOrBorrowedImmutably) :: variable_uses_of_expressions arguments
  | Ast.FunctionCall (_, called, Ast.Named named_arguments) ->
     (local_name called, ReadOrBorrowedImmutably) :: variable_uses_of_expressions (List.map snd named_arguments)

and variable_uses_of_expressions (exprs: Ast.aexpr list): (identifier * variable_use) list =
  List.concat_map variable_uses_of_expression exprs

and variable_uses_of_index_expressions_of_path (elems: Ast.path_elem list): (identifier * variable_use) list =
  List.concat_map (fun (elem: Ast.path_elem) ->
      match elem with
      | Ast.SlotAccessor _ | Ast.PointerSlotAccessor _ -> []
      | Ast.ArrayIndex (_, index) -> variable_uses_of_expression index)
    elems
