(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** The precision and the scale of a Decimal type (docs/decimal.md, section 1).
    A value of [t] is a pair the type allows: 1 <= precision <= 38, and
    0 <= scale <= precision. *)

type t = private { precision: int; scale: int }
[@@deriving (eq, show)]

val largest_precision : int

(** What is wrong with a pair of integers that is not of this type. *)
type out_of_range =
  | PrecisionOutOfRange of Z.t
  | ScaleOutOfRange of { precision: int; scale: Z.t }
  (** The precision is in its range, and the scale is not from 0 to it. *)

(** The only way to make a [t]. *)
val of_integers : precision:Z.t -> scale:Z.t -> (t, out_of_range) result
