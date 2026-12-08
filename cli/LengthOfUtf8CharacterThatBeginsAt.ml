(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)

let length_of_utf8_character_that_begins_at (bytes: string) (index: int): int option =
  (* Table 3-7 of the Unicode Standard, "Well-Formed UTF-8 Byte Sequences":
     a row for each shape of character, with the lowest and the highest value
     of each of its bytes. No row holds a character written with more bytes
     than it needs (C0 80), a surrogate (ED A0 80 to ED BF BF) or anything
     above U+10FFFF (F4 90 80 80 and on). *)
  let ranges_of_the_bytes_of_each_shape_of_character: (int * int) list list = [
      [(0x00, 0x7F)];
      [(0xC2, 0xDF); (0x80, 0xBF)];
      [(0xE0, 0xE0); (0xA0, 0xBF); (0x80, 0xBF)];
      [(0xE1, 0xEC); (0x80, 0xBF); (0x80, 0xBF)];
      [(0xED, 0xED); (0x80, 0x9F); (0x80, 0xBF)];
      [(0xEE, 0xEF); (0x80, 0xBF); (0x80, 0xBF)];
      [(0xF0, 0xF0); (0x90, 0xBF); (0x80, 0xBF); (0x80, 0xBF)];
      [(0xF1, 0xF3); (0x80, 0xBF); (0x80, 0xBF); (0x80, 0xBF)];
      [(0xF4, 0xF4); (0x80, 0x8F); (0x80, 0xBF); (0x80, 0xBF)];
    ]
  in
  let rec bytes_from_index_are_in_ranges (index: int) (ranges: (int * int) list): bool =
    match ranges with
    | [] ->
       true
    | (lowest, highest) :: ranges_of_later_bytes ->
       index < String.length bytes
       && lowest <= Char.code bytes.[index]
       && Char.code bytes.[index] <= highest
       && bytes_from_index_are_in_ranges (index + 1) ranges_of_later_bytes
  in
  Option.map List.length
    (List.find_opt (bytes_from_index_are_in_ranges index) ranges_of_the_bytes_of_each_shape_of_character)
