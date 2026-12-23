(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Identifier
open Common

let definition_of_type_is_visible_in_module (vis: type_vis) (declaring_module: module_name) (using_module: module_name): bool =
  match vis with
  | TypeVisPublic -> true
  | TypeVisOpaque | TypeVisPrivate -> equal_module_name declaring_module using_module
