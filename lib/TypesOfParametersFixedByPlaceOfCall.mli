(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Type
open Identifier

(** The parameters whose types the place of a call fixes, each with that type
    (issue #55). The place expects the type `expected` where the signature
    declares the type `declared_rt`, which binds type parameters. The place
    fixes a parameter that is declared with type variables when it binds every
    one of them. A parameter declared without type variables is not in the
    list, and the list is empty when the declared type cannot be the expected
    one. *)
val types_of_parameters_fixed_by_place_of_call : TypeMatch.ctx -> value_parameter list -> declared_rt:ty -> expected:ty -> (identifier * ty) list
