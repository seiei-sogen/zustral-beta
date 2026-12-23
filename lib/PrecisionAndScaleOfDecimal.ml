(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

type t = { precision: int; scale: int }
[@@deriving (eq, show)]

type out_of_range =
  | PrecisionOutOfRange of Z.t
  | ScaleOutOfRange of { precision: int; scale: Z.t }

let largest_precision: int = 38

let of_integers ~(precision: Z.t) ~(scale: Z.t): (t, out_of_range) result =
  if Z.lt precision Z.one || Z.gt precision (Z.of_int largest_precision) then
    Error (PrecisionOutOfRange precision)
  else if Z.lt scale Z.zero || Z.gt scale precision then
    Error (ScaleOutOfRange { precision = Z.to_int precision; scale })
  else
    Ok { precision = Z.to_int precision; scale = Z.to_int scale }
