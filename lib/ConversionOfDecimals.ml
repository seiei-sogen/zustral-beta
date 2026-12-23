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
  | WidenTo of target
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
  | Widen -> Option.map (fun target -> WidenTo target) (Option.bind expected target_of_type)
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

(* The widest Decimal type of which the target holds every value. An unsigned
   integer type holds no negative value, so it holds no Decimal type. *)
let widest_decimal_in_target (target: target): PrecisionAndScaleOfDecimal.t option =
  match target with
  | ToDecimal precision_and_scale -> Some precision_and_scale
  | ToInteger { least; greatest; _ } when Z.sign least < 0 ->
     (* The greatest value of a type is no power of ten less one, so the type
        holds the numbers with one digit less than that value has. *)
     let precision: Z.t = Z.of_int (String.length (Z.to_string greatest) - 1) in
     Some (Result.get_ok (PrecisionAndScaleOfDecimal.of_integers ~precision ~scale:Z.zero))
  | ToInteger _ -> None

let widen (place: place) (operation: identifier) (call: call) (operand: texpr) (target: target): texpr =
  let source: ty = TastUtil.get_type place operand in
  match (exact_source_of_type source, target, widest_decimal_in_target target) with
  | (None, _, _) ->
     type_error place (OperandNotDecimalOrInteger { operation; ty = source })
  | (Some { is_integer = true; _ }, ToInteger { ty; _ }, _) ->
     type_error place (ConversionWithoutDecimal { operation; source; target = ty })
  | (Some { integer_digits; scale; _ }, _, Some widest) when integer_digits <= widest.precision - widest.scale && scale <= widest.scale ->
     call "widenTo" [operand; int_constant scale; int_constant widest.scale]
  | (Some { integer_digits; scale; _ }, ToDecimal target, _) ->
     type_error place (WidenedTypeTooNarrow { operation; source; integer_digits; fraction_digits = scale; target })
  | (Some _, ToInteger { ty; _ }, widest) ->
     type_error place (IntegerTypeDoesNotHoldDecimal { operation; source; target = ty; widest })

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
       match exact_source_of_type ty with
       | Some source ->
          attempt_from_exact_source place operation call ~functions:("attemptRound", "attemptRoundToInteger") operand source mode target
       | None when equal_ty ty DoubleFloat ->
          (match target with
           | ToDecimal _ ->
              call "attemptRoundFromFloat64" ((operand :: mode) @ arguments_of_target target)
           | ToInteger { ty = integer; _ } ->
              type_error place (ConversionWithoutDecimal { operation; source = ty; target = integer }))
       | None ->
          type_error place (OperandNotRoundable { operation; ty })
     in
     result_of_attempt span call BuiltInNames.round_name target failure attempt
  | ApproximateToFloat64 ->
     (match precision_and_scale_of_type ty with
      | Some { scale; _ } -> call "approximateToFloat64" [operand; int_constant scale]
      | None -> type_error place (OperandNotDecimal { operation; ty }))
