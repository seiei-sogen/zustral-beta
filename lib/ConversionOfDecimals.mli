(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** The conversions of Zustral.Decimal (docs/decimal.md, section 9). *)

open Common
open Identifier
open Type
open Stages.Tast

(** What a conversion converts to, where the place of the call says it. *)
type target

(** A conversion with the type it converts to. *)
type conversion_at_place =
  | WidenTo of PrecisionAndScaleOfDecimal.t
  | ExactTo of target * decimal_failure
  | RoundTo of target * decimal_failure
  | ApproximateToFloat64

(** The conversion in a place that expects the type. [None] when the conversion
    does not give a value of that type, or needs a type and has none
    (section 4.1). *)
val conversion_at_place : decimal_conversion -> ty option -> conversion_at_place option

(** The value of the conversion: calls of functions in the body of
    Zustral.Decimal. [call] makes a call of the function with that name, in the
    place of the conversion. The span is that of the conversion, for the message
    that stops the program, and [mode] is the rounding mode of a conversion that
    takes one.

    A type of the operand that the conversion does not take, a type it is not
    widened to (section 9.2), and an [exact] or a [round] without a Decimal on
    either side are type errors at the place, which name the operation. *)
val convert : Error.place -> Span.span -> identifier -> (string -> texpr list -> texpr) -> conversion_at_place -> operand:texpr -> mode:texpr list -> texpr
