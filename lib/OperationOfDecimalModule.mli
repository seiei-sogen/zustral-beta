(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** The operations of Zustral.Decimal (docs/decimal.md, sections 5 and 12),
    which the type checker finds by the name a call calls. An operation that is
    not in the list here is an ordinary function to the type checker. *)

open Common

(** The operation that the name is, whatever name the module imports it under. *)
val operation_named : Identifier.qident -> decimal_operation option

(** Whether the operation takes the type of its result from the place of the
    call, so that a call of it does not decide its type itself (section 4.3). *)
val place_decides_type_of_result : decimal_operation -> bool
