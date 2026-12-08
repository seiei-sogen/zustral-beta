(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open LengthOfUtf8CharacterThatBeginsAt

let with_each_byte_that_is_not_utf8_in_hexadecimal (bytes: string): string =
  (* The pieces are kept last piece first and joined once at the end. Adding
     each piece to the text so far would copy that text for every byte. *)
  let rec pieces_from (index: int) (pieces_before_index_last_first: string list): string list =
    if index = String.length bytes then
      List.rev pieces_before_index_last_first
    else
      match length_of_utf8_character_that_begins_at bytes index with
      | Some length ->
         pieces_from (index + length) (String.sub bytes index length :: pieces_before_index_last_first)
      | None ->
         pieces_from (index + 1) (Printf.sprintf "\\x%02X" (Char.code bytes.[index]) :: pieces_before_index_last_first)
  in
  String.concat "" (pieces_from 0 [])
