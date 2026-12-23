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

let call_of_checked_sum (place: place) (operation: identifier) (operator: decimal_additive_operator) (left: texpr) (right: texpr): qident * texpr list =
  let left_ty: ty = TastUtil.get_type place left
  and right_ty: ty = TastUtil.get_type place right in
  match (precision_and_scale_of_type left_ty, precision_and_scale_of_type right_ty) with
  | (None, None) ->
     type_error place (OperandOfCheckedSumNotDecimal { operation; ty = left_ty })
  | (Some { precision; _ }, _) | (None, Some { precision; _ }) ->
     if equal_ty left_ty right_ty then
       let name: identifier = make_ident (BuiltInNames.checked_sum_function_name operator) in
       (make_qident (BuiltIn.decimal_module_name, name, name),
        [left; right; TIntConstant (NumberLiteral.of_value (Z.of_int precision))])
     else
       type_error place (ArithmeticIncompatibleTypes { lhs = left_ty; rhs = right_ty })
