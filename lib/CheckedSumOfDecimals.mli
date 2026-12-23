(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** The operations `checkedAdd` and `checkedSubtract` of Zustral.Decimal
    (docs/decimal.md, sections 4.3 and 5). *)

open Common
open Identifier
open Stages.Tast

(** The function in the body of Zustral.Decimal that does the operation, and
    its arguments: the two operands and the precision of their type. Operands
    that are not of one Decimal type are a type error at the place. The name is
    that of the operation. *)
val call_of_checked_sum : Error.place -> identifier -> decimal_additive_operator -> texpr -> texpr -> qident * texpr list
