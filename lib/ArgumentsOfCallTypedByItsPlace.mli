(*
   Part of the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

open Type
open Identifier

(** The arguments of a call, typed one after the other in the order they are
    written. [infer_argument] types the argument of the parameter of that name,
    and gives [None] when the argument does not have the type that the place of
    the call gives it (issue #55). In a call that no type reaches it always
    types the argument (issue #75). The result is [None] at the first [None],
    and for a positional list that does not have one argument for each
    parameter. *)
val arguments_of_call_typed_by_its_place : (identifier -> Stages.AstDB.aexpr -> Stages.Tast.texpr option) -> value_parameter list -> Stages.AstDB.abstract_arglist -> Stages.Tast.typed_arglist option
