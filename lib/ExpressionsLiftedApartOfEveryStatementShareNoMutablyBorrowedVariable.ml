(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open Stages
open VariableUsesOfExpression
open ExpressionsLiftedApartShareNoMutablyBorrowedVariable

let rec check_expressions_lifted_apart_of_every_statement_share_no_mutably_borrowed_variable (stmt: Ast.astmt): unit =
  let check_every_statement_of = check_expressions_lifted_apart_of_every_statement_share_no_mutably_borrowed_variable in
  match stmt with
  | Ast.ASkip _ | Ast.ADiscarding _ | Ast.AReturn _ ->
     ()
  | Ast.ALet (_, _, _, _, _, _, body) | Ast.ADestructure (_, _, _, _, body) | Ast.AWhen (_, _, body) | Ast.AWhile (_, _, body) | Ast.ABorrow { body; _ } ->
     check_every_statement_of body
  | Ast.AAssign (span, Ast.LValue (_, target_path), value) ->
     check_expressions_lifted_apart_share_no_mutably_borrowed_variable (Error.AtSpan span) [variable_uses_of_expression value; variable_uses_of_index_expressions_of_path target_path]
  | Ast.AFor { span; initial; final; body; _ } ->
     check_expressions_lifted_apart_share_no_mutably_borrowed_variable (Error.AtSpan span) [variable_uses_of_expression initial; variable_uses_of_expression final];
     check_every_statement_of body
  | Ast.AIf (_, _, then_branch, else_branch) ->
     check_every_statement_of then_branch;
     check_every_statement_of else_branch
  | Ast.ABlock (_, first_statement, rest_of_block) ->
     check_every_statement_of first_statement;
     check_every_statement_of rest_of_block
  | Ast.ACase (_, _, whens) ->
     List.iter (fun (Ast.AbstractWhen (_, _, body)) -> check_every_statement_of body) whens
