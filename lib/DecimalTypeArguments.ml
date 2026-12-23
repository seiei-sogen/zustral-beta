(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Identifier
open Stages.Ast
open TypeErrors
open Error

(* The value of the argument. The type parser has not looked at an argument
   that is a type specifier: a constant or a type parameter gets this error,
   and not that no type has its name. *)
let integer_of_type_argument (place: place) (argument: decimal_type_argument) (written: qtype_argument): Z.t =
  let is_digit (c: char): bool = '0' <= c && c <= '9' in
  match written with
  | QIntegerLiteralArgument literal when String.for_all is_digit literal.written ->
     literal.value
  | QIntegerLiteralArgument _ | QTypespecArgument _ ->
     type_error place (DecimalTypeArgumentNotPlainIntegerLiteral argument)

let precision_and_scale_of_type_arguments (place: place) (args: qtype_argument list): PrecisionAndScaleOfDecimal.t =
  match args with
  | [precision; scale] ->
     let precision: Z.t = integer_of_type_argument place PrecisionArgument precision in
     let scale: Z.t = integer_of_type_argument place ScaleArgument scale in
     (match PrecisionAndScaleOfDecimal.of_integers ~precision ~scale with
      | Ok precision_and_scale ->
         precision_and_scale
      | Error out_of_range ->
         type_error place (DecimalTypeArgumentOutOfRange out_of_range))
  | _ ->
     generic_error place (TypeWrongArity {
         typename = make_ident BuiltInNames.(type_name Decimal);
         expected = 2;
         actual = Some (List.length args);
       })
