(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** The operation `parse` of Zustral.Decimal (docs/decimal.md, section 11.3). *)

open Identifier
open Stages.Tast

(** The function in the body of Zustral.Decimal that reads the text, and its
    arguments. The precision and the scale are those of the type to read. *)
val call_of_parse : PrecisionAndScaleOfDecimal.t -> texpr -> qident * texpr list
