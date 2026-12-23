(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

(** Whether a method stops the program when its operation fails, and is one that
    [lib/builtin/Pervasive.zum] defines for a built-in number type: the
    arithmetic operators, [modularDivide] and [rem] for the integer types, and
    only the division for the float types. The C function of such a method takes
    the position of the call as its last parameter, to show it in the message.

    The arguments are the module of the typeclass, the name of the method, and
    the type the method returns, which is the type of the instance. *)
val is_built_in_method_that_stops_program : Identifier.module_name -> Identifier.identifier -> MonoType.mono_ty -> bool
