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

let quotient_of_division (division: decimal_division) (expected: ty): PrecisionAndScaleOfDecimal.t option =
  match division with
  | DivideOrStop -> precision_and_scale_of_type expected
  | DivideOrNone -> Option.bind (TypeInOption.type_in_option expected) precision_and_scale_of_type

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

let call_of_division (span: Span.span) (division: decimal_division) (quotient: PrecisionAndScaleOfDecimal.t) ~dividend:((dividend, dividend_scale): texpr * int) ~divisor:((divisor, divisor_scale): texpr * int) ~(mode: texpr): qident * texpr list =
  let what_a_failure_reports: texpr list =
    match division with
    | DivideOrStop ->
       arguments_that_say_what_stopped span BuiltInNames.divide_name (Decimal quotient)
    | DivideOrNone ->
       []
  in
  (BuiltIn.function_of_decimal_module (BuiltInNames.division_function_name division),
   [dividend; int_constant dividend_scale; divisor; int_constant divisor_scale; mode; int_constant quotient.precision; int_constant quotient.scale]
   @ what_a_failure_reports)
