(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open LengthOfUtf8CharacterThatBeginsAt

let index_of_first_byte_that_is_not_utf8 (bytes: string): int option =
  let rec index_of_first_such_byte_from (index: int): int option =
    if index = String.length bytes then
      None
    else
      match length_of_utf8_character_that_begins_at bytes index with
      | Some length -> index_of_first_such_byte_from (index + length)
      | None -> Some index
  in
  index_of_first_such_byte_from 0
