(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Stages.Tast
open Error

let constant_where_no_type_reaches (place: place) (literal: NumberLiteral.t): texpr =
  match literal with
  | IntLiteral { radix = Decimal; value; _ } ->
     let digits: int = String.length (Z.to_string (Z.abs value)) in
     (* A literal with more digits does not fit the widest type, and the error says so. *)
     let precision: Z.t = Z.of_int (min digits PrecisionAndScaleOfDecimal.largest_precision) in
     let precision_and_scale = Result.get_ok (PrecisionAndScaleOfDecimal.of_integers ~precision ~scale:Z.zero) in
     DecimalConstantOfLiteral.constant_of_literal place precision_and_scale literal
  | IntLiteral { radix = NotWritten; _ } ->
     type_error place LiteralExpressionWithoutDecimalType
  | IntLiteral { radix = (Hexadecimal | Binary | Octal | Character); _ } | FloatLiteral _ ->
     type_error place (LiteralWithoutDecimalType literal)
