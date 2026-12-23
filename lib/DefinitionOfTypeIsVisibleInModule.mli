(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** Whether the module can use the definition of the type, that is, the slots
    of a record or the cases of a union, and not only its name. Every module
    can if the type is public, and only the declaring module if it is not.
    Constructing a record, destructuring it, reading its slots and a `case`
    over a union all ask here. The constructor of a union case does not: only a
    public union has cases that another module can import. *)
val definition_of_type_is_visible_in_module : Common.type_vis -> Identifier.module_name -> Identifier.module_name -> bool
