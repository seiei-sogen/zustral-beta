(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** Arguments that the type checker gives a function in the body of
    Zustral.Decimal, besides those that the program writes. *)

open Stages.Tast

val int_constant : int -> texpr

(** The last two arguments of a function that stops the program when it fails:
    the operation with the type of its result, as in `round (Decimal[4, 1])`,
    and the file and the line of the call, whose span is given
    (docs/decimal.md, section 8.1). *)
val arguments_that_say_what_stopped : Span.span -> string -> Type.ty -> texpr list
