(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open LengthOfUtf8CharacterThatBeginsAt

let with_each_byte_that_is_not_utf8_in_hexadecimal (bytes: string): string =
  let shown: Buffer.t = Buffer.create (String.length bytes) in
  let rec show_from (index: int): unit =
    if index < String.length bytes then
      match length_of_utf8_character_that_begins_at bytes index with
      | Some length ->
         Buffer.add_substring shown bytes index length;
         show_from (index + length)
      | None ->
         Buffer.add_string shown (Printf.sprintf "\\x%02X" (Char.code bytes.[index]));
         show_from (index + 1)
  in
  show_from 0;
  Buffer.contents shown
