(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Common
open Identifier
open Type
open Stages.Tast
open Error
open ArgumentsOfDecimalModuleFunction

let result_at_place (failure: decimal_failure) (expected: ty): PrecisionAndScaleOfDecimal.t option =
  match failure with
  | StopsTheProgram -> precision_and_scale_of_type expected
  | GivesNone -> Option.bind (TypeInOption.type_in_option expected) precision_and_scale_of_type

let is_literal_zero (divisor: Stages.AstDB.aexpr): bool =
  match divisor with
  | IntConstant { value; _ } ->
     Z.equal value Z.zero
  | FloatConstant _ | NilConstant | BoolConstant _ | StringConstant _ | Variable _ | Temporary _
  | FunctionCall _ | ArithmeticExpression _ | ArithmeticNegation _ | Comparison _ | Conjunction _
  | Disjunction _ | Negation _ | IfExpression _ | Embed _ | Deref _ | Typecast _ | SizeOf _
  | SlotAccessor _ | PointerSlotAccessor _ | ArrayIndex _ ->
     false

let scale_of_operand (place: place) (operation: identifier) (operand: texpr): int =
  match TastUtil.get_type place operand with
  | Decimal { scale; _ } ->
     scale
  | Integer _ ->
     0
  | (Unit | Boolean | SingleFloat | DoubleFloat | NamedType _ | RegionTy _ | ReadRef _
    | WriteRef _ | Span _ | SpanMut _ | TyVar _ | Address _ | Pointer _ | FnPtr _) as ty ->
     type_error place (OperandNotDecimalOrInteger { operation; ty })

let name_of_operator (operator: decimal_rounded_operator): string =
  match operator with
  | DivideAndRound -> BuiltInNames.divide_name
  | MultiplyAndRound -> BuiltInNames.multiply_name

let call_of_rounded_operation (span: Span.span) (operator: decimal_rounded_operator) (failure: decimal_failure) (result: PrecisionAndScaleOfDecimal.t) ~left:((left, left_scale): texpr * int) ~right:((right, right_scale): texpr * int) ~(mode: texpr): qident * texpr list =
  let what_a_failure_reports: texpr list =
    match failure with
    | StopsTheProgram ->
       arguments_that_say_what_stopped span (name_of_operator operator) (Decimal result)
    | GivesNone ->
       []
  in
  (BuiltIn.function_of_decimal_module (BuiltInNames.rounded_operation_function_name operator failure),
   [left; int_constant left_scale; right; int_constant right_scale; mode; int_constant result.precision; int_constant result.scale]
   @ what_a_failure_reports)
