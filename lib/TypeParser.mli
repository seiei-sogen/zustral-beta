(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open IdentifierMap
open Type
open TypeSignature
open TypeParameters
open RegionMap
open Stages.Ast
open Env

(* Parse a qualified type specifier.

   The second argument has the local type signatures, by name, from the module the
   type specifier is being parsed in.Arith_status

   The third argument is the list of type parameters known at parse time.  *)
val parse_type : Error.place -> env -> type_signature IdentifierMap.t -> region_map -> typarams -> qtypespec -> ty

val universe_compatible : universe -> universe -> bool
