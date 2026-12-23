(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open Identifier
open Cst

(** What the interface of a module declares, and what its body defines, found
    by name. The combining pass looks up each declaration of the interface in
    the body, and each definition of the body in the interface (#258).

    An instance has no name. It is found by what it is written with: the name of
    its typeclass, its type parameters and its argument. *)

type interface_by_name

val interface_by_name : concrete_module_interface -> interface_by_name

val interface_declares_name : interface_by_name -> identifier -> bool

val interface_declares_instance : interface_by_name -> identifier -> concrete_type_param list -> typespec -> bool

type body_by_name

val body_by_name : concrete_module_body -> body_by_name

(** Of two definitions of one name, the first: the later one is an error. *)
val first_definition_of_name : body_by_name -> identifier -> concrete_named_def option

(** Of two definitions of one instance, the first. *)
val first_definition_of_instance : body_by_name -> identifier -> concrete_type_param list -> typespec -> concrete_instance option
