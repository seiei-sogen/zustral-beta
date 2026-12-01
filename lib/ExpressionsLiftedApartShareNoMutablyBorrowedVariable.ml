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

let check_expressions_lifted_apart_share_no_mutably_borrowed_variable (place: Error.place) (parts: (qident * variable_use) list list): unit =
  List.iteri (fun index part ->
      let uses_in_other_parts = List.concat (List.filteri (fun other_index _ -> other_index <> index) parts) in
      List.iter (fun (name, use) ->
          match use with
          | ReadOrBorrowedImmutably -> ()
          | BorrowedMutably | Reborrowed ->
             match List.find_opt (fun (other_name, _) -> equal_qident name other_name) uses_in_other_parts with
             | None -> ()
             | Some (_, ReadOrBorrowedImmutably) ->
                Error.linearity_error place (ReadWhileBorrowedWrite (local_name name))
             | Some (_, BorrowedMutably) ->
                Error.linearity_error place (CannotBorrow { mode = Write; name = local_name name; state = ReportedBorrowedWrite })
             | Some (_, Reborrowed) ->
                Error.linearity_error place (CannotBorrow { mode = Reborrow; name = local_name name; state = ReportedBorrowedWrite }))
        part)
    parts
