(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Type
open DigitsOfIntegerType
open Stages.Tast
open Error

let product_of_decimals (place: place) (lhs: texpr) (rhs: texpr): texpr =
  let lhs_ty: ty = TastUtil.get_type place lhs
  and rhs_ty: ty = TastUtil.get_type place rhs in
  let not_with_integer (decimal: PrecisionAndScaleOfDecimal.t) (integer: ty) (digits: int): texpr =
    type_error place (DecimalMultipliedByInteger { decimal; integer; digits })
  in
  match (precision_and_scale_of_type lhs_ty, precision_and_scale_of_type rhs_ty, digits_of_integer_type lhs_ty, digits_of_integer_type rhs_ty) with
  | (Some left, Some right, _, _) ->
     let precision: int = left.precision + right.precision in
     (match PrecisionAndScaleOfDecimal.of_integers ~precision:(Z.of_int precision) ~scale:(Z.of_int (left.scale + right.scale)) with
      | Ok precision_and_scale ->
         TDecimalProduct (precision_and_scale, lhs, rhs)
      | Error _ ->
         type_error place (ProductPrecisionAboveLargest { lhs = lhs_ty; rhs = rhs_ty; precision }))
  | (Some decimal, _, _, Some digits) ->
     not_with_integer decimal rhs_ty digits
  | (_, Some decimal, Some digits, _) ->
     not_with_integer decimal lhs_ty digits
  | _ ->
     type_error place (ArithmeticIncompatibleTypes { lhs = lhs_ty; rhs = rhs_ty })
