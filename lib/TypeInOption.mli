(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** The type T of an `Option[T]`, and [None] for any other type. *)
val type_in_option : Type.ty -> Type.ty option
