(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Common
open Type
open Stages.Tast
open Error

let arithmetic_on_decimals (place: place) (span: Span.span) (operator: arithmetic_operator) (lhs: texpr) (rhs: texpr): texpr option =
  let lhs_ty: ty = TastUtil.get_type place lhs
  and rhs_ty: ty = TastUtil.get_type place rhs in
  let of_same_type (operator: decimal_additive_operator) (precision_and_scale: PrecisionAndScaleOfDecimal.t): texpr option =
    if equal_ty lhs_ty rhs_ty then
      Some (TDecimalAdditive (span, operator, precision_and_scale, lhs, rhs))
    else
      type_error place (ArithmeticIncompatibleTypes { lhs = lhs_ty; rhs = rhs_ty })
  in
  match (precision_and_scale_of_type lhs_ty, precision_and_scale_of_type rhs_ty) with
  | (None, None) ->
     None
  | (Some precision_and_scale, _) | (None, Some precision_and_scale) ->
     (match operator with
      | Add -> of_same_type AddDecimals precision_and_scale
      | Subtract -> of_same_type SubtractDecimals precision_and_scale
      | Multiply -> type_error place (ArithmeticNotNumeric (Decimal precision_and_scale))
      | Divide -> type_error place (DecimalDividedWithOperator (Decimal precision_and_scale)))
