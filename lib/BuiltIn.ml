(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open Identifier
open Cst

(* Zustral.Pervasive *)

let pervasive_module_name = make_mod_name BuiltInNames.pervasive_module

(* No source has this import, so it has the empty span. *)
let pervasive_imports =
  ConcreteImportList (
      Span.empty_span,
      pervasive_module_name,
      List.map (fun name -> ConcreteImport (make_ident name, None)) BuiltInNames.pervasive_import_names
    )

let is_option_type (name: qident): bool =
  equal_module_name (source_module_name name) pervasive_module_name
  && equal_identifier (original_name name) (make_ident BuiltInNames.option_name)

(* Zustral.Memory *)

let memory_module_name = make_mod_name BuiltInNames.memory_module

let is_address_type (name: qident): bool =
  let s = source_module_name name
  and o = original_name name
  in
  (equal_module_name s memory_module_name)
  && (equal_identifier o (make_ident BuiltInNames.address_name))

let is_pointer_type (name: qident): bool =
  let s = source_module_name name
  and o = original_name name
  in
  (equal_module_name s memory_module_name)
  && (equal_identifier o (make_ident BuiltInNames.pointer_name))

(* Zustral.Decimal *)

let decimal_module_name = make_mod_name BuiltInNames.decimal_module

let function_of_decimal_module (name: string): qident =
  make_qident (decimal_module_name, make_ident name, make_ident name)
