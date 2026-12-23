(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Type
open Identifier
open Env
open EnvTypes

(** The parameters of a callable and the type of a call of it, where it is
    used ({!SignatureTypeAtUse.signature_type_at_use}). The parameters of a
    constructor are its slots, and its type is the record or the union with
    its type parameters as the arguments. The name is the one the program
    calls it by. *)
val signature_of_callable_at_use : Error.place -> env -> qident -> callable -> value_parameter list * ty

(** The name of a union, for a type that a constructor of the union gives. *)
val name_of_union : Error.place -> env -> Id.union_id -> qident
