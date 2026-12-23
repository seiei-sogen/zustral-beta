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

let division_named (name: qident): decimal_division option =
  if equal_module_name (source_module_name name) BuiltIn.decimal_module_name then
    List.assoc_opt (ident_string (original_name name)) [(BuiltInNames.divide_name, DivideOrStop); (BuiltInNames.checked_divide_name, DivideOrNone)]
  else
    None

let quotient_of_division (division: decimal_division) (expected: ty): PrecisionAndScaleOfDecimal.t option =
  match (division, expected) with
  | (DivideOrStop, _) ->
     precision_and_scale_of_type expected
  | (DivideOrNone, NamedType (name, _, [value], _)) when BuiltIn.is_option_type name ->
     precision_and_scale_of_type value
  | (DivideOrNone, (Unit | Boolean | Integer _ | SingleFloat | DoubleFloat | Decimal _ | NamedType _ | RegionTy _
                   | ReadRef _ | WriteRef _ | Span _ | SpanMut _ | TyVar _ | Address _ | Pointer _ | FnPtr _)) ->
     None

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

let int_constant (value: int): texpr =
  TIntConstant (NumberLiteral.of_value (Z.of_int value))

let string_constant (value: string): texpr =
  TStringConstant (Escape.escaped_string_of_value value)

let call_of_division (span: Span.span) (division: decimal_division) (quotient: PrecisionAndScaleOfDecimal.t) ~dividend:((dividend, dividend_scale): texpr * int) ~divisor:((divisor, divisor_scale): texpr * int) ~(mode: texpr): qident * texpr list =
  let what_a_failure_reports: texpr list =
    match division with
    | DivideOrStop ->
       [string_constant (BuiltInNames.divide_name ^ " (" ^ type_string (Decimal quotient) ^ ")"); string_constant (Span.file_and_line span)]
    | DivideOrNone ->
       []
  in
  let name: identifier = make_ident (BuiltInNames.division_function_name division) in
  (make_qident (BuiltIn.decimal_module_name, name, name),
   [dividend; int_constant dividend_scale; divisor; int_constant divisor_scale; mode; int_constant quotient.precision; int_constant quotient.scale]
   @ what_a_failure_reports)
