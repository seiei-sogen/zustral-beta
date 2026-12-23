(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Common
open Identifier
open Stages.AstDB

let rec is_made_of_literals (expr: aexpr): bool =
  match expr with
  | IntConstant _ | FloatConstant _ ->
     true
  | ArithmeticNegation (_, operand) ->
     is_made_of_literals operand
  | ArithmeticExpression (_, _, lhs, rhs) ->
     is_made_of_literals lhs && is_made_of_literals rhs
  | NilConstant | BoolConstant _ | StringConstant _ | Variable _ | Temporary _ | FunctionCall _
  | Comparison _ | Conjunction _ | Disjunction _ | Negation _ | IfExpression _ | Embed _ | Deref _
  | Typecast _ | SizeOf _ | SlotAccessor _ | PointerSlotAccessor _ | ArrayIndex _ ->
     false

let rec place_decides_type (place_decides_type_of_call: qident -> bool) (expr: aexpr): bool =
  let place_decides_type = place_decides_type place_decides_type_of_call in
  match expr with
  | IntConstant _ | FloatConstant _ ->
     true
  | ArithmeticNegation (_, operand) ->
     place_decides_type operand
  | ArithmeticExpression (_, (Add | Subtract), lhs, rhs) ->
     place_decides_type lhs && place_decides_type rhs
  | ArithmeticExpression (_, (Multiply | Divide), _, _) ->
     is_made_of_literals expr
  | IfExpression (_, then_branch, else_branch) ->
     place_decides_type then_branch || place_decides_type else_branch
  | FunctionCall (_, name, _) ->
     place_decides_type_of_call name
  | NilConstant | BoolConstant _ | StringConstant _ | Variable _ | Temporary _
  | Comparison _ | Conjunction _ | Disjunction _ | Negation _ | Embed _ | Deref _
  | Typecast _ | SizeOf _ | SlotAccessor _ | PointerSlotAccessor _ | ArrayIndex _ ->
     false

let rec calls_operation_typed_by_place (place_decides_type_of_call: qident -> bool) (expr: aexpr): bool =
  let calls_operation_typed_by_place = calls_operation_typed_by_place place_decides_type_of_call in
  match expr with
  | FunctionCall (_, name, _) ->
     place_decides_type_of_call name
  | ArithmeticNegation (_, operand) ->
     calls_operation_typed_by_place operand
  | ArithmeticExpression (_, (Add | Subtract), left, right) | IfExpression (_, left, right) ->
     calls_operation_typed_by_place left || calls_operation_typed_by_place right
  | ArithmeticExpression (_, (Multiply | Divide), _, _) | IntConstant _ | FloatConstant _
  | NilConstant | BoolConstant _ | StringConstant _ | Variable _ | Temporary _
  | Comparison _ | Conjunction _ | Disjunction _ | Negation _ | Embed _ | Deref _
  | Typecast _ | SizeOf _ | SlotAccessor _ | PointerSlotAccessor _ | ArrayIndex _ ->
     false
