(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** The least P such that a `Decimal[P, 0]` holds every value of the integer
    type (docs/decimal.md, section 9.2). [None] for any other type. *)
val digits_of_integer_type : Type.ty -> int option
