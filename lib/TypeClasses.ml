(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Id
open Identifier
open IdentifierSet
open Type
open TypeParameter
open TypeParameters
open TypeParser
open TypeSystem
open Env
open EnvTypes
open EnvUtils
open HeadOfType
open Error

let check_instance_argument_has_right_universe (place: place) (universe: universe) (arg: ty): unit =
  if universe_compatible universe (type_universe arg) then
    ()
  else
    type_error place (InstanceArgumentWrongUniverse {
        ty = arg;
        expected = universe;
        actual = type_universe arg;
      })

let check_instance_argument_has_right_shape (place: place) (typarams: typarams) (arg: ty): unit =
  let is_tyvar (ty: ty): type_var =
    match ty with
    | TyVar tv ->
       tv
    | Unit | Boolean | Integer _ | SingleFloat | DoubleFloat | Decimal _ | NamedType _ | RegionTy _
    | ReadRef _ | WriteRef _ | Span _ | SpanMut _ | Address _ | Pointer _ | FnPtr _ ->
       declaration_error place (InstanceArgumentNotATyvar { ty; universe = type_universe ty })
  and all_distinct (tyvars: type_var list): unit =
    let names: identifier list = List.map (fun (TypeVariable (name, _, _, _, _)) -> name) tyvars in
    let set: IdentifierSet.t = IdentifierSet.of_list names in
    if List.length tyvars = IdentifierSet.cardinal set then
      ()
    else
      declaration_error place InstanceDuplicateTyvars
  (* Assert the number of type parameters *)
  and no_leftovers (n: int): unit =
    if (typarams_size typarams) = n then
      ()
    else
      declaration_error place InstanceLeftoverTypeParameters
  in
  match arg with
  | Unit | Boolean | Integer _ | SingleFloat | DoubleFloat | Decimal _ ->
     (* No type is an argument of these built-in types, so nothing binds a type
        parameter of the instance (#175). *)
     no_leftovers 0
  | NamedType (_, _, args, _) ->
     let _ = all_distinct (List.map is_tyvar args) in
     let _ = no_leftovers (List.length args) in
     ()
  | RegionTy _ ->
     declaration_error place InstanceArgumentRegion
  | ReadRef (ty, r) ->
     let _ = all_distinct [is_tyvar ty; is_tyvar (ty_of_ref_region r)] in
     let _ = no_leftovers 2 in
     ()
  | WriteRef (ty, r) ->
     let _ = all_distinct [is_tyvar ty; is_tyvar (ty_of_ref_region r)] in
     let _ = no_leftovers 2 in
     ()
  | Span (ty, r) ->
     let _ = all_distinct [is_tyvar ty; is_tyvar (ty_of_ref_region r)] in
     let _ = no_leftovers 2 in
     ()
  | SpanMut (ty, r) ->
     let _ = all_distinct [is_tyvar ty; is_tyvar (ty_of_ref_region r)] in
     let _ = no_leftovers 2 in
     ()
  | TyVar _ ->
     declaration_error place InstanceArgumentLoneTyvar
  | Address ty ->
     let _ = is_tyvar ty in
     let _ = no_leftovers 1 in
     ()
  | Pointer ty ->
     let _ = is_tyvar ty in
     let _ = no_leftovers 1 in
     ()
  | FnPtr (args, ty) ->
     let args' = ty :: args in
     let _ = all_distinct (List.map is_tyvar args') in
     let _ = no_leftovers (List.length args') in
     ()

(* Under its head, the argument of an instance has type variables only, all
   distinct (check_instance_argument_has_right_shape): two arguments of one head
   have a type in common. *)
let overlapping_instances (place: place) (a: ty) (b: ty): bool =
  match a with
  | RegionTy _ | TyVar _ ->
     generic_error place InstanceOverlapTypeNotAllowed
  | Unit | Boolean | Integer _ | SingleFloat | DoubleFloat | Decimal _ | NamedType _
  | ReadRef _ | WriteRef _ | Span _ | SpanMut _ | Address _ | Pointer _ | FnPtr _ ->
     head_of_type a = head_of_type b

let check_instance_locally_unique (place: place) (instances: instance_decl list) (argument: ty): unit =
  let pred (instance: instance_decl): bool =
    overlapping_instances place argument instance.argument
  in
  if List.exists pred instances then
    generic_error place OverlappingInstances
  else
    ()

let rec check_instance_orphan_rules (place: place) (decl_place: place) (env: env) (mod_id: mod_id) (typeclass_mod_id: mod_id) (ty: ty): unit =
  let tc_local: bool = equal_mod_id mod_id typeclass_mod_id
  and ty_local: bool = is_type_local place decl_place env mod_id ty
  in
  if (not tc_local) && (not ty_local) then
    generic_error place BrokenOrphanRule
  else
    ()

and is_type_local (place: place) (decl_place: place) (env: env) (mod_id: mod_id) (ty: ty): bool =
  match ty with
  | NamedType (name, _, _, _) ->
     (match get_decl_by_name place env (qident_to_sident name) with
      | Some decl ->
         equal_mod_id mod_id (decl_mod_id decl)
      | None ->
         (* The type parser found the type among the signatures of this module,
            but the declarations are registered in order, and the type's comes
            after the instance's. The interface's declarations come first, in
            its order, so the error is where the instance is declared. *)
         declaration_error decl_place (InstanceBeforeType (original_name name)))
  | Unit | Boolean | Integer _ | SingleFloat | DoubleFloat | Decimal _ | RegionTy _ | ReadRef _
  | WriteRef _ | Span _ | SpanMut _ | TyVar _ | Address _ | Pointer _ | FnPtr _ ->
     (* A built-in type belongs to no module, so its instances are in the
        modules of their typeclasses, and two modules cannot both have one
        (issue #72). A region or a type variable is never the argument of an
        instance. *)
     false

let check_disjoint_typarams (place: place) (name: identifier) (typarams: typarams): unit =
  match get_typaram typarams name with
  | Some _ ->
     declaration_error place (InstanceShadowsTypeclassParam name)
  | None ->
     (* No collision *)
     ()

let check_method_type_parameters_are_regions (place: place) (method_name: identifier) (method_typarams: typarams): unit =
  let is_not_region (typaram: type_parameter): bool =
    not (equal_universe (typaram_universe typaram) RegionUniverse)
  in
  match List.find_opt is_not_region (typarams_as_list method_typarams) with
  | Some typaram ->
     declaration_error place (MethodTypeParameterNotRegion { method_name; typaram })
  | None ->
     ()
