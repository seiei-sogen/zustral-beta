(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Type
open Stages.Tast
open Error

let ten_to_the (exponent: int): Z.t = Z.pow (Z.of_int 10) exponent

(* The digits of the literal as one integer, without the decimal point, and how
   many of them follow the point. *)
let digits_and_fraction_digits (place: place) (ty: ty) (literal: NumberLiteral.t): Z.t * int =
  match literal with
  | IntLiteral { radix = Decimal; value; _ } ->
     (value, 0)
  | FloatLiteral ({ has_exponent = false; fraction_digits; _ } as literal) ->
     (Z.of_string (String.concat "" (String.split_on_char '.' (NumberLiteral.float_text literal))), fraction_digits)
  | IntLiteral { radix = NotWritten; _ } ->
     type_error place (ComputedIntegerNotDecimal ty)
  | IntLiteral { radix = (Hexadecimal | Binary | Octal | Character); _ } | FloatLiteral { has_exponent = true; _ } ->
     type_error place (LiteralFormNotDecimal { literal; ty })

let constant_of_literal (place: place) (precision_and_scale: PrecisionAndScaleOfDecimal.t) (literal: NumberLiteral.t): texpr =
  let { precision; scale }: PrecisionAndScaleOfDecimal.t = precision_and_scale in
  let (digits, fraction_digits): Z.t * int = digits_and_fraction_digits place (Decimal precision_and_scale) literal in
  let (coefficient, rest): Z.t * Z.t =
    if fraction_digits <= scale then
      (Z.mul digits (ten_to_the (scale - fraction_digits)), Z.zero)
    else
      Z.div_rem digits (ten_to_the (fraction_digits - scale))
  in
  if Z.equal rest Z.zero && Z.lt (Z.abs coefficient) (ten_to_the precision) then
    TDecimalConstant (precision_and_scale, coefficient)
  else
    type_error place (LiteralNotExactInDecimal { literal; precision_and_scale })
