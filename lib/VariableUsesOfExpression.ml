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
  | Ast.ArithmeticNegation operand | Ast.Negation operand | Ast.Deref operand | Ast.Typecast (operand, _) ->
     variable_uses_of_expression operand
  | Ast.ArithmeticExpression (_, left, right) | Ast.Comparison (_, left, right) | Ast.Conjunction (left, right) | Ast.Disjunction (left, right) ->
     variable_uses_of_expressions [left; right]
  | Ast.IfExpression (condition, then_value, else_value) ->
     variable_uses_of_expressions [condition; then_value; else_value]
  (* The name of the called function is left out: the linearity check does not
     count the call of a function pointer variable as a use of it either. *)
  | Ast.Embed (_, _, arguments) | Ast.FunctionCall (_, Ast.Positional arguments) ->
     variable_uses_of_expressions arguments
  | Ast.FunctionCall (_, Ast.Named named_arguments) ->
     variable_uses_of_expressions (List.map snd named_arguments)

and variable_uses_of_expressions (exprs: Ast.aexpr list): (identifier * variable_use) list =
  List.concat_map variable_uses_of_expression exprs

and variable_uses_of_index_expressions_of_path (elems: Ast.path_elem list): (identifier * variable_use) list =
  List.concat_map (fun (elem: Ast.path_elem) ->
      match elem with
      | Ast.SlotAccessor _ | Ast.PointerSlotAccessor _ -> []
      | Ast.ArrayIndex index -> variable_uses_of_expression index)
    elems
