(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Type
open TypeSystem
open TypeBindings
open TypeParameter
open TypeVarSet
open Identifier

let types_of_parameters_fixed_by_place_of_call (ctx: TypeMatch.ctx) (params: value_parameter list) ~(declared_rt: ty) ~(expected: ty): (identifier * ty) list =
  match TypeMatch.try_match_type ctx declared_rt expected with
  | Ok bindings ->
     let is_bound (tv: type_var): bool = Option.is_some (get_binding bindings (tyvar_to_typaram tv)) in
     List.filter_map
       (fun (ValueParameter (name, ty)) ->
         let variables: TypeVarSet.t = type_variables ty in
         if not (TypeVarSet.is_empty variables) && TypeVarSet.for_all is_bound variables then
           Some (name, replace_variables bindings ty)
         else
           None)
       params
  | Error _ ->
     (* The place reports the difference, when it compares the type of the call
        with the type it expects. *)
     []
