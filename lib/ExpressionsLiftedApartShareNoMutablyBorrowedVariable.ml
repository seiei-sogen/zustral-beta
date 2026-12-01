(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open Identifier
open Common
open LinearityErrors
open VariableUsesOfExpression

let check_expressions_lifted_apart_share_no_mutably_borrowed_variable (place: Error.place) (variable_uses_of_parts_lifted_apart: (identifier * variable_use) list list): unit =
  List.iteri (fun position variable_uses_of_part ->
      let variable_uses_of_other_parts = List.concat (List.filteri (fun other_position _ -> other_position <> position) variable_uses_of_parts_lifted_apart) in
      List.iter (fun (name, use) ->
          match use with
          | ReadOrBorrowedImmutably -> ()
          | BorrowedMutably | Reborrowed ->
             match List.find_opt (fun (other_name, _) -> equal_identifier name other_name) variable_uses_of_other_parts with
             | None -> ()
             | Some (_, ReadOrBorrowedImmutably) ->
                Error.linearity_error place (ReadWhileBorrowedWrite name)
             | Some (_, BorrowedMutably) ->
                Error.linearity_error place (CannotBorrow { mode = Write; name; state = ReportedBorrowedWrite })
             | Some (_, Reborrowed) ->
                Error.linearity_error place (CannotBorrow { mode = Reborrow; name; state = ReportedBorrowedWrite }))
        variable_uses_of_part)
    variable_uses_of_parts_lifted_apart
