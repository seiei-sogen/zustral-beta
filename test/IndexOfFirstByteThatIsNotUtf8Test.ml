(*
   Part of the Austral project, under the Apache License v2.0 with LLVM Exceptions.
   Modified in the Zustral project, a fork of Austral.
   See LICENSE file for details.

   SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
*)
open OUnit2
open Zustral_cli.IndexOfFirstByteThatIsNotUtf8

let text_of_index (index: int option): string =
  match index with
  | Some index -> string_of_int index
  | None -> "none"

(* Bytes written out by hand from the Unicode Standard (issue #227). *)
let test_bytes_written_by_hand _ =
  List.iter (fun (bytes, index) ->
      assert_equal ~msg:(String.escaped bytes) ~printer:text_of_index index (index_of_first_byte_that_is_not_utf8 bytes))
    [
      ("", None);
      ("abc", None);
      (* U+58F2 and U+4E0A, three bytes each. *)
      ("\xE5\xA3\xB2\xE4\xB8\x8A", None);
      (* U+1F363, four bytes. *)
      ("\xF0\x9F\x8D\xA3", None);
      ("\xFF", Some 0);
      ("a\xFFb", Some 1);
      (* U+58F2 in UTF-8, then U+4E0A in Shift_JIS. *)
      ("\xE5\xA3\xB2\x8F\xE3", Some 3);
      (* The first two bytes of U+58F2: the character is cut off. *)
      ("\xE5\xA3", Some 0);
      (* A continuation byte with no first byte before it. *)
      ("a\x80", Some 1);
      (* U+0000 in two bytes: longer than it needs to be. *)
      ("\xC0\x80", Some 0);
      (* U+D800, a surrogate. *)
      ("\xED\xA0\x80", Some 0);
      (* U+110000, above the last code point. *)
      ("\xF4\x90\x80\x80", Some 0);
    ]

(* The encoding of every scalar value (U+0000 to U+D7FF and U+E000 to
   U+10FFFF), as the standard library writes it. *)
let every_utf8_character: (string, unit) Hashtbl.t =
  let characters: (string, unit) Hashtbl.t = Hashtbl.create 2_000_000 in
  let encoding: Buffer.t = Buffer.create 4 in
  let add_character_of_scalar_value (scalar_value: int): unit =
    Buffer.clear encoding;
    Buffer.add_utf_8_uchar encoding (Uchar.of_int scalar_value);
    Hashtbl.replace characters (Buffer.contents encoding) ()
  in
  for scalar_value = 0x0000 to 0xD7FF do add_character_of_scalar_value scalar_value done;
  for scalar_value = 0xE000 to 0x10FFFF do add_character_of_scalar_value scalar_value done;
  characters

(* The answer worked out from the set of characters, not from the ranges of
   bytes that the compiler holds: walk the bytes from the start, one character
   of the set at a time, to the first index where none of them begins. *)
let rec index_where_no_character_of_the_set_begins (bytes: string) (index: int): int option =
  if index = String.length bytes then
    None
  else
    let character_of_the_set_begins_with_length (length: int): bool =
      index + length <= String.length bytes && Hashtbl.mem every_utf8_character (String.sub bytes index length)
    in
    match List.find_opt character_of_the_set_begins_with_length [1; 2; 3; 4] with
    | Some length -> index_where_no_character_of_the_set_begins bytes (index + length)
    | None -> Some index

(* The two ends of each range of bytes in table 3-7 of the Unicode Standard
   ("Well-Formed UTF-8 Byte Sequences"), and the byte on each side of them. *)
let bytes_at_the_ends_of_the_ranges: char list =
  List.map Char.chr [
      0x00; 0x01; 0x7E; 0x7F; 0x80; 0x81; 0x8E; 0x8F; 0x90; 0x91; 0x9E; 0x9F; 0xA0; 0xA1; 0xBE; 0xBF;
      0xC0; 0xC1; 0xC2; 0xC3; 0xDE; 0xDF; 0xE0; 0xE1; 0xE2; 0xEB; 0xEC; 0xED; 0xEE; 0xEF;
      0xF0; 0xF1; 0xF2; 0xF3; 0xF4; 0xF5
    ]

let rec every_sequence_of_length (length: int) (check: string -> unit) (sequence_so_far: string): unit =
  if length = 0 then
    check sequence_so_far
  else
    List.iter (fun byte -> every_sequence_of_length (length - 1) check (sequence_so_far ^ String.make 1 byte))
      bytes_at_the_ends_of_the_ranges

(* A character is at most four bytes, so every way a character can go wrong at
   one of the ends is among the sequences of up to four of these bytes. *)
let test_every_sequence_of_bytes_at_the_ends_of_the_ranges _ =
  List.iter (fun length ->
      every_sequence_of_length length (fun bytes ->
          let expected: int option = index_where_no_character_of_the_set_begins bytes 0 in
          if index_of_first_byte_that_is_not_utf8 bytes <> expected then
            assert_equal ~msg:(String.escaped bytes) ~printer:text_of_index expected (index_of_first_byte_that_is_not_utf8 bytes))
        "")
    [1; 2; 3; 4]

let suite =
  "IndexOfFirstByteThatIsNotUtf8" >::: [
      "bytes written by hand" >:: test_bytes_written_by_hand;
      "every sequence of bytes at the ends of the ranges" >:: test_every_sequence_of_bytes_at_the_ends_of_the_ranges
    ]

let _ = run_test_tt_main suite
