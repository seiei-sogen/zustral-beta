(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open Identifier
open IdentifierMap
open IdentifierSet
open Cst
open CstUtil

(* The name of the typeclass, the type parameters and the argument hold no
   span: two places that write one instance have the same key. *)
module InstancesAsWritten =
  Map.Make (struct
      type t = identifier * concrete_type_param list * typespec
      let compare: t -> t -> int = Stdlib.compare
    end)

type interface_by_name = {
    declared_names: IdentifierSet.t;
    declared_instances: unit InstancesAsWritten.t;
  }

type body_by_name = {
    first_definition_of_name: concrete_named_def IdentifierMap.t;
    first_definition_of_instance: concrete_instance InstancesAsWritten.t;
  }

let interface_by_name (ConcreteModuleInterface (_, _, _, decls)): interface_by_name =
  let add (found: interface_by_name) (decl: concrete_decl): interface_by_name =
    match decl with
    | ConcreteInstanceDecl (_, typeclass, typarams, argument, _) ->
       { found with declared_instances = InstancesAsWritten.add (typeclass, typarams, argument) () found.declared_instances }
    | ConcreteConstantDecl (_, name, _, _)
    | ConcreteOpaqueTypeDecl (_, name, _, _, _)
    | ConcreteRecordDecl (ConcreteRecord (_, name, _, _, _, _))
    | ConcreteUnionDecl (ConcreteUnion (_, name, _, _, _, _))
    | ConcreteFunctionDecl (_, name, _, _, _, _)
    | ConcreteTypeClassDecl (ConcreteTypeClass (_, name, _, _, _)) ->
       { found with declared_names = IdentifierSet.add name found.declared_names }
  in
  List.fold_left add { declared_names = IdentifierSet.empty; declared_instances = InstancesAsWritten.empty } decls

let body_by_name (ConcreteModuleBody (_, _, _, _, _, defs)): body_by_name =
  let add (found: body_by_name) (def: concrete_def): body_by_name =
    match def with
    | ConcreteNamedDef named ->
       { found with first_definition_of_name = IdentifierMap.add (def_name named) named found.first_definition_of_name }
    | ConcreteInstanceDef (ConcreteInstance (_, typeclass, typarams, argument, _, _) as instance) ->
       { found with first_definition_of_instance = InstancesAsWritten.add (typeclass, typarams, argument) instance found.first_definition_of_instance }
  in
  (* From the last, so that the first definition is the one that stays. *)
  List.fold_left add { first_definition_of_name = IdentifierMap.empty; first_definition_of_instance = InstancesAsWritten.empty } (List.rev defs)

let interface_declares_name (interface: interface_by_name) (name: identifier): bool =
  IdentifierSet.mem name interface.declared_names

let interface_declares_instance (interface: interface_by_name) (typeclass: identifier) (typarams: concrete_type_param list) (argument: typespec): bool =
  InstancesAsWritten.mem (typeclass, typarams, argument) interface.declared_instances

let first_definition_of_name (body: body_by_name) (name: identifier): concrete_named_def option =
  IdentifierMap.find_opt name body.first_definition_of_name

let first_definition_of_instance (body: body_by_name) (typeclass: identifier) (typarams: concrete_type_param list) (argument: typespec): concrete_instance option =
  InstancesAsWritten.find_opt (typeclass, typarams, argument) body.first_definition_of_instance
