(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open Identifier
open MonoType
open BuiltInNames

let names_of_integer_methods_that_stop_program: string list =
  modular_divide_method_name
  :: remainder_method_name
  :: List.map arithmetic_method_name [Common.Add; Common.Subtract; Common.Multiply; Common.Divide]

let is_built_in_method_that_stops_program (module_of_typeclass: module_name) (method_name: identifier) (return_type: mono_ty): bool =
  equal_module_name module_of_typeclass BuiltIn.pervasive_module_name
  && (match return_type with
      | MonoInteger _ ->
         List.mem (ident_string method_name) names_of_integer_methods_that_stop_program
      | MonoSingleFloat | MonoDoubleFloat ->
         String.equal (ident_string method_name) (arithmetic_method_name Common.Divide)
      | MonoUnit | MonoBoolean | MonoDecimal _ | MonoNamedType _ | MonoRegionTy _ | MonoReadRef _
      | MonoWriteRef _ | MonoSpan _ | MonoSpanMut _ | MonoAddress _ | MonoPointer _ | MonoFnPtr _ ->
         false)
