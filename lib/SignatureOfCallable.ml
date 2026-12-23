(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Type
open TypeParameter
open TypeParameters
open Identifier
open Env
open EnvTypes
open SignatureTypeAtUse

let name_of_union (place: Error.place) (env: env) (union_id: Id.union_id): qident =
  let { name; mod_id; _ }: union_decl = get_union place env union_id in
  (* TODO: constructing a fake qident *)
  make_qident (module_name_from_id place env mod_id, name, name)

let signature_of_callable_at_use (place: Error.place) (env: env) (name: qident) (callable: callable): value_parameter list * ty =
  let parameters_of_slots: typed_slot list -> value_parameter list =
    List.map (fun (TypedSlot (n, ty)) -> ValueParameter (n, ty))
  and constructed_type (name: qident) (id: Id.type_decl_id) (typarams: typarams) (universe: universe): ty =
    NamedType (name, id, List.map (fun tp -> TyVar (typaram_to_tyvar tp)) (typarams_as_list typarams), universe)
  in
  let (params, rt): value_parameter list * ty =
    match callable with
    | FunctionCallable (_, _, params, rt) ->
       (params, rt)
    | MethodCallable { value_parameters; return_type; _ } ->
       (value_parameters, return_type)
    | RecordConstructor (id, typarams, universe, slots) ->
       (parameters_of_slots slots, constructed_type name (RecordTypeId id) typarams universe)
    | UnionConstructor { union_id; type_params; universe; case = TypedCase (_, slots) } ->
       (parameters_of_slots slots, constructed_type (name_of_union place env union_id) (UnionTypeId union_id) type_params universe)
  in
  (List.map (fun (ValueParameter (n, ty)) -> ValueParameter (n, signature_type_at_use ty)) params, signature_type_at_use rt)
