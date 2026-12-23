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
open DigitsOfIntegerType
open ArgumentsOfDecimalModuleFunction

type target =
  | ToDecimal of PrecisionAndScaleOfDecimal.t
  | ToInteger of { ty: ty; least: Z.t; greatest: Z.t }

type conversion_at_place =
  | WidenTo of PrecisionAndScaleOfDecimal.t
  | ExactTo of target * decimal_failure
  | RoundTo of target * decimal_failure
  | ApproximateToFloat64

let target_of_type (ty: ty): target option =
  match (precision_and_scale_of_type ty, LiteralTyping.range_of_integer_type ty) with
  | (Some precision_and_scale, _) -> Some (ToDecimal precision_and_scale)
  | (None, Some (least, greatest)) -> Some (ToInteger { ty; least; greatest })
  | (None, None) -> None

let type_of_target (target: target): ty =
  match target with
  | ToDecimal precision_and_scale -> Decimal precision_and_scale
  | ToInteger { ty; _ } -> ty

let conversion_at_place (conversion: decimal_conversion) (expected: ty option): conversion_at_place option =
  let target (failure: decimal_failure): target option =
    match failure with
    | StopsTheProgram -> Option.bind expected target_of_type
    | GivesNone -> Option.bind (Option.bind expected TypeInOption.type_in_option) target_of_type
  in
  match conversion with
  | Widen -> Option.map (fun decimal -> WidenTo decimal) (Option.bind expected precision_and_scale_of_type)
  | Exact failure -> Option.map (fun target -> ExactTo (target, failure)) (target failure)
  | Round failure -> Option.map (fun target -> RoundTo (target, failure)) (target failure)
  | Approximate -> Some ApproximateToFloat64

(* An operand whose value is a coefficient and a scale. The scale of an integer
   is 0. *)
type exact_source = { integer_digits: int; scale: int; is_integer: bool }

let exact_source_of_type (ty: ty): exact_source option =
  match (precision_and_scale_of_type ty, digits_of_integer_type ty) with
  | (Some { precision; scale }, _) -> Some { integer_digits = precision - scale; scale; is_integer = false }
  | (None, Some digits) -> Some { integer_digits = digits; scale = 0; is_integer = true }
  | (None, None) -> None

type call = string -> texpr list -> texpr

let widen (place: place) (operation: identifier) (call: call) (operand: texpr) (target: PrecisionAndScaleOfDecimal.t): texpr =
  let ty: ty = TastUtil.get_type place operand in
  match exact_source_of_type ty with
  | None ->
     type_error place (OperandNotDecimalOrInteger { operation; ty })
  | Some { integer_digits; scale; _ } ->
     if integer_digits <= target.precision - target.scale && scale <= target.scale then
       call "widenTo" [operand; int_constant scale; int_constant target.scale]
     else
       type_error place (WidenedTypeTooNarrow { operation; source = ty; integer_digits; fraction_digits = scale; target })

(* The arguments that say what the result has to fit. *)
let arguments_of_target (target: target): texpr list =
  match target with
  | ToDecimal { precision; scale } ->
     [int_constant precision; int_constant scale]
  | ToInteger { least; greatest; _ } ->
     let bound (value: Z.t): texpr = TDecimalConstant (Result.get_ok (PrecisionAndScaleOfDecimal.of_integers ~precision:(Z.of_int 20) ~scale:Z.zero), value) in
     [bound least; bound greatest]

(* `exact` or `round` from a Decimal or an integer, which is not converted to
   another integer type (docs/decimal.md, section 9.1). `functions` are the one
   to a Decimal type and the one to an integer type. *)
let attempt_from_exact_source (place: place) (operation: identifier) (call: call) ~functions:((to_decimal, to_integer): string * string) (operand: texpr) ({ scale; is_integer; _ }: exact_source) (mode: texpr list) (target: target): texpr =
  let attempt (name: string): texpr =
    call name ([operand; int_constant scale] @ mode @ arguments_of_target target)
  in
  match (is_integer, target) with
  | (_, ToDecimal _) -> attempt to_decimal
  | (false, ToInteger _) -> attempt to_integer
  | (true, ToInteger { ty; _ }) ->
     type_error place (ConversionWithoutDecimal { operation; source = TastUtil.get_type place operand; target = ty })

let result_of_attempt (span: Span.span) (call: call) (name: string) (target: target) (failure: decimal_failure) (attempt: texpr): texpr =
  match failure with
  | StopsTheProgram -> call "resultOrStop" (attempt :: arguments_that_say_what_stopped span name (type_of_target target))
  | GivesNone -> call "resultOrNone" [attempt]

let convert (place: place) (span: Span.span) (operation: identifier) (call: call) (conversion: conversion_at_place) ~(operand: texpr) ~(mode: texpr list): texpr =
  let ty: ty = TastUtil.get_type place operand in
  match conversion with
  | WidenTo target ->
     widen place operation call operand target
  | ExactTo (target, failure) ->
     (match exact_source_of_type ty with
      | Some source ->
         attempt_from_exact_source place operation call ~functions:("attemptExact", "attemptExactToInteger") operand source mode target
         |> result_of_attempt span call BuiltInNames.exact_name target failure
      | None ->
         type_error place (OperandNotDecimalOrInteger { operation; ty }))
  | RoundTo (target, failure) ->
     let attempt: texpr =
       match (exact_source_of_type ty, ty, target) with
       | (Some source, _, _) ->
          attempt_from_exact_source place operation call ~functions:("attemptRound", "attemptRoundToInteger") operand source mode target
       | (None, DoubleFloat, ToDecimal _) ->
          call "attemptRoundFromFloat64" ((operand :: mode) @ arguments_of_target target)
       | (None, DoubleFloat, ToInteger { ty = integer; _ }) ->
          type_error place (ConversionWithoutDecimal { operation; source = ty; target = integer })
       | (None, (Unit | Boolean | Integer _ | SingleFloat | Decimal _ | NamedType _ | RegionTy _ | ReadRef _
                | WriteRef _ | Span _ | SpanMut _ | TyVar _ | Address _ | Pointer _ | FnPtr _), _) ->
          type_error place (OperandNotRoundable { operation; ty })
     in
     result_of_attempt span call BuiltInNames.round_name target failure attempt
  | ApproximateToFloat64 ->
     (match precision_and_scale_of_type ty with
      | Some { scale; _ } -> call "approximateToFloat64" [operand; int_constant scale]
      | None -> type_error place (OperandNotDecimal { operation; ty }))
